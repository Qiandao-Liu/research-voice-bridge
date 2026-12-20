import AVFoundation

// Exercise the same synthesizer, player and time-pitch unit without sending
// sound to the speakers. Count audible frames to exclude synthesis latency.
let engine = AVAudioEngine()
let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512)!
try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 512)
let speech = SpeechPlayer(engine: engine)
let speeds: [Float] = [1, 1.5, 2, 3, 4]
var index = 0
var voiced = 0
var baseline: Float = 0
func start() {
  speech.speed = speeds[index]
  voiced = 0
  let u = AVSpeechUtterance(
    string:
      "This is an experiment about energy and sound. Please review the results and tell me what you think."
  )
  u.voice = AVSpeechSynthesisVoice(language: "en-US")
  speech.speak(u)
  let followup = AVSpeechUtterance(string: "请解释一下刚才的实验结果。")
  followup.voice = AVSpeechSynthesisVoice(language: "zh-CN")
  speech.speak(followup)
}
speech.onError = { fatalError("Speech render failed") }
speech.onFinish = {
  precondition(voiced > 0)
  if index == 0 { baseline = Float(voiced) }
  let ratio = baseline / Float(voiced)
  print("Requested", speeds[index], "measured", ratio)
  precondition(abs(ratio / speeds[index] - 1) < 0.15)
  index += 1
  if index == speeds.count { exit(0) }
  start()
}
speech.stop()
start()
var pausedAt = 0
Timer.scheduledTimer(withTimeInterval: 0.002, repeats: true) { _ in
  guard engine.isRunning else { return }
  if try! engine.renderOffline(512, to: output) == .success {
    let frames = UnsafeBufferPointer(
      start: output.floatChannelData![0], count: Int(output.frameLength))
    if frames.contains(where: { abs($0) > 0.005 }) { voiced += frames.count }
    if index == 0 && voiced > 24000 && pausedAt == 0 {
      pausedAt = voiced
      speech.pause()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
        precondition(voiced - pausedAt < 8192)
        speech.resume()
      }
    }
  }
}
DispatchQueue.main.asyncAfter(deadline: .now() + 25) { fatalError("Playback did not finish") }
RunLoop.main.run()
