#!/usr/bin/env bash
# Rebuilds the whole KaToonT brand asset package from source, at zero cost.
# Needs Python 3.13 and ffmpeg; installs the pinned pipeline into .brand-venv/.
# Usage: assets/pipeline/brand/build_all.sh [--quick]
#   --quick  low-resolution draft (for checking changes; do not commit its output)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
HERE="$ROOT/assets/pipeline/brand"
VENV="$ROOT/.brand-venv"
OUT="$ROOT/assets/brand"
WORK="$(mktemp -d)"
QUICK="${1:-}"

if [[ ! -x "$VENV/bin/python" ]]; then
  python3.13 -m venv "$VENV"
  "$VENV/bin/pip" install --quiet --require-hashes --only-binary=:all: -r "$HERE/requirements.txt"
fi
PY="$VENV/bin/python"

if [[ "$QUICK" == "--quick" ]]; then
  "$PY" "$HERE/build_logo_3d.py" --out "$WORK/3d" --logo-res 1024 --mark-res 512 --samples 32
else
  "$PY" "$HERE/build_logo_3d.py" --out "$WORK/3d"
fi
"$PY" "$HERE/build_vector.py" --out "$WORK/vector"
"$PY" "$HERE/compose_brand_png.py" --renders "$WORK/3d" --vector "$WORK/vector" --out "$WORK/png"
"$PY" "$HERE/build_launch_sting.py" --out "$WORK/launch"
"$PY" "$HERE/render_launch_preview.py" --blend "$WORK/3d/KaToonT_Logo_3D.blend" \
  --sting "$WORK/launch/KaToonT_Launch_Sting.wav" --out "$WORK/launch/KaToonT_Launch_Preview.mp4" \
  $([[ "$QUICK" == "--quick" ]] && echo "--res 360 --samples 8")

"$PY" "$HERE/install_outputs.py" --work "$WORK" --brand "$OUT" --app "$ROOT/app"
echo "Brand package rebuilt from $WORK"
