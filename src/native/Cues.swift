import AVFoundation

// Short tapered notes use the normal playback route, independently of paused speech.
final class Cues {
  private var player: AVAudioPlayer?
  static func wave(_ name: String) -> Data? {
    let notes: [Double]
    switch name {
    case "prepare": notes = [659]
    case "thinking": notes = [659, 988]
    case "paused": notes = [784, 494]
    case "resume": notes = [494, 784]
    case "waiting": notes = [440]
    case "empty", "error": notes = [330, 262]
    default: return nil
    }
    let rate = 24000
    let frames = 2640
    let size = frames * notes.count * 2
    var wav = Data()
    func add<T: FixedWidthInteger>(_ value: T) {
      var bytes = value.littleEndian
      withUnsafeBytes(of: &bytes) { wav.append(contentsOf: $0) }
    }
    wav.append(contentsOf: "RIFF".utf8)
    add(UInt32(36 + size))
    wav.append(contentsOf: "WAVEfmt ".utf8)
    add(UInt32(16))
    add(UInt16(1))
    add(UInt16(1))
    add(UInt32(rate))
    add(UInt32(2 * rate))
    add(UInt16(2))
    add(UInt16(16))
    wav.append(contentsOf: "data".utf8)
    add(UInt32(size))
    for pitch in notes {
      for n in 0..<frames {
        let time = Double(n) / Double(rate)
        let envelope = sin(.pi * Double(n) / Double(frames))
        let amplitude = name == "waiting" ? 2000.0 : 5100.0
        add(Int16(amplitude * envelope * envelope * sin(2 * .pi * pitch * time)))
      }
    }
    return wav
  }
  func play(_ name: String, volume: Float) {
    guard let wav = Self.wave(name) else { return }
    player = try? AVAudioPlayer(data: wav)
    player?.volume = volume
    player?.play()
  }
  func stop() { player?.stop() }
}
