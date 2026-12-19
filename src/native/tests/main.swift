import AVFoundation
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

for rate in [16000, 24000, 44100, 48000] {
  var audio = SpeechBuffer(rate: rate)
  let noise = [Float](repeating: 0.04, count: rate / 20)
  let sound = [Float](repeating: 0.008, count: rate / 20)
  var fragments = 0
  func feed(_ speaking: Bool, _ frames: Int) {
    for _ in 0..<frames {
      switch audio.append(speaking ? sound : noise, speech: speaking, silence: 1.2) {
      case .more: break
      case .segment: _ = audio.take(final: false)
      case .end:
        let part = audio.take(final: true)
        precondition(part.detected || part.continuing)
        fragments += 1
      }
    }
  }
  feed(false, 600)
  precondition(fragments == 0 && audio.samples.count <= rate / 2)
  for expected in 1...10 {
    feed(true, 20)
    feed(false, 16)
    feed(true, 10)
    feed(false, 23)
    precondition(fragments == expected - 1)
    feed(false, 1)
    precondition(fragments == expected && !audio.detected)
  }
  // A 22-second chunk boundary inside a pause must not reset the silence clock.
  feed(true, 430)
  feed(false, 10)
  precondition(audio.continuing && fragments == 10)
  feed(false, 14)
  precondition(fragments == 11 && !audio.continuing)
  for _ in 0..<10 { _ = audio.record(sound) }
  for _ in 0..<60 { precondition(audio.record([Float](repeating: 0, count: rate / 20)) == .more) }
  precondition(audio.take(final: true).detected)
}

// Validate audio without playing it or opening a microphone.
for cue in ["prepare", "thinking", "waiting", "paused", "resume", "error"] {
  let wave = Cues.wave(cue)!
  let player = try AVAudioPlayer(data: wave)
  precondition(player.duration >= 0.10 && player.duration <= 0.23)
}
precondition(Cues.wave("prepare") != Cues.wave("thinking"))
precondition(Cues.wave("paused") != Cues.wave("resume"))
