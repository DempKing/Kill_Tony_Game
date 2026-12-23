#!/usr/bin/env python3
"""Synthesizes every sound in the game (original, no recordings or samples).

Usage: python3 tools/make_sounds.py    -> assets/audio/*.ogg (needs numpy, scipy, ffmpeg)
"""
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter, sosfilt

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


def t_(d):
    return np.arange(int(d * SR)) / SR


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, min(hi, SR * 0.49)], "band", fs=SR, output="sos"), x)


def lp(x, hi, order=2):
    return sosfilt(butter(order, hi, "low", fs=SR, output="sos"), x)


def hp(x, lo, order=2):
    return sosfilt(butter(order, lo, "high", fs=SR, output="sos"), x)


def mix(buf, x, at, gain=1.0):
    i = max(0, int(at * SR))
    n = min(len(x), len(buf) - i)
    if n > 0:
        buf[i:i + n] += x[:n] * gain


def room(x, wet=0.25, size=1.0):
    """Cheap reverb: decaying noise convolution."""
    n = int(0.55 * size * SR)
    ir = rng.standard_normal(n) * np.exp(-np.linspace(0, 7, n))
    ir = lp(ir, 4200)
    ir /= np.sqrt((ir ** 2).sum())
    w = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(ir, len(x) + n))[:len(x) + n]
    out = np.zeros(len(x) + n)
    out[:len(x)] = x * (1 - wet)
    return out + w * wet


def voice(f0, dur, vowel=(730, 1090, 2440), breath=0.35):
    """A pitched voice: pulse train through three formants plus breath."""
    f0 = np.asarray(f0, dtype=float) if np.ndim(f0) else np.full(int(dur * SR), float(f0))
    ph = np.cumsum(f0) / SR
    src = 2 * (ph % 1.0) - 1
    src = lp(src, 3800) + rng.standard_normal(len(src)) * breath
    y = np.zeros(len(src))
    for f, w, g in zip(vowel, (110, 140, 220), (1.0, 0.6, 0.25)):
        y += bp(src, f - w, f + w, 1) * g
    return y


def ha_laugh(base, n, rate, vowel):
    """One person laughing: a run of short, falling 'ha's."""
    out = np.zeros(int((n / rate + 0.5) * SR))
    for k in range(n):
        d = 0.6 / rate
        m = int(d * SR)
        p = base * (1.18 - 0.035 * k) * np.linspace(1.12, 0.86, m)
        v = voice(p, d + 1e-6, vowel, 0.55)[:m]
        env = np.sin(np.linspace(0, np.pi, len(v))) ** 0.7
        mix(out, v * env, k / rate + rng.uniform(-0.012, 0.012), np.exp(-k * 0.13) * rng.uniform(0.8, 1.1))
    return out


VOWELS = [(730, 1090, 2440), (660, 1200, 2500), (570, 900, 2410), (850, 1300, 2800)]


def crowd_laugh(dur, people, tail, claps=0):
    buf = np.zeros(int(dur * SR))
    for i in range(people):
        base = rng.choice([rng.uniform(105, 170), rng.uniform(190, 330)])
        start = abs(rng.normal(0.0, 0.16)) + (rng.uniform(0, dur * 0.35) if i % 4 == 0 else 0)
        x = ha_laugh(base, int(rng.integers(4, 11)), rng.uniform(4.2, 6.2), VOWELS[rng.integers(4)])
        mix(buf, x, start, rng.uniform(0.25, 1.0))
    if claps:
        mix(buf, applause(dur - 0.3, claps), 0.35, 0.9 * np.abs(buf).max())
    t = t_(dur)
    buf *= np.minimum(1, t * 14) * np.clip((dur - t) / tail, 0, 1) ** 1.3
    return room(buf, 0.32)


