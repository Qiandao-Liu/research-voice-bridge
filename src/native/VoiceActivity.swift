import Foundation

// The detector needs a continuous 16 kHz stream. Keep the original PCM for
// SenseVoice so detection and transcription can use independent chunk sizes.
final class VoiceActivity {
  private let detector: OpaquePointer
  private let resampler: OpaquePointer?
  static let release = 0.12

  init?(model: String, rate: Int) {
    guard rate > 0, FileManager.default.isReadableFile(atPath: model) else { return nil }
    var cfg = SherpaOnnxVadModelConfig()
    cfg.sample_rate = 16000
    cfg.num_threads = 1
    cfg.silero_vad.threshold = 0.45
    cfg.silero_vad.min_silence_duration = Float(Self.release)
    cfg.silero_vad.min_speech_duration = 0.10
    cfg.silero_vad.window_size = 512
    cfg.silero_vad.max_speech_duration = 22
    guard
      let vad = model.withCString({ name in
        cfg.silero_vad.model = name
        return SherpaOnnxCreateVoiceActivityDetector(&cfg, 32)
      })
    else { return nil }
    detector = vad
    if rate == 16000 {
      resampler = nil
    } else {
      resampler = SherpaOnnxCreateLinearResampler(
        Int32(rate), 16000, Float(min(rate, 16000)) * 0.45, 6)
      if resampler == nil { return nil }
    }
  }

  deinit {
    if let resampler { SherpaOnnxDestroyLinearResampler(resampler) }
    SherpaOnnxDestroyVoiceActivityDetector(detector)
  }

  func speech(_ samples: [Float]) -> Bool {
    if let resampler {
      guard let out = SherpaOnnxLinearResamplerResample(resampler, samples, Int32(samples.count), 0)
      else { return false }
      defer { SherpaOnnxLinearResamplerResampleFree(out) }
      if out.pointee.n > 0 {
        SherpaOnnxVoiceActivityDetectorAcceptWaveform(detector, out.pointee.samples, out.pointee.n)
      }
    } else {
      SherpaOnnxVoiceActivityDetectorAcceptWaveform(detector, samples, Int32(samples.count))
    }
    // Drain the detector's own segments. SpeechBuffer owns the audio and
    // decides whether a pause ends the question or just separates words.
    var active = SherpaOnnxVoiceActivityDetectorDetected(detector) != 0
    while SherpaOnnxVoiceActivityDetectorEmpty(detector) == 0 {
      active = true
      SherpaOnnxVoiceActivityDetectorPop(detector)
    }
    return active
  }

  func reset() {
    SherpaOnnxVoiceActivityDetectorReset(detector)
    if let resampler { SherpaOnnxLinearResamplerReset(resampler) }
  }
}
