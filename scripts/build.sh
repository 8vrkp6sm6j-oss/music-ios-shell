#!/bin/bash
# Build the native iOS shell into an ad-hoc signed IPA on a macOS runner.
# Runs on GitHub Actions (macos-latest). Output: music-shell.ipa
set -euo pipefail

APP=Payload/NitronShell.app
rm -rf Payload build music-shell.ipa
mkdir -p "$APP"

# iOS SDK for device (arm64)
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
echo "SDK: $SDK"

# Compile native shell (no Xcode project file needed)
xcrun clang \
  -target arm64-apple-ios12.0 \
  -isysroot "$SDK" \
  -fobjc-arc \
  -ObjC \
  -framework Foundation \
  -framework UIKit \
  -framework WebKit \
  -framework CoreGraphics \
  -o "$APP/NitronShell" \
  shell/main.m shell/AppDelegate.m shell/ViewController.m

# Bundle resources
cp shell/Info.plist "$APP/Info.plist"
cp -r www "$APP/www"

# App icon (optional; Info.plist references the file)
if [ -f www/assets/icon-512.png ]; then
  cp www/assets/icon-512.png "$APP/AppIcon512.png"
fi

# Ad-hoc signature (re-signed on-device by the sideload tool / 全能签)
codesign --sign - --force "$APP" || true

# Pack IPA
zip -qr music-shell.ipa Payload

echo "=== Built ==="
ls -la music-shell.ipa
