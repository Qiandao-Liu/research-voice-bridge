#!/bin/bash
set -eu
bash src/native/build.sh
npm test
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
npx --yes @vscode/vsce@4.1.1 package --target darwin-arm64 --no-dependencies --githubBranch main -o "$work/bridge.vsix"
bash src/launcher/assemble.sh "$PWD" "$PWD/research-voice-bridge.vsix" "$work/bridge.vsix"
if [ "${1:-}" = "--refresh-launcher" ]; then
  bash src/launcher/build.sh
  cp "$work/bridge.vsix" src/launcher/bridge.vsix
fi
