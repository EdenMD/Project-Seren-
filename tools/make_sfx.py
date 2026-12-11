#!/usr/bin/env python3
"""Synthesises the game's UI / radio / small gameplay sound effects as WAV files.
usage: make_sfx.py <output-dir>      (pure numpy/scipy, no samples used - everything is generated)"""
import os
import sys
import wave
import numpy as np
from scipy import signal

SR = 44100
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(7)


def t(d):
    return np.linspace(0, d, int(SR * d), endpoint=False)


def env(n, attack=0.004, decay=6.0):
    x = np.arange(n) / SR
    e = np.exp(-decay * x)
    a = int(attack * SR)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return e


def tone(freq, d, decay=6.0, harmonics=((1, 1.0), (2, 0.35), (3, 0.15)), attack=0.004):
    x = t(d)
    f = freq if np.isscalar(freq) else freq
    ph = 2 * np.pi * np.cumsum(f * np.ones_like(x)) / SR if np.isscalar(freq) else 2 * np.pi * np.cumsum(freq) / SR
    y = sum(a * np.sin(h * ph) for h, a in harmonics)
    return y * env(len(x), attack, decay)


def sweep(f0, f1, d, decay=5.0, harmonics=((1, 1.0), (2, 0.25))):
    x = t(d)
    f = f0 * (f1 / f0) ** (x / d)
    return tone(f, d, decay, harmonics)


def noise(d, lo=None, hi=None, decay=8.0):
    n = rng.standard_normal(int(SR * d))
    if lo or hi:
        if lo and hi:
            b, a = signal.butter(2, [lo / (SR / 2), hi / (SR / 2)], "band")
        elif hi:
            b, a = signal.butter(2, hi / (SR / 2), "low")
        else:
            b, a = signal.butter(2, lo / (SR / 2), "high")
        n = signal.lfilter(b, a, n)
    return n * env(len(n), 0.002, decay)


def pad(y, d):
    z = np.zeros(int(SR * d))
    z[: len(y)] = y[: len(z)]
    return z


def mix(*parts):
    n = max(len(p) for p in parts)
    z = np.zeros(n)
    for p in parts:
        z[: len(p)] += p
    return z


def delay(y, secs, gain):
    z = np.zeros(len(y) + int(SR * secs))
    z[: len(y)] += y
    z[int(SR * secs):] += y * gain
    return z


def reverb(y, amount=0.25):
    out_ = y.copy()
    for d, g in ((0.029, 0.45), (0.047, 0.35), (0.071, 0.25), (0.103, 0.18)):
        out_ = delay(out_, d, g * amount * 2)
    return out_


def save(name, y, peak=0.8):
    y = np.asarray(y, dtype=np.float64)
    fade = int(0.004 * SR)
    y[-fade:] *= np.linspace(1, 0, fade)
    y = y / (np.max(np.abs(y)) + 1e-9) * peak
    data = (y * 32767).astype("<i2")
    with wave.open(os.path.join(out, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("%-14s %.2fs %5.1f KB" % (name, len(y) / SR, len(data) * 2 / 1024))


# --- UI -------------------------------------------------------------------
save("ui_click", mix(tone(1900, 0.06, 55, ((1, 1), (2, 0.2))), noise(0.02, 3000, None, 150) * 0.15), 0.55)
save("ui_confirm", reverb(mix(tone(660, 0.22, 9), pad(tone(990, 0.28, 8), 0.28) * 0.0 + np.concatenate([np.zeros(int(SR * 0.07)), tone(990, 0.25, 8)])[: int(SR * 0.28)] * 0.9), 0.15), 0.7)
save("ui_back", reverb(mix(tone(520, 0.18, 12), np.concatenate([np.zeros(int(SR * 0.06)), tone(390, 0.2, 10)])[: int(SR * 0.2)] * 0.9), 0.12), 0.6)
save("ui_error", mix(tone(150, 0.28, 7, ((1, 1), (3, 0.5), (5, 0.25))), tone(158, 0.28, 7, ((1, 1), (3, 0.5)))) , 0.6)
save("toast_save", reverb(mix(tone(880, 0.5, 5, ((1, 1), (2, 0.3), (3.01, 0.12))), np.concatenate([np.zeros(int(SR * 0.09)), tone(1320, 0.5, 5, ((1, 1), (2, 0.25)))])[: int(SR * 0.5)] * 0.8,
                              np.concatenate([np.zeros(int(SR * 0.18)), tone(1760, 0.5, 6, ((1, 1), (2, 0.2)))])[: int(SR * 0.5)] * 0.6), 0.35), 0.7)
save("objective", reverb(mix(tone(523, 0.3, 7), np.concatenate([np.zeros(int(SR * 0.1)), tone(784, 0.35, 6)])[: int(SR * 0.35)] * 0.9, np.concatenate([np.zeros(int(SR * 0.2)), tone(1047, 0.4, 5)])[: int(SR * 0.4)] * 0.8), 0.3), 0.7)

# --- transitions / splash ---------------------------------------------------
w = noise(0.55, 400, 6000, 5.0)
w *= np.sin(np.linspace(0, np.pi, len(w))) ** 1.5
save("whoosh", reverb(w, 0.15), 0.5)
boom = sweep(95, 38, 0.9, 4.0, ((1, 1), (2, 0.3)))
shimmer = sum(tone(f, 1.6, 2.2, ((1, 1),)) * 0.18 for f in (880, 1320, 1760, 2640)) * np.linspace(0, 1, int(SR * 1.6)) ** 0.5
swell = noise(1.0, 800, 8000, 1.5) * np.linspace(0, 1, int(SR * 1.0)) ** 2 * 0.25
save("splash_hit", reverb(mix(boom * 1.0, pad(shimmer, 1.6), swell), 0.5), 0.8)

# --- radio -------------------------------------------------------------------
beep = mix(tone(1450, 0.07, 30, ((1, 1),)), np.concatenate([np.zeros(int(SR * 0.1)), tone(1850, 0.09, 25, ((1, 1),))])[: int(SR * 0.19)])
stat = noise(0.22, 1200, 6500, 6) * 0.5
save("radio_beep", mix(beep, stat * 0.6), 0.55)
crack = noise(0.5, 900, 7000, 4.5) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 37 * t(0.5))))
save("radio_static", crack, 0.45)

# --- gameplay ----------------------------------------------------------------
shoot = mix(sweep(1800, 180, 0.22, 14, ((1, 1), (2, 0.5), (3, 0.25))), noise(0.12, 1500, 9000, 28) * 0.7, tone(70, 0.18, 22, ((1, 1),)) * 0.8)
save("shoot", reverb(shoot, 0.12), 0.85)
save("jump", mix(sweep(260, 520, 0.16, 11, ((1, 1), (2, 0.3))), noise(0.1, 500, 2500, 25) * 0.15), 0.5)
