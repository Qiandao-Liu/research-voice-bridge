#!/bin/bash
set -eu
app=Voice.app
mkdir -p "$app/Contents/MacOS"
cp native/Info.plist "$app/Contents/"
swiftc -target arm64-apple-macosx14.0 -O native/main.swift -o "$app/Contents/MacOS/Voice"
codesign -s - --force "$app"
