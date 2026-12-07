#!/usr/bin/env bash
# G05 runtime probe (PR-08): runs the app under strace and fails if it opens any
# non-loopback internet socket connection. Complements the static source scan.
# Linux desktop build only: the phone proof (proxy capture with network on) is a
# separate device check. Needs: strace, xvfb-run. Output: build/network-probe/
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-$("$ROOT/tools/fetch_godot.sh" linux)}"
OUT="$ROOT/build/network-probe"
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$ROOT/app"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
set +e
xvfb-run -a strace -f -qq -e trace=connect,sendto,sendmsg,bind,listen -o "$OUT/strace.log" \
  "$GODOT_BIN" --audio-driver Dummy --rendering-driver opengl3 --path . \
  -s res://tools/bench.gd -- --seconds=6 >"$OUT/run.log" 2>&1
status=$?
set -e
grep -q '^bench: ' "$OUT/run.log" || { echo "probe: the app did not run (exit $status)"; tail -20 "$OUT/run.log"; exit 2; }
python3 "$ROOT/tools/check_strace_network.py" "$OUT/strace.log"
