import AVFoundation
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
  let cues = Cues()
  func cue(_ name: String) {
    guard ready, routeReady, cfg["soundCues"] as? Bool != false else { return }
    let match = cfg["device"] as? String ?? "AirPods"
    guard
      match.isEmpty
        || device(kAudioHardwarePropertyDefaultOutputDevice).localizedCaseInsensitiveContains(match)
    else { return }
    cues.play(name, volume: (cfg["volume"] as? NSNumber)?.floatValue ?? 1)
  }
  var cfg = Message()
  var calibration: Calibration?
  var profile: VoiceProfile?
  var mixed: MixedRecognizer?
  var buffer = SpeechBuffer()
  var pieces = ""
  var activity: VoiceActivity?
  let decoding = DispatchQueue(label: "local.mixed.decode")
  var engine: AVAudioEngine?
  var task: SFSpeechRecognitionTask?
  var recognizer: SFSpeechRecognizer?
  var generation = 0
  var controls: HeadphoneControls?
  var paused = false
  var routeReady = false
  var ready = false, manual = false, held = false, speaking = false
  var route = "", partial = "", lastStatus = ""
  var changed = Date(), began = Date(), retry = Date()
  var accumulated = ""
  var silence = 0.8
  var pendingTranscripts = 0
  func status(_ s: String) {
    if let calibration {
      switch s {
      case "Listening · Hands-free": calibration.status = "Listening"
      case "Hearing you · Drafting": calibration.status = "Hearing you…"
      default: calibration.status = s
      }
      return
    }
    if lastStatus != s {
      lastStatus = s
      emit("state", s)
    }
  }
  func start(_ m: Message) {
    cfg = m
    synth.delegate = self
    silence = m["silence"] as? Double ?? 0.8
    manual = m["manual"] as? Bool ?? false
    if let directory = m["modelDirectory"] as? String {
      status("Loading SenseVoice…")
      guard let recognizer = MixedRecognizer(directory) else {
        emit("error", "Cannot load SenseVoice. Reinstall the full VSIX or select Apple Speech.")
        return
      }
      mixed = recognizer
      if !manual, calibration == nil, let path = m["profilePath"] as? String {
        profile = VoiceProfile.load(path)
      }
    }
    let localOnly = mixed != nil
    AVCaptureDevice.requestAccess(for: .audio) { ok in
      guard ok else {
        emit("error", "Allow microphone access in System Settings > Privacy & Security.")
        return
      }
      if localOnly {
        DispatchQueue.main.async { self.ready = true }
        return
      }
      SFSpeechRecognizer.requestAuthorization { auth in
        DispatchQueue.main.async {
          guard auth == .authorized else {
            emit("error", "Allow speech recognition in System Settings > Privacy & Security.")
            return
          }
          self.ready = true
        }
      }
    }
  }
  func reset() {
    if !pieces.isEmpty || !partial.isEmpty || !accumulated.isEmpty { emit("preview", "") }
    calibration?.busy = false
    generation += 1
    pendingTranscripts = 0
    buffer = SpeechBuffer()
    pieces = ""
    activity = nil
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
  func submitMixed(final: Bool) {
    guard let mixed else { return }
    let part = buffer.take(final: final)
    let token = generation
    if !final { activity?.reset() }
    if let wizard = calibration {
      guard wizard.collecting, !wizard.busy else { return }
      wizard.busy = true
      status("Checking…")
      decoding.async {
        let text =
          final && !part.continuing && part.samples.count < part.rate * 5
          ? mixed.decode(part.samples, rate: part.rate) : ""
        let sample = VoiceSample(part.samples, rate: part.rate, transcript: text)
        DispatchQueue.main.async {
          guard token == self.generation else { return }
          wizard.accept(sample, transcript: text)
        }
      }
      return
    }
    let templates = final && !part.continuing ? profile : nil
    if final {
      pendingTranscripts += 1
      if !manual { status("Transcribing draft…") }
    }
    decoding.async {
      let raw = part.detected ? mixed.decode(part.samples, rate: part.rate) : ""
      let text = templates?.correct(raw, pcm: part.samples, rate: part.rate) ?? raw
      DispatchQueue.main.async {
        guard token == self.generation else { return }
        if !text.isEmpty { self.pieces += (self.pieces.isEmpty ? "" : " ") + text }
        if !final { emit("preview", self.pieces) }
        if final {
          self.pendingTranscripts -= 1
          if !self.manual && !self.drafting { self.status("Listening · Hands-free") }
          let result = self.pieces
          self.pieces = ""
          if !result.isEmpty { emit("text", result) }
        }
      }
    }
  }
  func captureMixed() {
    let audio = AVAudioEngine()
    let node = audio.inputNode
    let f = node.outputFormat(forBus: 0)
    guard f.sampleRate > 0 && f.channelCount > 0 else {
      status("Microphone unavailable")
      return
    }
    buffer = SpeechBuffer(rate: Int(f.sampleRate))
    if !manual {
      guard let directory = cfg["modelDirectory"] as? String,
        let vad = VoiceActivity(model: directory + "/silero_vad.onnx", rate: buffer.rate)
      else {
        emit("error", "Cannot load local voice detection. Reinstall the extension.")
        ready = false
        return
      }
      activity = vad
    }
    let token = generation
    node.installTap(onBus: 0, bufferSize: 1024, format: f) { pcm, _ in
      guard let data = pcm.floatChannelData?[0] else { return }
      let chunk = Array(UnsafeBufferPointer(start: data, count: Int(pcm.frameLength)))
      DispatchQueue.main.async {
        guard token == self.generation, !self.manual || self.held else { return }
        self.receive(chunk)
      }
    }
    engine = audio
    do {
      try audio.start()
      status(manual ? "Recording · ⌘⌥V to send" : "Listening · Hands-free")
    } catch {
      reset()
      status("Microphone error (\((error as NSError).code)). Retrying…")
      retry = Date().addingTimeInterval(2)
    }
  }
  func receive(_ chunk: [Float]) {
    if calibration?.busy == true { return }
    let boundary: SpeechBuffer.Boundary
    if let activity {
      let active = activity.speech(chunk)
      if active && !buffer.detected && !buffer.continuing {
        status("Hearing you · Drafting")
        setPaused(true)
      }
      boundary = buffer.append(chunk, speech: active, silence: silence - VoiceActivity.release)
    } else {
      guard manual else { return }
      boundary = buffer.record(chunk)
    }
    switch boundary {
    case .end: submitMixed(final: true)
    case .segment: submitMixed(final: false)
    case .more: break
    }
  }
  func listen() {
    guard
      let r = SFSpeechRecognizer(locale: Locale(identifier: cfg["locale"] as? String ?? "zh-CN")),
      r.supportsOnDeviceRecognition, r.isAvailable
    else {
      status("On-device recognition unavailable. Check the language pack.")
      retry = Date().addingTimeInterval(4)
      return
    }
    recognizer = r
    let audio = AVAudioEngine()
    let node = audio.inputNode
    let f = node.outputFormat(forBus: 0)
    guard f.sampleRate > 0 && f.channelCount > 0 else {
      status("Microphone unavailable")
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
            if self.partial.isEmpty && !text.isEmpty { self.setPaused(true) }
            if !self.manual && !text.isEmpty { self.status("Hearing you · Drafting") }
            self.partial = text
            emit("preview", self.accumulated + text)
            self.changed = Date()
          }
          if res.isFinal {
            self.rotate()
            return
          }
        }
        if let err = error {
          self.reset()
          self.status("Recognition error (\((err as NSError).code)). Retrying…")
          self.retry = Date().addingTimeInterval(1)
        }
      }
    }
    node.installTap(onBus: 0, bufferSize: 1024, format: f) { buffer, _ in
      req.append(buffer)
    }
    engine = audio
    do {
      try audio.start()
      began = Date()
      status(manual ? "Recording · ⌘⌥V to send" : "Listening · Hands-free")
    } catch {
      reset()
      status("Microphone error (\((error as NSError).code)). Retrying…")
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
      setPaused(event == "toggle" ? !paused : event == "pause")
    default:
      emit(drafting ? "busyGesture" : "gesture", event)
    }
  }
  var drafting: Bool {
    pendingTranscripts > 0 || buffer.detected || buffer.continuing
      || !partial.isEmpty || !accumulated.isEmpty
  }
  func setPaused(_ pause: Bool) {
    guard pause != paused else { return }
    if pause {
      guard speaking, synth.pauseSpeaking(at: .immediate) else { return }
      paused = true
      cue("paused")
      controls?.playback(false)
      emit("speaking", "paused")
      return
    }
    guard !drafting else { return }
    if speaking {
      guard synth.continueSpeaking() else { return }
      controls?.playback(true)
      emit("speaking", "yes")
    }
    paused = false
    cue("resume")
    let waiting = deferredSpeech
    deferredSpeech.removeAll()
    for message in waiting { command(message) }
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
      cues.stop()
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
      routeReady = false
      status(match.isEmpty ? "Waiting for audio devices" : "Waiting for " + match)
      return
    }
    routeReady = true
    if controls == nil, !match.isEmpty, let mode = cfg["airPodsControls"] as? String,
      ["presses", "tilts", "both"].contains(mode)
    {
      controls = HeadphoneControls(mode: mode) { [weak self] event in
        self?.headphoneEvent(event)
      }
      if speaking { controls?.playback(!paused) }
    }
    controls?.yieldToMusic()
    if manual && !held {
      status("Push-to-talk ready")
      return
    }
    if speaking && match.isEmpty {
      status("Listening paused during playback")
      return
    }
    if mixed != nil {
      if engine?.isRunning == false { reset() }
      if engine == nil && Date() >= retry { captureMixed() }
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
  var deferredSpeech: [Message] = []
  var pending = Set<ObjectIdentifier>()
  func stop() {
    deferredSpeech.removeAll()
    pending.removeAll()
    synth.stopSpeaking(at: .immediate)
    endPlayback()
  }
  func endPlayback() {
    controls?.releaseMedia()
    speaking = false
    paused = false
    emit("speaking", "no")
  }
  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance)
  {
    guard pending.remove(ObjectIdentifier(utterance)) != nil else { return }
    if pending.isEmpty && paused && !deferredSpeech.isEmpty {
      speaking = false
      return
    }
    if pending.isEmpty {
      retry = Date().addingTimeInterval(0.45)
      endPlayback()
    }
  }
  func command(_ m: Message) {
    switch m["op"] as? String {
    case "calibrate":
      guard let path = m["profilePath"] as? String, let directory = m["modelDirectory"] as? String
      else { return }
      let wizard = Calibration(path: path, first: m["first"] as? Bool == true)
      calibration = wizard
      wizard.begin = { [weak self] in
        self?.start(["modelDirectory": directory, "device": m["device"] as? String ?? "AirPods"])
      }
      wizard.resetCapture = { [weak self, weak wizard] in
        self?.reset()
        if wizard?.collecting != true { self?.ready = false }
      }
      wizard.show()
    case "start": start(m)
    case "stop": stop()
    case "cue": if let name = m["name"] as? String { cue(name) }
    case "pause": setPaused(true)
    case "resume": setPaused(false)
    case "togglePlayback": setPaused(!paused)
    case "controls":
      detachControls()
      cfg["airPodsControls"] = m["mode"]
    case "hold":
      // A running conversation never changes to push-to-talk.
      guard manual else { return }
      held.toggle()
      if held {
        stop()
        status("Preparing to record…")
      } else if mixed != nil {
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        submitMixed(final: true)
      } else {
        finish()
      }
      if !held { status("Push-to-talk ready") }
    case "say":
      guard ready, routeReady, let text = m["text"] as? String
      else { return }
      let match = cfg["device"] as? String ?? "AirPods"
      if !match.isEmpty
        && !device(kAudioHardwarePropertyDefaultOutputDevice).localizedCaseInsensitiveContains(
          match)
      {
        return
      }
      if held { return }
      // Preserve streamed sentences that arrive while the user has the floor.
      if paused || (!manual && drafting) {
        deferredSpeech.append(m)
        if !paused {
          paused = true
          emit("speaking", "paused")
        }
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
      let zh = text.range(of: #"\p{Han}"#, options: .regularExpression) != nil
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
// Exercise the same offline decoder on local test files without opening a microphone.
if CommandLine.arguments.dropFirst().first == "--transcribe" {
  let args = CommandLine.arguments
  guard args.count >= 4, let model = MixedRecognizer(args[2]) else { exit(2) }
  for file in args.dropFirst(3) {
    let wav = try AVAudioFile(forReading: URL(fileURLWithPath: file))
    let f = wav.processingFormat
    guard wav.length > 0, wav.length <= Int64(f.sampleRate * 30),
      let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(wav.length))
    else { exit(3) }
    try wav.read(into: b)
    let a = Array(UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength)))
    let start = Date()
    let text = model.decode(a, rate: Int(f.sampleRate))
    emit("text", text)
    emit("ms", String(Int(-start.timeIntervalSinceNow * 1000)))
  }
  exit(0)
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
