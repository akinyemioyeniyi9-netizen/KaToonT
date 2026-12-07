#!/usr/bin/env bash
# Exports the debug APK with the pinned Godot. Needs ANDROID_HOME, JAVA_HOME and
# the GODOT_ANDROID_KEYSTORE_DEBUG_* variables (CI generates a throwaway key).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/tools/versions.env"
GODOT_BIN="${GODOT_BIN:-$("$ROOT/tools/fetch_godot.sh" linux --templates)}"
mkdir -p "$ROOT/build/android"

# Point the editor at the runner's Android SDK and JDK 17.
JAVA17="${JAVA_HOME_17_X64:-${JAVA_HOME:-}}"
CFG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
mkdir -p "$CFG_DIR"
GODOT_MINOR="$(echo "${GODOT_VERSION:-4.8}" | cut -d. -f1-2 | cut -d- -f1)"
cat > "$CFG_DIR/editor_settings-${GODOT_MINOR}.tres" <<TRES
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "${ANDROID_HOME}"
export/android/java_sdk_path = "${JAVA17}"
TRES

cd "$ROOT/app"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT_BIN" --headless --path . --export-debug "Android" "$ROOT/build/android/KaToonT-debug.apk"
ls -l "$ROOT/build/android/KaToonT-debug.apk"
