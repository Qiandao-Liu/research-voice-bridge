import AVFoundation
import Accelerate
import AppKit
import CoreAudio
import Speech

typealias Message = [String: Any]
func emit(_ key: String, _ value: String) {
  let data = try! JSONSerialization.data(withJSONObject: [key: value])
  FileHandle.standardOutput.write(data + Data([10]))
}
func device(_ selector: AudioObjectPropertySelector) -> String {
  var addr = AudioObjectPropertyAddress(
    mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
  var id: AudioDeviceID = 0
  var size = UInt32(MemoryLayout.size(ofValue: id))
  guard
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
      == 0, id != 0
  else { return "" }
  addr.mSelector = kAudioObjectPropertyName
  var name: Unmanaged<CFString>?
  size = UInt32(MemoryLayout.size(ofValue: name))
  guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &name) == 0 else { return "" }
  return (name?.takeRetainedValue() as String?) ?? ""
}

final class Audio: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
  let synth = AVSpeechSynthesizer()
  var cfg = Message()
  var engine: AVAudioEngine?
  var task: SFSpeechRecognitionTask?
  var recognizer: SFSpeechRecognizer?
  var generation = 0
  var controls: HeadphoneControls?
  var paused = false
  var ready = false, manual = false, held = false, speaking = false
  var route = "", partial = "", lastStatus = ""
  var changed = Date(), began = Date(), retry = Date()
  var accumulated = ""
  var silence = 1.6
  func status(_ s: String) {
    if lastStatus != s {
      lastStatus = s
      emit("state", s)
    }
  }
  func start(_ m: Message) {
    cfg = m
    synth.delegate = self
    silence = m["silence"] as? Double ?? 1.6
    manual = m["manual"] as? Bool ?? false
    AVCaptureDevice.requestAccess(for: .audio) { ok in
      guard ok else {
        emit("error", "请允许麦克风权限")
        return
      }
      SFSpeechRecognizer.requestAuthorization { auth in
        DispatchQueue.main.async {
          guard auth == .authorized else {
            emit("error", "请允许语音识别权限")
            return
          }
          self.ready = true
        }
      }
    }
  }
  func reset() {
    generation += 1
    engine?.stop()
    engine?.inputNode.removeTap(onBus: 0)
    engine = nil
    task?.cancel()
    task = nil
    partial = ""
    accumulated = ""
  }
  func rotate() {
    let saved = accumulated + partial + (partial.isEmpty ? "" : " ")
    reset()
    accumulated = saved
  }
  func finish() {
    let text = (accumulated + partial).trimmingCharacters(in: .whitespacesAndNewlines)
    reset()
    if !text.isEmpty { emit("text", text) }
  }
  func listen() {
    guard
      let r = SFSpeechRecognizer(locale: Locale(identifier: cfg["locale"] as? String ?? "zh-CN")),
      r.supportsOnDeviceRecognition, r.isAvailable
    else {
      status("本地识别不可用，请检查语言包")
      retry = Date().addingTimeInterval(4)
      return
    }
    recognizer = r
    let audio = AVAudioEngine()
    let node = audio.inputNode
    let f = node.outputFormat(forBus: 0)
    guard f.sampleRate > 0 && f.channelCount > 0 else {
      status("麦克风不可用")
      return
    }
    let req = SFSpeechAudioBufferRecognitionRequest()
    req.requiresOnDeviceRecognition = true
    req.shouldReportPartialResults = true
    req.contextualStrings = cfg["terms"] as? [String] ?? []
    let token = generation
    task = r.recognitionTask(with: req) { result, error in
      DispatchQueue.main.async {
        guard token == self.generation else { return }
        if let res = result {
          let text = res.bestTranscription.formattedString
          if text != self.partial {
            if self.partial.isEmpty && self.speaking { emit("barge", "yes") }
            self.partial = text
            self.changed = Date()
          }
          if res.isFinal {
            self.rotate()
            return
          }
        }
        if let err = error {
          self.reset()
          self.status(err.localizedDescription)
          self.retry = Date().addingTimeInterval(1)
        }
      }
    }
    node.installTap(onBus: 0, bufferSize: 1024, format: f) { buffer, _ in
      req.append(buffer)
      guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
      var rms: Float = 0
      vDSP_rmsqv(samples, 1, &rms, vDSP_Length(buffer.frameLength))
      if rms > 0.012 {
        DispatchQueue.main.async {
          if token == self.generation { self.changed = Date() }
        }
      }
    }
    engine = audio
    do {
      try audio.start()
      began = Date()
      status("监听中")
    } catch {
      reset()
      status(error.localizedDescription)
      retry = Date().addingTimeInterval(2)
    }
  }
  func headphoneEvent(_ event: String) {
    // Recheck the route in case it changed between timer ticks.
    let input = device(kAudioHardwarePropertyDefaultInputDevice)
    let output = device(kAudioHardwarePropertyDefaultOutputDevice)
    guard controls != nil, input + " → " + output == route, !held else { return }
    switch event {
    case "toggle", "play", "pause":
      guard speaking else { return }
      let pause = event == "toggle" ? !paused : event == "pause"
      guard pause != paused else { return }
      let changed = pause ? synth.pauseSpeaking(at: .immediate) : synth.continueSpeaking()
      if changed {
        paused = pause
        controls?.playback(!paused)
        emit("speaking", paused ? "paused" : "yes")
      }
    default:
      emit("gesture", event)
    }
  }
  func detachControls() {
    controls?.detach()
    controls = nil
    if paused { stop() }
  }
  func tick() {
    guard ready else { return }
    let input = device(kAudioHardwarePropertyDefaultInputDevice)
    let output = device(kAudioHardwarePropertyDefaultOutputDevice)
    let next = input + " → " + output
    if next != route {
      detachControls()
      route = next
      emit("route", next)
      reset()
      stop()
      retry = Date().addingTimeInterval(0.8)
    }
    let match = cfg["device"] as? String ?? "AirPods"
    guard
      !input.isEmpty && !output.isEmpty
        && (match.isEmpty
          || (input.localizedCaseInsensitiveContains(match)
            && output.localizedCaseInsensitiveContains(match)))
    else {
      status("等待耳机 " + match)
      return
    }
    if controls == nil, !match.isEmpty, let mode = cfg["airPodsControls"] as? String,
      ["presses", "tilts", "both"].contains(mode)
    {
      controls = HeadphoneControls(mode: mode) { [weak self] event in
        self?.headphoneEvent(event)
      }
      if speaking { controls?.playback(!paused) }
    }
    if manual && !held {
      status("按键待机")
      return
    }
    if speaking && match.isEmpty {
      status("扬声器保护")
      return
    }
    if !manual && (!partial.isEmpty || !accumulated.isEmpty)
      && -changed.timeIntervalSinceNow >= silence
    {
      finish()
    } else if task == nil {
      if Date() >= retry { listen() }
    } else if -began.timeIntervalSinceNow > 54 || engine?.isRunning != true {
      rotate()
    }
  }
  var pending = Set<ObjectIdentifier>()
  func stop() {
    pending.removeAll()
    synth.stopSpeaking(at: .immediate)
    endPlayback()
  }
  func endPlayback() {
    if speaking { controls?.playback(false) }
    speaking = false
    paused = false
    emit("speaking", "no")
  }
  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance)
  {
    guard pending.remove(ObjectIdentifier(utterance)) != nil else { return }
    if pending.isEmpty {
      retry = Date().addingTimeInterval(0.45)
      endPlayback()
    }
  }
  func command(_ m: Message) {
    switch m["op"] as? String {
    case "start": start(m)
    case "stop": stop()
    case "controls":
      detachControls()
      cfg["airPodsControls"] = m["mode"]
    case "hold":
      held.toggle()
      if !held { finish() } else { stop() }
    case "say":
      guard ready, !route.isEmpty, !lastStatus.hasPrefix("等待"), let text = m["text"] as? String
      else { return }
      let match = cfg["device"] as? String ?? "AirPods"
      if !match.isEmpty
        && !device(kAudioHardwarePropertyDefaultOutputDevice).localizedCaseInsensitiveContains(
          match)
      {
        return
      }
      if match.isEmpty {
        reset()
        retry = Date().addingTimeInterval(0.5)
      }
      if !speaking {
        speaking = true
        controls?.playback(true)
        emit("speaking", "yes")
      }
      let u = AVSpeechUtterance(string: text)
      let zh = text.range(of: "[一-龥]", options: .regularExpression) != nil
      let voice = cfg[zh ? "chineseVoice" : "englishVoice"] as? String ?? ""
      u.voice =
        AVSpeechSynthesisVoice(identifier: voice)
        ?? AVSpeechSynthesisVoice(language: zh ? "zh-CN" : "en-US")
      u.rate = (cfg["rate"] as? NSNumber)?.floatValue ?? 0.5
      u.volume = (cfg["volume"] as? NSNumber)?.floatValue ?? 1
      pending.insert(ObjectIdentifier(u))
      synth.speak(u)
    default: break
    }
  }
}
if CommandLine.arguments.contains("--probe") {
  emit("input", device(kAudioHardwarePropertyDefaultInputDevice))
  emit("output", device(kAudioHardwarePropertyDefaultOutputDevice))
  for v in AVSpeechSynthesisVoice.speechVoices()
  where v.language.hasPrefix("zh") || v.language.hasPrefix("en") { emit(v.name, v.identifier) }
  exit(0)
}
let app = NSApplication.shared
let audio = Audio()
DispatchQueue.global().async {
  while let line = readLine() {
    if let msg = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? Message {
      DispatchQueue.main.async { audio.command(msg) }
    }
  }
  exit(0)
}
Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in audio.tick() }
app.run()
