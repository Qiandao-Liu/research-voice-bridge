# Research Voice Bridge

English · [Simplified Chinese](README.zh-CN.md)

**Talk research with Codex, hands-free.** Research Voice Bridge is a VS Code extension for Mac. Discuss a hypothesis, ask Codex to check it against your project, and listen to the results while you step away from the keyboard.

Your Mac handles speech. The Codex reasoning model you choose works in your local project using your ChatGPT account allowance.

Experimental · Apple Silicon · macOS 14+ · [Quick start](#open-without-a-terminal) · [Troubleshooting](#troubleshooting)

![Talk research with Codex. A researcher wearing headphones holds a cup of coffee.](docs/teaser/preview.gif)

## Voice controls

**Start once.** Click **Voice** or press **⌘⌥V** or **⌘⇧⌥V**. Complete or skip the first-time setup. Speak when you see `Listening · Hands-free`. Think for as long as you like. Pauses add text to a local draft and **never send it**. Say **“confirm and send”** or **“send draft”** on its own or at the end of your request. The bridge removes the command and sends the combined draft.

**Teach the bridge your pronunciation.** On your first hands-free start with `mixed`, click **Begin**. Say **Send draft**, **Discard draft**, **Pause reading**, **Resume reading** and **Confirm and send** three times each. Wait for the next prompt between takes. Setup captures short speech samples without transcribing them or grading your pronunciation. You can skip individual commands or the whole setup. Click **Save and continue** to start listening.

Say trained commands **on their own** so the bridge can match their sound to your examples. A close match can pause or resume playback even if the recognizer misses the words. Sending and clearing still need a matching or similar transcript during use. Commands attached to a longer request, Mandarin commands, Apple Speech and push-to-talk still use regular transcription. If you switch microphones, stop voice mode and run `Set up voice commands` to replace your profile. `Reset voice profile` deletes it and brings back setup on the next eligible start.

**Adjust reading speed.** Use the speed menu in the chat window or run `Set reading speed` in VS Code. Choose **1×, 1.5×, 2×, 3× or 4×** during playback. The setting is remembered across projects. Status tones stay at their original speed.

**Interrupt naturally.** With matching headphones, speaking pauses the reply. Keep talking to add to your draft, or say **“resume reading”** to pick up where you left off. Sending a new question ends the old playback. Say **“end voice mode”** to stop and discard the draft. With speakers and an empty device setting, listening resumes after playback.

> “Compare the two models on the validation set.”
>
> *Pause to think.* “Also check for overlap with the training set. Keep the files unchanged. Send draft.”

Reserve “confirm and send” and “send draft” at the end of a sentence for submission. Playback controls such as “pause reading” and “resume reading” stay local even when transcribed together with your question. Say other controls **on their own**. Typed prompts bypass the draft. See the [Mandarin commands](README.zh-CN.md).

| English | Effect |
| --- | --- |
| confirm and send | Submit all draft fragments together. |
| send draft | Send the whole draft once. An empty draft does nothing. |
| discard draft | Clear unsent speech. |
| pause reading | Pause playback and keep listening. Codex keeps working. |
| resume reading | Continue from the paused position. Keep the draft. |
| stop speaking | Silence the rest of this turn and drop the playback position. Also available as `Stop speaking`. |
| repeat the conclusion | Replay the latest complete message. |
| experiment status | Report pending approval or the current stage, elapsed time and queue length. Also available as `Task status`. |
| cancel task | Request interruption of the running turn and clear the queue. External jobs may continue. |
| increase reasoning effort | Move up one level for the next turn, if available. |
| save this idea | Save the last complete reply in workspace state. Open `Show research notes` to read it. |
| end voice mode | Stop listening and playback. Active and queued tasks can still run. |

**Listen for feedback.** One short note means the bridge recognized your send command and is preparing the text. Two rising notes mean Codex accepted the request. A quiet pulse every 12 seconds means it is still thinking. A falling pair signals a pause when you interrupt. A lower pair signals a problem. If you see “Not sent”, check the draft and say “confirm and send” separately. Without a confident personalized match, common isolated mishearings such as “sand draft” or “this guy draft” trigger a retry prompt and stay out of the draft. Queued requests get the acceptance sound only when they start.

## AirPods controls (experimental)

Gestures are off by default. **Use tilts only to avoid sharing media controls with Apple Music.** Press **⇧⌘P** and run `Configure AirPods controls` to enable presses, head tilts or both. On [AirPods Pro 2](https://support.apple.com/en-us/111834), **either ear works the same way**.

| Gesture | Default action |
| --- | --- |
| Press once on either stem during speech | Pause or resume playback at the same position. **Listening stays on** in continuous mode. |
| Press twice (next track) | Stop reading this turn. Codex keeps working. |
| Press three times (previous track) | Replay the most recent complete reply. |
| Tilt left and return upright | Pause or resume at the same position. |
| Tilt right and return upright **twice** | Send the draft. Start after `Draft ready`. Complete both gestures within five seconds, resting upright for about 1.5 seconds between them. |

For a tilt, start upright, lean one ear toward your shoulder about 25°, hold briefly and return upright. This requires compatible headphones and Motion permission. Walking can trigger unintended gestures.

The first right tilt displays `Tilt again to send`. A single tilt, a media key or a tilt while speech is still being transcribed cannot send the draft. Only tilt-enabled modes support gesture sending. No gesture approves actions or cancels tasks.

## Capabilities and limits

| Use it for | Keep in mind |
| --- | --- |
| Discuss ideas, code and results in Mandarin or English | Local SenseVoice Small INT8 accepts both languages in one sentence. Check technical terms, names and formulas in the transcript. The interface and spoken notifications use English. |
| Ask Codex to inspect files or run a small test | The workspace is read-only by default. Some actions require approval on screen. Voice cannot grant permission. |
| Ask a new question while Codex works | Only confirmed questions join the queue. Failure or interruption clears the queue. A draft stays local until you confirm it. |
| Check progress while away from the keyboard | Stay within audio range of your Mac and keep VS Code open. Status covers the Codex turn only. External jobs may continue independently. |
| Switch between voice and text in the same conversation | The bridge works in a trusted local folder. It uses the first folder in a multi-root workspace. Remote and virtual workspaces, live sidebar sync and automatic editor selection sharing are unsupported. |

**Privacy.** Listening is off by default. Nearby voices may add to your draft or trigger a command. Keep the microphone in a private space. Audio stays local. Unsent speech stays in memory and is cleared when you stop voice mode. Submitted prompts and task context go to Codex.

## Open without a terminal

1. Install Apple Silicon VS Code and the official Codex extension. Sign in with ChatGPT.
2. In Finder, double-click **Start Voice Bridge.app** inside the trusted clone. The built-in **User Guide** covers Quick start, Voice commands and AirPods. Choose **New Project** for a fresh folder under ~/Research Voice Bridge or **Open Project…** for an existing folder or .code-workspace file. Keep the app inside the repository. It assembles and installs the extension on first launch or upgrade. No Node, Python or developer tools are needed for this path.
3. In VS Code, trust only folders you recognize. Click **Voice** or press **⇧⌥⌘V** (`Toggle voice mode`). Grant microphone access. The launcher leaves the mic off until you choose to listen. Use **⇧⌥⌘W** (`Open workspace`) for another project. If already open, reload the window after upgrading.

**Live chat.** Keep the launcher beside VS Code. The pin keeps it above other windows. It shows local speech after each pause, pending requests, the last 40 messages and streaming Codex replies. Long messages show the latest 12,000 characters. Use `Show transcript` in VS Code for the full conversation. **Projects & Guide** reopens the guide and project picker. Closing the chat leaves voice mode running. Say “end voice mode” to stop listening.

The chat displays the selected project and can change only the reading speed. It cannot submit prompts or approve actions. It connects through a Unix socket in a private user directory. Other processes under your macOS account can access this view. No chat files are created by the launcher.

**Automatic workspace names.** Choose **New Project** in Finder or **New research folder** in `Open workspace`. After two successful voice or typed turns, the bridge uses the first 600 characters of each question in a separate, temporary Codex request. This uses quota. Voice controls and interrupted or failed turns do not count. The name uses up to three lowercase English words, such as `retrieval_quality_test`.

The current window shows the name unless you set a custom workspace title. Reopen `~/Research Voice Bridge/retrieval_quality_test.code-workspace` to see the named project and continue the conversation. Project files stay in `~/Research Voice Bridge/Projects/` so their paths remain stable. Existing projects and workspace files are never overwritten. If naming fails, check the transcript and reopen the project to retry after the next successful turn.

The launcher is locally signed and not notarized. If macOS blocks it, review the source and use the build instructions below. The clone includes the [model and licenses](assets/models/README.md). Only speech runs offline. Codex still requires connectivity.

## Build from source (optional)

You need an Apple Silicon Mac, local **arm64 VS Code 1.96+**, Xcode Command Line Tools, Node.js 22+, npm and a ChatGPT account with Codex access.

1. Install the official Codex extension in VS Code and sign in with ChatGPT. The bridge looks for its bundled Codex CLI. If you use a standalone CLI, run `codex login` with ChatGPT and set `researchVoice.codexPath` to the absolute path printed by `command -v codex`. Requests use your account allowance. An API key alone will not work.
2. Clone the repository and build the extension in Terminal. If you already have the source, run just the last command from the repository root.

   ```sh
   git clone https://github.com/Qiandao-Liu/research-voice-bridge.git
   cd research-voice-bridge
   bash package.sh
   ```

3. In VS Code, open **Extensions → … → Install from VSIX…** and select `research-voice-bridge.vsix` from that folder. If the `code` command is available, you can instead run the following in the same directory.

   ```sh
   code --install-extension ./research-voice-bridge.vsix
   ```

The build compiles and ad hoc signs the Swift helper, runs the offline tests and uses `npx` to fetch the packaging tool. The helper is not notarized. Review the source before building.

## Your first conversation

1. **Check the connection with text.** Open a trusted local research folder in VS Code. Press **⇧⌘P** and search for `Voice Bridge:` before each command below. Run `Choose model and effort`, select a model and reasoning level, then use `Send text` to ask “What is data leakage?” Open `Show transcript` to see the requested model, effort and reply. This works without microphone access.
2. **Choose a language and device.** In VS Code **User Settings**, search for `researchVoice`. Keep `mixed` for bilingual speech. With Apple Speech, set `researchVoice.locale` to `en-US` for English or `zh-CN` for Mandarin. In **System Settings → Sound**, select AirPods for both input and output. For other headphones, set `researchVoice.device` to a shared part of both device names. Clear it to try the built-in microphone and speakers.
3. **Start talking.** Click `Voice` or run `Start listening`. Grant microphone access and, for Apple Speech only, speech recognition access. Speak and end with “send draft”. Codex replies aloud. The microphone stays ready for follow-ups with matching headphones.
4. **Finish.** Say “end voice mode” or run `Stop voice mode`. This closes the microphone and stops playback. **Active and queued requests can still run.** To interrupt an active task, use `Interrupt current turn` and check the transcript.

### Models and conversation history

When the bridge starts or resumes a conversation, it automatically asks Codex to write natural, listenable text, explain symbols in words and avoid images, ASCII art, diagrams and tables. This instruction creates no extra chat turn. Model replies can still vary.

Codex supplies the models and effort levels. The bridge remembers your choices per workspace and falls back to an available default if needed.

The bridge remembers the last thread. Use `New session` to start fresh or `Resume session` to choose from up to 100 recent threads in the same directory. Restart listening after switching. Codex stores the history. Long threads may load only partially. Avoid using the same thread in two clients at once.

## Settings

Search for `researchVoice` in **User Settings**. Restart voice mode after changing audio settings other than live playback speed.

| Setting | Default | How to use it |
| --- | --- | --- |
| `researchVoice.recognizer` | `mixed` | SenseVoice for Mandarin and English. Choose `apple` for system speech. Restart voice mode after changing. |
| `researchVoice.locale` | `zh-CN` | Apple only. Choose one installed on-device recognition language. Mixed-language speech, formulas and names may be misheard. |
| `researchVoice.terms` | Codex, Python, PyTorch, gradient descent, reasoning effort | Apple only. Add technical terms separated by commas. |
| `researchVoice.device` | `AirPods` | Both default device names must contain this text. An empty value pauses listening during playback, disabling spoken interruption. |
| `researchVoice.airPodsControls` | `off` | Choose `presses`, `tilts`, `both` or `off`. |
| `researchVoice.gestureActions` | See AirPods table | Map `next`, `previous`, `tiltLeft` or `tiltRight` to `togglePlayback`, `mute`, `repeat`, `status` or `none`. Only tilts accept `confirmSend` (two matching gestures). Single press is fixed. |
| `researchVoice.soundCues` | `true` | Play short status tones in voice mode. Restart voice mode after changing. |
| `researchVoice.silence` | `0.8` s | Pause to separate local draft fragments and commands (0.5–15 seconds). It never triggers submission. Restart voice mode after changing. |
| `researchVoice.manual` | `false` | Optional push-to-talk. Enable it to use **⌘⌥V** or `Toggle push-to-talk` once to record and again to send. Changing this setting stops the current recording. |
| `researchVoice.speed` | `1` | Live playback multiplier (1, 1.5, 2, 3 or 4). |
| `researchVoice.rate` / `researchVoice.volume` | `0.5` / `1` | Adjust the base speech rate (0.1–0.65) and volume (0–1). |
| `researchVoice.brief` | `false` | Read only the first two spoken segments of each turn. The transcript keeps the full reply. |
| `researchVoice.chineseVoice` / `researchVoice.englishVoice` | System defaults | Enter macOS voice IDs. After building, run `Voice.app/Contents/MacOS/Voice --probe` from the repository root to list devices and voices. Segments containing Chinese characters use the Chinese voice. |
| `researchVoice.codexPath` | Auto-detect | Override the Codex executable path. Reload VS Code after changing it. |
| `researchVoice.autoNameWorkspace` | `true` | Automatically name new Voice Bridge projects. Turn off before chatting to skip the extra Codex request and keep the generated folder ID. |
| `researchVoice.workspaceWrite` | `false` | Allow sandboxed workspace edits. Read the permissions section before enabling it. |

### AirPods setup

- **Device matching.** Set a nonempty device name that matches both audio input and output. You can change control modes during voice mode. Try a long reply first. Replay and status replace queued speech. Gestures are ignored while recording manually.
- **Presses.** macOS sends [media commands](https://developer.apple.com/documentation/mediaplayer/mpremotecommandevent) without an ear identifier. If your [AirPods 1 or 2 settings](https://support.apple.com/en-us/108764) support separate double-tap actions, assign previous track to the left and next track to the right for distinct controls.
- **Tilts.** With [compatible motion sensors](https://developer.apple.com/documentation/coremotion/cmheadphonemotionmanager), hold the tilt for a quarter second and return upright within 1.4 seconds. Allow a second between gestures. Motion data is processed locally and discarded.

## Permissions and privacy

- The default sandbox is `read-only` with the `untrusted` approval policy. If you see `Approval required`, click **Show VS Code** in the chat, then click the approval indicator in the VS Code status bar or run `Review pending approval`. Queued messages wait until the current task finishes. Check the command, directory and reason before choosing **Approve once** or **Decline**. Voice cannot approve actions. Only command and file change requests sent by Codex are shown.
- Enable `researchVoice.workspaceWrite` only in a project where unattended file edits and deletions are acceptable. Run `Developer: Reload Window` after changing it. This is a user setting that can affect other workspaces. Turn it off and reload when finished.
- Practice never enters your draft or goes to Codex. The extension saves only acoustic features in VS Code’s local extension storage, shared across projects on this Mac. It keeps no recordings. Matching can make mistakes and does not verify who is speaking.
- Transcriptions appear in local output. Keep secrets out of speech and review tool access, including MCP and network access.
- Speech recognition and output filtering can make mistakes. Verify commands, results and logs. There is no independent spending limit or dangerous-action detector. Avoid unattended costly or destructive tasks. Turn voice mode off before driving.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| No models or connection failure | Verify ChatGPT sign-in and the CLI path. Check the transcript before retrying a failed request. Restart voice mode if the service exits. |
| `Waiting for AirPods` | Reconnect in macOS and reselect both input and output. The bridge retries when they match. Bluetooth audio quality can drop while the mic is active. Switching devices may briefly route sound to speakers. |
| `On-device recognition unavailable` or no microphone | Check the installed language and **Privacy & Security → Microphone / Speech Recognition** for VS Code or Research Voice Bridge. Restart VS Code after granting access. Try text while diagnosing. |
| Chat stays on `Waiting for VS Code` | Check that the selected project is open and trusted. After upgrading, run `Developer: Reload Window` in VS Code. |
| `Draft ready` but no reply | Say “send draft” as a separate phrase, or use two right tilts in tilt mode. Say “discard draft” to start over. |
| `Push-to-talk ready` or `Recording · ⌘⌥V to send` | Turn off `researchVoice.manual` and click **Voice** to use spoken confirmation. |
| Cannot resume a session | Check the folder, close any other client using that thread, or start a new session. |
| Presses control another player | The bridge only requests media keys during speech or paused speech and yields when Music is open. macOS can still launch Music on a physical press. Use tilts or voice instead. |
| Tilts do nothing | Check Motion permission and open `Show transcript` for AirPods messages. |

## Development and testing

The Swift helper handles speech. Rebuild the Finder launcher with `bash src/launcher/build.sh`. The extension talks to Codex App Server over stdio JSON-RPC. See the [architecture notes](docs/ARCHITECTURE.md) and [manual checklist](docs/CHECKLIST.md).

- `npm test` runs offline checks including ten simulated turns. After packaging, `bash tests/conversation/run.sh` tests local draft segmentation using synthetic English and Mandarin speech with background noise. It requires ffmpeg and macOS speech voices. Physical gestures, media routing, reconnection, permissions, sleep and long sessions still need manual testing.
- `node tests/smoke.js` optionally uses the local Codex CLI and **one real subscription request** in a temporary folder to check text and session recovery. It does not use the microphone.
- Issues and pull requests are welcome. Include macOS and VS Code versions, reproduction steps, test results and redacted logs. Remove credentials, private transcripts and project data.

[MIT License](LICENSE)
