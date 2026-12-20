import AVFoundation

// Synthesize at the user's base rate, then time-stretch the audio. The system
// utterance rate is not a linear speed multiplier. All state lives on main.
final class SpeechPlayer {
  private let synth = AVSpeechSynthesizer()
  private let engine: AVAudioEngine
  private let player = AVAudioPlayerNode()
  private let tempo = AVAudioUnitTimePitch()
  private var queue = [AVSpeechUtterance]()
  private var generation = 0
  private var outstanding = 0
  private var complete = false
  private var paused = false
  private var format: AVAudioFormat?
  var onFinish: () -> Void = {}
  var onError: () -> Void = {}

  init(engine: AVAudioEngine = AVAudioEngine()) {
    self.engine = engine
    engine.attach(player)
    engine.attach(tempo)
  }

  var speed: Float = 1 {
    didSet { tempo.rate = min(4, max(1, speed)) }
  }

  func speak(_ utterance: AVSpeechUtterance) {
    queue.append(utterance)
    if queue.count == 1 { renderNext() }
  }

  func pause() {
    paused = true
    if player.isPlaying { player.pause() }
  }

  func resume() {
    paused = false
    if outstanding > 0 && engine.isRunning { player.play() }
  }

  func stop() {
    generation += 1
    paused = false
    queue.removeAll()
    outstanding = 0
    synth.stopSpeaking(at: .immediate)
    player.stop()
    engine.stop()
  }

  private func renderNext() {
    generation += 1
    let token = generation
    complete = false
    synth.write(queue[0]) { [weak self] buffer in
      DispatchQueue.main.async {
        guard let self, token == self.generation, !self.complete else { return }
        guard let pcm = buffer as? AVAudioPCMBuffer, pcm.frameLength > 0 else {
          self.complete = true
          self.advanceIfReady()
          return
        }
        do {
          try self.play(pcm, token: token)
        } catch {
          self.stop()
          self.onError()
        }
      }
    }
  }

  private func play(_ pcm: AVAudioPCMBuffer, token: Int) throws {
    if format != pcm.format {
      // The selected Mandarin and English voices can use different sample rates.
      guard outstanding == 0, pcm.format.commonFormat == .pcmFormatFloat32 else {
        throw CocoaError(.fileReadCorruptFile)
      }
      engine.stop()
      engine.connect(player, to: tempo, format: pcm.format)
      engine.connect(tempo, to: engine.mainMixerNode, format: pcm.format)
      format = pcm.format
    }
    if !engine.isRunning { try engine.start() }
    outstanding += 1
    player.scheduleBuffer(
      pcm, completionCallbackType: engine.isInManualRenderingMode ? .dataRendered : .dataPlayedBack
    ) { [weak self] _ in
      DispatchQueue.main.async {
        guard let self, token == self.generation else { return }
        self.outstanding -= 1
        self.advanceIfReady()
      }
    }
    if !paused && !player.isPlaying { player.play() }
  }

  private func advanceIfReady() {
    guard complete && outstanding == 0 else { return }
    player.stop()
    queue.removeFirst()
    if !queue.isEmpty {
      renderNext()
      return
    }
    engine.stop()
    paused = false
    onFinish()
  }
}
