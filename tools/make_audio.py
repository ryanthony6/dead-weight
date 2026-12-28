"""Synthesises every sound effect and music track into assets/audio. Needs only numpy.

    python make_audio.py            everything
    python make_audio.py fx         effects only
    python make_audio.py music      music only
    python make_audio.py ambience   background loops only
    python make_audio.py slam boss  just the named ones
"""
import copy
import os
import sys
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)


# ------------------------------------------------------------------ basics
def db(x):
    return 10 ** (x / 20)


def tt(dur):
    return np.arange(int(dur * SR)) / SR


def bandpass(x, lo=0.0, hi=0.0, order=2):
    """Zero-phase Butterworth-shaped filter. It wraps around, which is what loops want."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = np.ones_like(f)
    if lo:
        g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
    if hi:
        g *= 1 / np.sqrt(1 + (f / hi) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def noise(dur, lo=0.0, hi=0.0):
    x = bandpass(rng.standard_normal(int(dur * SR)), lo, hi)
    return x / (np.abs(x).max() + 1e-9)


def sweep_noise(dur, f0, f1, width=0.7):
    """Noise whose band slides from f0 to f1: a crossfade between fixed bands."""
    n, steps = int(dur * SR), 9
    src = rng.standard_normal(n)
    pos = np.linspace(0, steps - 1, n)
    out = np.zeros(n)
    for k in range(steps):
        c = f0 * (f1 / f0) ** (k / (steps - 1))
        out += bandpass(src, c * (1 - width / 2), c * (1 + width)) * np.clip(1 - np.abs(pos - k), 0, 1)
    return out / (np.abs(out).max() + 1e-9)


def decay(n, time, attack=0.001):
    t = np.arange(n) / SR
    return np.minimum(t / attack, 1.0) * np.exp(-t / time * 3.0)


def bell_env(n, peak=0.4):
    x = np.linspace(0, 1, n)
    return np.where(x < peak, np.sin(x / peak * np.pi / 2), np.cos((x - peak) / (1 - peak) * np.pi / 2)) ** 2


def glide(dur, f0, f1, curve=1.0):
    """Phase of a tone that slides from f0 to f1. curve > 1 drops fast, then settles."""
    x = (1 - tt(dur) / dur) ** curve
    return 2 * np.pi * np.cumsum(f1 * (f0 / f1) ** x) / SR


def thump(dur, f0, f1, time, curve=3.0):
    return np.sin(glide(dur, f0, f1, curve)) * decay(int(dur * SR), time)


def tone(dur, f0, f1=None, duty=0.5, hi=3000, curve=1.0):
    """Pulse wave, softened so it never turns into a buzz."""
    ph = glide(dur, f0, f1 or f0, curve) / (2 * np.pi) % 1.0
    return bandpass(np.where(ph < duty, 1.0, -1.0) - (2 * duty - 1), 0, hi)


def clang(dur, partials, time):
    """Struck metal: partials that do not line up, higher ones dying first."""
    t = tt(dur)
    out = np.zeros(len(t))
    for i, f in enumerate(partials):
        out += np.sin(2 * np.pi * f * t + i) * np.exp(-t / time * 3 * (1 + i * 0.45)) / (1 + i * 0.5)
    return out * np.minimum(t / 0.0008, 1)


def blip(dur, f0, f1, time):
    """One bubble."""
    return np.sin(glide(dur, f0, f1, 0.7)) * decay(int(dur * SR), time, 0.004)


def mix(*parts):
    """parts: (signal, gain, start seconds)."""
    n = max(int(p[2] * SR) + len(p[0]) for p in parts)
    out = np.zeros(n)
    for sig, gain, at in parts:
        i = int(at * SR)
        out[i:i + len(sig)] += sig * gain
    return out


def drive(x, amount):
    return np.tanh(x * amount) / np.tanh(amount)


def crush(x, bits=6, hold=2):
    """A little grit for the retro edge."""
    y = np.repeat(x[::hold], hold)[:len(x)]
    q = 2 ** (bits - 1)
    return np.round(y * q) / q


# ------------------------------------------------------------------ effects
def rattle(dur, count, up=True, lo=420):
    """Chain links knocking together, speeding up or slowing down."""
    x = np.linspace(0, 1, count) ** (0.65 if up else 1.5)
    parts = []
    for i, p in enumerate(x):
        f = lo * (1 + 0.35 * rng.random())
        c = clang(0.05, [f, f * 2.3, f * 3.7], 0.035) + noise(0.05, 700, 3800) * decay(1600, 0.012) * 0.6
        parts.append((c, 0.55 + 0.45 * rng.random(), p * (dur - 0.05)))
    return mix(*parts)


def fx_throw():
    n = int(0.24 * SR)
    return mix((sweep_noise(0.24, 900, 280) * bell_env(n, 0.22), 0.75, 0), (thump(0.2, 170, 62, 0.16), 0.85, 0),
               (rattle(0.2, 5, False), 0.16, 0.03))


def fx_heave():
    n = int(0.42 * SR)
    horn = (tone(0.36, 147, 220, 0.4, 1500) + tone(0.36, 220, 330, 0.4, 1700) * 0.7) * bell_env(int(0.36 * SR), 0.2)
    return drive(mix((sweep_noise(0.42, 1500, 240) * bell_env(n, 0.15), 0.8, 0), (thump(0.4, 210, 44, 0.34), 1.1, 0),
                     (horn, 0.42, 0), (rattle(0.25, 6, False), 0.18, 0.04)), 1.5)


def fx_thunk():
    return drive(mix((thump(0.24, 230, 58, 0.17), 1.0, 0), (noise(0.09, 200, 1500) * decay(2880, 0.05), 0.8, 0),
                     (clang(0.2, [212, 347, 561], 0.12), 0.4, 0.002)), 1.7)


def fx_land():
    return drive(mix((thump(0.2, 190, 58, 0.14), 1.0, 0), (noise(0.16, 180, 1300) * decay(5120, 0.07), 0.8, 0),
                     (clang(0.12, [262, 431, 718], 0.08), 0.35, 0.002)), 1.5)


def fx_haul():
    n = int(0.3 * SR)
    return mix((rattle(0.3, 9, True, 360), 0.55, 0), (sweep_noise(0.3, 260, 900) * bell_env(n, 0.75), 0.5, 0),
               (thump(0.12, 150, 90, 0.09), 0.7, 0))


def fx_catch():
    return drive(mix((clang(0.11, [392, 611, 988], 0.07), 0.55, 0), (thump(0.13, 210, 92, 0.1), 1.0, 0),
                     (noise(0.03, 400, 2600) * decay(960, 0.012), 0.5, 0)), 1.4)


def chime(freqs, step, dur, time, hi=3600):
    """Notes in quick succession with a soft pulse and a sine underneath."""
    parts = []
    for i, f in enumerate(freqs):
        env = decay(int(dur * SR), time, 0.003)
        parts.append(((tone(dur, f, duty=0.25, hi=hi) * 0.4 + np.sin(2 * np.pi * f * tt(dur))) * env, 0.6, i * step))
    return mix(*parts)


def fx_catch_heave():
    # The same clack as a plain catch, then a rising fourth-fifth-octave call nothing else uses.
    call = chime([440.0, 659.3, 880.0], 0.055, 0.34, 0.26)
    low = tone(0.3, 110, 220, 0.5, 900) * decay(int(0.3 * SR), 0.22, 0.01)
    return drive(mix((fx_catch(), 0.75, 0), (call, 0.75, 0.012), (low, 0.35, 0.0),
                     (noise(0.25, 1800, 5200) * decay(8000, 0.14, 0.03), 0.08, 0.12)), 1.3)


def fx_zip():
    d = 0.22
    n = int(d * SR)
    gate = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 46 * tt(d)))
    return mix((tone(d, 130, 470, 0.35, 1900, 0.8) * gate * bell_env(n, 0.6), 0.5, 0),
               (sweep_noise(d, 300, 1500) * bell_env(n, 0.7), 0.7, 0), (thump(0.1, 180, 100, 0.08), 0.5, 0))


def fx_slam():
    return drive(mix((thump(0.5, 190, 36, 0.38, 4), 1.2, 0), (noise(0.3, 60, 900) * decay(9600, 0.16), 0.9, 0),
                     (noise(0.06, 500, 3200) * decay(1920, 0.025), 0.6, 0),
                     (clang(0.3, [147, 233, 389], 0.2), 0.35, 0.004),
                     (noise(0.35, 200, 1400) * decay(11200, 0.25, 0.06), 0.18, 0.08)), 2.0)


def fx_roll():
    n = int(0.2 * SR)
    return mix((sweep_noise(0.2, 350, 760) * bell_env(n, 0.4), 0.8, 0), (thump(0.1, 120, 80, 0.07), 0.45, 0.12))


def fx_hit():
    return drive(mix((thump(0.13, 280, 88, 0.09), 1.0, 0), (noise(0.06, 300, 2800) * decay(1920, 0.03), 0.85, 0)), 2.0)


def fx_hit_heavy():
    return drive(mix((thump(0.25, 260, 52, 0.18), 1.2, 0), (noise(0.11, 200, 2300) * decay(3520, 0.055), 1.0, 0),
                     (tone(0.12, 160, 70, 0.5, 900) * decay(3840, 0.08), 0.5, 0)), 2.4)


def fx_block():
    return mix((clang(0.3, [330, 547, 893, 1421], 0.2), 0.75, 0), (thump(0.1, 220, 120, 0.07), 0.7, 0),
               (noise(0.03, 800, 3600) * decay(960, 0.012), 0.5, 0))


def fx_kill():
    return drive(mix((tone(0.2, 330, 70, 0.4, 1600, 1.5) * decay(6400, 0.15), 0.6, 0), (thump(0.22, 200, 55, 0.15), 0.9, 0),
                     (noise(0.12, 250, 2400) * decay(3840, 0.06), 0.7, 0),
                     (blip(0.07, 380, 760, 0.06), 0.35, 0.1), (blip(0.06, 520, 980, 0.05), 0.25, 0.16)), 1.6)


def fx_smack():
    return drive(mix((thump(0.2, 250, 60, 0.13), 1.1, 0), (noise(0.05, 500, 3400) * decay(1600, 0.02), 1.0, 0),
                     (noise(0.15, 150, 1000) * decay(4800, 0.08), 0.6, 0.015)), 2.0)


def fx_inflate():
    d = 0.5
    wob = 1 + 0.03 * np.sin(2 * np.pi * 17 * tt(d))
    ph = np.cumsum(np.linspace(130, 340, int(d * SR)) * wob) / SR % 1
    x = bandpass(np.abs(ph * 4 - 2) - 1, 0, 1600)
    return mix((x * bell_env(len(x), 0.85), 0.7, 0), (noise(d, 300, 1100) * bell_env(len(x), 0.9), 0.2, 0))


def fx_burst():
    return drive(mix((thump(0.25, 300, 60, 0.15), 1.0, 0), (noise(0.3, 250, 2600) * decay(9600, 0.13), 0.9, 0),
                     (tone(0.09, 600, 180, 0.5, 2200) * decay(2880, 0.06), 0.4, 0)), 1.9)


def fx_shoot():
    return drive(mix((noise(0.3, 90, 1900) * decay(9600, 0.13), 1.0, 0), (thump(0.24, 200, 50, 0.15), 1.0, 0),
                     (noise(0.04, 700, 3600) * decay(1280, 0.015), 0.5, 0)), 2.2)


def fx_spine():
    return mix((noise(0.1, 700, 3000) * decay(3200, 0.045), 0.7, 0), (tone(0.1, 620, 310, 0.25, 2200) * decay(3200, 0.06), 0.5, 0))


def fx_zap():
    d = 0.3
    t = tt(d)
    steps = np.repeat(rng.uniform(0.5, 1.6, 40), len(t) // 40 + 1)[:len(t)]
    x = np.sign(np.sin(2 * np.pi * np.cumsum(230 * steps) / SR)) * (rng.random(len(t)) * 0.5 + 0.5)
    return mix((bandpass(x, 180, 2600) * decay(len(t), 0.2), 0.8, 0), (noise(0.04, 900, 4200) * decay(1280, 0.02), 0.45, 0))


def fx_dive():
    d = 0.45
    grit = bandpass(np.repeat(rng.standard_normal(int(d * 700) + 1), SR // 700 + 1)[:int(d * SR)], 60, 1200)
    return drive(mix((grit * bell_env(len(grit), 0.3), 0.5, 0), (thump(0.4, 110, 45, 0.35), 0.8, 0)), 1.5)


def fx_bite():
    snap = mix((noise(0.05, 400, 2900) * decay(1600, 0.02), 1.0, 0), (thump(0.1, 330, 110, 0.06), 0.9, 0))
    return drive(mix((snap, 0.6, 0), (snap, 1.0, 0.07)), 1.7)


def fx_sing():
    d = 1.0
    t = tt(d)
    f = np.interp(t, [0, 0.3, 0.42, 1.0], [440, 440, 523.3, 493.9]) * (1 + 0.012 * np.sin(2 * np.pi * 5.6 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    voice = np.sin(ph) + 0.42 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)
    low = np.sin(ph * 0.75) * 0.4
    return (voice + low) * bell_env(len(t), 0.3) * 0.5 + noise(d, 700, 1800) * bell_env(len(t), 0.3) * 0.05


def fx_ward_pop():
    return mix((blip(0.09, 300, 900, 0.07), 0.9, 0), (clang(0.25, [660, 988, 1480], 0.17), 0.4, 0.02),
               (noise(0.05, 500, 2800) * decay(1600, 0.02), 0.5, 0))


def fx_spawn():
    parts = [(noise(0.55, 70, 420) * bell_env(int(0.55 * SR), 0.6), 0.4, 0)]
    for i in range(7):
        f = 150 + i * 38 + rng.random() * 50
        parts.append((blip(0.09, f, f * 1.8, 0.07), 0.55, i * 0.065 + rng.random() * 0.02))
    return mix(*parts)


def fx_pearl():
    return chime([784.0, 1174.7], 0.035, 0.15, 0.1, 3000)


def fx_brass():
    return mix((clang(0.24, [587, 1174, 1568], 0.15), 0.6, 0), (clang(0.26, [784, 1568, 2090], 0.17), 0.6, 0.07))


def fx_air():
    parts = [(blip(0.1, 240 * 1.22 ** i, 420 * 1.22 ** i, 0.09), 0.7, i * 0.06) for i in range(4)]
    return mix(*parts, (chime([523.3, 659.3], 0.05, 0.4, 0.3, 2000), 0.35, 0.2))


def fx_chest():
    creak = tone(0.22, 90, 150, 0.2, 1300) * (0.4 + 0.6 * (np.sin(2 * np.pi * 31 * tt(0.22)) > 0)) * bell_env(int(0.22 * SR), 0.6)
    return mix((creak, 0.35, 0), (thump(0.16, 170, 80, 0.1), 0.8, 0.2), (chime([293.7, 440.0, 587.3, 880.0], 0.06, 0.45, 0.35), 0.6, 0.22))


def fx_charm():
    return mix((chime([293.7, 349.2, 440.0, 587.3, 740.0, 880.0], 0.065, 0.6, 0.5), 0.7, 0),
               (tone(0.9, 73.4, 146.8, 0.5, 700) * bell_env(int(0.9 * SR), 0.35), 0.35, 0),
               (noise(0.7, 1500, 4500) * bell_env(int(0.7 * SR), 0.5), 0.05, 0.15))


def fx_door():
    d = 0.42
    creak = tone(d, 66, 104, 0.18, 1000) * (0.35 + 0.65 * (np.sin(2 * np.pi * np.linspace(15, 34, int(d * SR)).cumsum() / SR) > 0))
    return drive(mix((creak * bell_env(int(d * SR), 0.5), 0.5, 0), (noise(d, 90, 600) * bell_env(int(d * SR), 0.5), 0.35, 0),
                     (fx_thunk(), 0.9, 0.4)), 1.3)


def fx_hurt():
    return drive(mix((thump(0.3, 240, 48, 0.2), 1.0, 0), (tone(0.3, 392, 131, 0.5, 1900, 1.4) * decay(9600, 0.22), 0.65, 0),
                     (tone(0.3, 415, 139, 0.5, 1900, 1.4) * decay(9600, 0.22), 0.45, 0),
                     (noise(0.35, 700, 2800) * decay(11200, 0.18, 0.02), 0.35, 0.03)), 1.8)


def fx_die():
    d = 1.5
    n = int(d * SR)
    wob = 1 + 0.05 * np.sin(2 * np.pi * 7 * tt(d))
    ph = np.cumsum(294 * (55 / 294) ** np.linspace(0, 1, n) * wob) / SR % 1
    x = bandpass(np.where(ph < 0.5, 1.0, -1.0), 0, 1300) * decay(n, 1.3)
    parts = [(x, 0.6, 0), (thump(0.7, 170, 32, 0.6), 1.0, 0)]
    for i in range(12):
        f = 420 - i * 20 + rng.random() * 90
        parts.append((blip(0.1, f, f * 1.7, 0.08), 0.35 * (1 - i / 14), 0.3 + i * 0.1 + rng.random() * 0.04))
    return drive(mix(*parts), 1.4)


def fx_crate():
    parts = [(thump(0.15, 220, 90, 0.1), 0.9, 0)]
    for i in range(6):
        f = 260 + rng.random() * 420
        wood = np.sin(2 * np.pi * f * tt(0.06)) * decay(1920, 0.035) + noise(0.06, 350, 2600) * decay(1920, 0.015)
        parts.append((wood, 0.8 - i * 0.09, i * 0.028 + rng.random() * 0.012))
    return drive(mix(*parts), 1.6)


def fx_keg():
    return drive(mix((thump(0.9, 170, 30, 0.7, 4), 1.3, 0), (noise(0.9, 40, 1300) * decay(28800, 0.5), 1.0, 0),
                     (noise(0.1, 400, 3400) * decay(3200, 0.05), 0.7, 0),
                     (noise(0.7, 100, 500) * decay(22400, 0.55, 0.1), 0.5, 0.12)), 2.4)


def fx_freeze():
    parts = [(noise(0.3, 900, 3200) * decay(9600, 0.12), 0.3, 0), (thump(0.1, 200, 120, 0.07), 0.5, 0)]
    for i in range(6):
        f = 740 + rng.random() * 900
        parts.append((clang(0.1, [f, f * 1.51], 0.06), 0.32, i * 0.035 + rng.random() * 0.02))
    return mix(*parts)


def fx_ui_move():
    return tone(0.045, 294, 330, 0.5, 1700) * decay(1440, 0.035)


def fx_ui_ok():
    return chime([392.0, 587.3], 0.055, 0.16, 0.12, 2400)


def fx_ui_back():
    return chime([440.0, 293.7], 0.055, 0.15, 0.11, 2000)


def fx_buy():
    return mix((fx_brass(), 0.6, 0), (fx_brass(), 0.4, 0.09), (chime([392.0, 493.9, 587.3], 0.06, 0.25, 0.2), 0.55, 0.12))


def fx_deny():
    b = (tone(0.09, 117, None, 0.5, 900) + tone(0.09, 124, None, 0.5, 900)) * bell_env(2880, 0.2)
    return mix((b, 0.5, 0), (b, 0.5, 0.12))


def growl(d, f0, f1, rough=1.0):
    n = int(d * SR)
    jitter = bandpass(rng.standard_normal(n), 0, 28)
    jitter /= np.abs(jitter).max()
    f = np.linspace(f0, f1, n) * (1 + 0.28 * rough * jitter)
    ph = np.cumsum(f) / SR % 1
    x = ph * 2 - 1 + 0.6 * ((np.cumsum(f * 1.498) / SR % 1) * 2 - 1)
    throat = bandpass(x, 260, 620, 3) * 1.6 + bandpass(x, 800, 1300, 3) * 0.7 + bandpass(x, 0, 220) * 0.9
    return throat * (0.75 + 0.25 * np.sin(2 * np.pi * 23 * tt(d)))


def fx_roar():
    d = 1.25
    n = int(d * SR)
    return drive(mix((growl(d, 86, 48) * bell_env(n, 0.22), 1.0, 0), (noise(d, 120, 1200) * bell_env(n, 0.25), 0.35, 0),
                     (thump(0.8, 90, 34, 0.7), 0.6, 0)), 1.8)


def fx_boss_slam():
    return drive(mix((thump(1.0, 170, 27, 0.75, 4), 1.4, 0), (noise(0.7, 40, 800) * decay(22400, 0.35), 1.0, 0),
                     (noise(0.07, 400, 3000) * decay(2240, 0.03), 0.6, 0), (clang(0.6, [98, 157, 261], 0.45), 0.4, 0.004),
                     (rattle(0.5, 9, False, 260), 0.12, 0.15)), 2.3)


def fx_boss_die():
    parts = [(growl(2.0, 96, 30, 1.3) * decay(int(2.0 * SR), 1.9, 0.02), 0.9, 0)]
    for at, g in ((0, 0.8), (0.35, 0.6), (0.62, 0.7), (0.95, 0.65), (1.35, 1.2)):
        parts.append((fx_keg(), g, at))
    for f in (73.4, 110.0, 146.8):
        parts.append((tone(1.5, f, None, 0.4, 700) * decay(int(1.5 * SR), 1.3, 0.05), 0.25, 1.35))
    return drive(mix(*parts), 1.5)


def fx_tentacle():
    n = int(0.36 * SR)
    wob = 0.6 + 0.4 * np.sin(2 * np.pi * 21 * tt(0.36))
    return drive(mix((sweep_noise(0.36, 230, 1100) * bell_env(n, 0.55) * wob, 0.8, 0), (thump(0.2, 180, 55, 0.13), 1.0, 0.19),
                     (tone(0.3, 80, 160, 0.4, 700) * bell_env(int(0.3 * SR), 0.6), 0.3, 0)), 1.5)


def fx_clam_open():
    n = int(0.6 * SR)
    grind = bandpass(np.repeat(rng.standard_normal(301), n // 300 + 1)[:n], 70, 900)
    return mix((grind * bell_env(n, 0.5), 0.3, 0), (tone(0.6, 58, 92, 0.2, 800) * bell_env(n, 0.6), 0.35, 0),
               (chime([440.0, 622.3, 880.0], 0.08, 0.5, 0.4, 2600), 0.3, 0.3))


def fx_clam_shut():
    return drive(mix((thump(0.5, 210, 40, 0.35), 1.3, 0), (noise(0.12, 200, 2400) * decay(3840, 0.05), 1.0, 0),
                     (clang(0.35, [196, 311, 494, 740], 0.22), 0.5, 0)), 2.0)


def fx_low_air():
    beat = drive(thump(0.2, 120, 55, 0.15) + thump(0.2, 290, 130, 0.09) * 0.6, 2.2)
    return mix((beat, 1.0, 0), (beat, 0.7, 0.2))


def resonate(x, peaks):
    """Rings a few narrow bands: turns clicks into wood or iron. peaks: (Hz, gain)."""
    out = sum(bandpass(x, f * 0.93, f * 1.07, 3) * g for f, g in peaks)
    return out / np.abs(out).max()


def groan(dur, times, rates, peaks):
    """Timber under strain: it sticks and slips, and each slip knocks the wood."""
    n = int(dur * SR)
    rate = np.interp(tt(dur), times, rates) * (1 + 0.09 * bandpass(rng.standard_normal(n), 0, 25) * 12)
    ph = np.cumsum(np.maximum(rate, 5)) / SR
    slips = np.nonzero(np.diff(np.floor(ph)))[0]
    x = np.zeros(n)
    x[slips] = rng.uniform(0.6, 1.0, len(slips))
    return resonate(x, peaks)


def whale(dur, times, freqs, harmonics=(1, 0.75, 0.6, 0.34, 0.22, 0.1), vib=0.008):
    """A huge throat: a tone that swoops between pitches with no corners."""
    n = int(dur * SR)
    soft = int(0.18 * SR)
    f = np.interp(tt(dur), times, freqs)
    f = np.convolve(np.pad(f, soft, mode="edge"), np.hanning(soft) / np.hanning(soft).sum(), "same")[soft:-soft]
    ph = 2 * np.pi * np.cumsum(f * (1 + vib * np.sin(2 * np.pi * 4.3 * tt(dur)))) / SR
    return sum(a * np.sin(ph * (k + 1)) for k, a in enumerate(harmonics))[:n] / 2


def far(x, taps, hi=900):
    """Echoes from a long way off, each one duller. taps: (seconds, gain)."""
    return mix((x, 1.0, 0), *((bandpass(x, 90, hi * (1 - i * 0.18)), g, at) for i, (at, g) in enumerate(taps)))


def splash(dur, time):
    n = int(dur * SR)
    return sweep_noise(dur, 2400, 380) * decay(n, time, 0.006) + noise(dur, 150, 2600) * decay(n, time * 0.6, 0.004) * 0.7


def droplets(count, start, end, lo=420, hi=1300):
    parts = []
    for _ in range(count):
        f = rng.uniform(lo, hi)
        parts.append((blip(0.06, f, f * 1.7, 0.045), rng.uniform(0.25, 0.7), rng.uniform(start, end)))
    return mix(*parts)


def fx_creak():
    # A warning, so it has to cut through a fight: a rasping squeal at 700 to 2500 Hz that climbs twice, over knocking wood.
    d = 1.15
    n = int(d * SR)
    at = [0, 0.32, 0.5, 1.15]
    wood = groan(d, at, [52, 104, 74, 150], [(870, 1.0), (1430, 0.9), (2250, 0.5)])
    rasp = np.exp(-2.2 * (np.cumsum(np.interp(tt(d), at, [52, 104, 74, 150])) / SR % 1))
    squeal = bandpass(np.sign(np.sin(2 * np.pi * np.cumsum(np.interp(tt(d), at, [610, 1010, 740, 1290])) / SR)), 350, 2300) * rasp
    env = np.interp(tt(d), [0, 0.05, 0.3, 0.45, 0.6, 1.0, 1.15], [0, 0.7, 1, 0.35, 0.9, 1, 0])
    return drive(mix(((squeal * 0.8 + wood * 0.7) * env, 1.0, 0), (whale(d, [0, 1.15], [62, 88]) * bell_env(n, 0.6), 0.3, 0)), 2.2)


def fx_deck_roll():
    d = 2.5
    n = int(d * SR)
    env = bell_env(n, 0.45)
    turn = 0.45 + 0.55 * np.sin(2 * np.pi * np.cumsum(np.linspace(5, 12, n)) / SR) ** 2  # barrels trundling
    parts = [(noise(d, 45, 240) * env, 0.9, 0), (noise(d, 160, 800) * env * turn, 0.7, 0),
             (groan(1.6, [0, 1.6], [70, 46], [(410, 1.0), (760, 0.7)]) * bell_env(int(1.6 * SR), 0.4), 0.35, 0.2)]
    for at in (1.62, 1.85, 1.97, 2.2):
        parts.append((fx_crate()[:5200], rng.uniform(0.25, 0.45), at))
    return drive(mix(*parts), 1.4)


def fx_cannon():
    return drive(mix((thump(1.0, 260, 32, 0.62, 5), 1.5, 0), (noise(0.9, 50, 1500) * decay(28800, 0.38), 1.0, 0),
                     (noise(0.06, 500, 4200) * decay(1920, 0.022), 1.1, 0), (clang(0.7, [131, 211, 342, 517], 0.45), 0.5, 0.004),
                     (noise(0.8, 80, 460) * decay(25600, 0.6, 0.08), 0.4, 0.14)), 2.6)


def fx_cannon_ready():
    tick = mix((clang(0.05, [523, 1190, 1870], 0.03), 0.6, 0), (noise(0.02, 700, 3400) * decay(640, 0.01), 0.5, 0))
    return mix((tick, 0.55, 0), (tick, 0.65, 0.055), (tick, 0.75, 0.11), (fx_catch(), 1.0, 0.18))


def fx_plank_break():
    parts = [(thump(0.25, 210, 55, 0.18), 1.1, 0), (noise(0.05, 400, 4200) * decay(1600, 0.02), 1.1, 0),
             (groan(0.3, [0, 0.3], [160, 60], [(480, 1.0), (930, 0.8), (1650, 0.5)]) * decay(9600, 0.25), 0.7, 0.01)]
    for i in range(11):
        f = 280 + rng.random() * 620
        snap = np.sin(2 * np.pi * f * tt(0.05)) * decay(1600, 0.03) + noise(0.05, 400, 3200) * decay(1600, 0.012)
        parts.append((snap, 0.75 * (1 - i / 14), 0.03 + (i / 11) ** 1.4 * 0.42 + rng.random() * 0.02))
    return drive(mix(*parts, (droplets(4, 0.4, 0.55, 260, 600), 0.4, 0)), 1.7)


def fx_overboard():
    d = 0.36
    fall = (np.sin(glide(d, 620, 150, 0.8)) + 0.3 * np.sin(2 * glide(d, 620, 150, 0.8))) * bell_env(int(d * SR), 0.35)
    parts = [(fall, 0.42, 0), (splash(0.5, 0.3), 0.95, 0.31), (thump(0.3, 170, 48, 0.22), 1.0, 0.31)]
    for i in range(6):  # glug, slower and deeper
        parts.append((blip(0.1, 420 - i * 42, 700 - i * 66, 0.08), 0.5 - i * 0.05, 0.5 + i * 0.055 + i * i * 0.006))
    return drive(mix(*parts), 1.4)


def fx_boing():
    d = 0.34
    t = tt(d)
    f = 250 * (1 + 0.5 * t / d) * (1 + 0.26 * np.exp(-t * 8) * np.sin(2 * np.pi * 21 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.22 * np.sin(3 * ph)) * decay(len(t), 0.3, 0.002)
    return drive(mix((x, 0.7, 0), (thump(0.1, 230, 110, 0.07), 0.8, 0), (noise(0.03, 300, 2200) * decay(960, 0.012), 0.4, 0)), 1.3)


def fx_geyser():
    d = 1.05
    n = int(d * SR)
    return drive(mix((sweep_noise(d, 380, 1700) * bell_env(n, 0.16) ** 0.8, 1.0, 0), (noise(d, 60, 420) * bell_env(n, 0.12), 0.9, 0),
                     (thump(0.4, 190, 52, 0.3), 1.0, 0), (droplets(16, 0.1, 0.95), 0.4, 0)), 1.7)


def fx_crystal():
    glow = (tone(0.9, 294, None, 0.3, 1500) + tone(0.9, 441, None, 0.3, 1500)) * bell_env(int(0.9 * SR), 0.25)
    return mix((clang(1.1, [587, 926, 1391, 1862, 2470], 0.85), 0.7, 0), (clang(0.8, [881, 1322, 1987], 0.55), 0.35, 0.06),
               (glow, 0.16, 0.02), (thump(0.08, 260, 150, 0.05), 0.5, 0))


def fx_mine_beep():
    # A warning too: a plain square beep, the only sound in the game this electric.
    d = 0.14
    n = int(d * SR)
    env = np.minimum(1, np.minimum(np.arange(n) / 60, np.arange(n)[::-1] / 700))
    return mix(((tone(d, 1109, None, 0.5, 3400) + tone(d, 1112, None, 0.5, 3400) * 0.8) * env, 0.5, 0),
               (clang(0.14, [554, 1370], 0.1), 0.25, 0))


def fx_hook():
    return drive(mix((clang(0.14, [466, 742, 1180], 0.09), 0.7, 0), (thump(0.12, 250, 105, 0.09), 1.0, 0),
                     (noise(0.03, 500, 3200) * decay(960, 0.012), 0.6, 0), (clang(0.12, [622, 990, 1570], 0.08), 0.55, 0.06),
                     (rattle(0.18, 5, True, 520), 0.3, 0.07)), 1.4)


def fx_fling():
    d = 0.42
    n = int(d * SR)
    spin = 0.5 + 0.5 * np.sin(2 * np.pi * 14 * tt(d) - 1)
    return drive(mix((sweep_noise(d, 320, 1300) * bell_env(n, 0.4) * (0.35 + 0.65 * spin), 1.0, 0), (thump(0.3, 190, 60, 0.22), 0.9, 0),
                     (rattle(0.3, 6, True, 400), 0.22, 0)), 1.4)


def fx_trip():
    twang = tone(0.28, 104, 93, 0.14, 1900) * decay(int(0.28 * SR), 0.2)
    return drive(mix((twang, 0.75, 0), (clang(0.1, [392, 811], 0.06), 0.35, 0), (thump(0.18, 180, 58, 0.13), 1.0, 0.14),
                     (noise(0.12, 200, 1300) * decay(3840, 0.07), 0.5, 0.14)), 1.5)


def fx_bell():
    # Partials of a cast bell: hum, prime, minor-third tierce, quint, nominal and up. Pairs a hair apart give the slow beat.
    d = 3.0
    t = tt(d)
    out = np.zeros(len(t))
    for ratio, gain, ring in ((0.5, 0.55, 3.4), (1, 1.0, 2.6), (1.183, 0.75, 2.1), (1.506, 0.35, 1.5), (2, 0.85, 1.7),
                              (2.514, 0.32, 0.9), (2.662, 0.28, 0.8), (3.011, 0.3, 0.7), (4.166, 0.2, 0.4)):
        for split in (0.9988, 1.0012):
            out += 0.5 * gain * np.sin(2 * np.pi * 523.3 * ratio * split * t + ratio) * np.exp(-t / ring * 3)
    out *= np.minimum(t / 0.001, 1) * np.minimum(1, (d - t) / 0.4)
    return drive(mix((out, 0.6, 0), (thump(0.08, 300, 180, 0.05), 0.5, 0), (noise(0.02, 700, 3600) * decay(640, 0.008), 0.5, 0)), 1.5)


def fx_box_drag():
    d = 0.5
    n = int(d * SR)
    grit = bandpass(np.repeat(rng.standard_normal(int(d * 900) + 1), SR // 900 + 1)[:n], 80, 1100)
    scrape = groan(d, [0, 0.5], [34, 27], [(330, 1.0), (610, 0.7), (1240, 0.35)])
    return drive(mix((grit * bell_env(n, 0.35), 0.45, 0), (scrape * bell_env(n, 0.4), 0.7, 0), (thump(0.4, 95, 55, 0.35), 0.6, 0),
                     (thump(0.14, 170, 70, 0.1), 0.8, 0.4)), 1.6)


def fx_box_done():
    return mix((fx_thunk(), 0.9, 0), (fx_catch(), 0.7, 0.13), (chime([293.7, 440.0, 587.3, 740.0, 880.0], 0.07, 0.5, 0.4), 0.6, 0.2),
               (fx_brass(), 0.45, 0.42), (fx_brass(), 0.35, 0.55))


def fx_whale_ready():
    d = 0.75
    call = whale(d, [0, 0.2, 0.5, 0.75], [131, 139, 262, 294]) * bell_env(int(d * SR), 0.6)
    return far(mix((call, 0.8, 0), (chime([587.3, 880.0], 0.08, 0.5, 0.42, 2400), 0.35, 0.42),
                   (tone(0.8, 73.4, 146.8, 0.5, 700) * bell_env(int(0.8 * SR), 0.6), 0.3, 0)), [(0.22, 0.3), (0.44, 0.14)])


def fx_whale_call():
    low = whale(2.5, [0, 0.45, 1.05, 1.7, 2.5], [92, 147, 123, 196, 104]) * bell_env(int(2.5 * SR), 0.35) ** 0.7
    high = whale(1.7, [0, 0.6, 1.0, 1.7], [349, 247, 262, 185], (1, 0.35, 0.12)) * bell_env(int(1.7 * SR), 0.45)
    under = np.sin(glide(2.5, 46, 55)) * bell_env(int(2.5 * SR), 0.5)
    return drive(far(mix((low, 1.0, 0), (high, 0.36, 0.6), (under, 0.45, 0), (noise(2.5, 90, 420) * bell_env(80000, 0.4), 0.12, 0)),
                     [(0.31, 0.42), (0.62, 0.27), (0.95, 0.17), (1.3, 0.1)]), 1.5)


def fx_breach():
    # The surge takes 0.3 s, then the whale is out. It falls back at 1.05 s.
    rise = sweep_noise(0.36, 160, 1100) * np.linspace(0, 1, int(0.36 * SR)) ** 1.6
    return drive(mix((rise, 0.9, 0), (np.sin(glide(0.32, 40, 95)) * np.linspace(0, 1, int(0.32 * SR)), 0.8, 0),
                     (thump(1.3, 165, 26, 0.95, 4), 1.5, 0.3), (splash(1.5, 0.95), 1.1, 0.3), (noise(1.3, 40, 700) * decay(41600, 0.7), 0.9, 0.3),
                     (whale(0.9, [0, 0.3, 0.9], [147, 175, 82]) * bell_env(28800, 0.25), 0.55, 0.25),
                     (thump(0.9, 120, 30, 0.65), 1.0, 1.05), (splash(1.2, 0.75), 0.8, 1.05), (droplets(26, 1.3, 2.5), 0.22, 0)), 1.9)


def fx_idol():
    gong = clang(1.7, [104, 157, 233, 311, 449, 622], 1.5)
    choir = (whale(1.5, [0, 1.5], [220, 220]) + whale(1.5, [0, 1.5], [233, 228])) * bell_env(int(1.5 * SR), 0.4)
    return mix((gong, 0.8, 0), (choir, 0.3, 0.05), (noise(1.4, 900, 2600) * bell_env(int(1.4 * SR), 0.45), 0.07, 0.1),
               (chime([440.0, 622.3], 0.16, 0.6, 0.5, 2200), 0.28, 0.35))


def fx_curse():
    d = 1.1
    n = int(d * SR)
    fall = tone(d, 311, 147, 0.4, 1500) + tone(d, 440, 208, 0.4, 1500) * 0.8  # a tritone, sinking
    flutter = 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(np.linspace(15, 6, n)) / SR)
    return drive(mix((fall * flutter * bell_env(n, 0.2), 0.45, 0), (sweep_noise(d, 1700, 300) * bell_env(n, 0.3), 0.3, 0),
                     (thump(0.7, 110, 34, 0.55), 1.0, 0), (thump(0.5, 90, 34, 0.4), 0.7, 0.42)), 1.5)


def fx_curse_end():
    return mix((sweep_noise(0.7, 350, 1500) * bell_env(int(0.7 * SR), 0.6), 0.3, 0),
               (chime([220.0, 293.7, 370.0, 440.0, 587.3], 0.075, 0.55, 0.45, 2600), 0.65, 0.08),
               (tone(0.9, 73.4, 146.8, 0.5, 700) * bell_env(int(0.9 * SR), 0.5), 0.3, 0))


def fx_fish():
    return mix((noise(0.12, 500, 2400) * bell_env(3840, 0.3), 0.35, 0), (droplets(4, 0, 0.11, 600, 1100), 0.8, 0))


def choir(dur, freqs, bend=1.0):
    """Many throats on nearly the same note. bend is where the pitch ends up."""
    n = int(dur * SR)
    out = np.zeros(n)
    for f in freqs:
        for det in (0.991, 1.0, 1.007, 1.013):
            sway = 1 + 0.006 * np.sin(2 * np.pi * rng.uniform(3.6, 5.8) * tt(dur) + rng.uniform(0, 6.3))
            ph = np.cumsum(f * det * sway * np.linspace(1, bend, n)) / SR + rng.random()
            out += ph % 1 * 2 - 1
    ah = bandpass(out, 560, 860, 3) + bandpass(out, 1000, 1350, 3) * 0.6 + bandpass(out, 80, 420) * 0.5
    return ah / np.abs(ah).max()


def rubble(count, start, end, gain=0.8):
    """Stones coming down, big ones first."""
    parts = []
    for i in range(count):
        f = rng.uniform(150, 260) + 40 * i / count * rng.uniform(1, 6)
        stone = np.sin(2 * np.pi * f * tt(0.09)) * decay(2880, 0.06) + noise(0.09, 150, 1900) * decay(2880, 0.03)
        parts.append((stone, gain * rng.uniform(0.4, 1.0) * (1 - 0.6 * i / count), start + (end - start) * (i / count) ** 1.3 + rng.random() * 0.05))
    return mix(*parts)


def fx_sleeper_breath():
    d = 2.1  # in for two seconds, then it holds
    n = int(d * SR)
    air = sweep_noise(d, 190, 820) * bell_env(n, 0.82)
    throat = groan(d, [0, 2.1], [17, 31], [(140, 1.0), (260, 0.8), (520, 0.4)]) * bell_env(n, 0.75)
    return drive(mix((air, 0.8, 0), (throat, 0.6, 0), (whale(d, [0, 1.6, 2.1], [49, 78, 70]) * bell_env(n, 0.7), 0.6, 0)), 1.4)


def fx_sleeper_wake():
    # Everything leans in for 1.5 s, then the eyes open.
    n = int(1.5 * SR)
    swell = np.linspace(0, 1, n) ** 2.2
    return drive(mix((choir(1.5, (73.4, 110.0, 155.6, 233.1), 1.06) * swell, 1.0, 0), (sweep_noise(1.5, 150, 1500) * swell, 0.6, 0),
                     (rubble(9, 0.2, 1.4, 0.4), 0.5, 0), (thump(1.4, 150, 25, 1.1, 4), 1.4, 1.5), (noise(1.0, 40, 900) * decay(SR, 0.6), 0.8, 1.5),
                     (choir(1.5, (73.4, 77.8, 220.0, 311.1), 0.97) * decay(int(1.5 * SR), 1.4, 0.004), 0.9, 1.5),
                     (clang(1.5, [73, 116, 171, 262, 371], 1.2), 0.5, 1.5)), 1.8)


def fx_sleeper_roar():
    d = 2.9
    n = int(d * SR)
    env = np.interp(tt(d), [0, 0.12, 0.5, 1.9, d], [0, 0.9, 1, 0.85, 0])
    low = growl(d, 74, 33, 1.2) + growl(d, 49.5, 24, 0.9)
    return drive(mix((low * env, 1.0, 0), (choir(d, (146.8, 155.6, 207.7, 220.0), 0.62) * env, 0.9, 0),
                     (sweep_noise(d, 1500, 260) * env, 0.5, 0), (noise(d, 60, 500) * env, 0.5, 0), (thump(1.6, 105, 24, 1.4), 1.2, 0.04)), 2.8)


def fx_hand_slam():
    return drive(mix((thump(1.2, 185, 25, 0.9, 4), 1.6, 0), (noise(0.8, 40, 900) * decay(25600, 0.4), 1.0, 0),
                     (noise(0.08, 350, 3200) * decay(2560, 0.03), 0.8, 0), (clang(0.8, [83, 131, 214, 327], 0.6), 0.4, 0.004),
                     (rubble(10, 0.12, 0.95), 0.4, 0)), 2.5)


def fx_hand_rake():
    d = 0.8
    n = int(d * SR)
    claws = sum(groan(d, [0, 0.8], [a, b], [(f, 1.0), (f * 1.9, 0.7), (f * 2.9, 0.4)]) for a, b, f in ((62, 118, 470), (71, 139, 610), (55, 101, 780)))
    return drive(mix((claws * bell_env(n, 0.55), 0.6, 0), (sweep_noise(d, 300, 1700) * bell_env(n, 0.6), 0.8, 0),
                     (noise(d, 60, 380) * bell_env(n, 0.5), 0.6, 0), (thump(0.3, 140, 45, 0.24), 0.8, 0.5)), 1.8)


def fx_gaze():
    # Players dodge this by ear. 0 to 0.6 s: a climbing, quickening siren. At 0.6 s the beam is on, and it stays on for 2 s.
    t = tt(0.6)
    climb = 294 * (1245 / 294) ** (t / 0.6)  # starts above the thumps of the fight, so it is heard at once
    pulse = 0.3 + 0.7 * (np.cumsum(np.linspace(11, 34, len(t))) / SR % 1 < 0.7)
    ph = np.cumsum(climb) / SR
    siren = bandpass(np.sign(np.sin(2 * np.pi * ph)) + 0.8 * np.sign(np.sin(2 * np.pi * ph * 1.414)), 200, 2600) * pulse
    siren *= np.linspace(0.9, 1, len(t))
    d = 2.0
    n = int(d * SR)
    hum = np.interp(tt(d), [0, 1.0, 2.0], [185, 208, 175])
    beam = sum(np.sign(np.sin(2 * np.pi * np.cumsum(hum * k) / SR)) * g for k, g in ((1, 1.0), (1.414, 0.7), (2.01, 0.45), (0.5, 0.8)))
    beam = bandpass(beam, 60, 1900) * (0.75 + 0.25 * np.sin(2 * np.pi * 27 * tt(d))) * np.interp(tt(d), [0, 0.02, 1.8, 2.0], [0, 1, 0.8, 0])
    return drive(mix((siren, 0.62, 0), (beam, 0.34, 0.6), (thump(0.6, 210, 38, 0.45), 1.1, 0.6),
                     (noise(d, 300, 2200) * np.interp(tt(d), [0, 0.02, 0.3, 1.8, 2.0], [0, 1, 0.4, 0.4, 0]), 0.35, 0.6)), 1.6)


def fx_gate():
    # Falls through the floor and out of the ceiling.
    d = 0.5
    t = tt(d)
    f = np.where(t < 0.24, 520 * (0.22 ** (t / 0.24)), 1040 * (0.3 ** ((t - 0.24) / 0.26)))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + 0.5 * np.sin(1.414 * ph)) * (0.6 + 0.4 * np.sin(2 * np.pi * 31 * t))
    return drive(mix((x * bell_env(len(t), 0.4), 0.6, 0), (sweep_noise(0.24, 1500, 250) * bell_env(int(0.24 * SR), 0.8), 0.6, 0),
                     (sweep_noise(0.26, 350, 1300) * bell_env(int(0.26 * SR), 0.2), 0.5, 0.24), (thump(0.16, 170, 70, 0.12), 0.8, 0.23)), 1.3)


def fx_whisper():
    # Nothing it says is a word: hissed syllables through a moving mouth, some of them backwards.
    parts, at = [], 0.0
    while at < 1.5:
        d = rng.uniform(0.09, 0.24)
        n = int(d * SR)
        mouth = rng.uniform(380, 900)
        x = bandpass(noise(d), mouth * 0.85, mouth * 1.2, 3) + bandpass(noise(d), mouth * 2.1, mouth * 2.7, 3) * 0.8 + noise(d, 2300, 4200) * 0.02
        env = decay(n, d * 0.9, 0.02)
        parts.append((x * (env[::-1] if rng.random() < 0.5 else env), rng.uniform(0.5, 1.0), at))
        at += d * rng.uniform(0.7, 1.25)
    return mix(*parts, (choir(1.7, (155.6, 164.8), 0.94) * bell_env(int(1.7 * SR), 0.5), 0.08, 0))


def fx_seal_hit():
    return drive(mix((clang(0.7, [311, 466, 733, 1107, 1570], 0.5), 0.8, 0), (thump(0.3, 240, 58, 0.2), 1.1, 0),
                     (noise(0.08, 400, 3400) * decay(2560, 0.03), 0.8, 0), (chime([466.2, 622.3], 0.05, 0.4, 0.3, 2400), 0.35, 0.03)), 1.7)


def fx_seal_crack():
    parts = [(fx_seal_hit(), 0.9, 0), (thump(1.1, 170, 28, 0.8, 4), 1.4, 0.18), (noise(0.8, 60, 1500) * decay(25600, 0.4), 0.9, 0.18),
             (choir(1.3, (146.8, 220.0, 293.7, 370.0), 1.03) * decay(int(1.3 * SR), 1.2, 0.05), 0.6, 0.2)]
    for i in range(12):  # the crack runs outward
        f = 380 + rng.random() * 900
        parts.append((clang(0.1, [f, f * 1.47], 0.05) + noise(0.1, 500, 3400) * decay(3200, 0.012), 0.6 * (1 - i / 16), 0.02 + i * 0.042 + rng.random() * 0.01))
    return drive(mix(*parts, (rubble(10, 0.35, 1.2), 0.4, 0)), 1.8)


def fx_dream_throw():
    back = fx_throw()[::-1]
    d = len(back) / SR
    ghost = np.sin(glide(0.42, 220, 311)) * (0.6 + 0.4 * np.sin(2 * np.pi * 18 * tt(0.42))) * bell_env(int(0.42 * SR), 0.6)
    return mix((back, 1.0, 0), (ghost, 0.4, 0), (np.sin(glide(0.42, 311, 440)) * bell_env(int(0.42 * SR), 0.6), 0.2, 0),
               (bandpass(fx_throw(), 120, 900), 0.6, d))


def fx_sleeper_die():
    # Three blows, the longest roar in the game, the city coming down, then for the first time a clean chord.
    n = int(3.6 * SR)
    env = np.interp(tt(3.6), [0, 0.1, 2.4, 3.6], [0, 1, 0.75, 0])
    parts = [((growl(3.6, 92, 22, 1.4) + growl(3.6, 61, 19, 1.0)) * env, 0.9, 0), (choir(3.6, (155.6, 220.0, 233.1, 311.1), 0.42) * env, 0.9, 0),
             (sweep_noise(3.6, 1700, 160) * env, 0.45, 0)]
    for at, g in ((0, 1.0), (0.55, 0.8), (1.0, 0.9), (1.5, 0.7), (1.85, 0.8), (2.4, 0.8), (3.1, 1.5)):
        parts.append((fx_keg(), g, at))
    parts += [(fx_boss_slam(), 1.4, 3.1), (rubble(34, 1.0, 5.0), 0.55, 0), (noise(2.4, 40, 420) * decay(int(2.4 * SR), 1.9, 0.05), 0.8, 3.1),
              (choir(2.9, (73.4, 110.0, 146.8, 220.0, 293.7, 370.0)) * bell_env(int(2.9 * SR), 0.35), 0.75, 3.4),
              (whale(2.2, [0, 0.8, 2.2], [147, 98, 55]) * bell_env(int(2.2 * SR), 0.3), 0.4, 3.9)]
    return drive(mix(*parts), 1.7)


# Peak level in dBFS. Things heard constantly sit under things that matter.
FX = {
    "throw": -8, "heave": -4, "thunk": -7, "land": -9, "haul": -9, "catch": -8, "catch_heave": -5, "zip": -8, "slam": -4,
    "roll": -12, "hit": -8, "hit_heavy": -5, "block": -9, "kill": -7, "smack": -5, "inflate": -10, "burst": -6, "shoot": -7,
    "spine": -12, "zap": -9, "dive": -9, "bite": -7, "sing": -11, "ward_pop": -8, "spawn": -12, "pearl": -15, "brass": -12,
    "air": -8, "chest": -7, "charm": -6, "door": -8, "hurt": -3, "die": -4, "crate": -8, "keg": -3, "freeze": -12,
    "ui_move": -17, "ui_ok": -13, "ui_back": -14, "buy": -9, "deny": -13, "roar": -4, "boss_slam": -3, "boss_die": -3,
    "tentacle": -7, "clam_open": -9, "clam_shut": -5, "low_air": -8,
    # New sounds go at the end: a sound's place in this list seeds its randomness.
    "creak": -12, "deck_roll": -8, "cannon": -3, "cannon_ready": -11, "plank_break": -6, "overboard": -7, "boing": -9,
    "geyser": -6, "crystal": -9, "mine_beep": -13, "hook": -8, "fling": -8, "trip": -8, "bell": -6, "box_drag": -9,
    "box_done": -7, "whale_ready": -7, "whale_call": -3, "breach": -2, "idol": -6, "curse": -6, "curse_end": -8, "fish": -20,
    "sleeper_breath": -8, "sleeper_wake": -3, "sleeper_roar": -2, "hand_slam": -2.5, "hand_rake": -6, "gaze": -5, "gate": -8,
    "whisper": -16, "seal_hit": -5, "seal_crack": -3, "dream_throw": -9, "sleeper_die": -1.5,
}


# ------------------------------------------------------------------ music engine
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):
    """'F#5' -> 78"""
    n = NOTE[name[0]] + name.count("#") - name[1:].count("b")
    return n + 12 * (int(name[-1]) + 1)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def chord(name):
    """'Bbm' -> pitch classes, root first."""
    i = 2 if len(name) > 1 and name[1] in "#b" else 1
    root = NOTE[name[0]] + (0 if i == 1 else (1 if name[1] == "#" else -1))
    shape = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "dim": (0, 3, 6)}[name[i:]]
    return [(root + s) % 12 for s in shape]


def parse(text, bar_units):
    """'A4:2 r:1 | ...' -> [(start in units, midi or None, units)]. Checks that every bar adds up."""
    out, pos = [], 0.0
    for b, bar in enumerate(text.split("|")):
        used = 0.0
        for tok in bar.split():
            name, d = tok.split(":")
            out.append((pos + used, None if name == "r" else midi(name), float(d)))
            used += float(d)
        assert abs(used - bar_units) < 1e-6, f"bar {b + 1} has {used} units: {bar}"
        pos += bar_units
    return out


TABLES = {}


def table(voice, f):
    """One cycle, with only the harmonics that fit under the voice's ceiling."""
    amps, ceiling = {
        "pulse": (lambda k: 2 / (np.pi * k) * np.sin(np.pi * k * 0.25), 6500),
        "square": (lambda k: (k % 2) / k, 5500),
        "tri": (lambda k: (k % 2) * (-1) ** ((k - 1) // 2) / k ** 2 + (0.07 / k if k < 12 else 0), 2400),
        "reed": (lambda k: (1.0, 0.75, 0.62, 0.3, 0.34, 0.14, 0.16, 0.08, 0.06, 0.04)[k - 1] if k <= 10 else 0, 4200),
        "sine": (lambda k: float(k == 1), 9000),
    }[voice]
    count = max(1, int(ceiling / f))
    key = (voice, min(count, 60))
    if key not in TABLES:
        x = np.arange(2048) / 2048 * 2 * np.pi
        w = sum(amps(k) * np.sin(k * x) for k in range(1, key[1] + 1))
        TABLES[key] = np.append(w, w[0]) / np.abs(w).max()
    return TABLES[key]


def osc(voice, f, n, vib=0.0, rate=5.2, late=0.18, phase=0.0):
    t = np.arange(n) / SR
    ff = f * (1 + vib * np.clip((t - late) / 0.15, 0, 1) * np.sin(2 * np.pi * rate * t))
    ph = (np.cumsum(ff) / SR + phase) % 1.0 * 2048
    i = ph.astype(int)
    tb = table(voice, f)
    return tb[i] + (tb[i + 1] - tb[i]) * (ph - i)


def adsr(n, a, d, s, r):
    """n covers the held part; the release is added on the end."""
    t = np.arange(n) / SR
    env = np.minimum(t / a, 1) * (s + (1 - s) * np.exp(-np.maximum(t - a, 0) / d * 3))
    tail = int(r * SR)
    return np.concatenate([env, env[-1] * np.exp(-np.arange(tail) / tail * 5) * np.linspace(1, 0, tail)])


def play_note(voice, m, dur, gate=0.9):
    f, held = hz(m), max(int(dur * gate * SR), 200)

    def go(env, *layers):
        return env * sum(g * osc(v, f * k, len(env), vib, phase=p) for v, k, g, vib, p in layers)

    if voice == "lead":
        return go(adsr(held, 0.006, 0.25, 0.6, 0.06), ("pulse", 1, 0.9, 0.006, 0), ("pulse", 1.004, 0.35, 0.006, 0.3))
    if voice == "reed":  # soft accordion: three reeds slightly out of tune
        return go(adsr(held, 0.035, 0.4, 0.82, 0.09), ("reed", 1, 0.5, 0.003, 0), ("reed", 1.0055, 0.38, 0.003, 0.4),
                  ("reed", 0.9950, 0.38, 0.003, 0.7))
    if voice == "chop":  # short accordion chord
        return go(adsr(held, 0.012, 0.12, 0.35, 0.05), ("reed", 1, 0.6, 0, 0), ("reed", 1.006, 0.5, 0, 0.4))
    if voice == "bass":
        return go(adsr(held, 0.005, 0.3, 0.7, 0.04), ("tri", 1, 1.0, 0, 0), ("square", 1, 0.13, 0, 0))
    if voice == "growl":
        return go(adsr(held, 0.004, 0.16, 0.45, 0.04), ("tri", 1, 0.9, 0, 0), ("pulse", 1.003, 0.36, 0, 0.2))
    if voice == "pluck":
        return go(adsr(held, 0.003, 0.16, 0.12, 0.08), ("square", 1, 0.55, 0, 0), ("sine", 2, 0.25, 0, 0))
    if voice == "bell":
        return go(adsr(held, 0.003, 0.9, 0.05, 0.5), ("sine", 1, 0.8, 0, 0), ("sine", 2.76, 0.25, 0, 0), ("sine", 5.4, 0.06, 0, 0))
    if voice == "pad":
        return go(adsr(held, 0.25, 1.0, 0.8, 0.5), ("reed", 1, 0.4, 0.004, 0), ("reed", 1.007, 0.4, 0.004, 0.5))
    if voice in ("choir", "memory"):
        # choir: detuned voices singing "ah", none of them together. memory: a tune played on something that is winding down.
        env = adsr(held, 0.3, 1.2, 0.85, 0.7) if voice == "choir" else adsr(held, 0.02, 1.4, 0.35, 0.6)
        if voice == "memory":
            return env * (0.7 * osc("sine", f, len(env), 0.014, 0.9, 0) + 0.3 * osc("reed", f * 1.004, len(env), 0.011, 0.7, 0)
                          + 0.2 * osc("sine", f * 2.76, len(env), 0.014, 0.9, 0) * np.exp(-np.arange(len(env)) / SR * 5))
        x = sum(osc("pulse", f * k, len(env), 0.007, rate, 0.1, p) for k, rate, p in
                ((0.990, 4.1, 0), (0.996, 5.3, 0.2), (1.0, 4.7, 0.45), (1.008, 5.9, 0.6), (1.013, 3.7, 0.85)))
        return env * (bandpass(x, 540, 900, 3) + bandpass(x, 1000, 1350, 3) * 0.55 + bandpass(x, 60, 420) * 0.55) * 0.5
    raise KeyError(voice)


def drum(kind):
    if kind == "k":
        return drive(thump(0.22, 165, 46, 0.17, 4) + noise(0.22, 300, 1800) * decay(7040, 0.012) * 0.3, 1.5)
    if kind == "K":  # stomp on a deck
        return drive(thump(0.34, 140, 40, 0.26, 4) + noise(0.34, 80, 700) * decay(10880, 0.08) * 0.7, 1.8)
    if kind == "s":
        return noise(0.17, 500, 5200) * decay(5440, 0.1) * 0.75 + thump(0.17, 240, 150, 0.08) * 0.6
    if kind == "c":  # clap from a crew
        x = noise(0.16, 600, 3400)
        return sum(np.roll(x * decay(5120, 0.05), int(k * 0.011 * SR)) for k in range(3)) * 0.4
    if kind == "h":
        return noise(0.045, 3800, 9500) * decay(1440, 0.028) * 0.7
    if kind == "o":
        return noise(0.16, 3400, 9000) * decay(5120, 0.13) * 0.6
    if kind == "t":
        return thump(0.24, 190, 88, 0.17, 2)
    if kind == "w":
        return (np.sin(2 * np.pi * 640 * tt(0.06)) + 0.5 * np.sin(2 * np.pi * 985 * tt(0.06))) * decay(1920, 0.035) * 0.6
    if kind == "a":  # anchor chain dropped on iron
        return clang(0.4, [174, 283, 467, 721], 0.28) * 0.6 + noise(0.4, 300, 2200) * decay(12800, 0.05) * 0.4
    if kind == "G":  # something enormous landing
        return drive(thump(1.8, 125, 25, 1.4, 5) + noise(1.8, 40, 500) * decay(57600, 0.35) * 0.7 + clang(1.8, [73, 117, 174, 268], 1.1) * 0.22, 2.0)
    raise KeyError(kind)


class Song:
    def __init__(self, unit, bar_units, bars, tail=0.0):
        self.unit, self.bar_units, self.bars = unit, bar_units, bars
        self.n = int(round(unit * bar_units * bars * SR)) + int(tail * SR)
        self.wrap = tail == 0.0
        self.dry, self.wet = np.zeros(self.n), np.zeros(self.n)
        self.kit = {}
        self.origin = 0

    def meter(self, bar_units, origin):
        """The same song counted in bars of another length, with bar 0 at `origin` units."""
        view = copy.copy(self)
        view.bar_units, view.origin = bar_units, origin
        return view

    def add(self, sig, units, gain, echo=0.0):
        i = int(round((units + self.origin) * self.unit * SR))
        idx = np.arange(i, i + len(sig))
        if self.wrap:
            idx %= self.n
        else:
            idx, sig = idx[idx < self.n], sig[:max(0, self.n - i)]
        np.add.at(self.dry, idx, sig * gain)
        if echo:
            np.add.at(self.wet, idx, sig * gain * echo)

    def tune(self, text, bar, voice, gain, octave=0, echo=0.25, gate=0.9, harmony=None):
        """harmony: the chord list; plays the nearest chord note at least a third below instead."""
        for at, m, d in parse(text, self.bar_units):
            if m is None:
                continue
            if harmony:
                pcs = chord(harmony[int(at // self.bar_units) % len(harmony)])
                m = next(x for x in range(m - 3, m - 13, -1) if x % 12 in pcs)
            sig = play_note(voice, m + 12 * octave, d * self.unit, gate)
            strong = 1.0 if at % self.bar_units == 0 else 0.93
            self.add(sig, bar * self.bar_units + at, gain * strong * rng.uniform(0.96, 1.04), echo)

    def bass(self, chords, bar, pattern, gain, voice="bass", low=33, gate=0.85):
        """pattern: [(unit, step, units)], step r root, f fifth, o octave, t third, or a semitone offset."""
        for b, name in enumerate(chords):
            pcs = chord(name)
            root = low + (pcs[0] - low) % 12
            for at, step, d in pattern:
                m = root + {"r": 0, "f": (pcs[2] - pcs[0]) % 12, "o": 12, "t": (pcs[1] - pcs[0]) % 12}.get(step, step if isinstance(step, int) else 0)
                self.add(play_note(voice, m, d * self.unit, gate), (bar + b) * self.bar_units + at, gain * BASS_LEVEL)

    def comp(self, chords, bar, hits, d, gain, voice="chop", low=55, echo=0.1):
        for b, name in enumerate(chords):
            notes = [low + (pc - low) % 12 for pc in chord(name)[:3]]
            for at in hits:
                for m in notes:
                    self.add(play_note(voice, m, d * self.unit), (bar + b) * self.bar_units + at, gain, echo)

    def arp(self, chords, bar, steps, d, gain, voice="pluck", low=62, echo=0.35):
        """steps: indexes into the chord, going up through octaves; None rests."""
        for b, name in enumerate(chords):
            pcs = chord(name)[:3]
            ladder = sorted(low + (pc - low) % 12 + 12 * o for pc in pcs for o in (0, 1))
            for i, s in enumerate(steps):
                if s is not None:
                    self.add(play_note(voice, ladder[s], d * self.unit), (bar + b) * self.bar_units + i * d, gain, echo)

    def drums(self, bar, bars, rows, gain=1.0, fill=None):
        """rows: {'k': 'x..x..'}; X hits harder. fill replaces the last bar."""
        for b in range(bars):
            use = fill if fill and b == bars - 1 else rows
            for kind, row in use.items():
                step = self.bar_units / len(row)
                if kind not in self.kit:
                    self.kit[kind] = drum(kind)
                for i, ch in enumerate(row):
                    if ch in "xX-":
                        g = {"x": 0.8, "X": 1.0, "-": 0.4}[ch]
                        self.add(self.kit[kind], (bar + b) * self.bar_units + i * step, gain * DRUM_LEVEL * g * rng.uniform(0.92, 1.0))

    def finish(self, echo_units, feedback=0.36, hi=8500):
        pad = 0 if self.wrap else SR // 4  # room for the filters, so a sting's end can't leak into its start
        wet = np.pad(self.wet, (pad, pad))
        out, tap = np.pad(self.dry, (pad, pad)), bandpass(wet, 250, 2600)
        shift = int(echo_units * self.unit * SR)
        for k in range(1, 6):
            if self.wrap:
                out += np.roll(tap, k * shift) * feedback ** (k - 1)
            elif k * shift < self.n:
                out[k * shift:] += tap[:len(tap) - k * shift] * feedback ** (k - 1)
        return bandpass(out, 38, hi)[pad:]


# ------------------------------------------------------------------ the tunes (all original)
SIX = [(0, "r", 2), (2, "o", 1), (3, "f", 2), (5, "o", 1)]
GALLOP = [(0, "r", 1), (1, "r", 1), (2, "o", 1), (3, "r", 1), (4, "f", 1), (5, "o", 1)]


def m_title():
    s = Song(60 / 50 / 3, 6, 32)
    ca = ["Dm", "Dm", "C", "Am", "Bb", "F", "C", "Dm"]
    a = ("A4:3 D5:2 E5:1 | F5:4 E5:1 D5:1 | E5:3 C5:3 | A4:5 r:1 | "
         "D5:3 F5:2 G5:1 | A5:4 G5:1 F5:1 | G5:2 F5:1 E5:2 C5:1 | D5:5 r:1")
    cb = ["F", "C", "Dm", "Bb", "Gm", "Dm", "A", "Dm"]
    b = ("A5:3 C6:2 A5:1 | G5:4 E5:1 G5:1 | F5:2 E5:1 D5:3 | D5:3 F5:3 | "
         "G5:3 Bb5:2 A5:1 | A5:3 F5:3 | E5:2 F5:1 E5:2 C#5:1 | D5:5 r:1")
    slow = [(0, "r", 3), (3, "f", 3)]
    s.tune(a, 0, "reed", 0.34, -1, 0.4)
    s.bass(ca, 0, [(0, "r", 6)], 0.34)
    s.tune(a, 8, "reed", 0.32, 0, 0.4)
    s.arp(ca, 8, [0, 1, 2, 3, 2, 1], 1, 0.13)
    s.bass(ca, 8, slow, 0.38)
    s.comp(ca, 8, [0], 6, 0.05, "pad", 53)
    s.tune(b, 16, "reed", 0.34, 0, 0.4)
    s.tune(b, 16, "lead", 0.12, 0, 0.4, harmony=cb)
    s.arp(cb, 16, [0, 2, 3, 4, 3, 2], 1, 0.13)
    s.bass(cb, 16, slow, 0.42)
    s.comp(cb, 16, [0], 6, 0.07, "pad", 53)
    s.drums(16, 8, {"K": "x.....", "w": "...-.."}, 0.3)
    s.tune(a, 24, "lead", 0.2, 0, 0.5)
    s.tune(a, 24, "reed", 0.15, -1, 0.3, harmony=ca)
    s.bass(ca, 24, slow, 0.38)
    s.comp(ca, 24, [0], 6, 0.06, "pad", 53)
    s.arp(ca, 24, [None, 4, None, None, 3, None], 1, 0.11, "bell", 62)
    out = s.finish(3, 0.42, 6500)
    swell = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(s.n) / s.n * 9)  # nine waves per loop
    return out + noise(s.n / SR, 120, 900)[:s.n] * (0.025 + 0.05 * swell ** 2)


def m_wreck(calm=False):
    s = Song(60 / 116 / 3, 6, 56)
    ca = ["Am", "Am", "G", "G", "Am", "F", "Em", "Am"]
    a1 = ("A4:2 C5:1 E5:2 D5:1 | C5:2 B4:1 A4:3 | B4:2 D5:1 G5:2 D5:1 | D5:1 C5:1 B4:1 G4:3 | "
          "A4:2 C5:1 E5:2 A5:1 | A5:2 G5:1 F5:2 E5:1 | E5:1 D5:1 C5:1 B4:2 G4:1 | A4:3 A4:2 r:1")
    a2 = ("A4:2 C5:1 E5:2 D5:1 | C5:2 B4:1 A4:3 | B4:2 D5:1 G5:2 D5:1 | D5:1 C5:1 B4:1 G4:3 | "
          "A4:2 C5:1 E5:2 A5:1 | A5:2 G5:1 F5:2 A5:1 | G5:1 E5:1 D5:1 B4:2 D5:1 | A4:4 E5:1 G5:1")
    cb = ["F", "C", "Dm", "Am", "F", "C", "E", "Am"]
    b = ("A5:3 C6:2 A5:1 | G5:3 E5:3 | F5:2 E5:1 D5:2 F5:1 | E5:4 C5:1 D5:1 | "
         "A5:3 C6:2 B5:1 | G5:2 A5:1 G5:2 E5:1 | G#5:2 B5:1 E5:2 D5:1 | C5:2 B4:1 A4:3")
    cc = ["Am", "Am", "F", "F", "Dm", "Dm", "E", "E"]
    c = ("E5:6 | D5:3 C5:3 | C5:6 | A4:4 B4:1 C5:1 | F5:6 | E5:3 D5:3 | B4:6 | G#4:3 B4:3")
    if calm:  # same tune, same bars, nobody fighting
        for bar, ch, tune, voice, octave in ((0, ca, a1, "reed", -1), (8, ca, a2, "reed", 0), (16, cb, b, "bell", 0), (24, cb, b, "reed", -1),
                                             (32, cc, c, "bell", 0), (40, ca, a1, "bell", 0), (48, cb, b, "reed", -1)):
            s.tune(tune, bar, voice, 0.2, octave, 0.45)
            s.comp(ch, bar, [0], 6, 0.06, "pad", 53)
            s.bass(ch, bar, [(0, "r", 5)] if bar % 16 else [(0, "r", 3), (3, "f", 2)], 0.4)
            s.arp(ch, bar, [None, 2, 3, None, 4, 3], 1, 0.08)
            s.drums(bar, 8, {"K": "x.....", "w": "...-.."}, 0.24)
        return s.finish(3, 0.42, 6500)
    beat = {"k": "X..x..", "s": "...X..", "h": "x-xx-x"}
    fill = {"k": "X..x..", "s": "..xXxX", "t": "xxx..."}
    s.tune(a1, 0, "lead", 0.27)
    s.bass(ca, 0, SIX, 0.44)
    s.comp(ca, 0, [2, 5], 0.8, 0.06)
    s.drums(0, 8, {"K": "X..x..", "c": "...x..", "h": "..x..x"}, 0.5, fill)
    s.tune(a2, 8, "lead", 0.27)
    s.tune(a2, 8, "reed", 0.13, 0, harmony=ca)
    s.bass(ca, 8, SIX, 0.46)
    s.comp(ca, 8, [1, 2, 4, 5], 0.7, 0.055)
    s.drums(8, 8, beat, 0.5, fill)
    for bar in (16, 24):
        s.tune(b, bar, "reed", 0.3)
        s.tune(b, bar, "lead", 0.13 if bar == 16 else 0.17, 0, harmony=cb)
        s.bass(cb, bar, GALLOP, 0.42)
        s.comp(cb, bar, [2, 5], 0.8, 0.06)
        s.drums(bar, 8, beat, 0.52, fill)
    s.tune(c, 32, "reed", 0.24, -1, 0.35)
    s.arp(cc, 32, [0, 2, 3, 4, 3, 2], 1, 0.13)
    s.bass(cc, 32, [(0, "r", 1), (3, "r", 1), (5, "f", 1)], 0.48)
    s.drums(32, 8, {"K": "X..x..", "a": "x.....", "w": "..-..-"}, 0.46, {"K": "X..X..", "s": "xxxxxX"})
    s.tune(a1, 40, "lead", 0.27)
    s.tune(a1, 40, "reed", 0.15, 0, harmony=ca)
    s.bass(ca, 40, GALLOP, 0.44)
    s.comp(ca, 40, [2, 5], 0.8, 0.06)
    s.drums(40, 8, beat, 0.52, fill)
    s.tune(b, 48, "lead", 0.24)
    s.tune(b, 48, "reed", 0.2, -1)
    s.arp(cb, 48, [0, 2, 3, 4, 3, 2], 1, 0.07)
    s.bass(cb, 48, GALLOP, 0.44)
    s.drums(48, 8, beat, 0.54, fill)
    return s.finish(2, 0.3)


def m_reef(calm=False):
    s = Song(60 / 132 / 2, 8, 40)
    ca = ["Em", "D", "Em", "A", "Em", "G", "D", "Em"]
    a = ("E5:3 G5:3 F#5:2 | D5:3 F#5:3 A5:2 | B5:3 A5:1 G5:2 F#5:2 | E5:3 C#5:3 A4:2 | "
         "E5:3 G5:3 B5:2 | D6:2 B5:2 G5:2 A5:2 | F#5:3 E5:1 D5:2 F#5:2 | E5:6 r:2")
    cb = ["C", "D", "Em", "Em", "C", "D", "B", "B"]
    b = ("r:2 G5:2 E5:2 G5:2 | A5:3 F#5:3 D5:2 | B5:4 G5:2 E5:2 | G5:6 F#5:2 | "
         "E5:2 G5:2 C6:3 B5:1 | A5:3 B5:3 A5:2 | F#5:3 D#5:3 B4:2 | D#5:2 F#5:2 B5:4")
    cc = ["Em", "Em", "Am", "Am", "C", "C", "B", "B"]
    c = "E5:8 | F#5:4 G5:4 | A5:8 | G5:4 E5:4 | C5:8 | D5:4 E5:4 | F#5:8 | D#5:4 F#5:4"
    push = [(0, "r", 1.5), (1.5, "r", 1.5), (3, "o", 1), (4, "r", 1), (5, "f", 1), (6, "o", 1), (7, "f", 1)]
    beat = {"k": "X..x..x.", "s": "..X...X.", "h": "x-x-x-xx"}
    fill = {"k": "X..x....", "s": "..X.xxXx", "t": "....x.x."}
    bub = [0, 2, 4, 3, 5, 3, 4, 2]
    if calm:
        for bar, ch, tune, voice in ((0, ca, a, "bell"), (8, ca, a, "reed"), (16, cb, b, "bell"), (24, cb, b, "reed"), (32, cc, c, "bell")):
            s.tune(tune, bar, voice, 0.2, 0 if voice == "bell" else -1, 0.5)
            s.arp(ch, bar, [0, None, 4, 3, None, 3, 4, None], 1, 0.13, "pluck", 62 if bar < 32 else 57)
            s.comp(ch, bar, [0], 8, 0.055, "pad", 55)
            s.bass(ch, bar, [(0, "r", 5), (5, "f", 3)], 0.38)
            s.drums(bar, 8, {"K": "x.......", "w": "...-..-."}, 0.24)
        return s.finish(3, 0.48, 6500)
    s.arp(ca, 0, bub, 1, 0.16)
    s.tune(a, 0, "lead", 0.21)
    s.bass(ca, 0, push, 0.42)
    s.drums(0, 8, {"k": "X..x..x.", "w": "..x..x.-", "h": "x-x-x-x-"}, 0.5, fill)
    s.arp(ca, 8, bub, 1, 0.12)
    s.tune(a, 8, "lead", 0.21)
    s.tune(a, 8, "reed", 0.17, 0, harmony=ca)
    s.bass(ca, 8, push, 0.44)
    s.drums(8, 8, beat, 0.52, fill)
    for bar in (16, 24):
        s.tune(b, bar, "reed", 0.31)
        s.arp(cb, bar, [0, None, 2, 3, None, 4, 3, 2], 1, 0.13)
        if bar == 24:
            s.tune(b, bar, "lead", 0.17, 0, harmony=cb)
        s.comp(cb, bar, [2, 5], 0.8, 0.05)
        s.bass(cb, bar, push, 0.44)
        s.drums(bar, 8, beat, 0.52, fill)
    s.tune(c, 32, "reed", 0.23, 0, 0.4)
    s.arp(cc, 32, [0, 2, 3, 5, 4, 3, 2, 3], 1, 0.18, "pluck", 57)
    s.arp(cc, 32, [None, None, 5, None, None, 4, None, None], 1, 0.12, "bell", 62)
    s.bass(cc, 32, [(0, "r", 3), (3, "r", 3), (6, "f", 2)], 0.44)
    s.drums(32, 8, {"k": "X..x..x.", "w": "..-..x..", "h": "....-..."}, 0.46, {"k": "X...X...", "s": "x.x.xxxX"})
    return s.finish(3, 0.4)


def m_trench(calm=False):
    s = Song(60 / 100 / 3, 12, 32)
    ca = ["Cm", "Cm", "Db", "Cm", "Ab", "Fm", "Db", "G"]
    a = ("C4:3 Eb4:2 Db4:1 C4:6 | G4:3 F4:2 Eb4:1 F4:3 Eb4:3 | Db4:3 F4:3 Ab4:4 G4:2 | G4:6 Eb4:3 C4:3 | "
         "C5:5 Bb4:1 Ab4:3 Eb4:3 | F4:3 Ab4:3 G4:2 F4:1 Eb4:3 | F4:3 Db4:3 Ab3:3 Db4:3 | D4:3 B3:3 G3:6")
    cb = ["Fm", "Cm", "Db", "Ab", "Fm", "Cm", "Ddim", "G"]
    b = ("C5:6 Ab4:3 F4:3 | Eb5:5 D5:1 C5:6 | Db5:6 Ab4:3 F4:3 | C5:3 Bb4:3 Ab4:6 | "
         "F5:6 C5:3 Ab4:3 | G5:5 F5:1 Eb5:6 | D5:3 Eb5:2 D5:1 C5:3 Ab4:3 | B4:6 G4:6")
    cc = ["Cm", "Cm", "Db", "Db", "Cm", "Cm", "Db", "G"]
    c = ("G5:3 r:3 C5:3 r:3 | r:6 Eb5:3 r:3 | Ab5:3 r:3 Db5:3 r:3 | r:6 F5:3 r:3 | "
         "G5:3 r:3 Eb5:3 r:3 | r:3 C5:3 G4:3 r:3 | Ab5:3 r:3 F5:3 r:3 | D5:3 r:3 B4:3 r:3")
    if calm:
        for bar, ch, tune, voice, octave in ((0, ca, a, "reed", 0), (8, ca, a, "bell", 1), (16, cb, b, "reed", -1), (24, cc, c, "bell", 0)):
            s.tune(tune, bar, voice, 0.22, octave, 0.55)
            s.comp(ch, bar, [0], 12, 0.08, "pad", 43)
            s.comp(ch, bar, [6], 6, 0.03, "pad", 55)
            s.bass(ch, bar, [(0, "r", 5), (6, "r", 3), (9, "f", 3)], 0.42, "bass", 31)
            s.drums(bar, 8, {"K": "x.-.........", "w": ".........-.."}, 0.3, {"K": "x.-.........", "a": "......-....."})
        return s.finish(4, 0.5, 5500)
    grind = [(0, "r", 1), (1, "r", 1), (2, "r", 1), (3, "o", 1), (4, "r", 1), (5, 1, 1),
             (6, "r", 1), (7, "r", 1), (8, "r", 1), (9, "f", 1), (10, "r", 1), (11, 1, 1)]
    stomp = {"K": "X.....x.....", "a": "...X.....X..", "h": "x-xx-xx-xx-x"}
    fill = {"K": "X.....X..X..", "t": "...xxx...xxx", "a": "......X....."}
    s.tune(a, 0, "reed", 0.36, 0, 0.3)
    s.bass(ca, 0, grind, 0.4, "growl", 31)
    s.drums(0, 8, stomp, 0.52, fill)
    s.tune(a, 8, "reed", 0.33, 0, 0.3)
    s.tune(a, 8, "lead", 0.17, 1, 0.35)
    s.bass(ca, 8, grind, 0.4, "growl", 31)
    s.comp(ca, 8, [3, 9], 2, 0.06, "chop", 50)
    s.drums(8, 8, dict(stomp, k="..x..x..x..x"), 0.52, fill)
    s.tune(b, 16, "lead", 0.27, 0, 0.35)
    s.tune(b, 16, "reed", 0.2, 0, 0.3, harmony=cb)
    s.comp(cb, 16, [0], 12, 0.07, "pad", 48)
    s.bass(cb, 16, grind, 0.42, "growl", 31)
    s.drums(16, 8, {"K": "X..x..X..x..", "s": "...X.....X..", "h": "x-xx-xx-xx-x"}, 0.54, fill)
    s.tune(c, 24, "bell", 0.24, 0, 0.6)
    s.comp(cc, 24, [0], 12, 0.08, "pad", 43)
    s.bass(cc, 24, [(0, "r", 1), (2, "r", 1), (3, "r", 1), (5, 1, 1), (6, "r", 1), (8, "r", 1), (9, "r", 1), (11, 1, 1)], 0.42, "growl", 31)
    s.drums(24, 8, {"K": "X.....x.....", "a": "...x........", "w": "........-..-"}, 0.5, {"K": "X..X..X..X..", "s": "......xxxxxX"})
    return s.finish(4, 0.45, 7000)


def m_boss():
    s = Song(60 / 150 / 3, 6, 72)
    ca = ["Dm", "Dm", "Bb", "A", "Dm", "Gm", "A", "Dm"]
    a = ("D5:1 E5:1 F5:1 A5:2 F5:1 | E5:1 F5:1 E5:1 D5:3 | D5:1 F5:1 Bb5:1 A5:2 F5:1 | E5:1 C#5:1 E5:1 A4:3 | "
         "D5:1 E5:1 F5:1 A5:2 D6:1 | Bb5:2 A5:1 G5:2 Bb5:1 | A5:1 G5:1 E5:1 C#5:2 E5:1 | D5:3 D5:2 r:1")
    cb = ["Bb", "C", "Dm", "Dm", "Bb", "Gm", "A", "A"]
    b = ("F5:3 Bb5:3 | G5:2 A5:1 Bb5:2 G5:1 | A5:4 F5:1 G5:1 | A5:2 F5:1 D5:3 | "
         "F5:3 D6:3 | Bb5:2 A5:1 G5:2 F5:1 | E5:2 F5:1 G5:2 E5:1 | C#5:3 A5:3")
    cc = ["Dm", "Dm", "Eb", "Eb", "Dm", "Dm", "Eb", "A"]
    c = ("D5:1 r:2 D5:1 r:2 | A5:1 G#5:1 A5:1 F5:3 | Eb5:1 r:2 Eb5:1 r:2 | Bb5:1 A5:1 Bb5:1 G5:3 | "
         "D5:1 r:2 D5:1 r:2 | D6:1 C#6:1 D6:1 A5:3 | G5:1 Bb5:1 G5:1 Eb5:3 | E5:1 C#5:1 E5:1 A5:3")
    cd = ["A", "A", "Bb", "Bb", "A", "A", "Bb", "A"]
    d = ("A4:3 C#5:3 | E5:3 G5:3 | F5:3 D5:3 | Bb4:3 D5:3 | C#5:3 E5:3 | G5:3 A5:3 | "
         "Bb5:2 A5:1 G5:2 F5:1 | E5:1 F5:1 E5:1 C#5:3")
    beat = {"k": "X.xX.x", "s": "...X..", "h": "xxxxxx"}
    hard = {"k": "X.xX.x", "s": "..-X.x", "h": "x.xx.x", "a": "x....."}
    fill = {"k": "X..X..", "s": "xxxXXX", "t": "xx...."}
    for bar, full in ((0, 0), (8, 1), (24, 1)):
        s.tune(a, bar, "lead", 0.27, 0, 0.18)
        if full:
            s.tune(a, bar, "reed", 0.17, 0, 0.1, harmony=ca)
        s.bass(ca, bar, GALLOP, 0.44, "growl")
        s.comp(ca, bar, [0, 3] if full else [2, 5], 0.8, 0.06)
        s.drums(bar, 8, beat, 0.52, fill)
    for bar in (16, 48, 56):
        s.tune(b, bar, "reed", 0.3, 0, 0.2)
        s.tune(b, bar, "lead", 0.2, 0, 0.2, harmony=cb if bar != 56 else None)
        s.arp(cb, bar, [0, 2, 4, 3, 4, 2], 1, 0.08)
        s.bass(cb, bar, GALLOP, 0.44, "growl")
        s.drums(bar, 8, hard, 0.52, fill)
    for bar in (32, 40):
        s.tune(c, bar, "lead", 0.27, 0, 0.25)
        s.tune(c, bar, "reed", 0.2, -1, 0.1)
        s.bass(cc, bar, [(0, "r", 1), (1, "r", 1), (2, 1, 1), (3, "r", 1), (4, "r", 1), (5, 1, 1)], 0.44, "growl")
        s.drums(bar, 8, {"K": "X..X..", "h": "-.x-.x"} if bar == 32 else beat, 0.54, fill)
    s.tune(d, 64, "reed", 0.28, 0, 0.3)
    s.comp(cd, 64, [0], 6, 0.07, "pad", 50)
    s.bass(cd, 64, [(k, "r", 1) for k in range(6)], 0.42, "growl")
    s.drums(64, 4, {"K": "X..X.."}, 0.52)
    s.drums(68, 4, {"K": "X..X..", "s": "--x--x"}, 0.52, {"k": "X..X..", "s": "xxxXXX"})
    return s.finish(2, 0.28)


def m_shop():
    s = Song(60 / 108 / 2, 4, 48)
    ca = ["G", "G", "C", "G", "Em", "A7", "D7", "G"]
    a = ("D5:1 G5:1 B5:1 A5:.5 G5:.5 | D5:1 E5:.5 D5:.5 B4:2 | C5:1 E5:1 G5:1 F#5:.5 E5:.5 | D5:2 B4:1 r:1 | "
         "G5:1 F#5:.5 G5:.5 B5:1 G5:1 | A5:1 G5:.5 A5:.5 C#6:1 A5:1 | C6:1 B5:.5 A5:.5 F#5:1 D5:1 | G5:2 G5:1 r:1")
    cb = ["Eb", "Bb", "Cm", "D", "G", "Eb", "A7", "D7"]
    b = ("G5:1.5 F5:.5 Eb5:1 G5:1 | F5:1 D5:1 Bb4:2 | Eb5:1 C5:1 G5:1 Eb5:1 | F#5:1 A5:1 D5:2 | "
         "B5:1.5 A5:.5 G5:1 D5:1 | G5:1 Bb5:1 Eb5:2 | E5:1 G5:1 C#5:1 E5:1 | D5:1 r:1 F#5:.5 E5:.5 D5:1")
    oom = [(0, "r", 1), (2, "f", 1)]
    beat = {"k": "x.......", "w": "..x...x-", "h": "..-...-."}
    end = {"k": "x...x...", "w": "x.xx.x.x"}
    s.tune(a, 0, "reed", 0.32, 0, 0.12, 0.75)
    s.tune(a, 8, "lead", 0.23, 0, 0.12, 0.7)
    s.tune(a, 8, "reed", 0.16, 0, 0.1, 0.7, harmony=ca)
    s.tune(b, 16, "reed", 0.32, 0, 0.15, 0.8)
    s.arp(cb, 16, [None, 3, None, 4, None, 5, None, 4], 0.5, 0.12, "pluck", 67)
    s.tune(a, 24, "bell", 0.26, 0, 0.3, 0.9)
    s.tune(a, 24, "reed", 0.15, -1, 0.1, 0.6)
    s.tune(a, 32, "bass", 0.55, -3, 0.0, 0.7)  # the tuba player gets a turn
    s.tune(b, 40, "lead", 0.22, 0, 0.15, 0.75)
    s.tune(b, 40, "reed", 0.2, 0, 0.1, 0.75, harmony=cb)
    for bar, ch in ((0, ca), (8, ca), (16, cb), (24, ca), (32, ca), (40, cb)):
        if bar != 32:
            s.bass(ch, bar, oom, 0.46, "bass", 31, 0.7)
        s.comp(ch, bar, [1, 3], 0.7, 0.075)
        s.drums(bar, 8, beat, 0.5, end)
    out = s.finish(1.5, 0.2)
    # Wonky: the whole band drifts slightly sharp and flat, a whole number of times per loop.
    x = np.arange(s.n)
    warp = x + 26 * np.sin(2 * np.pi * x / s.n * 29) + 9 * np.sin(2 * np.pi * x / s.n * 71)
    i = np.floor(warp).astype(int)
    fr = warp - i
    return out[i % s.n] * (1 - fr) + out[(i + 1) % s.n] * fr


def m_victory():
    s = Song(60 / 120 / 3, 6, 6, 2.0)
    ch = ["Dm", "Bb", "C", "D", "D", "D"]
    t = "D5:2 E5:1 F5:2 A5:1 | Bb5:2 A5:1 Bb5:2 D6:1 | C6:2 G5:1 C6:2 E6:1 | D6:6 | r:3 A5:1 D6:1 F#5:1 | D6:6"
    s.tune(t, 0, "lead", 0.26, 0, 0.3)
    s.tune(t, 0, "reed", 0.24, 0, 0.2, harmony=ch)
    s.bass(ch[:3], 0, SIX, 0.46)
    s.bass(["D"], 3, [(0, "r", 6)], 0.46)
    s.bass(["D"], 5, [(0, "r", 6)], 0.5)
    s.comp(["D"], 3, [0], 9, 0.12, "pad", 54)
    s.comp(["D"], 5, [0], 6, 0.14, "pad", 54)
    s.drums(0, 3, {"k": "X..x..", "s": "...X.x", "h": "x-xx-x"}, 0.5)
    s.drums(3, 1, {"K": "X.....", "a": "x....."}, 0.55)
    s.drums(4, 1, {"s": "...xxx"}, 0.5)
    s.drums(5, 1, {"K": "X.....", "a": "X....."}, 0.6)
    return s.finish(2, 0.35)


def m_defeat():
    s = Song(60 / 66 / 3, 6, 3, 2.2)
    t = "A4:2 F4:1 E4:2 D4:1 | Bb3:3 A3:3 | D4:6"
    s.tune(t, 0, "reed", 0.38, 0, 0.45)
    s.tune(t, 0, "lead", 0.1, 1, 0.4)
    s.bass(["Dm", "Gm", "Dm"], 0, [(0, "r", 6)], 0.5)
    s.comp(["Dm", "Gm", "Dm"], 0, [0], 6, 0.08, "pad", 50)
    s.drums(0, 3, {"K": "x....."}, 0.5)
    return s.finish(3, 0.45, 5500)


def m_wreck_calm():
    return m_wreck(True)


def m_reef_calm():
    return m_reef(True)


def m_trench_calm():
    return m_trench(True)


def m_drop():
    """Sinking. Starts almost empty, gathers, and ends on a chord that wants the next depth to begin."""
    s = Song(60 / 54 / 3, 6, 12)
    ch = ["Dm", "Dm", "Bb", "Bb", "F", "F", "Gm", "Gm", "Bb", "C", "A", "A"]
    t = ("r:6 | r:3 A5:3 | D6:6 | F5:3 Bb5:3 | A5:6 | C6:3 A5:3 | Bb5:5 A5:1 | G5:6 | "
         "D5:2 F5:1 Bb5:3 | E5:2 G5:1 C6:3 | E6:3 C#6:3 | D6:1 E6:1 C#6:1 A5:3")
    s.tune(t, 0, "bell", 0.3, 0, 0.6)
    s.comp(ch, 0, [0], 6, 0.08, "pad", 50)
    s.arp(ch[:4], 0, [0, None, 3, None, 4, None], 1, 0.12, "pluck", 62, 0.6)
    s.arp(ch[4:8], 4, [0, 2, 3, 4, 3, 2], 1, 0.14, "pluck", 62, 0.5)
    s.arp(ch[8:], 8, [0, 2, 3, 4, 5, 4, 3, 5, 4, 3, 2, 3], 0.5, 0.13, "pluck", 62, 0.4)
    s.bass(ch[:4], 0, [(0, "r", 6)], 0.3)
    s.bass(ch[4:8], 4, [(0, "r", 3), (3, "f", 3)], 0.4)
    s.bass(ch[8:], 8, [(k, "r", 1) for k in range(6)], 0.42)
    for bar in range(8, 12):
        s.tune(t.split("|")[bar], bar, "reed", 0.1 + 0.05 * (bar - 8), 0, 0.3)
    s.drums(2, 6, {"K": "x-...."}, 0.3)  # a heartbeat
    s.drums(8, 2, {"K": "x-.x-.", "h": "--x--x"}, 0.4)
    s.drums(10, 2, {"K": "X-.x-.", "h": "-xx-xx", "t": "...xxx"}, 0.44, {"K": "X..X..", "s": "--xxxX", "t": "xxxxxx"})
    x = np.arange(s.n) / s.n
    rush = sweep_noise(s.n / SR, 220, 1300)[:s.n] * x ** 2.2 * np.minimum(1, (1 - x) * 60)
    return s.finish(3, 0.5, 7500) + rush * 0.16


# The Sleeper plays its slow opening once, then loops from inside the frantic part. In units of 0.19 s:
# 0 slow, 16 to a bar; 128 uneven, 7+7+7+5; 232 frantic in 7; 344 the slow theme over it; 440 a climb in 5; 496 frantic again.
SLEEPER_UNIT, SLEEPER_LOOP, SLEEPER_END = 0.19, 248, 512


def m_sleeper(calm=False):
    s = Song(SLEEPER_UNIT, 1, SLEEPER_END, 1.0)
    slow_part, uneven, wild, theme, climb = s.meter(16, 0), s.meter(26, 128), s.meter(7, 232), s.meter(16, 344), s.meter(5, 440)
    # The title tune, remembered wrongly: same shape, but the notes have slipped.
    c1 = ["Dm", "Dm", "Eb", "Dm", "Bbm", "F#m", "Ab", "A"]
    t1 = ("A3:8 D4:5 Eb4:3 | F4:10 Eb4:3 D4:3 | Eb4:8 Bb3:8 | A3:14 r:2 | "
          "Db4:8 F4:5 Gb4:3 | A4:10 F#4:6 | Ab4:6 Eb4:5 C4:5 | C#4:8 E4:8")
    c2 = ["Dm", "Bbm", "Eb", "A"]
    t2 = ("D5:4 Eb5:3 D5:4 F5:3 Eb5:4 D5:3 A4:5 | Db5:4 F5:3 Db5:4 Gb5:3 F5:4 Db5:3 Bb4:5 | "
          "Eb5:4 G5:3 Eb5:4 Bb5:3 G5:4 Eb5:3 D5:5 | E5:4 C#5:3 E5:4 G5:3 F5:4 E5:3 C#5:5")
    c3 = ["Dm", "Dm", "Eb", "Dm", "Bbm", "Bbm", "Ab", "A"]
    t3 = ("D5:1 Eb5:1 D5:1 A4:1 D5:1 F5:2 | Eb5:1 D5:1 F5:1 Eb5:1 D5:3 | G5:1 F5:1 G5:1 Eb5:1 G5:1 Bb5:2 | A5:1 Ab5:1 A5:1 F5:1 D5:3 | "
          "Db5:1 F5:1 Db5:1 Bb4:1 Db5:1 F5:2 | Gb5:1 F5:1 Db5:1 F5:1 Bb5:3 | Ab5:1 G5:1 Ab5:1 Eb5:1 C5:1 Eb5:2 | E5:1 C#5:1 E5:1 G5:1 E5:1 C#5:2")
    c4 = ["Dm", "Bbm", "F#m", "Eb", "Ab", "A"]
    t4 = "A4:6 D5:6 Eb5:4 | F5:10 Db5:6 | F#5:8 C#5:8 | Eb5:6 G5:6 Bb5:4 | Ab5:10 Eb5:6 | A5:8 C#6:8"
    c5 = ["Dm", "Eb", "Dm", "Eb", "Bbm", "B", "Bbm", "A"]
    t5 = ("D5:1 D5:1 r:1 Eb5:2 | Eb5:1 Eb5:1 r:1 G5:2 | F5:1 F5:1 r:1 A5:2 | G5:1 G5:1 r:1 Bb5:2 | "
          "Bb5:1 Bb5:1 r:1 Db6:2 | B5:1 B5:1 r:1 D#6:2 | Db6:1 Db6:1 r:1 F6:2 | A5:1 C#6:1 E6:1 C#6:2")
    t = np.arange(s.n) / SR
    drone = sum(g * np.sin(2 * np.pi * f * t + p) for f, g, p in ((36.7, 0.5, 0), (73.42, 0.4, 1), (73.9, 0.35, 2), (110.1, 0.16, 0), (155.6, 0.05, 3)))

    if calm:  # the same harmony, asleep
        slow_part.tune(t1, 0, "memory", 0.24, 1, 0.6)
        slow_part.comp(c1, 0, [0], 16, 0.06, "choir", 45, 0.3)
        uneven.tune("A4:14 D5:7 Eb5:5 | F5:21 r:5 | Eb5:14 Bb4:12 | A4:21 r:5", 0, "memory", 0.2, 0, 0.6)
        uneven.comp(c2, 0, [0], 26, 0.06, "choir", 45, 0.3)
        for at in (232, 496):
            half = s.meter(14, at)
            half.tune("A4:7 D5:4 Eb5:3 | F5:14 | Eb5:7 Bb4:7 | A4:14 | Db5:7 F5:4 Gb5:3 | F5:14 | Eb5:7 C5:7 | C#5:14", 0, "memory", 0.2, 0, 0.6)
            half.comp(["Dm", "Eb", "Bbm", "Ab"] * 2, 0, [0], 14, 0.055, "choir", 45, 0.3)
        theme.tune(t4, 0, "memory", 0.2, 0, 0.6)
        theme.comp(c4, 0, [0], 16, 0.06, "choir", 45, 0.3)
        s.meter(10, 440).comp(["Dm", "Dm", "Bbm", "Bbm"], 0, [0], 10, 0.055, "choir", 45, 0.3)
        s.meter(16, 480).comp(["A"], 0, [0], 16, 0.06, "choir", 45, 0.3)
        # One breath is 33 units, so eight of them fit the looped part exactly.
        x = t / SLEEPER_UNIT / 33 % 1
        breath_in = np.abs(np.sin(np.clip(x / 0.42, 0, 1) * np.pi)) ** 1.5
        breath_out = np.abs(np.sin(np.clip((x - 0.5) / 0.5, 0, 1) * np.pi)) ** 1.5 * (1.5 - x)
        for k in range(17):
            for at, g in ((3, 0.34), (5, 0.2)):  # a heart, in no hurry
                s.add(bandpass(np.pad(drum("K"), 4000), 0, 260), k * 33 + at, g)
        out = s.finish(5, 0.5, 5000)[:s.n]
        out += drone * 0.13 * (0.45 + 0.55 * breath_out) + noise(s.n / SR, 260, 900)[:s.n] * breath_in * 0.26 + noise(s.n / SR, 110, 520)[:s.n] * breath_out * 0.42
    else:
        slow_part.tune(t1, 0, "reed", 0.4, -1, 0.4)
        slow_part.tune(t1, 0, "choir", 0.3, 0, 0.4)
        slow_part.comp(c1, 0, [0], 16, 0.13, "choir", 50, 0.3)
        slow_part.bass(c1, 0, [(0, "r", 8), (8, "r", 6), (14, 1, 2)], 0.5, "growl", 26)
        slow_part.drums(0, 4, {"G": "X.......", "a": "....x..."}, 0.5)
        slow_part.drums(4, 4, {"G": "X...x...", "a": "..x...x.", "t": "......xx"}, 0.5, {"G": "X...X...", "t": "x.x.xxxx", "s": "....--xx"})
        uneven.comp(c2, 0, [0, 7, 14, 21], 4, 0.15, "choir", 50, 0.3)
        uneven.tune(t2, 0, "lead", 0.17, 0, 0.35)
        uneven.tune(t2, 0, "reed", 0.2, -1, 0.2)
        uneven.bass(c2, 0, [(0, "r", 2), (2, "r", 2), (4, "r", 1), (5, 1, 2), (7, "r", 2), (9, "r", 2), (11, "r", 1), (12, 1, 2), (14, "r", 2),
                            (16, "r", 2), (18, "f", 1), (19, "f", 2), (21, "r", 2), (23, 1, 1), (24, 1, 1), (25, "r", 1)], 0.46, "growl", 26)
        uneven.drums(0, 2, {"G": "X.............x...........", "K": "X......X......X......X....", "a": "....x......x......x....x..", "h": "-.-.x..-.-.x..-.-.x..-.x.."}, 0.48)
        uneven.drums(2, 2, {"G": "X.............x...........", "K": "X...x..X...x..X...x..X.x..", "s": "....x......x......x....x.x", "h": "xxxxxxxxxxxxxxxxxxxxxxxxxx"}, 0.5,
                     {"G": "X......X......X......X....", "K": "X...x..X...x..X...x..X.x..", "s": "....x......x..--xxxxxxXXXX", "t": "..xx.....xx.....xx.....xxx"})
        _sleeper_wild(wild, 0, c3, t3, False)
        _sleeper_wild(wild, 8, c3, t3, True)
        _sleeper_wild(s.meter(7, 496), 0, c3, t3, False)  # the first bars again, so both sides of the loop point match
        theme.tune(t4, 0, "choir", 0.3, 0, 0.4)
        theme.tune(t4, 0, "reed", 0.3, -1, 0.3)
        theme.tune(t4, 0, "lead", 0.2, 0, 0.35)
        theme.comp(c4, 0, [0], 16, 0.13, "choir", 50, 0.3)
        theme.bass(c4, 0, [(k, "o" if k in (3, 6, 9, 12, 14) else ("r" if k % 2 == 0 else 1), 1) for k in range(16)], 0.42, "growl", 26)
        theme.drums(0, 6, {"G": "X...............", "k": "X..X..X..X..X.X.", "s": "...x..x..x..x.xx", "h": "xxxxxxxxxxxxxxxx"}, 0.5,
                    {"G": "X.......X.......", "k": "X..X..X..X..X.X.", "s": "--x-xx-xxx-xXXXX", "t": "..x..x..x..xxxxx"})
        climb.tune(t5, 0, "lead", 0.25, 0, 0.25)
        climb.tune(t5, 0, "reed", 0.26, -1, 0.15)
        climb.comp(c5, 0, [0, 3], 2, 0.12, "choir", 50, 0.2)
        climb.bass(c5, 0, [(0, "r", 1), (1, "r", 1), (2, 1, 1), (3, "o", 1), (4, 1, 1)], 0.44, "growl", 26)
        climb.drums(0, 8, {"K": "X..X.", "s": "..x.x", "h": "xxxxx"}, 0.52, {"K": "X.XX.", "s": "xXxXX", "t": "xxxxx"})
        last = s.meter(16, 480)
        last.comp(["A"], 0, [0], 15, 0.17, "choir", 50, 0.3)
        last.bass(["A"], 0, [(0, "r", 6), (6, 1, 2), (8, "r", 6), (14, 1, 2)], 0.5, "growl", 26)
        last.drums(0, 1, {"G": "X.......X.......", "t": "xx.xx.xx.xx.xxxx", "s": "....--..--xxxxXX"}, 0.52)
        swell = np.interp(t / SLEEPER_UNIT, [0, 100, 232, 250, 340, 350, 440, 480, 495, 512], [1, 1, 0.6, 0.4, 0.4, 0.8, 0.6, 1, 0.5, 0.4])
        out = s.finish(3, 0.42, 8000)[:s.n] + drone * 0.15 * swell
    a, b = int(round(SLEEPER_LOOP * SLEEPER_UNIT * SR)), int(round(SLEEPER_END * SLEEPER_UNIT * SR))
    out = out[:b]
    fade, w = 1600, np.linspace(0, 1, 1600)
    out[b - fade:b] = out[b - fade:b] * (1 - w) + out[a - fade:a] * w  # the last 50 ms turn into what comes before the loop point
    out[:3200] *= np.linspace(0, 1, 3200)
    return out


def _sleeper_wild(v, bar, chords, tune, full):
    v.tune(tune, bar, "lead", 0.25, 0, 0.2)
    if full:
        v.tune(tune, bar, "reed", 0.2, 0, 0.1, harmony=chords)
        v.comp(chords, bar, [0, 4], 2.4, 0.1, "choir", 50, 0.2)
    v.arp(chords, bar, [0, 2, 4, 1, 3, 5, 4], 1, 0.07)
    v.bass(chords, bar, [(0, "r", 1), (1, "r", 1), (2, "o", 1), (3, "r", 1), (4, 1, 1), (5, "o", 1), (6, 1, 1)], 0.44, "growl", 26)
    v.drums(bar, 8, {"k": "X..x..X..x.x..", "s": "....X.....X..x", "h": "x-xxx-x-xxx-x-"} if full else {"k": "X..x..X..x....", "s": "....X.....X...", "h": "x.x.x.x.x.x.x."},
            0.52, {"k": "X..x..X.......", "s": "....x.x.xxxxXX", "t": "..x..x..x..xxx"})


def m_sleeper_calm():
    return m_sleeper(True)


# ------------------------------------------------------------------ background loops
def slow(n, cycles, phase=0.0, low=0.3):
    """A swell that repeats a whole number of times in the loop, so the seam can't be heard."""
    return low + (1 - low) * (0.5 - 0.5 * np.cos(2 * np.pi * (np.arange(n) / n * cycles + phase)))


def a_wreck():
    s = Song(1.0, 1, 28)
    for at, a, b in ((2.0, 46, 71), (8.6, 82, 58), (14.9, 40, 63), (21.3, 66, 98)):  # the hull settling
        d = 1.6 + rng.random()
        n = int(d * SR)
        s.add(groan(d, [0, d], [a, b], [(230, 1.0), (410, 0.7), (790, 0.3)]) * bell_env(n, 0.5), at, 0.34, 0.5)
        s.add(whale(d, [0, d], [a * 0.9, b * 0.9]) * bell_env(n, 0.45), at, 0.3, 0.3)
    for _ in range(15):  # drips
        f = rng.uniform(620, 1150)
        s.add(blip(0.08, f, f * 1.55, 0.05), rng.uniform(0, 28), rng.uniform(0.1, 0.24), 0.8)
    for at in (6.1, 6.55, 18.7):  # something knocking, a deck away
        s.add(bandpass(np.pad(drum("K"), 4000), 0, 420), at, 0.28, 0.5)
    return s.finish(0.37, 0.5, 4000) + noise(28, 45, 230) * 0.3 * slow(s.n, 3) + noise(28, 200, 700) * 0.06 * slow(s.n, 5, 0.3)


def a_reef():
    s = Song(1.0, 1, 24)
    for _ in range(9):  # strings of bubbles
        at, f = rng.uniform(0, 24), rng.uniform(300, 620)
        for i in range(rng.integers(3, 8)):
            s.add(blip(0.08, f * 1.07 ** i, f * 1.07 ** i * 1.6, 0.06), at + i * rng.uniform(0.05, 0.09), rng.uniform(0.08, 0.2), 0.4)
    for _ in range(60):  # shrimp clicking in the coral
        s.add(noise(0.012, 1200, 4200) * decay(384, 0.005), rng.uniform(0, 24), rng.uniform(0.02, 0.09), 0.3)
    wash = noise(24, 220, 950) * 0.26 * slow(s.n, 4, 0, 0.2) + noise(24, 700, 1900) * 0.06 * slow(s.n, 5, 0.4, 0.1)
    return s.finish(0.21, 0.4, 6000) + wash + noise(24, 60, 260) * 0.2 * slow(s.n, 3, 0.2)


def a_trench():
    s = Song(1.0, 1, 30)
    x = np.arange(s.n) / s.n
    # Drones on whole cycles per loop; the pairs beat slowly against each other.
    drone = sum(g * np.sin(2 * np.pi * round(f * 30) * x) for f, g in
                ((49, 0.5), (49.6, 0.5), (98, 0.34), (98.77, 0.3), (146.8, 0.14), (155.6, 0.1), (233.1, 0.05)))
    for at, f in ((4.0, 196), (12.5, 174.6), (20.2, 207.7), (26.0, 164.8)):  # a hull somewhere, giving way
        n = int(2.6 * SR)
        s.add(whale(2.6, [0, 1.2, 2.6], [f, f * 0.94, f * 0.7], (1, 0.3, 0.1)) * bell_env(n, 0.3), at, 0.1, 0.8)
        s.add(clang(1.6, [f * 0.75, f * 1.18, f * 2.07], 1.1), at + 0.4, 0.05, 0.9)
    return (s.finish(0.61, 0.6, 2500) + drone * 0.22 * slow(s.n, 4, 0, 0.45) + noise(30, 38, 150) * 0.42 * slow(s.n, 3, 0.35, 0.4)
            + noise(30, 180, 520) * 0.12 * slow(s.n, 7, 0.1, 0.1))


def a_city():
    s = Song(1.0, 1, 28)
    x = np.arange(s.n) / s.n
    # A tone that falls forever: each voice sinks one octave per loop and lands where the next one began.
    fall, phase = np.zeros(s.n), 0.0
    for k in range(6, -1, -1):
        octave = k + 1 - x
        ph = phase + 2 * np.pi * np.cumsum(27.5 * 2 ** octave) / SR
        fall += np.sin(ph) * np.sin(np.pi * octave / 7) ** 2
        phase = ph[-1]
    for at, f in ((1.5, 146.8), (8.5, 207.7), (15.0, 155.6), (22.0, 138.6)):  # bells rung backwards
        toll = clang(2.4, [f, f * 1.19, f * 2.0, f * 2.67], 1.9)[::-1] * np.linspace(0, 1, int(2.4 * SR))
        s.add(np.append(toll, toll[-1] * np.linspace(1, 0, 600)), at, 0.17, 0.9)
    for at in (5.4, 12.6, 19.7, 26.3):  # stone shifting where nothing should move
        d = rng.uniform(1.0, 1.8)
        s.add(groan(d, [0, d], [21, 14], [(150, 1.0), (290, 0.7), (540, 0.3)]) * bell_env(int(d * SR), 0.4), at, 0.24, 0.7)
    for at in (3.6, 17.4, 24.4):
        s.add(fx_whisper(), at, 0.05, 0.8)
    return (s.finish(0.53, 0.6, 3500) + fall * 0.055 * slow(s.n, 2, 0, 0.6) + noise(28, 40, 170) * 0.34 * slow(s.n, 3, 0.2, 0.4)
            + noise(28, 220, 640) * 0.08 * slow(s.n, 4, 0.6, 0.1))


AMBIENCE = {"wreck": -32, "reef": -35, "trench": -32, "city": -32}


# Loudness target in LUFS. Combat music leaves room for the anchor to be heard.
MUSIC = {"title": -21, "wreck": -21, "reef": -21, "trench": -21, "boss": -20, "shop": -21, "victory": -18, "defeat": -20,
         "wreck_calm": -25, "reef_calm": -25, "trench_calm": -25, "drop": -22, "sleeper": -18.5, "sleeper_calm": -24}
BASS_LEVEL, DRUM_LEVEL = 0.66, 1.45


# ------------------------------------------------------------------ output
def loudness(x):
    """Perceived level, roughly LUFS: broadcast K-weighting, ungated."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / np.sqrt(1 + (38 / np.maximum(f, 1e-3)) ** 4) * (1 + 0.585 * f ** 2 / (f ** 2 + 1500.0 ** 2))
    y = np.fft.irfft(np.fft.rfft(x) * g, len(x))
    return 10 * np.log10(np.mean(y ** 2)) - 0.7


def trim(x):
    """Drops the silent end and fades the last few milliseconds."""
    loud = np.nonzero(np.abs(x) > np.abs(x).max() * 0.012)[0]
    x = x[:min(len(x), loud[-1] + 200)].copy()
    n = min(256, len(x) // 4)
    x[-n:] *= np.linspace(1, 0, n)
    return x


def write(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def main():
    global rng
    want = set(sys.argv[1:])
    for i, (name, peak) in enumerate(FX.items()):
        if want and name not in want and "fx" not in want:
            continue
        rng = np.random.default_rng(100 + i)  # each sound keeps its shape when others change
        pad = SR // 4  # the filter rings both ways; without room the attack would echo at the end
        x = bandpass(np.pad(globals()["fx_" + name](), (pad, pad)), 32, 7000)[pad:]
        x = trim(crush(x, 9, 1))
        write(os.path.join(OUT, name + ".wav"), x / np.abs(x).max() * db(peak))
    for i, (name, level) in enumerate(MUSIC.items()):
        if want and name not in want and "music" not in want:
            continue
        rng = np.random.default_rng(500 + i)
        x = globals()["m_" + name]()
        for _ in range(4):  # soft clipping lowers the level a little, so settle on it
            x = np.tanh(x * db(level - loudness(x)) * 1.25) / 1.25
        x *= min(1.0, db(-1.5) / np.abs(x).max())
        if name in ("victory", "defeat"):
            x = trim(x)
            x[:64] *= np.linspace(0, 1, 64)
        write(os.path.join(OUT, "music", name + ".wav"), x)
        print(f"{name}: {len(x) / SR:.1f} s")
    for i, (name, level) in enumerate(AMBIENCE.items()):
        if want and name not in want and "ambience" not in want:
            continue
        rng = np.random.default_rng(900 + i)
        x = globals()["a_" + name]()
        x *= db(level - loudness(x))
        write(os.path.join(OUT, "ambience", name + ".wav"), x)
        print(f"ambience {name}: {len(x) / SR:.1f} s")


if __name__ == "__main__":
    main()
