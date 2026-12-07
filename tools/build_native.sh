#!/usr/bin/env bash
# Builds the native extension (movie encoder, backup exclusion) for one platform.
# Usage: tools/build_native.sh linux|android|ios
#   linux   -> app/bin/libkatoont_native.linux.template_debug.x86_64.so (tests only)
#   android -> app/bin/libkatoont_native.android.template_release.arm64.so (needs ANDROID_HOME, NDK)
#   ios     -> app/bin/katoont_native.xcframework (macOS with Xcode 26)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$ROOT/tools/fetch_godot_cpp.sh"
cd "$ROOT/native/katoont_native"
JOBS="$(nproc 2>/dev/null || sysctl -n hw.ncpu)"
case "${1:?platform}" in
  linux)
    scons platform=linux arch=x86_64 target=template_debug -j"$JOBS" ;;
  android)
    NDK_DIR="${ANDROID_NDK_ROOT:-$(ls -d "${ANDROID_HOME:?}"/ndk/*/ | sort -V | tail -1)}"
    NDK_DIR="${NDK_DIR%/}"
    export ANDROID_HOME="$(dirname "$(dirname "$NDK_DIR")")"
    scons platform=android arch=arm64 target=template_release android_api_level=26 \
      ndk_version="$(basename "$NDK_DIR")" -j"$JOBS" ;;
  ios)
    scons platform=ios arch=arm64 target=template_release ios_min_version=17.0 -j"$JOBS"
    FW="$ROOT/build/native/ios/katoont_native.framework"
    rm -rf "$FW"; mkdir -p "$FW"
    mv "$ROOT/build/native/ios/katoont_native" "$FW/katoont_native"
    cat > "$FW/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleExecutable</key><string>katoont_native</string>
<key>CFBundleIdentifier</key><string>com.katoont.native</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleName</key><string>katoont_native</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>0.0.1</string>
<key>CFBundleVersion</key><string>1</string>
<key>MinimumOSVersion</key><string>17.0</string>
</dict></plist>
PLIST
    rm -rf "$ROOT/app/bin/katoont_native.xcframework"; mkdir -p "$ROOT/app/bin"
    xcodebuild -create-xcframework -framework "$FW" -output "$ROOT/app/bin/katoont_native.xcframework" ;;
  *) echo "unknown platform" >&2; exit 2 ;;
esac
ls -l "$ROOT/app/bin"
