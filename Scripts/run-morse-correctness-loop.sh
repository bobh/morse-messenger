#!/bin/bash

set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"

echo "[1/3] Running deterministic Morse reference vectors"
swift test

echo "[2/3] Building the macOS renderer integration"
xcodebuild -quiet \
    -project MorseMessenger_mac/MorseMessengerApp.xcodeproj \
    -scheme MorseMessengerApp \
    -sdk macosx \
    -configuration Debug \
    -derivedDataPath /tmp/MorseCorrectness-macOS-DerivedData \
    CODE_SIGNING_ALLOWED=NO \
    build

echo "[3/3] Building the iOS renderer integration"
xcodebuild -quiet \
    -project MorseMessenger_ios/MorseMessengerApp.xcodeproj \
    -scheme MorseMessengerApp \
    -sdk iphoneos \
    -configuration Debug \
    -derivedDataPath /tmp/MorseCorrectness-iOS-DerivedData \
    CODE_SIGNING_ALLOWED=NO \
    build

echo "Morse correctness loop passed on the shared core, macOS, and iOS."
