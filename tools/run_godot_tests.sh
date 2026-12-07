#!/usr/bin/env bash
# Runs the GdUnit4 suites in app/tests headless with the pinned Godot.
# Usage: tools/run_godot_tests.sh   (GODOT_BIN may point at a Godot binary)
# Exit code is non-zero if any test fails or errors. Reports: app/reports/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-$("$ROOT/tools/fetch_godot.sh" linux)}"
"$ROOT/tools/fetch_gdunit4.sh"

cd "$ROOT/app"
# Import first so class_name scripts and resources are registered.
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true

set +e
# --remote-debug to an unbound port stops Godot's interactive CLI debugger
# from looping on a script error (same approach as GdUnit4's runtest.sh).
"$GODOT_BIN" --headless --path . -s -d --remote-debug tcp://127.0.0.1:0 \
  res://addons/gdUnit4/bin/GdUnitCmdTool.gd \
  --ignoreHeadlessMode -a res://tests -rd res://reports -c
status=$?
set -e
"$GODOT_BIN" --headless --path . --quiet -s res://addons/gdUnit4/bin/GdUnitCopyLog.gd \
  -a res://tests -rd res://reports >/dev/null 2>&1 || true
echo "GdUnit4 exit code: $status"
# GdUnit4 exits 0 on success, 100 on failures, 101 on warnings only.
if [[ $status -eq 101 ]]; then exit 0; fi
exit $status
