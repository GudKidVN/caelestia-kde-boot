#!/usr/bin/env python3
"""Synthesize the boot sound, timed to the animation (all times in seconds from the start of the splash).
Outputs: sound/boot-full.wav  (whole sequence, for previews/videos)
         sound/boot-chime.wav (short ~2.8 s chime used for the real boot, see install-sound.sh)
Requires numpy + scipy."""
import os, wave
import numpy as np
from scipy.signal import fftconvolve

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 44100
LEN = 7.6
N = int(SR * LEN)
rng = np.random.default_rng(7)
L = np.zeros(N); R = np.zeros(N)

def tvec(d): return np.arange(int(d * SR)) / SR

def add(sig, t0, pan=0.0, gain=1.0):
    i = int(t0 * SR); n = min(len(sig), N - i)
    if n <= 0: return
    gl = gain * np.sqrt(0.5 * (1 - pan)); gr = gain * np.sqrt(0.5 * (1 + pan))
    L[i:i + n] += sig[:n] * gl; R[i:i + n] += sig[:n] * gr

def bell(freq, dur, tau, partials=((1, 1.0), (2.0, 0.28), (3.01, 0.12), (4.2, 0.05))):
    t = tvec(dur)
    s = sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-t / (tau / (1 + 0.6 * (m - 1)))) for m, a in partials)
    env = np.minimum(t / 0.004, 1.0)
    return s * env

def pad(freqs, dur, attack, release):
    t = tvec(dur)
    s = sum(np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2 * t) for f in freqs) / len(freqs)
    env = np.minimum(t / attack, 1.0) * np.minimum((dur - t) / release, 1.0)
    return s * env

def swoosh(dur, f0, f1, q, peak, curve=1.0):
    """Band-passed noise whose centre frequency glides f0 -> f1 (state-variable filter)."""
    n = int(dur * SR); x = rng.standard_normal(n)
    u = np.linspace(0, 1, n) ** curve
    fc = f0 * (f1 / f0) ** u
    f = 2 * np.sin(np.pi * np.minimum(fc, SR / 6) / SR); damp = 1.0 / q
    low = band = 0.0; y = np.empty(n)
    for i in range(n):
        low += f[i] * band
        high = x[i] - low - damp * band
        band += f[i] * high
        y[i] = band
    y /= np.max(np.abs(y)) + 1e-9
    tt = np.linspace(0, 1, n)
    env = np.sin(np.pi * np.minimum(tt / peak, 1.0) / 2) ** 2 * np.where(tt < peak, 1.0, np.cos(np.pi / 2 * (tt - peak) / (1 - peak)) ** 2)
    return y * env

def glide(dur, f0, f1, shape=1.0):
    t = tvec(dur); u = (t / dur) ** shape
    ph = 2 * np.pi * np.cumsum(f0 * (f1 / f0) ** u) / SR
    env = np.sin(np.pi * t / dur) ** 2
    return np.sin(ph) * env

A3, E4, B4, CS5 = 220.0, 329.63, 493.88, 554.37

# 1) text fades in: soft pad
add(pad([A3, E4, B4, CS5], 2.4, 0.9, 0.9), 0.0, 0.0, 0.05)
# 2) letters collapse: inhale-like descending swoosh
add(swoosh(0.8, 3600, 500, 2.5, 0.55), 1.7, -0.2, 0.20)
# 3) logo spin-in: fast whoosh that settles, plus a rising glide
add(swoosh(1.8, 3200, 420, 2.0, 0.08, curve=0.6), 2.05, 0.1, 0.26)
add(glide(0.95, 330, 1320, 1.0), 2.1, 0.0, 0.05)
# 4) three stars pop (ascending A major)
for t0, f, pan in [(3.10, 880.0, -0.45), (3.25, 1108.73, 0.45), (3.40, 1318.51, 0.0)]:
    add(bell(f, 1.6, 0.55), t0, pan, 0.15)
# 5) KDE badge pop: pitch-drop "bloop" + warm chord
t = tvec(0.3); pop = np.sin(2 * np.pi * np.cumsum(280 + 320 * np.exp(-t / 0.035)) / SR) * np.exp(-t / 0.09)
add(pop, 3.9, 0.0, 0.07)
for f, g in [(440.0, 0.06), (659.25, 0.05), (880.0, 0.045), (1108.73, 0.03)]:
    add(bell(f, 2.2, 0.95), 3.9, 0.0, g)
# 6) hold: gentle pad under the chord
add(pad([A3, E4, B4], 1.9, 0.3, 0.7), 3.9, 0.0, 0.035)
# 7) shrink and vanish: descending swoosh + falling glide + tiny sparkle at the end
add(swoosh(1.3, 3000, 280, 2.2, 0.35), 5.5, 0.0, 0.20)
add(glide(1.2, 1100, 180, 1.0), 5.55, 0.0, 0.06)
add(bell(1318.51, 1.0, 0.28), 6.72, 0.0, 0.05)
add(bell(1760.0, 1.0, 0.22), 6.80, 0.15, 0.03)

# reverb (synthetic stereo room) + mix
def ir(seed):
    r = np.random.default_rng(seed); t = tvec(1.5)
    x = r.standard_normal(len(t)) * np.exp(-t / 0.35)
    k = np.ones(6) / 6; x = np.convolve(x, k, mode="same")
    return x / np.sqrt(np.sum(x ** 2))
wetL = fftconvolve(L, ir(1))[:N]; wetR = fftconvolve(R, ir(2))[:N]
outL = L + 0.30 * wetL; outR = R + 0.30 * wetR
fade = np.minimum((LEN - np.arange(N) / SR) / 0.6, 1.0)
outL *= fade; outR *= fade
peak = max(np.max(np.abs(outL)), np.max(np.abs(outR)))
outL *= 0.70 / peak; outR *= 0.70 / peak
stereo = np.stack([outL, outR], axis=1)

def save(path, data):
    pcm = (np.clip(data, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())

ROOT = os.path.dirname(HERE)
os.makedirs(os.path.join(ROOT, "sound"), exist_ok=True)
save(os.path.join(ROOT, "sound", "boot-full.wav"), stereo)
a, b = int(3.0 * SR), int(5.8 * SR)
chime = stereo[a:b].copy()
fi, fo = int(0.015 * SR), int(0.5 * SR)
chime[:fi] *= np.linspace(0, 1, fi)[:, None]; chime[-fo:] *= np.linspace(1, 0, fo)[:, None]
save(os.path.join(ROOT, "sound", "boot-chime.wav"), chime)
print("ok", stereo.shape, "peak", np.max(np.abs(stereo)))
