import AppKit
import UniformTypeIdentifiers

let app = NSApplication.shared
app.setActivationPolicy(.regular)
Timer.scheduledTimer(withTimeInterval: 0.05, repeats: false) { _ in
  app.activate(ignoringOtherApps: true)
  let fm = FileManager.default
  let root = Bundle.main.bundleURL.deletingLastPathComponent()
  func fail(_ text: String) -> Never {
    let alert = NSAlert()
    alert.messageText = "Research Voice Bridge"
    alert.informativeText = text
    alert.runModal()
    exit(1)
  }
  guard
    let vscode = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode")
  else {
    fail("Install Visual Studio Code for Apple Silicon first.")
  }
  let code = vscode.appendingPathComponent("Contents/Resources/app/bin/code")
  let alert = NSAlert()
  alert.messageText = "Research Voice Bridge"
  alert.informativeText =
    "Choose where to use Codex. The first launch installs the bundled extension. Click Voice in VS Code to start listening."
  alert.addButton(withTitle: "New")
  alert.addButton(withTitle: "Open")
  alert.addButton(withTitle: "Cancel")
  let folder: URL
  switch alert.runModal() {
  case .alertFirstButtonReturn:
    folder = fm.homeDirectoryForCurrentUser.appendingPathComponent(
      "Research Voice Bridge/Projects/Research-" + UUID().uuidString.lowercased())
    do { try fm.createDirectory(at: folder, withIntermediateDirectories: true) } catch {
      fail("Could not create a research folder. Check your folder permissions.")
    }
  case .alertSecondButtonReturn:
    let picker = NSOpenPanel()
    picker.canChooseDirectories = true
    picker.canChooseFiles = true
    picker.allowedContentTypes = [UTType(filenameExtension: "code-workspace")!]
    guard picker.runModal() == .OK, let selection = picker.url else { exit(0) }
    folder = selection
  default: exit(0)
  }
  let panel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 450, height: 70), styleMask: [.titled],
    backing: .buffered,
    defer: false)
  panel.title = "Research Voice Bridge"
  let label = NSTextField(labelWithString: "Preparing local speech model…")
  label.frame = NSRect(x: 18, y: 20, width: 420, height: 26)
  panel.contentView?.addSubview(label)
  panel.center()
  panel.makeKeyAndOrderFront(nil)

  func run(_ file: URL, _ args: [String]) throws -> String {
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
        domain: "Bridge", code: 1, userInfo: [NSLocalizedDescriptionKey: String(text.suffix(1200))])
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
      DispatchQueue.main.async { app.terminate(nil) }
    } catch {
      DispatchQueue.main.async {
        panel.close()
        fail(
          "Open the launcher inside the cloned repository.\n"
            + error.localizedDescription)
      }
    }
  }
}
app.run()
