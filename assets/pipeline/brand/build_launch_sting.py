"""Synthesise the KaToonT launch sting (sound for the animated launch identity).

Pure numpy synthesis, no samples, so KaToonT owns every sound outright.
The cues follow the launch animation in build_logo_3d.py (30 fps):
  0.00-0.47 s  soft whoosh as the tile spins in
  0.47 s       rounded "land" thump when the tile settles
  0.67 s       bubbly pop as the play triangle appears
  0.93 s       gold shimmer as the spark flares
  1.07-1.67 s  seven bright marimba plucks, one per letter (rising pentatonic)
  1.90 s       warm major-add9 bloom under the tagline, fading by 3.4 s
Peak level is -3 dBFS; the app plays it at the UI sound level (KAT-004).

Usage: python build_launch_sting.py --out <dir>   (writes .wav and .ogg; ogg needs ffmpeg)
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import wave

import numpy as np

SR = 48000
DUR = 3.6
FPS = 30


def env(t, a, d):
    """Attack-exponential-decay envelope starting at t=0."""
    e = np.where(t < 0, 0.0, np.minimum(1.0, np.maximum(t, 0) / max(a, 1e-4)))
    return e * np.exp(-np.maximum(t - a, 0) / d) * (t >= 0)


def tone(t, f, a, d, partials=((1, 1.0),), detune=0.0):
    out = np.zeros_like(t)
    for k, g in partials:
        out += g * np.sin(2 * np.pi * f * k * (1 + detune) * t)
    return out * env(t, a, d)


def build():
    rng = np.random.default_rng(20261207)  # fixed seed: the sting is reproducible
    n = int(SR * DUR)
    t = np.arange(n) / SR
    L = np.zeros(n)
    R = np.zeros(n)

    def add(sig, start, pan=0.0, gain=1.0):
        s = int(start * SR)
        seg = sig[: n - s] * gain
        L[s:] += seg * np.sqrt(0.5 * (1 - pan))
        R[s:] += seg * np.sqrt(0.5 * (1 + pan))

    # whoosh: band-passed noise sweeping up (simple one-pole filters)
    m = int(0.55 * SR)
    noise = rng.standard_normal(m)
    tt = np.arange(m) / SR
    cutoff = 300 + 3500 * (tt / tt[-1]) ** 2
    y = np.zeros(m)
    acc = 0.0
    for i in range(m):
        k = 1 - np.exp(-2 * np.pi * cutoff[i] / SR)
        acc += k * (noise[i] - acc)
        y[i] = acc
    y = y - np.convolve(y, np.ones(32) / 32, mode="same")  # high-pass a little
    y *= np.sin(np.pi * np.clip(tt / 0.55, 0, 1)) ** 2
    add(np.concatenate([y, np.zeros(n)]), 0.0, pan=-0.3, gain=0.5)

    # land thump: pitch-dropping sine + soft click
    tl = t.copy()
    f = 140 * np.exp(-tl * 18) + 70
    thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(tl, 0.004, 0.16)
    click = rng.standard_normal(n) * env(tl, 0.0005, 0.006) * 0.25
    add(thump + click, 14 / FPS, gain=0.9)

    # play pop: quick upward chirp
    fp = 420 + 900 * (1 - np.exp(-t * 40))
    pop = np.sin(2 * np.pi * np.cumsum(fp) / SR) * env(t, 0.002, 0.07)
    add(pop, 20 / FPS, pan=0.1, gain=0.55)

    # spark shimmer: inharmonic bell partials + sparkle grains
    bell = tone(t, 1567.98, 0.003, 0.55, ((1, 1.0), (2.76, 0.45), (5.4, 0.25), (8.93, 0.12)))
    add(bell, 28 / FPS, pan=0.45, gain=0.28)
    for i in range(9):
        fr = 2600 + 2200 * rng.random()
        add(tone(t, fr, 0.001, 0.05), 28 / FPS + 0.025 * i + 0.01 * rng.random(), pan=0.2 + 0.6 * rng.random(), gain=0.07)

    # letter plucks: marimba-like, C major pentatonic rising
    notes = [523.25, 587.33, 659.25, 783.99, 880.00, 1046.50, 1174.66]
    for i, fr in enumerate(notes):
        start = (24 + i * 3 + 8) / FPS
        pl = tone(t, fr, 0.002, 0.18, ((1, 1.0), (4.0, 0.18), (9.2, 0.05)))
        add(pl, start, pan=-0.6 + 1.2 * i / 6, gain=0.32)

    # tagline bloom: soft detuned pad chord, C E G D (add9)
    chord = [261.63, 329.63, 392.0, 587.33]
    tb = t
    pad = np.zeros(n)
    for fr in chord:
        for dt in (-0.003, 0.003):
            pad += np.sin(2 * np.pi * fr * (1 + dt) * tb) + 0.3 * np.sin(2 * np.pi * 2 * fr * (1 + dt) * tb)
    pad *= np.clip(tb / 0.25, 0, 1) * np.exp(-np.maximum(tb - 0.25, 0) / 0.6)
    add(pad / 10, 57 / FPS, gain=0.8)

    st = np.stack([L, R], axis=1)
    # gentle tail fade and normalise to -3 dBFS
    fade = int(0.15 * SR)
    st[-fade:] *= np.linspace(1, 0, fade)[:, None]
    st *= 10 ** (-3 / 20) / np.max(np.abs(st))
    return st


def write(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    st = build()
    wav = os.path.join(out_dir, "KaToonT_Launch_Sting.wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((st * 32767).astype("<i2").tobytes())
    outs = [wav]
    if shutil.which("ffmpeg"):
        ogg = wav[:-4] + ".ogg"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6", ogg], check=True)
        outs.append(ogg)
    return outs


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    print("\n".join(write(ap.parse_args().out)))
