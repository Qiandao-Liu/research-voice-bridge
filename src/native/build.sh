#!/bin/bash
set -eu
app=Voice.app
lib="$app/Contents/Frameworks"
mkdir -p "$app/Contents/MacOS" "$lib"
cp src/native/Info.plist "$app/Contents/"
echo '2862e2cbd00c5a94e1a939b48f56b9d15f3a7361535e63deb92937d1928539b5  assets/vendor/runtime.tar.bz2' | shasum -a 256 -c -
tar -xjf assets/vendor/runtime.tar.bz2 --strip-components 2 -C "$lib" '*/lib/libonnxruntime.dylib' '*/lib/libsherpa-onnx-c-api.dylib'
for f in "$lib"/*.dylib; do codesign -s - --force "$f"; done
mkdir -p "$app/Contents/Resources"
swift assets/icon/render.swift "$app/Contents/Resources/Voice.icns"
swiftc -target arm64-apple-macosx14.0 -O src/native/*.swift -import-objc-header assets/vendor/c-api.h \
  -L "$lib" -lsherpa-onnx-c-api -Xlinker -rpath -Xlinker @executable_path/../Frameworks -o "$app/Contents/MacOS/Voice"
codesign -s - --force "$app"
