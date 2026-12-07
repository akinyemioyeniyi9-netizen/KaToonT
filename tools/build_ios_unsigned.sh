#!/usr/bin/env bash
# Exports the iOS Xcode project with the pinned Godot, builds it without code
# signing and packs an unsigned IPA. The Sponsor signs and installs it with
# AltStore and a free Apple ID (KAT-003 s27).
# IOS_STEP=export : Godot export of the Xcode project only (any OS; CI uses Linux,
#                   because the pinned Godot macOS binary is arm64-only and the
#                   Apple-silicon runner pool is capacity-starved).
# IOS_STEP=build  : xcodebuild + unsigned IPA from an exported project (macOS only).
# IOS_STEP=all    : both (default, macOS arm64).
set -euo pipefail
IOS_STEP="${IOS_STEP:-all}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/build/ios"

if [[ "$IOS_STEP" != "build" ]]; then
  PLAT=linux; [[ "$(uname)" == Darwin ]] && PLAT=macos
  GODOT_BIN="${GODOT_BIN:-$("$ROOT/tools/fetch_godot.sh" "$PLAT" --templates)}"
  rm -rf "$OUT"; mkdir -p "$OUT"
  cd "$ROOT/app"
  "$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
  "$GODOT_BIN" --headless --path . --export-release "iOS" "$OUT/KaToonT.ipa"
  ls "$OUT"
  ls -d "$OUT"/*.xcodeproj >/dev/null
  [[ "$IOS_STEP" == "export" ]] && exit 0
fi

# Godot 4.8 templates link against the iOS 26 SDK (KAT-003 s17: Xcode 26).
if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  XCODE="$(ls -d /Applications/Xcode_26*.app 2>/dev/null | sort -V | tail -1 || true)"
  [[ -n "$XCODE" ]] || { echo "Xcode 26 not found; installed:" >&2; ls -d /Applications/Xcode*.app >&2; exit 1; }
  export DEVELOPER_DIR="$XCODE/Contents/Developer"
fi
xcodebuild -version

PROJ="$(ls -d "$OUT"/*.xcodeproj | head -1)"
SCHEME="$(basename "$PROJ" .xcodeproj)"
set +e
xcodebuild -project "$PROJ" -scheme "$SCHEME" -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath "$ROOT/build/ios-derived" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" build > "$ROOT/build/xcodebuild.log" 2>&1
xc_status=$?
set -e
grep -E "error:|Undefined symbols|\"_|BUILD (SUCCEEDED|FAILED)" "$ROOT/build/xcodebuild.log" | head -60 || true
[[ $xc_status -eq 0 ]] || { echo "xcodebuild failed ($xc_status); full log: build/xcodebuild.log" >&2; exit $xc_status; }

APP="$(find "$ROOT/build/ios-derived/Build/Products" -maxdepth 2 -name '*.app' -type d | head -1)"
[[ -d "$APP" ]] || { echo "no .app produced" >&2; exit 1; }
mkdir -p "$OUT/pack/Payload"
cp -R "$APP" "$OUT/pack/Payload/"
(cd "$OUT/pack" && zip -qry "$OUT/KaToonT-unsigned.ipa" Payload)
ls -l "$OUT/KaToonT-unsigned.ipa"