def applause(dur, people):
    buf = np.zeros(int(dur * SR))
    for _ in range(people):
        rate = rng.uniform(3.2, 5.5)
        at = rng.uniform(0, 0.4)
        tone = rng.uniform(900, 2300)
        g = rng.uniform(0.3, 1.0)
        stop = rng.uniform(dur * 0.6, dur)
        while at < stop:
            n = int(0.028 * SR)
            c = bp(rng.standard_normal(n), tone * 0.6, tone * 1.6, 1) * np.exp(-np.linspace(0, 6, n))
            mix(buf, c, at, g * rng.uniform(0.7, 1.0))
            at += 1 / rate * rng.uniform(0.85, 1.15)
    t = t_(dur)
    return buf / np.abs(buf).max() * np.clip((dur - t) / (dur * 0.35), 0, 1)


def pluck(f, d, bright=0.5):
    """Karplus-Strong string (bass and guitar)."""
    n = max(2, int(SR / f))
    a = np.zeros(int(d * SR))
    a[:n] = lp(rng.uniform(-1, 1, n), 1200 + 5000 * bright)
    b = np.zeros(n + 2)
    b[0] = 1.0
    b[n] = b[n + 1] = -0.4975
    return lfilter([1.0], b, a)


def kick():
    t = t_(0.26)
    return np.sin(2 * np.pi * (48 * t + 9 * (1 - np.exp(-t * 32)))) * np.exp(-t * 13)


def snare():
    t = t_(0.2)
    return hp(rng.standard_normal(len(t)), 1300) * np.exp(-t * 24) * 0.55 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 28) * 0.6


def hat(d=0.05):
    t = t_(d)
    return hp(rng.standard_normal(len(t)), 7000) * np.exp(-t * 4.5 / d) * 0.3


def crash():
    t = t_(1.5)
    return hp(rng.standard_normal(len(t)), 3500) * np.exp(-t * 3.2) * 0.45


def brass(freqs, d):
    t = t_(d)
    x = np.zeros(len(t))
    for f in freqs:
        vib = f * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * t))
        x += 2 * ((np.cumsum(vib) / SR) % 1.0) - 1
    env = np.minimum(1, t * 40) * np.minimum(1, (d - t) * 14)
    return lp(x, 2400) * env / len(freqs)


def organ(freqs, d):
    t = t_(d)
    x = sum(np.sin(2 * np.pi * f * m * t) * g for f in freqs for m, g in ((1, 1), (2, .5), (3, .25), (4, .12)))
    return x * np.minimum(1, t * 60) * np.minimum(1, (d - t) * 30) * (1 + 0.12 * np.sin(2 * np.pi * 6 * t)) / len(freqs)


