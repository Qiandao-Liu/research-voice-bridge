// Pass the app resource path to build its ICNS. Run without arguments
// from the repository root to refresh the VS Code PNG after changing the SVG.
import AppKit

let files = FileManager.default
let temp = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try files.createDirectory(at: temp, withIntermediateDirectories: true)
defer { try? files.removeItem(at: temp) }
let icons = temp.appendingPathComponent("Voice.iconset")
try files.createDirectory(at: icons, withIntermediateDirectories: false)
let source = NSImage(contentsOfFile: "assets/icon/voice.svg")!
for points in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let size = points * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    source.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.restoreGraphicsState()
    let png = bitmap.representation(using: .png, properties: [:])!
    let suffix = scale == 2 ? "@2x" : ""
    try png.write(to: icons.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
    if CommandLine.arguments.count == 1 && points == 256 && scale == 1 {
      try png.write(to: URL(fileURLWithPath: "assets/icon/voice.png"))
    }
  }
}
if CommandLine.arguments.count == 2 {
  let tool = Process()
  tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
  tool.arguments = ["-c", "icns", icons.path, "-o", CommandLine.arguments[1]]
  try tool.run()
  tool.waitUntilExit()
  precondition(tool.terminationStatus == 0, "iconutil failed")
}
