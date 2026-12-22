#!/bin/bash
# 纯 Swift 原生播放器：在 macOS runner 上编译并打 ad-hoc IPA。
# 无 Xcode 工程文件，直接 swiftc 编译；仅依赖系统框架（SwiftUI/AVFoundation/Foundation/UIKit）。
set -euo pipefail

APP=Payload/MusicNative.app
rm -rf Payload build music-native.ipa
mkdir -p "$APP"

SDK=$(xcrun --sdk iphoneos --show-sdk-path)
echo "SDK: $SDK"

xcrun swiftc \
  -target arm64-apple-ios17.0 \
  -sdk "$SDK" \
  -framework SwiftUI \
  -framework Combine \
  -framework AVFoundation \
  -framework Foundation \
  -framework UIKit \
  -framework UniformTypeIdentifiers \
  -o "$APP/MusicNative" \
  Sources/MusicApp.swift \
  Sources/Models/Song.swift \
  Sources/Stores/LibraryStore.swift \
  Sources/Audio/PlayerManager.swift \
  Sources/Views/ContentView.swift

cp Info.plist "$APP/Info.plist"

# Ad-hoc 签名（侧载时由全能签重签）
codesign --sign - --force "$APP" || true

zip -qr music-native.ipa Payload
echo "=== Built ==="
ls -la music-native.ipa
