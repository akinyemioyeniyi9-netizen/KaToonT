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


# ------------------------------------------------------------------- voice --
# Kato's "hi!" greeting: a small formant (source-filter) voice synthesiser,
# written here so the sound is original, offline and licence-clean. A
# Rosenberg glottal pulse train with vibrato, a little jitter and breath noise
# goes through five cascaded resonators whose frequencies glide between vowel
# targets; an unvoiced /h/ is breath noise through the same resonators. Kato's
# vowels sit about 30% above a child's, which reads as a small cartoon voice.

# Vowel formant targets in Hz (F1..F5), already scaled for Kato.
VOWEL = {
    "a": (1000, 1650, 3300, 4300, 5200),   # open start of "hi"
    "e": (640, 2450, 3400, 4400, 5300),    # "hey"
    "i": (420, 2900, 3750, 4600, 5500),    # end of "hi", the y of "hiya"
    "u": (900, 1750, 3200, 4300, 5200),    # the a of "hiya", a little rounder
}
BANDWIDTH = (90, 110, 170, 250, 320)


def keyed(keys, t: float) -> float:
    """Smooth (cosine-eased) interpolation through (time, value) keys."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            u = (t - t0) / (t1 - t0)
            return v0 + (v1 - v0) * (0.5 - 0.5 * math.cos(math.pi * u))
    return keys[-1][1]


def keyed_vowel(keys, t: float):
    """Formants gliding between vowel targets: keys are (time, vowel)."""
    if t <= keys[0][0]:
        return VOWEL[keys[0][1]]
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            u = (t - t0) / (t1 - t0)
            u = 0.5 - 0.5 * math.cos(math.pi * u)
            return tuple(x + (y - x) * u for x, y in zip(VOWEL[a], VOWEL[b]))
    return VOWEL[keys[-1][1]]


def _glottal(phase: float, open_q: float = 0.42, close_q: float = 0.22) -> float:
    """Rosenberg glottal flow over one period (phase 0..1)."""
    if phase < open_q:
        return 0.5 - 0.5 * math.cos(math.pi * phase / open_q)
    if phase < open_q + close_q:
        return math.cos(0.5 * math.pi * (phase - open_q) / close_q)
    return 0.0


def voice(seconds: float, rng: random.Random, *, pitch, vowels, voicing, breath, vibrato=(5.5, 0.012),
          formant_shift: float = 1.0, warmth_hz: float = 2800.0):
    """pitch, voicing and breath are (time, value) keys; vowels are (time, vowel)."""
    n = _len(seconds)
    out = []
    phase, flow_prev, jitter = 0.0, 0.0, 0.0
    y1 = [0.0] * 5
    y2 = [0.0] * 5
    coef = None
    lp, tilt = 0.0, 0.0
    tilt_a = 1 - math.exp(-2 * math.pi * warmth_hz / RATE)  # softens the buzz: warm, not reedy
    for i in range(n):
        t = i / RATE
        if i % 32 == 0:
            fs = keyed_vowel(vowels, t)
            coef = []
            for f, bw in zip(fs, BANDWIDTH):
                f *= formant_shift
                c = -math.exp(-2 * math.pi * bw / RATE)
                b = 2 * math.exp(-math.pi * bw / RATE) * math.cos(2 * math.pi * f / RATE)
                coef.append((1 - b - c, b, c))
        vib = 1 + vibrato[1] * math.sin(2 * math.pi * vibrato[0] * t) * min(1.0, t / 0.15)
        f0 = keyed(pitch, t) * vib * (1 + jitter)
        phase += f0 / RATE
        if phase >= 1.0:
            phase -= 1.0
            jitter = rng.uniform(-0.006, 0.006)  # tiny cycle-to-cycle wobble: alive, not robotic
        flow = _glottal(phase)
        dflow = (flow - flow_prev) * RATE / (f0 * 6.0)  # glottal flow derivative, level-normalised
        flow_prev = flow
        lp += 0.35 * (rng.uniform(-1, 1) - lp)  # breath noise, slightly darkened
        tilt += tilt_a * (dflow - tilt)
        x = keyed(voicing, t) * tilt + keyed(breath, t) * lp * (0.35 + 0.65 * flow)
        for k, (a, b, c) in enumerate(coef):
            y = a * x + b * y1[k] + c * y2[k]
            y2[k], y1[k] = y1[k], y
            x = y
        out.append(x)
    # Lip radiation: a gentle first difference adds presence.
    y = [out[0]] + [out[i] - 0.9 * out[i - 1] for i in range(1, n)]
    fade = _len(0.012)
    return [v * min(1.0, (n - 1 - i) / fade) for i, v in enumerate(y)]


def sparkle(rng: random.Random, start: float, notes=("A6", "D7", "F#7", "A7"), step=0.055, gain=1.0):
    """Soft glockenspiel twinkle: bell partials rising in D major, plus air."""
    freqs = {"A6": 1760.0, "D7": 2349.32, "F#7": 2959.96, "A7": 3520.0, "D8": 4698.64}
    bells = [tone(freqs[nm], 0.36, 0.002, 0.11, ((1, 1.0), (2.76, 0.18), (5.4, 0.05))) for nm in notes]
    air = noise(0.30, rng, 9000, 6000, 0.04, 0.10)
    parts = bells + [air]
    offsets = [start + i * step for i in range(len(bells))] + [start]
    gains = [gain * (0.9 - 0.12 * i) for i in range(len(bells))] + [gain * 0.25]
    return mix(*parts, gains=gains, offsets=offsets)


def hello_variants():
    """Three takes of Kato's greeting, for picking by ear in Settings."""
    out = {}
    # Bright: a quick, chirpy "Hi!" with an exclamation rise and fall.
    rng = random.Random(4101)
    hi = voice(0.48, rng,
               pitch=[(0, 380), (0.07, 400), (0.17, 500), (0.30, 470), (0.48, 340)],
               vowels=[(0, "a"), (0.12, "a"), (0.33, "i"), (0.48, "i")],
               voicing=[(0, 0), (0.045, 0), (0.08, 1.0), (0.34, 0.95), (0.48, 0)],
               breath=[(0, 0), (0.015, 0.55), (0.06, 0.5), (0.10, 0.07), (0.48, 0.05)])
    out["kato.hello.bright"] = mix(hi, sparkle(rng, 0.14), gains=[1.0, 0.10], length=_len(0.62))
    # Bouncy: a sing-song "Hi-ya!", second syllable up a step.
    rng = random.Random(4102)
    hiya = voice(0.60, rng,
                 pitch=[(0, 390), (0.07, 410), (0.16, 470), (0.25, 430), (0.31, 520), (0.40, 560), (0.60, 400)],
                 vowels=[(0, "a"), (0.10, "a"), (0.22, "i"), (0.29, "i"), (0.38, "u"), (0.60, "u")],
                 voicing=[(0, 0), (0.045, 0), (0.08, 1.0), (0.22, 0.9), (0.27, 0.65), (0.33, 1.0), (0.46, 0.9),
                          (0.60, 0)],
                 breath=[(0, 0), (0.015, 0.55), (0.06, 0.5), (0.10, 0.07), (0.60, 0.05)],
                 vibrato=(6.0, 0.015))
    out["kato.hello.bouncy"] = mix(hiya, sparkle(rng, 0.30, step=0.05), gains=[1.0, 0.10], length=_len(0.74))
    # Warm: a lower, softer "Hey!" with a gentle lift and more breath.
    rng = random.Random(4103)
    hey = voice(0.62, rng,
                pitch=[(0, 280), (0.08, 300), (0.20, 360), (0.38, 330), (0.62, 250)],
                vowels=[(0, "e"), (0.14, "e"), (0.42, "i"), (0.62, "i")],
                voicing=[(0, 0), (0.05, 0), (0.10, 1.0), (0.44, 0.9), (0.62, 0)],
                breath=[(0, 0), (0.02, 0.6), (0.07, 0.5), (0.12, 0.12), (0.62, 0.10)],
                vibrato=(5.0, 0.02), formant_shift=0.93, warmth_hz=2200.0)
    out["kato.hello.warm"] = mix(hey, sparkle(rng, 0.18, notes=("D7", "F#7", "A7"), step=0.07),
                                 gains=[1.0, 0.08], length=_len(0.74))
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
            "ui.nope": nope, "ui.undo": undo, "kato.giggle": giggle, **hello_variants()}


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
        print(f"{sid:18s} {len(y) / RATE * 1000:5.0f} ms  {loudness_lufs(y):6.1f} LUFS  {true_peak_dbtp(y):5.1f} dBTP")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
