#!/usr/bin/env bash
# Installs the pinned GdUnit4 addon into app/addons/gdUnit4 (git-ignored).
# The checked-out commit must equal GDUNIT4_COMMIT in tools/versions.env.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=versions.env
source "$ROOT/tools/versions.env"

DEST="$ROOT/app/addons/gdUnit4"
STAMP="$DEST/.katoont-commit"
if [[ -f "$STAMP" && "$(cat "$STAMP")" == "$GDUNIT4_COMMIT" ]]; then
  echo "cached: gdUnit4 $GDUNIT4_TAG" >&2; exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$GDUNIT4_TAG" "$GDUNIT4_REPO" "$TMP/src"
ACTUAL="$(git -C "$TMP/src" rev-parse HEAD)"
if [[ "$ACTUAL" != "$GDUNIT4_COMMIT" ]]; then
  echo "COMMIT MISMATCH for gdUnit4 $GDUNIT4_TAG: expected $GDUNIT4_COMMIT, got $ACTUAL" >&2
  exit 1
fi

rm -rf "$DEST"
mkdir -p "$(dirname "$DEST")"
cp -R "$TMP/src/addons/gdUnit4" "$DEST"
# The addon's own self-tests are not ours to run.
rm -rf "$DEST/test"
echo "$GDUNIT4_COMMIT" > "$STAMP"
echo "installed: gdUnit4 $GDUNIT4_TAG ($GDUNIT4_COMMIT)" >&2
