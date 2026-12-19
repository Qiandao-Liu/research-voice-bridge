import Accelerate

struct SpeechBuffer {
  enum Boundary { case more, segment, end }
  var samples: [Float] = []
  var rate = 16000
  private(set) var detected = false
  private(set) var quiet = 0
  private(set) var continuing = false

  // Only manual recordings use an energy gate. A press ends those explicitly.
  mutating func record(_ chunk: [Float]) -> Boundary {
    guard !chunk.isEmpty else { return .more }
    var rms: Float = 0
    vDSP_rmsqv(chunk, 1, &rms, vDSP_Length(chunk.count))
    return append(chunk, speech: rms > 0.004, silence: nil)
  }

  mutating func append(_ chunk: [Float], speech: Bool, silence: Double?) -> Boundary {
    samples.append(contentsOf: chunk)
    if speech {
      detected = true
      quiet = 0
    } else if detected || continuing {
      quiet += chunk.count
      if let silence, Double(quiet) >= silence * Double(rate) { return .end }
    } else {
      // Retain the onset while the detector confirms speech.
      if samples.count > rate / 2 { samples.removeFirst(samples.count - rate / 2) }
    }
    return samples.count >= rate * 22 ? .segment : .more
  }

  mutating func take(final: Bool) -> SpeechBuffer {
    let part = self
    self = SpeechBuffer(rate: rate)
    if !final {
      continuing = part.detected || part.continuing
      quiet = part.quiet
    }
    return part
  }
}
