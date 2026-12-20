import AppKit
import CryptoKit
import SwiftUI

struct ChatFrame: Decodable {
  struct Line: Decodable, Identifiable {
    let id, role, text: String
  }
  var projectName: String?
  var speed: Double?
  var approval: Bool?
  var retryHint: String?
  var messages: [Line] = []
  var draft = ""
  var pending = ""
  var status = "Opening VS Code…"
  var mic = "Waiting for the extension"
  var playback = ""
  var queued = 0
  var model = ""
}

// Chat snapshots and a speed selector. Local connection to this project's extension host. Reconnect on VS Code reload.
final class ChatFeed: ObservableObject, @unchecked Sendable {
  @Published var frame = ChatFrame()
  @Published var connected = false
  private var worker: Thread?
  private let lock = NSLock()
  private var socketFD: Int32 = -1

  func start(_ project: URL) {
    guard let resolved = realpath(project.path, nil) else {
      frame.status = "Project unavailable"
      return
    }
    defer { free(resolved) }
    let canonical = String(cString: resolved).precomposedStringWithCanonicalMapping
    let key =
      SHA256.hash(data: Data(canonical.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
      + "-"
    let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
      ".research-voice-bridge")
    frame.status = "Waiting for VS Code"
    frame.mic = "Check trust in VS Code. Reload Window after upgrading."
    let thread = Thread { [weak self] in
      while !Thread.current.isCancelled {
        let files =
          (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? []
        let paths = files.filter {
          $0.lastPathComponent.hasPrefix(key) && $0.pathExtension == "sock"
        }
        .sorted { $0.created > $1.created }
        for file in paths {
          if Thread.current.isCancelled { return }
          if self?.read(file.path) == true { break }
        }
        Thread.sleep(forTimeInterval: 0.8)
      }
    }
    worker = thread
    thread.start()
  }

  func stop() {
    worker?.cancel()
    lock.withLock { if socketFD >= 0 { shutdown(socketFD, SHUT_RDWR) } }
  }

  func setSpeed(_ value: Double) {
    var byte = UInt8(value * 10)
    lock.withLock {
      guard socketFD >= 0 else { return }
      _ = Darwin.send(socketFD, &byte, 1, MSG_DONTWAIT)
    }
  }

  private func read(_ path: String) -> Bool {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(path.utf8) + [UInt8(0)]
    guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { return false }
    withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return false }
    defer {
      lock.withLock { socketFD = -1 }
      close(fd)
    }
    let length = socklen_t(MemoryLayout<sockaddr_un>.size)
    address.sun_len = UInt8(length)
    let ok = withUnsafePointer(to: &address) { ptr in
      ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(fd, $0, length) == 0 }
    }
    guard ok else { return false }
    var enabled: Int32 = 1
    guard
      setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout<Int32>.size)) == 0
    else { return false }
    lock.withLock { socketFD = fd }
    var chunk = [UInt8](repeating: 0, count: 65536)
    var buffer = Data()
    receive: while !Thread.current.isCancelled {
      let count = chunk.withUnsafeMutableBytes { Darwin.read(fd, $0.baseAddress, $0.count) }
      if count < 0 && errno == EINTR { continue }
      if count <= 0 { break }
      buffer.append(contentsOf: chunk.prefix(count))
      if buffer.count > 4_000_000 { break }
      while let end = buffer.firstIndex(of: 10) {
        guard let value = try? JSONDecoder().decode(ChatFrame.self, from: buffer[..<end]) else {
          break receive
        }
        buffer.removeSubrange(...end)
        DispatchQueue.main.async {
          self.connected = true
          self.frame = value
        }
      }
    }
    DispatchQueue.main.async {
      self.connected = false
      self.frame = ChatFrame(
        status: "Reconnecting…", mic: "Reopen the project in VS Code if needed.")
    }
    return true
  }
}

