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
    fail("Install Visual Studio Code for Apple Silicon first. 请先安装 Apple Silicon 版 VS Code。")
  }
  let code = vscode.appendingPathComponent("Contents/Resources/app/bin/code")
  let alert = NSAlert()
  alert.messageText = "Research Voice Bridge"
  alert.informativeText =
    "Choose where to use Codex. The first launch installs the bundled extension. Click Voice in VS Code to start listening.\n\n首次使用会安装随仓库提供的扩展。进入 VS Code 后点击 Voice 开始监听。"
  alert.addButton(withTitle: "New · 新建工作区")
  alert.addButton(withTitle: "Open · 已有工作区")
  alert.addButton(withTitle: "Cancel · 取消")
  let folder: URL
  switch alert.runModal() {
  case .alertFirstButtonReturn:
    folder = fm.homeDirectoryForCurrentUser.appendingPathComponent(
      "Research Voice Bridge/Research-" + String(UUID().uuidString.prefix(8)))
    do { try fm.createDirectory(at: folder, withIntermediateDirectories: true) } catch {
      fail(error.localizedDescription)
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
  let label = NSTextField(labelWithString: "Preparing local speech model… 正在准备本地模型…")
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
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".vsix")
        defer { try? FileManager.default.removeItem(at: tmp) }
        _ = try run(
          URL(fileURLWithPath: "/bin/bash"),
          [root.appendingPathComponent("launcher/assemble.sh").path, root.path, tmp.path])
        _ = try run(code, ["--install-extension", tmp.path])
      }
      _ = try run(code, ["--new-window", folder.path])
      DispatchQueue.main.async { app.terminate(nil) }
    } catch {
      DispatchQueue.main.async {
        panel.close()
        fail(
          "Open the launcher inside the cloned repository. 请从克隆目录内打开。\n"
            + error.localizedDescription)
      }
    }
  }
}
app.run()
