import AppKit
import UniformTypeIdentifiers

let app = NSApplication.shared
app.setActivationPolicy(.regular)
@MainActor
final class Launcher: NSObject, NSApplicationDelegate {
  var windows: [ChatWindow] = []
  func openChooser() {
    Timer.scheduledTimer(withTimeInterval: 0.05, repeats: false) { _ in
      MainActor.assumeIsolated { self.choose() }
    }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if let active = windows.last { active.showWindow(nil) }
    return true
  }
  func choose() {
    app.activate(ignoringOtherApps: true)
    let fm = FileManager.default
    let root = Bundle.main.bundleURL.deletingLastPathComponent()
    func fail(_ text: String) {
      let alert = NSAlert()
      alert.messageText = "Research Voice Bridge"
      alert.informativeText = text
      alert.runModal()
      if windows.isEmpty { app.terminate(nil) }
    }
    let choice = ProjectChooser().run()
    if choice == .cancel {
      if windows.isEmpty { app.terminate(nil) }
      return
    }
    guard
      let vscode = NSWorkspace.shared.urlForApplication(
        withBundleIdentifier: "com.microsoft.VSCode")
    else {
      return fail("Install Visual Studio Code for Apple Silicon first.")
    }
    let code = vscode.appendingPathComponent("Contents/Resources/app/bin/code")
    let folder: URL
    switch choice {
    case .new:
      folder = fm.homeDirectoryForCurrentUser.appendingPathComponent(
        "Research Voice Bridge/Projects/Research-" + UUID().uuidString.lowercased())
      do { try fm.createDirectory(at: folder, withIntermediateDirectories: true) } catch {
        return fail("Could not create a research folder. Check your folder permissions.")
      }
    case .open:
      let picker = NSOpenPanel()
      picker.canChooseDirectories = true
      picker.canChooseFiles = true
      picker.allowedContentTypes = [UTType(filenameExtension: "code-workspace")!]
      guard picker.runModal() == .OK, let selection = picker.url else {
        if windows.isEmpty { app.terminate(nil) }
        return
      }
      folder = selection
    case .cancel: return
    }
    let chat = ChatWindow(project: folder) { [weak self] in self?.openChooser() }
    windows.append(chat)
    chat.closed = { [weak chat] in
      self.windows.removeAll { $0 === chat }
      if self.windows.isEmpty { app.terminate(nil) }
    }
    chat.feed.frame.status = "Preparing Voice Bridge…"
    chat.feed.frame.mic = "Checking the local extension"
    @Sendable func run(_ file: URL, _ args: [String]) throws -> String {
      let p = Process()
      let out = Pipe()
      p.executableURL = file
      p.arguments = args
      p.standardOutput = out
      p.standardError = out
      var env = ProcessInfo.processInfo.environment
      env["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
      env.removeValue(forKey: "VSCODE_IPC_HOOK_CLI")
      p.environment = env
      try p.run()
      let data = out.fileHandleForReading.readDataToEndOfFile()
      p.waitUntilExit()
      let text = String(decoding: data, as: UTF8.self)
      if p.terminationStatus != 0 {
        throw NSError(
          domain: "Bridge", code: 1,
          userInfo: [NSLocalizedDescriptionKey: String(text.suffix(1200))])
      }
      return text
    }
    DispatchQueue.global().async {
      do {
        let version =
          Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as! String
        let versions = try run(code, ["--list-extensions", "--show-versions"])
        let installed = versions.split(separator: "\n").first {
          $0.hasPrefix("local-research.research-voice-bridge@")
        }?.split(separator: "@").last
        if installed == nil
          || String(installed!).compare(version, options: .numeric) == .orderedAscending
        {
          let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString + ".vsix")
          defer { try? FileManager.default.removeItem(at: tmp) }
          _ = try run(
            URL(fileURLWithPath: "/bin/bash"),
            [root.appendingPathComponent("src/launcher/assemble.sh").path, root.path, tmp.path])
          _ = try run(code, ["--install-extension", tmp.path])
        }
        _ = try run(code, ["--new-window", folder.path])
        DispatchQueue.main.async {
          guard self.windows.contains(where: { $0 === chat }) else { return }
          chat.feed.start(folder)
          chat.showWindow(nil)
          app.activate(ignoringOtherApps: true)
        }
      } catch {
        DispatchQueue.main.async {
          chat.feed.frame.status = "Could not open project"
          fail(
            "Open the launcher inside the cloned repository.\n"
              + error.localizedDescription)
        }
      }
    }
  }
}
let launcher = MainActor.assumeIsolated { Launcher() }
app.delegate = launcher
MainActor.assumeIsolated { launcher.openChooser() }
app.run()
