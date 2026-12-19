# Architecture and design decisions

On December 19, 2026, we checked VS Code 1.147, openai.chatgpt 26.1215.41732 and Codex CLI 0.179.0-alpha.5.1. The [IDE commands](https://developers.openai.com/codex/ide/commands) and local manifest exposed panel and context actions. We found no public bidirectional stream for the active thread. The openai.codex-audio API was set to none. [Audio for Codex](https://marketplace.visualstudio.com/items?itemName=SpeakingPromptly.audio-for-codex) uses hooks and session records for read-aloud. Voice Bridge avoids private interfaces and session files.

The [SDK](https://developers.openai.com/codex/sdk) supports resuming threads. We chose [App Server](https://developers.openai.com/codex/app-server) over stdio JSON-RPC for model/list, account/read, thread/list, thread/resume, approvals and turn events. We checked the protocol with codex app-server generate-json-schema. The local account reported ChatGPT and listed gpt-6.3-astra and gpt-6.2-sol with high and xhigh effort. Listings do not guarantee quota or request success.

[Apple Speech](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportsondevicerecognition) requires on-device support for the selected language. The original implementation used one language with vocabulary hints to avoid a model download. [whisper.cpp](https://github.com/ggml-org/whisper.cpp) supports Metal and merits comparison for multilingual recognition, with distribution and inference costs. AVSpeechSynthesizer queues and interrupts speech using system Mandarin and English voices without a Kokoro runtime.

The local VS Code extension manages threads, permissions, status and text. A Swift subprocess handles audio and exchanges newline-delimited JSON with the extension. Codex receives recognized text and task context. Audio stays local. Speech and task state are independent. Stopping speech leaves the turn running. New requests queue while busy. Approvals require on-screen review.

## Headphone controls

In voice mode the helper registers selected controls when a nonempty device name matches both default audio devices. It detaches on route or mode changes. MPRemoteCommandCenter receives playback and track commands. MPNowPlayingInfoCenter shows only the app name and playback state. Pausing playback leaves the microphone setting unchanged. Media commands carry no ear identifier and may come from other devices.

CMHeadphoneMotionManager supplies gravity vectors to detect an upright position, a sustained tilt and a return to upright. Only action names reach the extension. Samples are never saved. The extension accepts draft confirmation only from two matching configured tilts within five seconds while transcription is idle. Media buttons control local playback or status only. No gesture interrupts the task or grants approvals.

## Mixed speech and Finder launcher

SenseVoiceSmall INT8 ships with the repository and runs by default. Apple Speech remains optional. Swift retains half a second of mono Float32 audio before speech. In hands-free mode a streaming resampler feeds Silero VAD at 16 kHz. Speech pauses the synthesizer in place. Resuming uses its saved position. After the configured pause the helper hands the original samples to the decoder and immediately collects the next question on the same input tap. Apple Speech uses time since the last transcription change. Manual mode requires explicit opt-in and only sends on a second press. A serial background queue passes in-memory samples to sherpa-onnx, which handles sample rate conversion. Long utterances decode in 22-second chunks. In hands-free mode a pause only finalizes local text. The extension recognizes standalone controls and a terminal send phrase. It accumulates other fragments in memory. Only a send command or confirmed tilt pair submits the draft. Stopping voice mode discards it. In opt-in push-to-talk mode a second press explicitly submits the recording. Changing audio devices discards unfinished transcripts. Noise and words spanning chunk boundaries can affect accuracy. See [model and runtime sources](../assets/models/README.md).

The Finder launcher passes paths directly to the VS Code CLI. During installation and upgrades it checks the SHA-256 digests of the local archive and speech detector, extracts the model and vocabulary, adds all three files to the extension template and installs it. Installation does not grant workspace trust or request microphone access. Optional media controls are active only during playback and pauses. The helper releases them while Music is running. macOS can still handle headphone presses independently.


## Companion and audio feedback

The local extension host publishes read-only, newline-delimited snapshots over a per-project Unix socket in a user-only directory. A normalized canonical project path selects the feed. The launcher reads the latest 40 messages, draft fragments and task state in memory. It reconnects on window reload. Closing it does not stop the extension.

The helper decodes fragments in order. The extension removes a final send phrase, plays a preparation cue and previews the combined text before issuing the request. A queued request waits for its own turn. Only the first successful turn/start response or turn/started notification triggers the acceptance chime. The helper plays a pause cue after the synthesizer pauses. Quiet reminders stop on the first response or completion.
