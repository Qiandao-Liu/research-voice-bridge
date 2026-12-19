# Local speech assets

SenseVoiceSmall by Alibaba Group / FunAudioLLM, [original model](https://huggingface.co/FunAudioLLM/SenseVoiceSmall), converted by the [sherpa-onnx project](https://k2-fsa.github.io/sherpa/onnx/sense-voice/pretrained.html). The model is governed by the [FunASR Model Open Source License Agreement](MODEL_LICENSE), not the extension's MIT license.

Concatenating the four parts in alphabetical order reproduces the [upstream int8 archive](https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17.tar.bz2) byte for byte. The installer checks SHA-256 and extracts only model.int8.onnx and tokens.txt. No network or Git LFS is needed after cloning for recognition.

The native runtime and C header in assets/vendor come from [sherpa-onnx v2.0.4](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v2.0.4), osx-arm64-shared-no-tts-lib. See vendor/LICENSE-sherpa (Apache 2.0), vendor/LICENSE-onnxruntime (MIT) and vendor/ThirdPartyNotices.txt. Build scripts apply local ad hoc signatures to the bundled runtime.

[Silero VAD v6.2](https://github.com/snakers4/silero-vad/tree/be95df9152c0d7618fa1edfeb296fc3dae32376f) detects speech locally in continuous mixed mode. The [ONNX file](https://github.com/snakers4/silero-vad/blob/be95df9152c0d7618fa1edfeb296fc3dae32376f/src/silero_vad/data/silero_vad.onnx) ships unchanged under the [MIT license](LICENSE-silero). SHA-256 is `1a153a22f4509e292a94e67d6f9b85e8deb25b4988682b7e174c65279d8788e3`.