def note(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def band_loop():
    bpm = 104
    beat = 60 / bpm
    bars = 8
    total = bars * 4 * beat
    buf = np.zeros(int(total * SR))
    roots = [40, 40, 45, 40, 47, 45, 40, 47]   # E blues
    for b in range(bars):
        for q in range(4):
            at = (b * 4 + q) * beat
            if q in (0, 2):
                mix(buf, kick(), at, 0.9)
            else:
                mix(buf, snare(), at, 0.55)
            if q == 2:
                mix(buf, kick(), at + beat * 0.5, 0.6)
            mix(buf, hat(), at, 0.8)
            mix(buf, hat(0.09), at + beat * 0.62, 0.55)
        walk = [0, 0, 7, 10, 12, 10, 7, 5] if b % 2 == 0 else [0, 3, 4, 7, 9, 10, 7, 4]
        for k, st in enumerate(walk):
            mix(buf, lp(pluck(note(roots[b] + st - 12), beat * 0.52, 0.35), 900), (b * 4 + k * 0.5 + (0.12 if k % 2 else 0)) * beat, 1.1)
        r = roots[b] + 12
        for at in (1.62, 3.0):
            mix(buf, organ([note(r + 4), note(r + 7), note(r + 10)], beat * 0.38), (b * 4 + at) * beat, 0.16)
    return buf


def sting(long=False):
    buf = np.zeros(int((2.6 if long else 1.7) * SR))
    hits = [(0.0, 64), (0.16, 64), (0.32, 67), (0.62, 71)] if not long else [(0.0, 71), (0.18, 69), (0.36, 67), (0.54, 66), (0.8, 64)]
    for i, (at, n) in enumerate(hits):
        last = i == len(hits) - 1
        d = 0.8 if last else 0.13
        mix(buf, brass([note(n), note(n - 5), note(n - 9), note(n - 24)], d), at, 0.7)
        mix(buf, kick(), at, 0.8)
        mix(buf, snare(), at, 0.35)
        if last:
            mix(buf, crash(), at, 0.8)
    return room(buf, 0.18)


def rimshot():
    buf = np.zeros(int(1.1 * SR))
    mix(buf, snare(), 0.0, 0.9)
    mix(buf, snare(), 0.13, 0.9)
    mix(buf, kick(), 0.3, 1.0)
    mix(buf, crash(), 0.3, 0.8)
    return room(buf, 0.15)


def kitten():
    d = 0.62
    n = int(d * SR)
    x = np.linspace(0, 1, n)
    f = 620 + 420 * np.sin(np.pi * x ** 0.6)
    a = voice(f, d + 1e-6, (900, 1900, 3200), 0.12)[:n]
    b = voice(f, d + 1e-6, (520, 1200, 2700), 0.12)[:n]
    y = (a * (1 - x) + b * x) * np.sin(np.pi * x) ** 0.6
    out = np.zeros(int(1.5 * SR))
    mix(out, y, 0.0)
    mix(out, y[:int(n * 0.8)] * 0.7, 0.78)
    return room(out, 0.2)


def bear():
    d = 1.9
    n = int(d * SR)
    x = np.linspace(0, 1, n)
    f = 74 * (1 + 0.35 * np.sin(np.pi * x)) * (1 + 0.09 * lp(rng.standard_normal(n), 28) * 6)
    y = voice(f, d + 1e-6, (380, 760, 1500), 1.3)[:n]
    y *= 1 + 0.7 * np.sin(2 * np.pi * 27 * t_(d)[:n])
    y = np.tanh(y / np.abs(y).max() * 3.5) * np.sin(np.pi * x ** 0.7) ** 0.6
    return room(y, 0.25)


def groan():
    buf = np.zeros(int(1.5 * SR))
    for _ in range(16):
        d = rng.uniform(0.7, 1.1)
        n = int(d * SR)
        x = np.linspace(0, 1, n)
        base = rng.choice([rng.uniform(95, 150), rng.uniform(170, 240)])
        v = voice(base * (1.1 - 0.25 * x), d + 1e-6, (450, 850, 2300), 0.25)[:n]
        mix(buf, v * np.sin(np.pi * x) ** 0.8, rng.uniform(0, 0.25), rng.uniform(0.4, 1))
    return room(buf, 0.3)


def murmur(d, people, loop=True):
    n = int(d * SR)
    buf = np.zeros(n * 2)
    for _ in range(people):
        at = rng.uniform(0, d)
        base = rng.choice([rng.uniform(95, 140), rng.uniform(180, 230)])
        while at < d + 1.0:
            k = rng.uniform(0.09, 0.22)
            m = int(k * SR)
            v = voice(base * rng.uniform(0.9, 1.15), k + 1e-6, VOWELS[rng.integers(4)], 0.3)[:m]
            mix(buf, v * np.hanning(len(v)), at, rng.uniform(0.2, 0.8))
            at += k + (rng.uniform(0.5, 1.6) if rng.random() < 0.18 else rng.uniform(0.0, 0.07))
    out = lp(buf[:n] + buf[n:2 * n], 1500)
    return out


def clink():
    buf = np.zeros(int(1.6 * SR))
    for at, f in ((0.25, 2700), (0.34, 3350)):
        t = t_(0.7)
        mix(buf, sum(np.sin(2 * np.pi * f * m * t) * g for m, g in ((1, 1), (2.76, .5), (5.4, .2))) * np.exp(-t * 11), at, 0.4)
    c = bp(rng.standard_normal(int(0.16 * SR)), 300, 1500, 1) * np.hanning(int(0.16 * SR))
    mix(buf, c, 0.95, 0.7)
    mix(buf, c, 1.14, 0.5)
    return room(buf, 0.3)


def street():
    d = 12.0
    n = int(d * SR)
    x = lp(rng.standard_normal(n), 220) * 2.4
    t = np.arange(n) / SR
    x *= 0.7 + 0.3 * np.sin(2 * np.pi * t / d * 2)
    for at in (2.0, 7.4):       # passing cars
        m = int(3.2 * SR)
        c = bp(rng.standard_normal(m), 150, 900, 1) * np.hanning(m) ** 1.6
        mix(x, c, at, 1.3)
    cr = np.sin(2 * np.pi * 4300 * t) * (np.sin(2 * np.pi * 17 * t) > 0.2) * (np.sin(2 * np.pi * t * 0.5) > 0.1)
    x += lp(cr, 6000) * 0.018
    x += murmur(d, 5) * 0.35
    return x


def click():
    t = t_(0.05)
    return (np.sin(2 * np.pi * 1900 * t) * 0.5 + bp(rng.standard_normal(len(t)), 1500, 5000, 1)) * np.exp(-t * 120)


def paper():
    d = 0.24
    t = t_(d)
    return hp(rng.standard_normal(len(t)), 2200) * np.sin(np.pi * t / d) ** 2 * (0.6 + 0.4 * np.sin(2 * np.pi * 37 * t))


def bells(ns, step, d=0.5):
    buf = np.zeros(int((step * len(ns) + d) * SR))
    for i, n in enumerate(ns):
        t = t_(d)
        f = note(n)
        mix(buf, (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 3 * t)) * np.exp(-t * 9), i * step)
    return buf


