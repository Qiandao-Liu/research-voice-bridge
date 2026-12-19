import AVFoundation
import Foundation

// Feed audio at microphone-sized intervals without mic access, real playback or a Codex request.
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
