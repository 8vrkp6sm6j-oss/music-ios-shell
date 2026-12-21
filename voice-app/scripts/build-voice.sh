#!/bin/bash
# 原生声音克隆 App：在 macOS runner 上编译并打 ad-hoc IPA。
# 第一步仅依赖系统框架（SwiftUI / AVFoundation / Foundation / UIKit），无第三方 SPM 包。
# 注意：本机无 Xcode，此脚本待 runner 地基验证后定稿。
set -euo pipefail

APP=Payload/VoiceClone.app
rm -rf Payload build voice-ipa.ipa
mkdir -p "$APP"

SDK=$(xcrun --sdk iphoneos --show-sdk-path)
echo "SDK: $SDK"

xcrun swiftc \
  -target arm64-apple-ios17.0 \
  -sdk "$SDK" \
  -framework SwiftUI \
  -framework AVFoundation \
  -framework Foundation \
  -framework UIKit \
  -o "$APP/VoiceClone" \
  Sources/VoiceApp.swift \
  Sources/Views/ContentView.swift \
  Sources/Audio/AudioRecorder.swift \
  Sources/Audio/AudioPlayer.swift \
  Sources/Model/VoiceModel.swift

cp Info.plist "$APP/Info.plist"

# Ad-hoc 签名（侧载时由全能签重签）
codesign --sign - --force "$APP" || true

zip -qr voice-ipa.ipa Payload
echo "=== Built ==="
ls -la voice-ipa.ipa
