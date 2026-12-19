# Verification checklist

- [x] Verify CLI ChatGPT sign-in, dynamic models and effort levels, a live read-only request and history recovery after restarting the service.
- [x] Simulate ten turns, independent speech and task interruption, queueing, manual denial and filtering across chunks.
- [x] Detect AirPods Pro as the default input and output. Build and verify the signed arm64 Swift helper.
- [ ] Grant, deny and restore permissions after installation. Confirm missing language packs never trigger cloud recognition.
- [x] Verify two local mixed-mode fragments with synthesized English and Mandarin over a steady tone at 16, 24, 44.1 and 48 kHz.
- [ ] Run ten hands-free turns wearing headphones. Try Mandarin, English, mixed terminology and pauses of one and three seconds. Check for echoes, duplicates and clipped endings. Repeat with push-to-talk.
- [ ] Verify early playback of the first sentence of a long reply. Compare filtered code, paths, JSON and logs with the full transcript. Nested inline markup and unlabeled logs may escape filtering.
- [ ] Ask Codex to calculate the sum of squares from 1 through 100 in Python. Expect 338350. Review any approval on screen. Test status, interruption, resume, cancellation and denial. Confirm denied requests never retry automatically.
- [ ] Disconnect and reconnect headphones, reselect both devices and check pause and recovery. Test minimized, background and locked sessions. Listening may continue while locked. Expect suspension during sleep or lid closure. Check task state on wake before resubmitting.
- [ ] Test network recovery, exhausted quota, service exit, extended idle time and a two-hour session. Check errors, resource use and duplicate submissions.

Prioritize macOS permission checks and extended Bluetooth sessions. Future options include multilingual Whisper, echo cancellation, per-command budgets, history pagination and separate experiment progress tracking. Currently the bridge tracks Codex turns and tool events only. Detached external processes are outside its scope.

## AirPods controls

- [x] Simulate media events and gravity sequences covering direction, jitter, sustained tilt, data loss, cooldown and disabled controls.
- [ ] Test each AirPod during playback. Single press pauses or resumes, double press stops speech and triple press repeats. Verify Codex continues and approvals remain manual.
- [ ] Test initial motion permission, presses after denial, left tilt pause and resume, double right tilt confirmation, accidental triggers while walking, remapping and gesture suppression during manual recording.
- [ ] Check media routing during music, reconnection, speaker switching and cleanup when disabling controls or exiting voice mode. Verify Now Playing contains no conversation text.

## Local mixed speech and launcher (0.3)

- [x] Test synthetic mixed speech, Mandarin commands and English at 16 and 48 kHz. Sentences containing “smoke test” and “accuracy” succeeded. Some samples misrecognized “Python” and “gradient descent”.
- [ ] Test real AirPods speech indoors and outdoors, manual submission, utterances over 22 seconds, switching to Apple Speech, short commands and false triggers in noise.
- [ ] On another Mac without developer tools, test first launch from Finder, existing and new folders, upgrades and permission prompts.
- [ ] Verify media key ownership while Music runs and confirm tilt-only mode registers no media keys.
