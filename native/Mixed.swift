import Accelerate
import Foundation

// Confined to the recognizer's serial queue after initialization.
final class MixedRecognizer: @unchecked Sendable {
  private let recognizer: OpaquePointer
  init?(_ directory: String) {
    var config = SherpaOnnxOfflineRecognizerConfig()
    config.feat_config.sample_rate = 16000
    config.feat_config.feature_dim = 80
    config.model_config.num_threads = 4
    config.model_config.sense_voice.use_itn = 1
    let model = directory + "/model.int8.onnx"
    let tokens = directory + "/tokens.txt"
    guard FileManager.default.isReadableFile(atPath: model),
      FileManager.default.isReadableFile(atPath: tokens)
    else { return nil }
    let r = model.withCString { m in
      tokens.withCString { t in
        "auto".withCString { lang in
          config.model_config.tokens = t
          config.model_config.sense_voice.model = m
          config.model_config.sense_voice.language = lang
          return SherpaOnnxCreateOfflineRecognizer(&config)
        }
      }
    }
    guard let r else { return nil }
    recognizer = r
  }
  deinit { SherpaOnnxDestroyOfflineRecognizer(recognizer) }

  func decode(_ samples: [Float], rate: Int) -> String {
    guard !samples.isEmpty, let stream = SherpaOnnxCreateOfflineStream(recognizer) else {
      return ""
    }
    defer { SherpaOnnxDestroyOfflineStream(stream) }
    SherpaOnnxAcceptWaveformOffline(stream, Int32(rate), samples, Int32(samples.count))
    SherpaOnnxDecodeOfflineStream(recognizer, stream)
    guard let result = SherpaOnnxGetOfflineStreamResult(stream) else { return "" }
    defer { SherpaOnnxDestroyOfflineRecognizerResult(result) }
    return String(cString: result.pointee.text).trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
