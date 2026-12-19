#!/bin/bash
# $1 is the absolute repository path, $2 is the destination VSIX.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
cat "$1"/assets/models/SenseVoiceSmall-int8.tar.bz2.* > model.tar.bz2
echo '7d1efa2138a65b0b488df37f8b89e3d91a60676e416f515b952358d83dfd347e  model.tar.bz2' | /usr/bin/shasum -a 256 -c -
mkdir -p extension/offline
cp "$1/assets/models/silero_vad.onnx" extension/offline/
echo '1a153a22f4509e292a94e67d6f9b85e8deb25b4988682b7e174c65279d8788e3  extension/offline/silero_vad.onnx' | /usr/bin/shasum -a 256 -c -
tar -xjf model.tar.bz2 --strip-components 1 -C extension/offline '*/model.int8.onnx' '*/tokens.txt'
cp "${3:-$1/src/launcher/bridge.vsix}" full.zip
/usr/bin/zip -q -0 full.zip extension/offline/{model.int8.onnx,tokens.txt,silero_vad.onnx}
mv full.zip "$2"
