#!/usr/bin/env bash
# Fetches godot-cpp (MIT) at the pinned commit into .godot-cpp/ for the native
# extension build. The commit must match the tag; see tools/versions.env.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/tools/versions.env"
DEST="$ROOT/.godot-cpp"
if [[ -d "$DEST/.git" ]] && [[ "$(git -C "$DEST" rev-parse HEAD)" == "$GODOT_CPP_COMMIT" ]]; then exit 0; fi
rm -rf "$DEST"
git clone -q --depth 1 --branch "$GODOT_CPP_TAG" "$GODOT_CPP_REPO" "$DEST"
[[ "$(git -C "$DEST" rev-parse HEAD)" == "$GODOT_CPP_COMMIT" ]] || { echo "godot-cpp commit mismatch" >&2; exit 1; }
