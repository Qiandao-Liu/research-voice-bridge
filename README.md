# Research Voice Bridge

**A hands-free research conversation with Codex, inside VS Code.**

[中文文档](README.zh-CN.md) | English

Research Voice Bridge is an experimental VS Code extension for talking through a local research workspace. A native macOS helper recognizes speech and reads responses aloud; the extension connects to the Codex App Server. Ask a question, listen while you work, and use short voice commands to control the conversation.

> **Early-stage software:** Apple Silicon and macOS 14 or later only. Use it in a private, trusted environment: speech can be misrecognized, and another person's voice may be interpreted as an instruction. Listening is off by default.

## Why use it?

**Keep the conversation moving.** Discuss an experiment, ask for an explanation of a code path, or request a summary without switching constantly between typing and reading.

**Stay in your workspace.** Use Codex in a local VS Code folder, with a transcript and a text-only fallback when you want to check what was said.

**Use Chinese or English.** The recognizer supports zh-CN and en-US, and the extension provides voice controls in both languages. Recognition quality and technical vocabulary vary.

**Keep a human in the loop.** The default is read-only with approval requests surfaced in VS Code. These controls reduce risk; they are not a guarantee of safety.

## Good fit

Talk through research code or results while pacing, use spoken summaries to revisit a long discussion, or brainstorm the next experiment while keeping the transcript available for review. It is not a substitute for checking code, results, or consequential actions yourself.

## Requirements

Apple Silicon Mac, macOS 14+, local arm64 VS Code 1.96+, and a trusted local workspace. A supported Codex CLI and ChatGPT login are required. To build from source, install Xcode Command Line Tools, Node.js 22+ and npm. Microphone and speech-recognition permissions are needed for voice mode.

## Build and install

The repository contains source; generated app and VSIX artifacts are not committed. From the project directory:

```sh
bash package.sh
code --install-extension ./research-voice-bridge.vsix
```

The packaging script builds the Swift helper, runs tests, and uses `npx` to obtain `@vscode/vsce`. The helper is ad-hoc signed, not notarized. Build only from source you trust. You can also install the resulting VSIX through VS Code's Extensions menu.

Install the official Codex VS Code extension and sign in with ChatGPT. The bridge prefers its bundled macOS arm64 CLI; alternatively set `researchVoice.codexPath` to a standalone CLI and run `codex login`. The bridge expects a ChatGPT account, not an API key.

## Start a conversation

Open a trusted local folder. In the Command Palette, run `Voice Bridge: Choose model and effort`, then `Voice Bridge: Send text` to test a question. Use `Voice Bridge: Show transcript` to inspect the conversation. Select the desired input and output in macOS Sound settings, then run `Voice Bridge: Start listening` and grant the requested permissions. Wait for the listening status before speaking. Run `Voice Bridge: Stop voice mode` when finished.

Try “Explain point two” or “Summarize our discussion”. Control phrases include “stop speaking”, “continue”, “repeat the conclusion”, “experiment status”, “cancel task”, “increase reasoning effort”, “save this idea”, and “end voice mode”. Stopping speech is distinct from cancelling a task; review the transcript when accuracy matters.

Search VS Code settings for `researchVoice` to configure locale, vocabulary terms, silence timing, audio device, voices, and other behavior. The default locale is zh-CN; choose en-US for English recognition. Some audio settings take effect on the next voice session.

## Privacy and safety

The helper does not save audio files and uses on-device speech recognition. Recognized text enters the local transcript and Codex; conversations and tool context are handled under the account's settings. Research notes are stored in VS Code workspace state. Avoid speaking secrets and review what you share.

The default is read-only with an untrusted approval policy. Use `Voice Bridge: Review pending approval` to inspect requests. Voice cannot approve them. Enabling `researchVoice.workspaceWrite` permits workspace changes and may reduce prompts; enable it only when necessary and reload the window. There is no independent safety classifier, and speech recognition, model output, tools, and permissions can all fail. Do not use this unattended for destructive or high-stakes work.

## How it works

A Swift helper uses Apple Speech and speech synthesis. The VS Code extension communicates with the Codex App Server over stdio JSON-RPC, manages conversation turns and approvals, and presents a transcript. See [ARCHITECTURE.md](ARCHITECTURE.md) for design notes and [CHECKLIST.md](CHECKLIST.md) for manual validation and open limitations.

## Testing and status

`npm test` runs the offline unit tests, including speech chunking, command matching, least-privilege settings, and simulated turns. These tests do not replace microphone, Bluetooth, permissions, or real Codex end-to-end testing. Voice recognition, reconnection, and long-running sessions remain experimental; check the manual checklist for outstanding work.

## Contributing

Issues and pull requests are welcome. Include your macOS and VS Code versions, steps to reproduce, and relevant redacted logs. Do not post private transcripts, credentials, or workspace contents. Please test changes with `npm test` and describe any manual testing.

## License

MIT. See [LICENSE](LICENSE).