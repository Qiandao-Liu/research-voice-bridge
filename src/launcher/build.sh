#!/bin/bash
set -eu
app="Start Voice Bridge.app"
mkdir -p "$app/Contents/MacOS"
version=$(node -p "require('./package.json').version")
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Start Voice Bridge</string>
<key>CFBundleIdentifier</key><string>local.research.voicebridge.launcher</string>
<key>CFBundleExecutable</key><string>Start</string>
<key>CFBundleIconFile</key><string>Voice.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
mkdir -p "$app/Contents/Resources"
swift assets/icon/render.swift "$app/Contents/Resources/Voice.icns"
swiftc -target arm64-apple-macosx14.0 -O src/launcher/main.swift -o "$app/Contents/MacOS/Start"
codesign --force -s - "$app"
