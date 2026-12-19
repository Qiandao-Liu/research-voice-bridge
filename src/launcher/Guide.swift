import AppKit
import SwiftUI

enum ProjectChoice { case new, open, cancel }
enum GuidePage: String, CaseIterable {
  case start = "Quick start"
  case voice = "Voice commands"
  case headphones = "AirPods"
}

struct LauncherGuide: View {
  @State var page: GuidePage = .start
  let choose: (ProjectChoice) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack(spacing: 12) {
        Image(nsImage: NSApp.applicationIconImage)
          .resizable().frame(width: 62, height: 62).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 4) {
          Text("Research Voice Bridge").font(.system(size: 23, weight: .bold))
          Text("Choose a project to talk with Codex in VS Code.").foregroundStyle(.secondary)
        }
      }
      HStack {
        Label("User Guide", systemImage: "book").font(.headline)
        Spacer()
        Picker("User Guide", selection: $page) {
          ForEach(GuidePage.allCases, id: \.self) { item in
            Text(item.rawValue).tag(item)
          }
        }
        .labelsHidden().pickerStyle(.segmented).fixedSize()
      }
      VStack(spacing: 0) {
        switch page {
        case .start:
          row(
            "airpodspro", "Connect your headphones",
            "Select AirPods for both input and output in System Settings → Sound. Sign in to Codex in VS Code."
          )
          Divider()
          row(
            "mic.fill", "Click Voice in VS Code or press ⌘⌥V",
            "On first use, say each command three times or skip setup. Allow mic access and wait for Listening."
          )
          Divider()
          row(
            "paperplane.fill", "Finish with “send draft”",
            "Watch your draft in the chat window. One tone means preparing to send. Two rising notes mean Codex has accepted it."
          )
        case .voice:
          row(
            "waveform", "“Send draft”  ·  “Discard draft”",
            "Say “send draft” or “confirm and send” after your question. Say “discard draft” separately to clear it."
          )
          Divider()
          row(
            "pause.fill", "“Pause reading”  ·  “Resume reading”",
            "Pause and continue from the same spot. With headphones, you can also just start talking to pause playback."
          )
          Divider()
          row(
            "mic.slash.fill", "“End voice mode”",
            "Stop listening and clear the unsent draft. To interrupt a running Codex task, say “cancel task” before you exit."
          )
        case .headphones:
          row(
            "slider.horizontal.3", "Enable head tilts in VS Code",
            "Press ⇧⌘P, run Configure AirPods controls and choose Head tilts only. Allow Motion access. Media keys stay free."
          )
          Divider()
          row(
            "face.smiling", "Tilt left once to pause or resume",
            "Lean toward your left shoulder about 25°, hold briefly and return upright. A single stem press also works if enabled.",
            tilt: -25)
          Divider()
          row(
            "face.smiling", "Tilt right twice to send",
            "Wait for Draft ready. Tilt and return upright twice within five seconds. Rest upright for 1.5 seconds between tilts.",
            tilt: 25)
        }
      }
      .padding(.horizontal, 18)
      .background(.background, in: RoundedRectangle(cornerRadius: 14))
      .overlay(RoundedRectangle(cornerRadius: 14).stroke(.quaternary))
      Text(footnote).font(.callout).foregroundStyle(.secondary)
      HStack {
        Button("Cancel") { choose(.cancel) }.keyboardShortcut(.cancelAction)
        Spacer()
        Button("Open Project…") { choose(.open) }
          .help("Choose an existing folder or .code-workspace file")
        Button("New Project") { choose(.new) }
          .keyboardShortcut(.defaultAction)
          .help("Create a folder in ~/Research Voice Bridge/Projects")
      }
      .controlSize(.large)
    }
    .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 22)
    .frame(width: 588)
    .background(Color(nsColor: .windowBackgroundColor))
  }

  private var footnote: String {
    switch page {
    case .start:
      return "First launch installs Voice Bridge. The microphone stays off until you start."
    case .voice: return "A falling tone marks a pause. A soft pulse means Codex is still thinking."
    case .headphones:
      return "Tilts require motion support. You can always say “send draft” instead."
    }
  }

  private func row(_ icon: String, _ title: String, _ detail: String, tilt: Double = 0) -> some View
  {
    HStack(spacing: 16) {
      ZStack {
        RoundedRectangle(cornerRadius: 12).fill(Color.indigo.opacity(0.10))
        Image(systemName: icon).font(.system(size: 23, weight: .medium))
          .foregroundStyle(.indigo).rotationEffect(.degrees(tilt))
        if tilt != 0 {
          Text(tilt > 0 ? "2×" : "1×").font(.system(size: 11, weight: .bold))
            .padding(.horizontal, 5).padding(.vertical, 2)
            .background(Color.orange.opacity(0.92), in: Capsule())
            .foregroundStyle(Color.black).offset(x: 18, y: 17)
        }
      }.frame(width: 46, height: 46).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.system(size: 14, weight: .semibold))
        Text(detail).foregroundStyle(.secondary).lineSpacing(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(height: 85)
  }
}

@MainActor
final class ProjectChooser: NSObject, NSWindowDelegate {
  private var choice = ProjectChoice.cancel

  func run() -> ProjectChoice {
    let window = NSWindow(
      contentRect: .zero, styleMask: [.titled, .closable],
      backing: .buffered, defer: false)
    window.title = "Research Voice Bridge"
    window.level = .modalPanel
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isReleasedWhenClosed = false
    window.delegate = self
    let view = NSHostingView(
      rootView: LauncherGuide { [weak self] choice in
        self?.choice = choice
        NSApp.stopModal()
      })
    window.contentView = view
    window.setContentSize(view.fittingSize)
    window.center()
    NSApp.runModal(for: window)
    window.orderOut(nil)
    return choice
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    NSApp.stopModal()
    return false
  }
}
