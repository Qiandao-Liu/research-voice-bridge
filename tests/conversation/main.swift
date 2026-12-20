import AVFoundation
import Foundation

var setupEvents = [String]()
func emit(_ key: String, _ value: String) {
  precondition(key == "setup")
  setupEvents.append(value)
}

// Feed audio at microphone-sized intervals without mic access, real playback or a Codex request.
if CommandLine.arguments[2] == "--commands" {
  let root = CommandLine.arguments[3]
  let readings = [
    "Sand draft", "This guy draft", "Paws reading", "Resume reeding", "Confirm and sent",
  ]
  func clip(_ index: Int, _ speed: Int) throws -> ([Float], Int) {
    let wav = try AVAudioFile(forReading: URL(fileURLWithPath: "\(root)/\(index)-\(speed).wav"))
    let pcm = AVAudioPCMBuffer(
      pcmFormat: wav.processingFormat, frameCapacity: AVAudioFrameCount(wav.length))!
    try wav.read(into: pcm)
    return (
      Array(UnsafeBufferPointer(start: pcm.floatChannelData![0], count: Int(pcm.frameLength))),
      Int(wav.processingFormat.sampleRate)
    )
  }
  let path = root + "/profile.json"
  let wizard = Calibration(path: path, first: true)
  wizard.start()
  wizard.accept(nil)
  precondition(wizard.takes.isEmpty && wizard.index == 0)
  for i in VoiceProfile.phrases.indices {
    for speed in [92, 100, 108] {
      let (pcm, rate) = try clip(i, speed)
      wizard.accept(VoiceSample(pcm, rate: rate))
    }
  }
  precondition(!wizard.collecting && wizard.count == 5 && setupEvents.isEmpty)
  wizard.save(skip: false)
  let cancelled = Calibration(path: path, first: false)
  cancelled.save(skip: true)
  precondition(setupEvents == ["saved", "cancelled"])
  let saved = VoiceProfile.load(path)!
  let serialized = try String(contentsOfFile: path, encoding: .utf8)
  precondition(!serialized.contains("\"reading\":"))
  // The current prompt labels the sound, regardless of how ASR might spell it.
  let alternative = Calibration(path: root + "/alternative.json", first: true)
  alternative.start()
  let (other, otherRate) = try clip(2, 105)
  alternative.accept(VoiceSample(other, rate: otherRate))
  precondition(alternative.takes.count == 1)
  let attributes = try FileManager.default.attributesOfItem(atPath: path)
  precondition(attributes[.posixPermissions] as? Int == 0o600)
  precondition(
    VoiceSample([Float](repeating: 0, count: 16000), rate: 16000) == nil)
  for (i, phrase) in VoiceProfile.phrases.enumerated() {
    let (pcm, rate) = try clip(i, 105)
    print("Testing held-out audio for", phrase, "with transcript", readings[i])
    precondition(saved.correct(readings[i], pcm: pcm, rate: rate) == phrase)
    for j in readings.indices where j != i {
      precondition(saved.correct(readings[j], pcm: pcm, rate: rate) == readings[j])
    }
    for ordinary in [
      "Do not send draft", "Second draft", "Confirm and never send", "We can review the sent draft",
      "Discuss this guy draft",
    ] {
      precondition(saved.correct(ordinary, pcm: pcm, rate: rate) == ordinary)
    }
    let fallback = saved.correct("", pcm: pcm, rate: rate)
    precondition(fallback == ([2, 3].contains(i) ? phrase : ""))
    if i < 2 {
      for misheard
        in (i == 0
        ? ["Sent drift.", "Sendrift.", "Sender draft."]
        : ["Dis car draftra", "This car draftraft."])
      {
        precondition(saved.correct(misheard, pcm: pcm, rate: rate) == phrase)
      }
    }
  }
  let skipped = Calibration(path: root + "/skip.json", first: true)
  skipped.save(skip: true)
  precondition(VoiceProfile.load(skipped.path)?.samples.isEmpty == true)
  exit(0)
}
let model = MixedRecognizer(CommandLine.arguments[1])!
for file in CommandLine.arguments.dropFirst(2) {
  let wav = try AVAudioFile(forReading: URL(fileURLWithPath: file))
  let format = wav.processingFormat
  let rate = Int(format.sampleRate)
  let detector = VoiceActivity(model: CommandLine.arguments[1] + "/silero_vad.onnx", rate: rate)!
  var audio = SpeechBuffer(rate: rate)
  var results = [String]()
  let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024)!
  while wav.framePosition < wav.length {
    try wav.read(into: pcm, frameCount: 1024)
    let samples = Array(
      UnsafeBufferPointer(start: pcm.floatChannelData![0], count: Int(pcm.frameLength)))
    let boundary = audio.append(
      samples, speech: detector.speech(samples), silence: 0.8 - VoiceActivity.release)
    if boundary == .end {
      let part = audio.take(final: true)
      let text = model.decode(part.samples, rate: rate)
      print(rate, Double(wav.framePosition) / Double(rate), text)
      results.append(text)
    }
  }
  guard results.count == 2, results[0].lowercased().contains("test"), results[1].contains("实验")
  else {
    print("Expected two local draft fragments, got", results)
    exit(1)
  }
}