extension URL {
  fileprivate var created: Date {
    (try? resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
  }
}

struct ConversationView: View {
  @ObservedObject var feed: ChatFeed
  let project: String
  let projects: () -> Void
  let pin: (Bool) -> Void
  @State private var pinned = false
  private var data: ChatFrame { feed.frame }
  @State private var follow = true
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 46, height: 46)
        VStack(alignment: .leading, spacing: 3) {
          Text(data.projectName ?? project).font(.system(size: 16, weight: .semibold)).lineLimit(1)
            .truncationMode(
              .middle)
          Text(data.model.isEmpty ? "Research Voice Bridge" : data.model).font(.callout)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Toggle(isOn: $pinned) { Image(systemName: pinned ? "pin.fill" : "pin") }.toggleStyle(
          .button
        )
        .help("Keep this chat above other windows").onChange(of: pinned) { pin(pinned) }
        Button("Projects & Guide", action: projects).controlSize(.large)
      }.padding(.horizontal, 18).padding(.vertical, 12)
      Divider()
      HStack(spacing: 9) {
        Circle().fill(feed.connected && data.approval != true ? Color.green : Color.orange).frame(
          width: 8, height: 8)
        Text(data.status).font(.headline).lineLimit(2)
        Spacer()
        if !data.playback.isEmpty && data.status != data.playback && data.status != "Speech paused"
        {
          Image(systemName: data.playback == "Paused" ? "pause.fill" : "waveform").foregroundStyle(
            .indigo)
          Text(data.playback).font(.callout)
        }
        if let speed = data.speed {
          Picker("Reading speed", selection: Binding(get: { speed }, set: feed.setSpeed)) {
            ForEach([1.0, 1.5, 2.0, 3.0, 4.0], id: \.self) { value in
              Text(value.formatted() + "×").tag(value)
            }
          }.labelsHidden().frame(width: 78).help("Reading speed")
        }
        if !data.messages.isEmpty {
          Toggle(isOn: $follow) { Image(systemName: "arrow.down.to.line") }.toggleStyle(.button)
            .help("Follow new messages")
        }
      }.padding(.horizontal, 22).padding(.vertical, 10).background(Color.indigo.opacity(0.065))
      if data.approval == true {
        HStack(spacing: 12) {
          Image(systemName: "hand.raised.fill").foregroundStyle(.orange)
          Text(
            "In VS Code, click Approval required in the status bar to review the request. Queued messages wait for this task."
          )
          .font(.callout).fixedSize(horizontal: false, vertical: true)
          Spacer()
          Button("Show VS Code") {
            if pinned { pinned = false }
            NSRunningApplication.runningApplications(withBundleIdentifier: "com.microsoft.VSCode")
              .first?.activate(options: [.activateAllWindows])
          }
        }.padding(.horizontal, 20).padding(.vertical, 12).background(Color.orange.opacity(0.09))
      }
      if data.messages.isEmpty {
        VStack(spacing: 12) {
          Image(systemName: "waveform").font(.system(size: 38, weight: .medium)).foregroundStyle(
            .indigo)
          Text("Talk through an idea").font(.title2.bold())
          Text(
            "Click Voice in VS Code or press ⌘⌥V.\nSpeak naturally, then finish with “send draft”."
          )
          .multilineTextAlignment(.center).foregroundStyle(.secondary).lineSpacing(4)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(.background)
      } else {
        ScrollViewReader { proxy in
          ScrollView {
            LazyVStack(spacing: 16) {
              ForEach(data.messages) { row in
                let mine = row.role != "Codex"
                VStack(alignment: mine ? .trailing : .leading, spacing: 5) {
                  Text(row.role).font(.caption.bold()).foregroundStyle(.secondary)
                  Text(verbatim: row.text).font(.system(size: 14)).lineSpacing(3).textSelection(
                    .enabled
                  )
                  .fixedSize(horizontal: false, vertical: true)
                  .padding(.horizontal, 14).padding(.vertical, 11)
                  .background(
                    mine ? Color.indigo.opacity(0.13) : Color.secondary.opacity(0.09),
                    in: RoundedRectangle(cornerRadius: 15))
                }
                .padding(mine ? .leading : .trailing, 38)
                .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
              }
              Color.clear.frame(height: 1).id("bottom")
            }.padding(.horizontal, 20).padding(.top, 16)
          }.background(.background)
            .onAppear { proxy.scrollTo("bottom") }
            .onChange(of: data.messages.last?.text) { if follow { proxy.scrollTo("bottom") } }
            .onChange(of: follow) { if follow { proxy.scrollTo("bottom") } }
        }
      }
      Divider()
      VStack(alignment: .leading, spacing: 9) {
        if !data.pending.isEmpty {
          Label(
            data.queued > 0 ? "Queued · \(data.queued)" : "Preparing to send",
            systemImage: "paperplane"
          ).font(.headline)
          Text(verbatim: data.pending).lineLimit(3).textSelection(.enabled)
        }
        HStack {
          Label("Local draft", systemImage: "lock").font(.headline)
          Spacer()
          Text(data.mic).font(.callout).foregroundStyle(.secondary).lineLimit(2)
        }
        if data.approval == true, let hint = data.retryHint, !hint.isEmpty {
          Label(hint, systemImage: "exclamationmark.triangle").font(.callout)
        }
        if data.draft.isEmpty {
          Text("Your words will appear here as you pause.").foregroundStyle(.secondary)
        } else {
          ScrollView {
            Text(verbatim: data.draft).textSelection(.enabled).frame(
              maxWidth: .infinity, alignment: .leading)
          }
          .defaultScrollAnchor(.bottom).frame(height: data.draft.count > 45 ? 72 : 26)
        }
        Divider()
        Label("“Confirm and send” to submit  ·  “Discard draft” to clear", systemImage: "mic").font(
          .callout
        ).foregroundStyle(.secondary)
      }.padding(18)
    }.frame(minWidth: 455, minHeight: 535)
      .background(Color(nsColor: .windowBackgroundColor))
  }
}

@MainActor
final class ChatWindow: NSWindowController, NSWindowDelegate {
  let feed = ChatFeed()
  var closed: (() -> Void)?
  init(project: URL, projects: @escaping () -> Void) {
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 520, height: 670),
      styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false
    )
    super.init(window: window)
    window.isReleasedWhenClosed = false
    window.title = "Voice Bridge · Chat"
    window.delegate = self
    let view = ConversationView(
      feed: feed,
      project: project.pathExtension == "code-workspace"
        ? project.deletingPathExtension().lastPathComponent : project.lastPathComponent,
      projects: projects, pin: { [weak window] on in window?.level = on ? .floating : .normal })
    window.contentView = NSHostingView(rootView: view)
    window.setContentSize(NSSize(width: 520, height: 670))
    window.center()
    showWindow(nil)
  }
  required init?(coder: NSCoder) { fatalError() }
  func windowWillClose(_ notification: Notification) {
    feed.stop()
    closed?()
  }
}
