#!/usr/bin/env python3
"""Known-answer checks on a proof MP4 (PR-06, gate G04).

The proof movie carries a frame counter (12 black or white blocks, then a beep
flag) in the top-left corner and a 1 kHz tone burst at each whole second 1..9.
This script checks, with ffprobe and ffmpeg only:
  - H.264 video, expected size, 30 fps, 300 frames, about 10 s
  - AAC stereo audio at 48 kHz, same length within 40 ms
  - frame k shows counter k for every frame, and the beep flag is set only on
    frames 30, 60, ... 270
  - each tone starts within 40 ms of its beep frame's time (A/V sync, AC-F11.7)
Usage: verify_mp4.py movie.mp4 [--size 720x1280] [--frames 300]
"""
from __future__ import annotations

import argparse
import json
import struct
import subprocess
import sys

BITS, BLOCK = 12, 24
FPS = 30
SR = 48000
SYNC_LIMIT_S = 0.040


def run(cmd: list[str]) -> bytes:
    return subprocess.run(cmd, check=True, capture_output=True).stdout


def probe(path: str) -> dict:
    out = run(["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", path])
    return json.loads(out)


def read_markers(path: str, frames: int, width: int) -> list[tuple[int, bool]]:
    strip_w = (BITS + 1) * BLOCK
    raw = run(["ffmpeg", "-v", "error", "-i", path, "-vf", f"crop={strip_w}:{BLOCK}:0:0,format=gray",
               "-f", "rawvideo", "-"])
    size = strip_w * BLOCK
    if len(raw) % size:
        raise SystemExit(f"FAIL: marker strip data is not a whole number of frames ({len(raw)} bytes)")
    result = []
    for k in range(len(raw) // size):
        f = raw[k * size:(k + 1) * size]
        bits = [f[(BLOCK // 2) * strip_w + b * BLOCK + BLOCK // 2] > 128 for b in range(BITS + 1)]
        index = 0
        for b in bits[:BITS]:
            index = (index << 1) | int(b)
        result.append((index, bits[BITS]))
    return result


def tone_onsets(path: str) -> list[float]:
    raw = run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"])
    n = len(raw) // 2
    s = struct.unpack(f"<{n}h", raw)
    onsets, quiet = [], True
    win = 48  # 1 ms
    for i in range(0, n - win, win):
        peak = max(abs(v) for v in s[i:i + win])
        if quiet and peak > 6000:
            onsets.append(i / SR)
            quiet = False
        elif not quiet and peak < 1500:
            # require 50 ms of near silence before the next burst
            if all(abs(v) < 1500 for v in s[i:i + win * 50]):
                quiet = True
    return onsets


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("movie")
    ap.add_argument("--size", default="720x1280")
    ap.add_argument("--frames", type=int, default=300)
    a = ap.parse_args()
    w, h = (int(x) for x in a.size.split("x"))
    errors: list[str] = []

    info = probe(a.movie)
    v = next((s for s in info["streams"] if s["codec_type"] == "video"), None)
    au = next((s for s in info["streams"] if s["codec_type"] == "audio"), None)
    if not v or v["codec_name"] != "h264":
        errors.append("video stream is not H.264")
    elif (v["width"], v["height"]) != (w, h):
        errors.append(f"video size {v['width']}x{v['height']}, expected {w}x{h}")
    if v and eval(v["avg_frame_rate"].replace("/", "/ ")) not in (30, 30.0):
        errors.append(f"frame rate {v['avg_frame_rate']}, expected 30")
    if not au or au["codec_name"] != "aac":
        errors.append("audio stream is not AAC")
    elif (int(au["sample_rate"]), au["channels"]) != (SR, 2):
        errors.append(f"audio is {au['sample_rate']} Hz x {au['channels']}, expected 48000 x 2")
    if v and au:
        dv, da = float(v.get("duration", 0)), float(au.get("duration", 0))
        print(f"durations: video {dv:.3f}s audio {da:.3f}s")
        if abs(dv - da) > SYNC_LIMIT_S + 0.025:  # AAC priming adds up to 21 ms
            errors.append(f"audio and video lengths differ by {abs(dv - da) * 1000:.0f} ms")
        if abs(dv - a.frames / FPS) > 0.05:
            errors.append(f"video is {dv:.3f}s, expected {a.frames / FPS:.3f}s")

    markers = read_markers(a.movie, a.frames, w)
    if len(markers) != a.frames:
        errors.append(f"{len(markers)} frames, expected {a.frames}")
    wrong = [k for k, (idx, _) in enumerate(markers) if idx != k]
    if wrong:
        errors.append(f"{len(wrong)} frames show the wrong counter, first at frame {wrong[0]}")
    beeps = [k for k, (_, b) in enumerate(markers) if b]
    expected_beeps = list(range(FPS, a.frames, FPS))
    if beeps != expected_beeps:
        errors.append(f"beep flags on frames {beeps}, expected {expected_beeps}")

    onsets = tone_onsets(a.movie)
    print("tone onsets (s):", [round(t, 3) for t in onsets])
    if len(onsets) != len(expected_beeps):
        errors.append(f"{len(onsets)} tones, expected {len(expected_beeps)}")
    else:
        worst = max(abs(t - k / FPS) for t, k in zip(onsets, expected_beeps))
        print(f"worst A/V offset: {worst * 1000:.1f} ms (limit {SYNC_LIMIT_S * 1000:.0f} ms)")
        if worst > SYNC_LIMIT_S:
            errors.append(f"audio is {worst * 1000:.0f} ms from video, limit {SYNC_LIMIT_S * 1000:.0f} ms")

    for e in errors:
        print("FAIL:", e)
    if not errors:
        print(f"ok: {a.movie} passes the frame-marker and tone known-answer checks")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
