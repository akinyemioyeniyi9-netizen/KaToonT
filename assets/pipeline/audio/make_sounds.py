#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Synthesises the PR-05 proof sounds from recipes (KAT-004 sound palette).

Standard library only, seeded, so the same script always writes the same
bytes. Every sound is in D major, mono 48 kHz 16-bit, normalised to about
-24 LUFS with true peaks at or below -1 dBTP (KAT-004 mix rules). These are
original proof sounds; the final palette is designed in PR-30 to the same
IDs, so the app never changes.

Usage: python3 make_sounds.py OUT_DIR      (normally app/assets/audio)
"""
from __future__ import annotations

import math
import random
import struct
import sys
import wave
from pathlib import Path

RATE = 48000
TARGET_LUFS = -24.0
CEILING_DBTP = -1.0

NOTE = {"F#3": 185.00, "A3": 220.00, "D4": 293.66, "A4": 440.00, "D5": 587.33, "F#5": 739.99,
        "A5": 880.00, "D6": 1174.66, "F#6": 1479.98, "A6": 1760.00, "D7": 2349.32}


# ---------------------------------------------------------------- loudness --

def _biquad(x, b, a):
    y, x1, x2, y1, y2 = [], 0.0, 0.0, 0.0, 0.0
    for s in x:
        out = b[0] * s + b[1] * x1 + b[2] * x2 - a[1] * y1 - a[2] * y2
        x2, x1, y2, y1 = x1, s, y1, out
        y.append(out)
    return y


def loudness_lufs(x) -> float:
    """ITU-R BS.1770 K-weighted loudness of a short mono clip at 48 kHz
    (no gating: our clips are shorter than one 400 ms block)."""
    stage1 = _biquad(x, (1.53512485958697, -2.69169618940638, 1.19839281085285),
                     (1.0, -1.69065929318241, 0.73248077421585))
    k = _biquad(stage1, (1.0, -2.0, 1.0), (1.0, -1.99004745483398, 0.99007225036621))
    ms = sum(v * v for v in k) / max(1, len(k))
    return -0.691 + 10 * math.log10(max(ms, 1e-12))


def true_peak_dbtp(x, factor: int = 4, taps: int = 12) -> float:
    """4x oversampled peak (windowed-sinc interpolation), as BS.1770 Annex 2."""
    peak = max((abs(v) for v in x), default=0.0)
    n = len(x)
    for i in range(n - 1):
        for p in range(1, factor):
            frac = p / factor
            acc = 0.0
            for k in range(-taps + 1, taps + 1):
                j = i + k
                if 0 <= j < n:
                    t = k - frac
                    sinc = math.sin(math.pi * t) / (math.pi * t)
                    win = 0.5 + 0.5 * math.cos(math.pi * t / taps)
                    acc += x[j] * sinc * win
            peak = max(peak, abs(acc))
    return 20 * math.log10(max(peak, 1e-12))


# ------------------------------------------------------------------ recipes --

def _len(seconds: float) -> int:
    return int(round(seconds * RATE))


def _env(i: int, n: int, attack: float, decay: float) -> float:
    t = i / RATE
    a = min(1.0, t / attack) if attack > 0 else 1.0
    tail = max(0.0, 1.0 - i / n)  # always reach silence at the end
    return a * math.exp(-t / decay) * min(1.0, tail * 12)


def tone(freq: float, seconds: float, attack=0.002, decay=0.08, harmonics=((1, 1.0),), bend=0.0):
    n = _len(seconds)
    out, phase = [], [0.0] * len(harmonics)
    for i in range(n):
        f = freq * (1 + bend * i / n)
        s = 0.0
        for h, (mult, amp) in enumerate(harmonics):
            phase[h] += 2 * math.pi * f * mult / RATE
            s += amp * math.sin(phase[h])
        out.append(s * _env(i, n, attack, decay))
    return out


def noise(seconds: float, rng: random.Random, cutoff_start: float, cutoff_end: float, attack=0.01, decay=0.1,
          reverse=False):
    n = _len(seconds)
    out, lp, bp = [], 0.0, 0.0
    for i in range(n):
        c = cutoff_start + (cutoff_end - cutoff_start) * i / n
        alpha = 1 - math.exp(-2 * math.pi * c / RATE)
        lp += alpha * (rng.uniform(-1, 1) - lp)
        bp += alpha * (lp - bp)
        e = _env(n - 1 - i if reverse else i, n, attack, decay)
        out.append((lp - bp) * e * 3.0)
    return out


def mix(*parts, gains=None, offsets=None, length=None):
    gains = gains or [1.0] * len(parts)
    offsets = offsets or [0.0] * len(parts)
    n = length or max(_len(o) + len(p) for p, o in zip(parts, offsets))
    out = [0.0] * n
    for p, g, o in zip(parts, gains, offsets):
        start = _len(o)
        for i, v in enumerate(p):
            if start + i < n:
                out[start + i] += v * g
    return out


def recipes():
    rng = random.Random(2026)
    # ui.tap: soft wooden tick on A5 (pitch varies at runtime to F#5 or B5).
    tap = mix(tone(NOTE["A5"], 0.07, 0.001, 0.018, ((1, 1.0), (2.76, 0.35), (5.4, 0.12))),
              noise(0.012, rng, 5000, 2000, 0.0005, 0.003), gains=[1.0, 0.35], length=_len(0.07))
    # ui.pickup: airy upward whoosh.
    pickup = mix(noise(0.18, rng, 700, 4200, 0.06, 0.09),
                 tone(NOTE["D5"], 0.18, 0.05, 0.08, ((1, 1.0),), bend=0.5), gains=[0.9, 0.12])
    # ui.land: rubbery thud on D, with a soft contact click.
    land = mix(tone(NOTE["D4"] / 2, 0.22, 0.002, 0.06, ((1, 1.0), (2, 0.25)), bend=-0.45),
               tone(NOTE["D4"], 0.12, 0.001, 0.03, ((1, 0.5),)),
               noise(0.02, rng, 2500, 800, 0.0005, 0.006), gains=[1.0, 0.35, 0.25], length=_len(0.22))
    # ui.snap: bright click plus a high chime (A6 over D7).
    snap = mix(noise(0.008, rng, 9000, 6000, 0.0003, 0.002),
               tone(NOTE["A6"], 0.25, 0.001, 0.07, ((1, 1.0), (2, 0.15))),
               tone(NOTE["D7"], 0.2, 0.001, 0.05), gains=[0.6, 0.5, 0.35], offsets=[0, 0.004, 0.02],
               length=_len(0.25))
    # ui.nope: low soft "hm-mm" (A3 then F#3), never a buzzer.
    hm = ((1, 1.0), (2, 0.18), (3, 0.05))
    nope = mix(tone(NOTE["A3"], 0.16, 0.02, 0.12, hm), tone(NOTE["F#3"], 0.19, 0.02, 0.12, hm),
               offsets=[0, 0.16], length=_len(0.35))
    # ui.undo: reversed swish.
    undo = noise(0.14, rng, 3500, 900, 0.0, 0.05, reverse=True)
    # kato.giggle: four quick rising pips, D6 F#6 A6 D7, with a little lift.
    pips = [tone(NOTE[n], 0.06, 0.002, 0.03, ((1, 1.0), (3, 0.12)), bend=0.04) for n in ("D6", "F#6", "A6", "D7")]
    giggle = mix(*pips, offsets=[0.0, 0.08, 0.16, 0.24], length=_len(0.32))
    return {"ui.tap": tap, "ui.pickup": pickup, "ui.land": land, "ui.snap": snap,
            "ui.nope": nope, "ui.undo": undo, "kato.giggle": giggle}


def normalise(x):
    gain = 10 ** ((TARGET_LUFS - loudness_lufs(x)) / 20)
    y = [v * gain for v in x]
    tp = true_peak_dbtp(y)
    if tp > CEILING_DBTP - 0.1:
        y = [v * 10 ** ((CEILING_DBTP - 0.1 - tp) / 20) for v in y]
    return y


def write_wav(path: Path, x) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", max(-32767, min(32767, int(round(v * 32767))))) for v in x))


def file_name(sound_id: str) -> str:
    return sound_id.replace(".", "_") + ".wav"


def main(argv) -> int:
    out = Path(argv[0]) if argv else Path("app/assets/audio")
    for sid, x in recipes().items():
        y = normalise(x)
        write_wav(out / file_name(sid), y)
        print(f"{sid:12s} {len(y) / RATE * 1000:5.0f} ms  {loudness_lufs(y):6.1f} LUFS  {true_peak_dbtp(y):5.1f} dBTP")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
