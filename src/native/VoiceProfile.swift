import Accelerate
import Foundation

// Command templates are short sequences of normalized spectral features.
// Raw audio and the recognizer's free-form transcripts are never serialized.
struct VoiceSample: Codable {
  let frames: [[Float]]

  static func normalize(_ text: String) -> String {
    String(text.lowercased().filter { $0.isLetter || $0.isNumber })
  }

  init?(_ pcm: [Float], rate: Int) {
    guard rate >= 8000, !pcm.isEmpty, pcm.count < rate * 6 else { return nil }
    // Match across Bluetooth and built-in microphone sample rates.
    var samples = pcm
    if rate != 16000 {
      guard
        let converter = SherpaOnnxCreateLinearResampler(
          Int32(rate), 16000, Float(min(rate, 16000)) * 0.45, 6)
      else { return nil }
      defer { SherpaOnnxDestroyLinearResampler(converter) }
      guard let out = SherpaOnnxLinearResamplerResample(converter, pcm, Int32(pcm.count), 1) else {
        return nil
      }
      defer { SherpaOnnxLinearResamplerResampleFree(out) }
      samples = Array(UnsafeBufferPointer(start: out.pointee.samples, count: Int(out.pointee.n)))
    }
    // Use 25 ms frames, 15 ms apart. Trim quiet lead-in and trailing padding.
    let offsets = Array(stride(from: 0, through: samples.count - 400, by: 240))
    let energy = offsets.map { i in samples[i..<i + 400].reduce(Float(0)) { $0 + $1 * $1 } }
    guard let peak = energy.max(), peak > 0.0001,
      let start = energy.firstIndex(where: { $0 > peak * 0.004 }),
      let end = energy.lastIndex(where: { $0 > peak * 0.004 }),
      (10...260).contains(end - start),
      let fft = vDSP_DFT_zop_CreateSetup(nil, 512, .FORWARD)
    else { return nil }
    defer { vDSP_DFT_DestroySetup(fft) }
    var input = [Float](repeating: 0, count: 512)
    let zeros = input
    var real = input
    var imag = input
    var result = [[Float]]()
    for frame in start...end {
      let offset = offsets[frame]
      for i in 0..<400 {
        let k = offset + i
        input[i] = (samples[k] - 0.96 * samples[max(k - 1, 0)]) * Self.window[i]
      }
      vDSP_DFT_Execute(fft, input, zeros, &real, &imag)
      var bands = [Float]()
      for (lo, hi) in zip(Self.edges, Self.edges.dropFirst()) {
        var power: Float = 0
        for k in lo..<hi { power += real[k] * real[k] + imag[k] * imag[k] }
        bands.append(log(max(1e-8, power / Float(hi - lo))))
      }
      let mean = bands.reduce(0, +) / Float(bands.count)
      let centered = bands.map { $0 - mean }
      let length = sqrt(centered.reduce(Float(1e-6)) { $0 + $1 * $1 })
      result.append(centered.map { $0 / length })
    }
    frames = result
  }

  private static let edges = [
    4, 6, 8, 10, 12, 15, 18, 21, 25, 29, 34, 39, 45, 52, 60, 69, 79, 90, 103, 118, 135, 154, 176,
    201, 229,
  ]
  private static let window = (0..<400).map { 0.54 - 0.46 * cos(2 * Float.pi * Float($0) / 399) }

  // Banded dynamic time warping tolerates modest variations in speaking speed.
  func distance(to other: VoiceSample) -> Float {
    let n = frames.count
    let m = other.frames.count
    guard max(n, m) * 10 <= min(n, m) * 16 else { return 1 }
    var previous = [Float](repeating: .infinity, count: m + 1)
    previous[0] = 0
    for i in 1...n {
      var row = [Float](repeating: .infinity, count: m + 1)
      let center = i * m / n
      let radius = max(5, m / 5)
      for j in max(1, center - radius)...min(m, center + radius) {
        var similarity: Float = 0
        vDSP_dotpr(frames[i - 1], 1, other.frames[j - 1], 1, &similarity, 24)
        let cost = max(0, 1 - similarity)
        row[j] = min(previous[j - 1] + 2 * cost, min(previous[j], row[j - 1]) + cost + 0.04)
      }
      previous = row
    }
    return previous[m] / Float(n + m)
  }
  var valid: Bool {
    (11...261).contains(frames.count)
      && frames.allSatisfy { $0.count == 24 && $0.allSatisfy(\.isFinite) }
  }
}

