#!/bin/bash
# Run from the repo root after packaging. Requires ffmpeg and macOS speech voices.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
unzip -q research-voice-bridge.vsix 'extension/offline/*' -d "$work"
lib="$PWD/Voice.app/Contents/Frameworks"
swiftc -O src/native/{VoiceActivity,SpeechBuffer,Mixed,VoiceProfile,Calibration}.swift tests/conversation/main.swift \
  -import-objc-header assets/vendor/c-api.h -L "$lib" -lsherpa-onnx-c-api \
  -Xlinker -rpath -Xlinker "$lib" -o "$work/test"
say -v Samantha -o "$work/first.aiff" "Run a smoke test on the new model."
say -v Tingting -o "$work/second.aiff" "请解释一下刚才的实验结果。"
for rate in 16000 24000 44100 48000; do
  ffmpeg -loglevel error -i "$work/first.aiff" -i "$work/second.aiff" \
    -filter_complex "[0:a]adelay=1500,apad=pad_dur=2[a];[1:a]apad=pad_dur=3[b];[a][b]concat=n=2:v=0:a=1[s];sine=frequency=180:sample_rate=48000,volume=0.18[n];[s][n]amix=inputs=2:duration=first:normalize=0" \
    -ar "$rate" -ac 1 "$work/$rate.wav"
done
"$work/test" "$work/extension/offline" "$work"/*.wav
i=0
for phrase in "Send draft" "Discard draft" "Pause reading" "Resume reading" "Confirm and send"; do
  say -v Samantha -o "$work/original.aiff" "$phrase"
  for tempo in 92 100 108 105; do
    rate=16000
    if [ "$tempo" = 105 ]; then rate=48000; fi
    ffmpeg -loglevel error -i "$work/original.aiff" -filter_complex \
      "[0:a]atempo=$tempo/100,adelay=250,apad=pad_dur=0.5[s];anoisesrc=amplitude=0.0005:seed=$tempo[n];[s][n]amix=inputs=2:duration=first:normalize=0" \
      -ar "$rate" -ac 1 "$work/$i-$tempo.wav"
  done
  i=$((i+1))
done
"$work/test" "$work/extension/offline" --commands "$work"
swiftc -O src/native/SpeechPlayer.swift tests/playback/main.swift -o "$work/playback"
"$work/playback"
