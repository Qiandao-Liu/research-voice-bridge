# Architecture and design decisions

On December 19, 2026, we checked VS Code 1.147, openai.chatgpt 26.1215.41732 and Codex CLI 0.179.0-alpha.5.1. The [IDE commands](https://developers.openai.com/codex/ide/commands) and local manifest exposed panel and context actions. We found no public bidirectional stream for the active thread. The openai.codex-audio API was set to none. [Audio for Codex](https://marketplace.visualstudio.com/items?itemName=SpeakingPromptly.audio-for-codex) uses hooks and session records for read-aloud. Voice Bridge avoids private interfaces and session files.

The [SDK](https://developers.openai.com/codex/sdk) supports resuming threads. We chose [App Server](https://developers.openai.com/codex/app-server) over stdio JSON-RPC for model/list, account/read, thread/list, thread/resume, approvals and turn events. We checked the protocol with codex app-server generate-json-schema. The local account reported ChatGPT and listed gpt-6.3-astra and gpt-6.2-sol with high and xhigh effort. Listings do not guarantee quota or request success.

[Apple Speech](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportsondevicerecognition) requires on-device support for the selected language. The original implementation used one language with vocabulary hints to avoid a model download. [whisper.cpp](https://github.com/ggml-org/whisper.cpp) supports Metal and merits comparison for multilingual recognition, with distribution and inference costs. AVSpeechSynthesizer queues and interrupts speech using system Mandarin and English voices without a Kokoro runtime.

The local VS Code extension manages threads, permissions, status and text. A Swift subprocess handles audio and exchanges newline-delimited JSON with the extension. Codex receives recognized text and task context. Audio stays local. Speech and task state are independent. Stopping speech leaves the turn running. New requests queue while busy. Approvals require on-screen review.

## Headphone controls

In voice mode the helper registers selected controls when a nonempty device name matches both default audio devices. It detaches on route or mode changes. MPRemoteCommandCenter receives playback and track commands. MPNowPlayingInfoCenter shows only the app name and playback state. Pausing playback leaves the microphone setting unchanged. Media commands carry no ear identifier and may come from other devices.

CMHeadphoneMotionManager supplies gravity vectors to detect an upright position, a sustained tilt and a return to upright. Only action names reach the extension. Samples are never saved. The extension limits track and tilt events to local actions. They cannot submit prompts, interrupt tasks or grant approvals.

## Mixed speech and Finder launcher (0.3)

SenseVoiceSmall INT8 ships with the repository and runs by default. Apple Speech remains optional. Swift captures mono Float32 samples, retains a short audio lead-in and uses volume and pauses to segment speech. A serial background queue passes in-memory samples to sherpa-onnx, which handles sample rate conversion. Long utterances decode in 22-second chunks. The combined transcript is submitted after a final pause or manual submission. Changing audio devices discards unfinished transcripts. Noise and words spanning chunk boundaries can affect accuracy. See [model and runtime sources](../assets/models/README.md).

The Finder launcher passes paths directly to the VS Code CLI. During installation and upgrades it verifies the local archive against its SHA-256 digest, extracts the model and vocabulary, adds them to the extension template and installs it. Installation does not grant workspace trust or request microphone access. Optional media controls are active only during playback and pauses. The helper releases them while Music is running. macOS can still handle headphone presses independently.
