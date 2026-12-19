import Foundation

// Synthetic headphone gravity vectors at 50 Hz. No devices or permissions required.
func simulate(_ steps: [(angle: Double, samples: Int)], pitch: Double = 0) -> [String] {
  var detector = TiltDetector()
  var time = 0.0
  var output: [String] = []
  for step in steps {
    if step.samples == 0 {
      time += 1
      continue
    }
    let angle = step.angle * Double.pi / 180
    for _ in 0..<step.samples {
      let result = detector.sample(
        x: sin(angle) * cos(pitch), y: sin(pitch),
        z: -cos(angle) * cos(pitch), time: time)
      if let result { output.append(result) }
      time += 0.02
    }
  }
  return output
}

let center = (0.0, 25)
let left = (-26.0, 15)
let right = (26.0, 15)
precondition(simulate([center, left, center]) == ["tiltLeft"])
precondition(simulate([center, right, center]) == ["tiltRight"])
precondition(simulate([center, left, center, right, center]) == ["tiltLeft"])
precondition(simulate([center, left, (0, 80), right, center]) == ["tiltLeft", "tiltRight"])
precondition(simulate([center, left]).isEmpty)  // no return
precondition(simulate([left, center]).isEmpty)  // no neutral baseline
precondition(simulate([center, (25, 5), center]).isEmpty)  // quick bump
precondition(simulate([center, (12, 30), center]).isEmpty)  // small motion
precondition(simulate([center, (26, 90), center]).isEmpty)  // prolonged lean
precondition(simulate([center, right, (0, 0), center]).isEmpty)  // sensor gap
precondition(simulate([center, left, center], pitch: 0.7).isEmpty)  // looking down
print("Head tilt detection passed")

for rate in [16000, 48000] {
  var audio = SpeechBuffer(rate: rate)
  let silence = [Float](repeating: 0, count: rate / 20)
  let sound = [Float](repeating: 0.08, count: rate / 20)
  for _ in 0..<600 { audio.append(silence) }
  precondition(!audio.detected && audio.samples.count <= rate / 3)
  audio.append(sound)
  for _ in 0..<10 { audio.append(silence) }
  precondition(!audio.detected)
  for _ in 0..<5 { audio.append(sound) }
  precondition(audio.detected && audio.quiet == 0)
  for _ in 0..<36 { audio.append(silence) }
  precondition(audio.detected && audio.quiet == rate * 18 / 10)
  audio.append(sound)
  precondition(audio.quiet == 0)
}
