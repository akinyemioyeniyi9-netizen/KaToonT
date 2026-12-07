#!/usr/bin/env bash
# Rebuilds every pipeline asset from code: Kato, hats, thumbnails, manifest
# (Blender 5.2.5 LTS as a Python module) and the proof sounds (stdlib Python).
#
# Usage:
#   assets/pipeline/build_assets.sh            write into app/assets (and docs/media with --hero)
#   assets/pipeline/build_assets.sh --check    build into a temp folder, audit it and compare
#                                              its manifest with the committed one (CI)
# Needs CPython 3.13 (bpy 5.2 wheels are cp313). Installs into .venv-blender/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PY="${PYTHON:-python3.13}"
VENV="$ROOT/.venv-blender"
MODE="${1:-}"

if [[ ! -x "$VENV/bin/python" ]]; then
  "$PY" -m venv "$VENV"
fi
"$VENV/bin/python" -m pip install --quiet --disable-pip-version-check --require-hashes \
  --only-binary=:all: -r "$ROOT/assets/pipeline/requirements-blender.txt"

if [[ "$MODE" == "--check" ]]; then
  OUT="$(mktemp -d)"
  "$VENV/bin/python" "$ROOT/assets/pipeline/kato/build_kato.py" --out "$OUT" --ao-samples 16
  python3 "$ROOT/assets/pipeline/audio/make_sounds.py" "$OUT/audio" >/dev/null
  cp -R "$ROOT/app/assets/fonts" "$OUT/" 2>/dev/null || true
  python3 "$ROOT/assets/pipeline/glb_audit.py" "$OUT"
  python3 - "$ROOT/app/assets/characters/manifest.json" "$OUT/characters/manifest.json" <<'PY'
import json, sys
committed, fresh = (json.load(open(p)) for p in sys.argv[1:3])
def shape(m):
    m = json.loads(json.dumps(m))
    tris = {"kato": m["character"].pop("triangles")}
    for slot, spec in m["slots"].items():
        if "replaced_triangles" in spec:
            tris[slot + " built-in"] = spec.pop("replaced_triangles")
        for p in spec["parts"]:
            if "triangles" in p:
                tris[p["id"]] = p.pop("triangles")
    return m, tris
(a, ta), (b, tb) = shape(committed), shape(fresh)
problems = []
if a != b:
    problems.append("manifest structure differs from a fresh build: re-run assets/pipeline/build_assets.sh and commit")
for k in ta:
    if abs(ta[k] - tb.get(k, 0)) > 0.02 * ta[k]:
        problems.append(f"{k}: committed {ta[k]} triangles, fresh build {tb.get(k)}")
for p in problems:
    print("FAIL:", p)
print("pipeline check:", "FAILED" if problems else "fresh build matches the committed assets")
sys.exit(1 if problems else 0)
PY
  # Sounds are pure Python and seeded, so they must match byte for byte.
  for f in "$OUT"/audio/*.wav; do
    cmp -s "$f" "$ROOT/app/assets/audio/$(basename "$f")" || { echo "FAIL: $(basename "$f") differs; re-run the build"; exit 1; }
  done
  echo "sounds: identical to the committed files"
  exit 0
fi

"$VENV/bin/python" "$ROOT/assets/pipeline/kato/build_kato.py" --out "$ROOT/app/assets" "$@"
python3 "$ROOT/assets/pipeline/audio/make_sounds.py" "$ROOT/app/assets/audio"
python3 "$ROOT/assets/pipeline/glb_audit.py" "$ROOT/app/assets"
