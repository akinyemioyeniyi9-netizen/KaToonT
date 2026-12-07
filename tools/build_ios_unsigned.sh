#!/usr/bin/env bash
# Exports the iOS Xcode project with the pinned Godot, builds it without code
# signing and packs an unsigned IPA. The Sponsor signs and installs it with
# AltStore and a free Apple ID (KAT-003 s27). Runs on a macOS runner only.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-$("$ROOT/tools/fetch_godot.sh" macos --templates)}"
OUT="$ROOT/build/ios"
rm -rf "$OUT"; mkdir -p "$OUT"

cd "$ROOT/app"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT_BIN" --headless --path . --export-release "iOS" "$OUT/KaToonT.ipa"
ls "$OUT"

PROJ="$(ls -d "$OUT"/*.xcodeproj | head -1)"
SCHEME="$(basename "$PROJ" .xcodeproj)"
xcodebuild -project "$PROJ" -scheme "$SCHEME" -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath "$OUT/DerivedData" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" build | tail -40

APP="$(find "$OUT/DerivedData/Build/Products" -maxdepth 2 -name '*.app' -type d | head -1)"
[[ -d "$APP" ]] || { echo "no .app produced" >&2; exit 1; }
mkdir -p "$OUT/pack/Payload"
cp -R "$APP" "$OUT/pack/Payload/"
(cd "$OUT/pack" && zip -qry "$OUT/KaToonT-unsigned.ipa" Payload)
ls -l "$OUT/KaToonT-unsigned.ipa"
