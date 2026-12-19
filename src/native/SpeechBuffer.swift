import Accelerate

// Keep only a short pre-roll until voice starts. Long turns are decoded in
// pieces, but they reach Codex only after a pause or explicit manual release.
struct SpeechBuffer {
  var samples: [Float] = []
  var voiced = 0, quiet = 0, rate = 16000
  var detected: Bool { voiced >= rate / 5 }
  mutating func append(_ chunk: [Float]) {
    guard !chunk.isEmpty else { return }
    var rms: Float = 0
    vDSP_rmsqv(chunk, 1, &rms, vDSP_Length(chunk.count))
    samples.append(contentsOf: chunk)
    if rms > 0.012 {
      voiced += chunk.count
      quiet = 0
    } else {
      quiet += chunk.count
    }
    if !detected && quiet > rate / 4 {
      voiced = 0
      if samples.count > rate / 3 { samples.removeFirst(samples.count - rate / 3) }
    }
  }
}
