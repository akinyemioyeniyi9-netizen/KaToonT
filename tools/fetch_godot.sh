#!/usr/bin/env bash
# Downloads the pinned Godot editor (and optionally export templates) and
# verifies each file against the SHA-512 in tools/versions.env.
# Usage: tools/fetch_godot.sh [linux|macos] [--templates]
# Output: .godot-bin/ (git-ignored). Prints the path of the Godot binary last.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=versions.env
source "$ROOT/tools/versions.env"

PLATFORM="${1:-linux}"
WITH_TEMPLATES="no"
[[ "${2:-}" == "--templates" ]] && WITH_TEMPLATES="yes"

DEST="$ROOT/.godot-bin/$GODOT_VERSION"
mkdir -p "$DEST"

sha512_of() {
  if command -v sha512sum >/dev/null 2>&1; then sha512sum "$1" | cut -d' ' -f1
  else shasum -a 512 "$1" | cut -d' ' -f1; fi
}

fetch_verified() {
  local name="$1" expected="$2" out="$DEST/$1"
  if [[ -f "$out" && "$(sha512_of "$out")" == "$expected" ]]; then
    echo "cached: $name" >&2; return 0
  fi
  echo "downloading: $name" >&2
  curl --fail --silent --show-error --location --retry 4 --retry-delay 5 \
    -o "$out.part" "$GODOT_RELEASE_URL/$name"
  local actual; actual="$(sha512_of "$out.part")"
  if [[ "$actual" != "$expected" ]]; then
    rm -f "$out.part"
    echo "CHECKSUM MISMATCH for $name" >&2
    echo "  expected $expected" >&2
    echo "  actual   $actual" >&2
    exit 1
  fi
  mv "$out.part" "$out"
  echo "verified: $name" >&2
}

case "$PLATFORM" in
  linux)
    fetch_verified "$GODOT_LINUX_ZIP" "$GODOT_LINUX_ZIP_SHA512"
    unzip -o -q "$DEST/$GODOT_LINUX_ZIP" -d "$DEST"
    BIN="$DEST/Godot_v${GODOT_VERSION}_linux.x86_64"
    chmod +x "$BIN"
    ;;
  macos)
    fetch_verified "$GODOT_MACOS_ZIP" "$GODOT_MACOS_ZIP_SHA512"
    unzip -o -q "$DEST/$GODOT_MACOS_ZIP" -d "$DEST"
    BIN="$DEST/Godot.app/Contents/MacOS/Godot"
    ;;
  *) echo "unknown platform: $PLATFORM (use linux or macos)" >&2; exit 2 ;;
esac

if [[ "$WITH_TEMPLATES" == "yes" ]]; then
  fetch_verified "$GODOT_TEMPLATES_TPZ" "$GODOT_TEMPLATES_TPZ_SHA512"
  # Godot looks for templates in a per-user folder named after the version,
  # with "-" replaced by "." (for example 4.8.rc2).
  TPL_VERSION="${GODOT_VERSION/-/.}"
  if [[ "$PLATFORM" == "macos" ]]; then
    TPL_DIR="$HOME/Library/Application Support/Godot/export_templates/$TPL_VERSION"
  else
    TPL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$TPL_VERSION"
  fi
  mkdir -p "$TPL_DIR"
  TMP="$(mktemp -d)"
  unzip -o -q "$DEST/$GODOT_TEMPLATES_TPZ" -d "$TMP"
  cp -R "$TMP/templates/." "$TPL_DIR/"
  rm -rf "$TMP"
  echo "templates installed: $TPL_DIR" >&2
fi

echo "$BIN"
