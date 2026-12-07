#!/usr/bin/env bash
# PR-06 export proof on a desktop or CI machine: renders the 10-second proof
# movie offscreen with the pinned Godot (software GL under Xvfb), muxes the PNG
# frames and WAV into an MP4 with ffmpeg, and runs the known-answer checks.
# Device encoders (AVAssetWriter, MediaCodec) are NOT exercised here.
# Needs: xvfb-run, ffmpeg, ffprobe, python3. Output: build/export-proof/proof.mp4
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-$("$ROOT/tools/fetch_godot.sh" linux)}"
OUT="$ROOT/build/export-proof"
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$ROOT/app"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
xvfb-run -a -s "-screen 0 1280x1024x24" "$GODOT_BIN" --audio-driver Dummy --rendering-driver opengl3 \
  --path . -s res://tools/render_proof.gd -- --out="$OUT/frames" --test-pattern | tee "$OUT/render.log"
grep -q '"ok":true' "$OUT/render.log"
ffmpeg -v error -y -framerate 30 -i "$OUT/frames/frame_%05d.png" -i "$OUT/frames/audio.wav" \
  -c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p -c:a aac -b:a 128k "$OUT/proof.mp4"
ls -l "$OUT/proof.mp4"
python3 "$ROOT/tools/verify_mp4.py" "$OUT/proof.mp4"