SOUNDS = {
    "click": (click, 0.30), "confirm": (lambda: bells([76, 83], 0.07, 0.35), 0.35), "paper": (paper, 0.35),
    "cash": (lambda: bells([88, 93, 88, 95], 0.05, 0.3), 0.35), "level_up": (lambda: room(bells([67, 71, 74, 79, 83], 0.085, 0.8), 0.2), 0.5),
    "chuckle": (lambda: crowd_laugh(1.3, 7, 0.9), 0.35), "laugh": (lambda: crowd_laugh(2.0, 24, 1.2), 0.6),
    "big_laugh": (lambda: crowd_laugh(3.0, 48, 1.7), 0.85), "applause": (lambda: crowd_laugh(3.8, 44, 2.0, 46), 0.9),
    "clap": (lambda: applause(2.6, 40), 0.6), "groan": (groan, 0.5), "silence": (clink, 0.35),
    "heckle": (lambda: murmur(1.4, 9) * np.hanning(int(1.4 * SR)) ** 0.5, 0.5), "sting": (sting, 0.75),
    "playoff": (lambda: sting(True), 0.8), "rimshot": (rimshot, 0.7), "kitten": (kitten, 0.55), "bear": (bear, 0.9),
    "street_loop": (street, 0.35), "band_loop": (band_loop, 0.55), "room_loop": (lambda: murmur(9.0, 16), 0.22),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for name, (fn, peak) in SOUNDS.items():
            x = np.asarray(fn(), dtype=np.float64)
            x = hp(x, 30)
            x = np.tanh(x / (np.percentile(np.abs(x), 99.8) + 1e-9)) * peak
            wav = os.path.join(tmp, name + ".wav")
            wavfile.write(wav, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, name + ".ogg")], check=True)
            print("%-12s %.2fs rms %.3f" % (name, len(x) / SR, np.sqrt((x ** 2).mean())))


if __name__ == "__main__":
    main()
