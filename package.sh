#!/bin/bash
set -eu
bash build.sh
npm test
npx --yes @vscode/vsce@4.1.1 package --target darwin-arm64 --no-dependencies --allow-missing-repository --skip-license -o research-voice-bridge.vsix