struct VoiceProfile: Codable {
  static let phrases = [
    "Send draft", "Discard draft", "Pause reading", "Resume reading", "Confirm and send",
  ]
  var samples: [String: [VoiceSample]] = [:]

  static func load(_ path: String) -> VoiceProfile? {
    guard let data = FileManager.default.contents(atPath: path), data.count <= 3_000_000,
      let profile = try? JSONDecoder().decode(Self.self, from: data),
      profile.samples.allSatisfy({
        phrases.contains($0.key) && $0.value.count == 3 && $0.value.allSatisfy(\.valid)
      })
    else { return nil }
    return profile
  }
  func save(_ path: String) throws {
    let file = URL(fileURLWithPath: path)
    let temporary = file.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
    let fm = FileManager.default
    guard
      fm.createFile(
        atPath: temporary.path, contents: try JSONEncoder().encode(self),
        attributes: [.posixPermissions: 0o600])
    else { throw CocoaError(.fileWriteUnknown) }
    defer { try? fm.removeItem(at: temporary) }
    guard rename(temporary.path, file.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
  }

  func correct(_ transcript: String, pcm: [Float], rate: Int) -> String {
    guard !samples.isEmpty, transcript.count < 40,
      let sample = VoiceSample(pcm, rate: rate)
    else { return transcript }
    return match(sample, transcript: transcript) ?? transcript
  }

  func match(_ sample: VoiceSample, transcript: String) -> String? {
    let text = VoiceSample.normalize(transcript)
    guard !Self.phrases.contains(where: { VoiceSample.normalize($0) == text }) else { return nil }
    var scores = [(String, Float)]()
    for (phrase, examples) in samples where examples.count == 3 {
      let distances = examples.map { sample.distance(to: $0) }.sorted()
      scores.append((phrase, distances[1]))
    }
    scores.sort { $0.1 < $1.1 }
    guard let (phrase, score) = scores.first,
      score + 0.045 < (scores.dropFirst().first?.1 ?? 1),
      !text.contains("not"), !text.contains("dont"), !text.contains("never"),
      !text.hasPrefix("second")
    else { return nil }
    // Only use a sound-only fallback for reversible playback controls.
    // Submission and deletion always require supporting text at runtime.
    if score < 0.16, ["Pause reading", "Resume reading"].contains(phrase),
      text.count <= 14, !Self.phrases.contains(where: { Self.plausible(text, for: $0) })
    {
      return phrase
    }
    guard score < 0.21, Self.plausible(text, for: phrase) else { return nil }
    return phrase
  }

  private static func plausible(_ t: String, for phrase: String) -> Bool {
    switch phrase {
    case "Send draft":
      return t.range(
        of: #"^(s[eai]n[dt]?(er)?|scent|centent)(draft|drift|draf|draught)$"#,
        options: .regularExpression) != nil
    case "Discard draft":
      return t.range(
        of:
          #"^(dis|this|disk|these)(car|card|guy|guard|gar|ka)?(d|dra[fv]t(ra|raft)?|drift|draught)$"#,
        options: .regularExpression) != nil
    case "Pause reading":
      return t.range(of: #"^(paus|paws|po[sz])e?ree?ading$"#, options: .regularExpression) != nil
    case "Resume reading":
      return t.range(of: #"^re[sz]ume?(reading|riding|reeding)$"#, options: .regularExpression)
        != nil
    case "Confirm and send":
      return t.range(of: #"^confirm(and|an)?sen[td]$"#, options: .regularExpression) != nil
    default: return false
    }
  }
}
