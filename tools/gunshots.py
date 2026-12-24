#!/usr/bin/env python3
"""Makes the gun sounds, since Kenney has no gunshots: noise and a falling
low note, so they thump rather than crack. Needs numpy.

    python3 tools/gunshots.py            writes assets/audio/{pistol,shotgun,reload}.wav
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")


def low(x, hz):
    """A one-pole low pass; twice, for a steeper fall."""
    k = 1 - np.exp(-2 * np.pi * hz / RATE)
    for _ in range(2):
        y, out = 0.0, np.empty_like(x)
        for i, v in enumerate(x):
            y += k * (v - y)
            out[i] = y
        x = out
    return x


def shot(rnd, secs, body, tail, note, crack):
    t = np.arange(int(RATE * secs)) / RATE
    noise = rnd.standard_normal(t.size)
    blast = low(noise, 1900) * np.exp(-t / body) * 3.0
    room = low(rnd.standard_normal(t.size), 520) * np.exp(-t / tail) * 1.5
    thump = np.sin(2 * np.pi * np.cumsum(note * (0.45 + 0.55 * np.exp(-t / 0.05))) / RATE) * np.exp(-t / (body * 2.2))
    snap = noise * np.exp(-t / 0.0025) * crack
    x = np.tanh((blast + room + thump * 1.3 + snap) * 1.2)
    return x * np.minimum(1, (secs - t) / 0.05)


def clicks(rnd, at):
    x = np.zeros(int(RATE * 0.75))
    for when, hz, loud in at:
        t = np.arange(int(RATE * 0.07)) / RATE
        c = (np.sin(2 * np.pi * hz * t) * 0.5 + low(rnd.standard_normal(t.size), 3500)) * np.exp(-t / 0.011) * loud
        i = int(RATE * when)
        x[i:i + c.size] += c
    return x


def write(name, x):
    x = (x / np.abs(x).max() * 0.89 * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(x.tobytes())


rnd = np.random.default_rng(51)
write("pistol", shot(rnd, 0.7, 0.045, 0.16, 150, 0.35))
write("shotgun", shot(rnd, 1.1, 0.085, 0.28, 95, 0.25))
write("reload", clicks(rnd, [(0.02, 900, 0.7), (0.30, 620, 0.9), (0.40, 1150, 1.0)]))
