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


def fx_whistle():
    # A bosun's pipe: low, high with a trill, low. The one clean, high, held note in his fight, so it carries.
    d = 0.85
    t = tt(d)
    f = np.interp(t, [0, 0.12, 0.2, 0.62, 0.7, d], [1150, 1150, 1720, 1720, 1190, 1150])
    f *= 1 + 0.035 * np.sign(np.sin(2 * np.pi * 19 * t)) * ((t > 0.24) & (t < 0.6))
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.interp(t, [0, 0.02, 0.8, d], [0, 1, 0.8, 0])
    return mix(((np.sin(ph) + 0.12 * np.sin(2 * ph)) * env, 0.8, 0), (noise(d, 900, 2600) * env, 0.12, 0))


def fx_gun_out():
    d = 0.6
    n = int(d * SR)
    trucks = noise(d, 70, 520) * (0.5 + 0.5 * np.sin(2 * np.pi * 15 * tt(d)) ** 2) * bell_env(n, 0.6)
    return drive(mix((trucks, 0.8, 0), (groan(d, [0, d], [44, 72], [(360, 1.0), (690, 0.6)]) * bell_env(n, 0.6), 0.4, 0),
                     (fx_thunk(), 1.0, 0.55), (rattle(0.2, 4, False, 380), 0.25, 0.58)), 1.4)


def fx_broadside():
    parts = [(fx_cannon(), g, at) for at, g in ((0, 0.9), (0.07, 0.8), (0.13, 0.9), (0.22, 0.8), (0.31, 1.0))]
    return drive(mix(*parts, (noise(1.6, 40, 420) * decay(int(1.6 * SR), 1.3, 0.05), 0.7, 0.2), (rubble(8, 0.4, 1.3), 0.3, 0)), 1.5)


def fx_spit_back():
    d = 0.3
    n = int(d * SR)
    snap = np.sin(glide(d, 170, 640, 0.6)) * (0.7 + 0.3 * np.sin(2 * np.pi * 37 * tt(d))) * bell_env(n, 0.35)
    return drive(mix((snap, 0.6, 0), (sweep_noise(d, 350, 1700) * bell_env(n, 0.45), 0.7, 0), (thump(0.2, 230, 70, 0.14), 1.0, 0)), 1.5)


def fx_cloak_shut():
    # Heavy wet leather folding over, then the spines lock.
    parts = [(sweep_noise(0.34, 900, 220) * bell_env(int(0.34 * SR), 0.7), 0.9, 0), (thump(0.35, 160, 45, 0.27), 1.2, 0.27)]
    for i in range(8):
        f = 640 + i * 95
        parts.append((clang(0.07, [f, f * 1.62], 0.04) + noise(0.07, 600, 2800) * decay(2240, 0.01), 0.42, 0.29 + i * 0.022))
    return drive(mix(*parts), 1.5)


def fx_cloak_open():
    d = 0.5
    n = int(d * SR)
    flap = 0.4 + 0.6 * np.sin(2 * np.pi * np.cumsum(np.linspace(7, 13, n)) / SR) ** 2
    return mix((sweep_noise(d, 260, 1100) * bell_env(n, 0.35) * flap, 0.9, 0), (thump(0.2, 120, 70, 0.15), 0.7, 0),
               (chime([466.2, 370.0], 0.09, 0.35, 0.28, 2000), 0.22, 0.08))


def fx_countess_laugh():
    # Six notes down a crooked scale, sung with the mouth nearly shut.
    parts = []
    for i, f in enumerate((932.3, 880.0, 740.0, 698.5, 587.3, 466.2)):
        d = 0.16 if i < 5 else 0.42
        t = tt(d)
        ph = 2 * np.pi * np.cumsum(f * (1.05 - 0.1 * t / d) * (1 + 0.012 * np.sin(2 * np.pi * 7 * t))) / SR
        voice = np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.35 * np.sin(ph / 2) + noise(d, 700, 2400) * 0.12
        parts.append((voice * decay(len(t), d * 0.95, 0.012), 0.75 - i * 0.05, i * 0.125 + (0.03 if i > 2 else 0)))
    return far(mix(*parts), [(0.17, 0.32), (0.34, 0.16)], 1600)


def fx_candle():
    return mix((np.sin(glide(0.4, 587, 622)) * bell_env(int(0.4 * SR), 0.2), 0.5, 0), (np.sin(glide(0.4, 880, 932)) * bell_env(int(0.4 * SR), 0.35), 0.3, 0.03),
               (noise(0.16, 400, 1600) * bell_env(int(0.16 * SR), 0.25), 0.3, 0))


def fx_pearl_roll():
    d = 1.1
    n = int(d * SR)
    turn = 0.45 + 0.55 * np.sin(2 * np.pi * 5.5 * tt(d)) ** 2
    return drive(mix((noise(d, 60, 330) * turn * bell_env(n, 0.45), 1.0, 0), (np.sin(glide(d, 311, 294)) * turn * bell_env(n, 0.45), 0.16, 0),
                     (noise(d, 500, 1300) * turn * bell_env(n, 0.45), 0.16, 0)), 1.3)


def fx_pearl_crack():
    parts = [(clang(0.7, [392, 611, 988, 1480], 0.45), 0.7, 0), (thump(0.4, 230, 48, 0.28), 1.2, 0), (noise(0.09, 400, 3600) * decay(2880, 0.03), 0.9, 0)]
    for i in range(7):
        f = 700 + rng.random() * 800
        parts.append((clang(0.12, [f, f * 1.51], 0.07), 0.35, 0.05 + i * 0.05 + rng.random() * 0.02))
    return drive(mix(*parts), 1.7)


def lamp(freqs, times, d):
    """The lure's voice: a warm hum with one bright overtone. Nothing else in the trench sounds pretty."""
    t = tt(d)
    ph = 2 * np.pi * np.cumsum(np.interp(t, times, freqs) * (1 + 0.008 * np.sin(2 * np.pi * 6 * t))) / SR
    return np.sin(ph) + 0.55 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph) + 0.3 * np.sin(ph / 2)


def fx_lure_on():
    # A warning: two notes up, a fifth apart, there from the first moment.
    d = 0.95
    env = np.interp(tt(d), [0, 0.01, 0.3, 0.6, d], [0, 1, 0.9, 0.7, 0])
    return mix((lamp([659.3, 659.3, 987.8, 987.8], [0, 0.2, 0.26, d], d) * env, 0.6, 0),
               (chime([659.3, 987.8], 0.22, 0.4, 0.3, 3000), 0.4, 0))


def fx_lure_out():
    d = 0.7
    n = int(d * SR)
    sputter = np.where(np.sin(2 * np.pi * np.cumsum(np.linspace(9, 26, n)) / SR) > -0.2, 1, 0.15)
    sputter = np.convolve(sputter, np.ones(160) / 160, "same")
    return mix((lamp([987.8, 659.3, 247], [0, 0.18, d], d) * decay(n, 0.6) * sputter, 0.55, 0.03), (clang(0.3, [811, 1297, 1930], 0.12), 0.5, 0),
               (noise(0.05, 700, 3600) * decay(1600, 0.015), 0.6, 0), (thump(0.4, 170, 45, 0.3), 0.8, 0.02))


def fx_jaws():
    # Bone on bone at once, then the glass teeth ring.
    parts = [(thump(0.6, 250, 34, 0.42, 5), 1.5, 0), (noise(0.07, 350, 3800) * decay(2240, 0.02), 1.3, 0),
             (noise(0.35, 70, 1000) * decay(11200, 0.18), 0.9, 0), (fx_bite(), 0.7, 0)]
    for i in range(9):
        f = 900 + rng.random() * 1000
        parts.append((clang(0.16, [f, f * 1.43], 0.09), 0.3 * (1 - i / 12), 0.03 + i * 0.026 + rng.random() * 0.01))
    return drive(mix(*parts), 2.3)


def fx_trawl():
    d = 2.2
    n = int(d * SR)
    env = np.interp(tt(d), [0, 0.35, 1.7, d], [0, 1, 0.9, 0])
    return drive(mix((sweep_noise(d, 260, 900) * env, 0.8, 0), (growl(d, 44, 62, 0.8) * env, 0.7, 0), (noise(d, 40, 200) * env, 0.9, 0),
                     (rattle(1.7, 13, False, 300), 0.14, 0.3)), 1.7)


def fx_latch():
    return mix((blip(0.09, 620, 210, 0.08), 0.8, 0), (noise(0.09, 300, 1700) * bell_env(2880, 0.7), 0.5, 0), (thump(0.09, 210, 110, 0.06), 0.8, 0.07))


def fx_whirlpool():
    d = 1.9
    n = int(d * SR)
    spin = 0.45 + 0.55 * np.sin(np.pi * np.cumsum(np.linspace(3, 7, n)) / SR) ** 2
    return mix((sweep_noise(d, 700, 240) * bell_env(n, 0.35) * spin, 1.0, 0), (noise(d, 50, 260) * bell_env(n, 0.45), 0.7, 0),
               (droplets(14, 0.2, 1.6, 260, 620), 0.25, 0))


def fx_cork():
    return drive(mix((fx_thunk(), 1.0, 0), (blip(0.12, 180, 520, 0.1), 0.8, 0.05), (noise(0.3, 90, 600) * decay(9600, 0.2), 0.5, 0.02),
                     (blip(0.1, 300, 190, 0.08), 0.4, 0.22), (blip(0.1, 240, 150, 0.08), 0.3, 0.31)), 1.4)


def fx_spout():
    return drive(mix((thump(0.6, 170, 36, 0.42, 4), 1.3, 0), (splash(1.0, 0.65), 1.0, 0), (noise(0.7, 60, 500) * decay(22400, 0.4), 0.8, 0),
                     (droplets(12, 0.45, 1.05), 0.3, 0)), 1.7)


def fx_weakness():
    # Something closes around the ankle and pulls.
    d = 0.9
    n = int(d * SR)
    sink = np.sin(glide(d, 233, 110)) + 0.6 * np.sin(glide(d, 330, 156)) + 0.3 * np.sin(glide(d, 466, 220))
    return drive(mix((fx_hook(), 0.6, 0), (sink * bell_env(n, 0.2), 0.45, 0.06), (thump(0.6, 120, 38, 0.45), 1.0, 0.08), (rattle(0.4, 6, False, 330), 0.2, 0.12)), 1.4)


def fx_skill_ready():
    return np.sin(glide(0.08, 523, 659)) * decay(int(0.08 * SR), 0.07, 0.006)


def fx_skill_wait():
    return np.sin(glide(0.055, 247, 208)) * decay(int(0.055 * SR), 0.05, 0.005)


def fx_laser_charge():
    # Wet finger on a glass, climbing. It starts high enough to be heard at once and is loudest just before the beam.
    d = 0.7
    t = tt(d)
    f = 523 * (1568 / 523) ** ((t / d) ** 1.3)
    ph = 2 * np.pi * np.cumsum(f) / SR
    glass = np.sin(ph) + 0.45 * np.sin(1.503 * ph) + 0.25 * np.sin(2.01 * ph)
    shake = 0.72 + 0.28 * np.sin(2 * np.pi * np.cumsum(np.linspace(12, 40, len(t))) / SR)
    env = np.interp(t, [0, 0.015, 0.62, d], [0, 0.85, 1, 0])
    return mix((glass * shake * env, 0.6, 0), (sweep_noise(d, 500, 2300) * env * t / d, 0.25, 0), (tone(d, 98, 294, 0.4, 900) * env, 0.25, 0))


def fx_laser():
    d = 1.1
    t = tt(d)
    env = np.interp(t, [0, 0.07, 0.8, d], [0, 1, 0.9, 0])
    hum = sum(g * np.sign(np.sin(2 * np.pi * f * t)) for f, g in ((110, 0.8), (165.5, 0.7), (221, 0.6), (331, 0.4), (443, 0.3)))
    hum = bandpass(hum, 70, 2100) * (0.85 + 0.15 * np.sin(2 * np.pi * 33 * t))
    return drive(mix((hum * env, 0.4, 0), (noise(d, 600, 2600) * env, 0.25, 0), (noise(d, 60, 300) * env, 0.3, 0)), 1.6)


def fx_star_spin():
    d = 0.6
    n = int(d * SR)
    arms = 0.25 + 0.75 * np.sin(np.pi * np.cumsum(np.interp(tt(d), [0, 0.3, d], [9, 19, 12])) / SR) ** 2
    return drive(mix((sweep_noise(d, 280, 1000) * bell_env(n, 0.45) * arms, 1.0, 0), (noise(d, 50, 280) * bell_env(n, 0.45) * arms, 0.9, 0),
                     (thump(0.3, 150, 55, 0.22), 0.7, 0)), 1.5)


def fx_arm_off():
    # A snap, then the wet part.
    return drive(mix((noise(0.05, 450, 3600) * decay(1600, 0.016), 1.1, 0), (clang(0.08, [410, 870, 1390], 0.04), 0.5, 0), (thump(0.25, 260, 60, 0.18), 1.1, 0),
                     (blip(0.1, 520, 190, 0.09), 0.6, 0.05), (noise(0.22, 250, 1500) * bell_env(int(0.22 * SR), 0.25), 0.6, 0.05),
                     (blip(0.08, 300, 140, 0.07), 0.4, 0.15)), 1.6)


def fx_mirage():
    # lure_on told by a liar: the second note stops short of the fifth, and every note has a ghost beside it.
    d = 0.9
    env = np.interp(tt(d), [0, 0.03, 0.3, 0.6, d], [0, 1, 0.85, 0.6, 0])
    shimmer = 0.6 + 0.4 * np.sin(2 * np.pi * 11 * tt(d))
    at = [0, 0.2, 0.28, d]
    return mix((lamp([659.3, 659.3, 932.3, 914], at, d) * env, 0.45, 0), (lamp([673, 673, 951, 948], at, d) * env * shimmer, 0.35, 0),
               (chime([1318.5, 1245, 1108.7, 1174.7], 0.13, 0.35, 0.25, 3000), 0.14, 0.2))


def fx_vampire():
    d = 1.0
    n = int(d * SR)
    swell = np.interp(tt(d), [0, 0.8, 0.88, d], [0.08, 1, 1, 0]) ** 1.3
    beat = drive(thump(0.2, 130, 50, 0.15) + thump(0.2, 280, 120, 0.08) * 0.5, 2.0)
    return drive(mix((choir(d, (110.0, 130.8, 185.0), 1.06) * swell, 0.8, 0), (growl(d, 52, 78, 0.6) * swell, 0.5, 0), (sweep_noise(d, 250, 1200) * swell, 0.25, 0),
                     (beat, 0.9, 0.05), (beat, 0.7, 0.2), (beat, 1.0, 0.55), (beat, 0.8, 0.7)), 1.6)


def fx_drink():
    return drive(mix((blip(0.13, 210, 480, 0.12), 0.9, 0), (blip(0.12, 330, 170, 0.11), 0.9, 0.12), (noise(0.12, 200, 900) * bell_env(3840, 0.6), 0.4, 0),
                     (thump(0.14, 150, 70, 0.1), 0.8, 0.13)), 1.3)


def fx_eye_turn():
    # Two barrels turning in their sockets: small even ticks under a glassy slide.
    d = 0.4
    n = int(d * SR)
    ticks = groan(d, [0, 0.2, d], [38, 60, 34], [(760, 1.0), (1340, 0.8), (2100, 0.4)])
    slide = np.sin(glide(d, 494, 784)) + 0.4 * np.sin(1.51 * glide(d, 494, 784))
    return mix((ticks * bell_env(n, 0.4), 0.7, 0), (slide * bell_env(n, 0.5), 0.25, 0), (clang(0.1, [622, 1244], 0.06), 0.4, 0.33))


def fx_sight():
    # A warning: it has seen you. Two pale voices climb together and stay up.
    d = 0.6
    t = tt(d)
    ph = 2 * np.pi * np.cumsum(np.interp(t, [0, 0.35, d], [784, 1397, 1397])) / SR
    pale = np.sin(ph) + 0.6 * np.sin(1.189 * ph) + 0.25 * np.sin(2 * ph)
    return mix((pale * np.interp(t, [0, 0.012, 0.42, d], [0, 0.9, 1, 0]), 0.6, 0), (noise(d, 900, 2600) * bell_env(len(t), 0.5), 0.08, 0))


def fx_shaft():
    d = 0.7
    n = int(d * SR)
    light = sum(np.sin(2 * np.pi * f * tt(d) + i) for i, f in enumerate((392, 587, 880, 1319))) / 3
    return drive(mix((thump(0.5, 260, 44, 0.33, 4), 1.2, 0), (noise(0.07, 500, 3800) * decay(2240, 0.02), 0.8, 0), (light * decay(n, 0.55, 0.003), 0.5, 0),
                     (sweep_noise(d, 1900, 400) * decay(n, 0.4, 0.005), 0.5, 0)), 1.6)


def fx_dome_crack():
    parts = [(clang(0.5, [523, 831, 1330, 1990], 0.3), 0.8, 0), (thump(0.25, 250, 62, 0.17), 1.0, 0), (noise(0.06, 600, 4000) * decay(1920, 0.02), 1.0, 0)]
    for i in range(8):  # the crack creeping on after the blow
        f = 900 + rng.random() * 900
        parts.append((clang(0.06, [f, f * 1.47], 0.03) + noise(0.06, 800, 3800) * decay(1920, 0.006), 0.4 * (1 - i / 12), 0.07 + i * 0.042 + rng.random() * 0.012))
    return drive(mix(*parts), 1.6)


def fx_string_cut():
    twang = np.sin(glide(0.3, 466, 330, 2)) + 0.5 * np.sin(2.01 * glide(0.3, 466, 330, 2)) + 0.3 * np.sin(3.02 * glide(0.3, 466, 330, 2))
    return drive(mix((twang * decay(9600, 0.2), 0.7, 0), (noise(0.04, 600, 3400) * decay(1280, 0.012), 0.7, 0), (blip(0.1, 640, 240, 0.08), 0.5, 0.03),
                     (noise(0.15, 300, 1400) * bell_env(4800, 0.2), 0.3, 0.03)), 1.4)


def fx_clank():
    # Dull on purpose: it says "not here".
    return drive(mix((clang(0.24, [196, 307, 463], 0.12), 0.9, 0), (thump(0.14, 190, 100, 0.09), 0.9, 0), (noise(0.03, 300, 1500) * decay(960, 0.01), 0.6, 0)), 1.5)


def fx_curl():
    # A warning: fourteen plates clap shut, faster and higher each time, then lock.
    parts = [(sweep_noise(0.42, 300, 900) * bell_env(int(0.42 * SR), 0.7), 0.3, 0)]
    for i in range(12):
        f = 560 * 1.07 ** i
        plate = clang(0.07, [f, f * 1.58, f * 2.4], 0.045) + noise(0.07, 600, 3000) * decay(2240, 0.01)
        parts.append((plate, 0.6 + i * 0.03, 0.4 * (i / 11) ** 0.75))
    return drive(mix(*parts, (thump(0.12, 230, 80, 0.08), 1.0, 0.4)), 2.0)


def fx_ball_roll():
    # Played again every 0.8 s. It has five turns in 0.8 s and equal-power fades of 0.1 s, so the next one takes over where this one leaves.
    d = 0.9
    t = tt(d)
    turn = 0.55 + 0.45 * np.sin(2 * np.pi * 6.25 * t)
    env = np.sin(np.clip(np.minimum(t, d - t) / 0.1, 0, 1) * np.pi / 2)
    return (noise(d, 45, 230) * 0.9 + noise(d, 200, 900) * 0.5 * turn + noise(d, 700, 1900) * 0.14 * turn ** 2) * (0.6 + 0.4 * turn) * env


def fx_flip():
    # Up he goes, over, and down on his back with his legs running on air.
    whoop = np.sin(glide(0.26, 180, 520, 0.7)) + 0.35 * np.sin(2 * glide(0.26, 180, 520, 0.7))
    parts = [(whoop * bell_env(int(0.26 * SR), 0.6), 0.45, 0), (thump(0.1, 220, 100, 0.07), 0.8, 0), (thump(0.35, 170, 42, 0.26), 1.4, 0.26),
             (noise(0.15, 150, 1400) * decay(4800, 0.07), 0.8, 0.26), (clang(0.2, [233, 370, 551], 0.12), 0.5, 0.265)]
    for i in range(8):
        parts.append((clang(0.03, [880 + 130 * (i % 3), 1600], 0.018), 0.3, 0.36 + i * 0.03))
    return drive(mix(*parts), 1.6)


def fx_dig():
    d = 0.7
    n = int(d * SR)
    silt = bandpass(np.repeat(rng.standard_normal(int(d * 1100) + 1), SR // 1100 + 1)[:n], 80, 1300)
    paws = 0.35 + 0.65 * np.sin(np.pi * 8 * tt(d)) ** 2
    return drive(mix((silt * paws * bell_env(n, 0.4), 0.5, 0), (noise(d, 50, 300) * bell_env(n, 0.5), 0.6, 0), (thump(0.3, 120, 50, 0.24), 0.8, 0)), 1.4)


def fx_shed():
    parts = [(thump(0.2, 210, 70, 0.14), 0.9, 0)]
    for i in range(6):  # each plate leaves spinning
        f = 420 + i * 70
        spin = 0.5 + 0.5 * np.sin(2 * np.pi * (24 + i * 2) * tt(0.26))
        parts += [(clang(0.1, [f, f * 1.6, f * 2.5], 0.06), 0.55, i * 0.035), (sweep_noise(0.26, 1500, 500) * spin * bell_env(int(0.26 * SR), 0.2), 0.45, i * 0.035)]
    return drive(mix(*parts), 1.5)


def fx_moult():
    parts = [(noise(1.0, 200, 1100) * bell_env(SR, 0.5), 0.12, 0), (groan(0.9, [0, 0.9], [16, 40], [(340, 1.0), (690, 0.8), (1290, 0.5)]) * bell_env(int(0.9 * SR), 0.6), 0.5, 0.05)]
    for i in range(34):  # old shell splitting, thickest in the middle
        f = 380 + rng.random() * 1300
        parts.append((clang(0.03, [f, f * 1.7], 0.015) + noise(0.03, 500, 3600) * decay(960, 0.005), rng.uniform(0.25, 0.8), np.clip(rng.normal(0.5, 0.22), 0, 0.95)))
    return drive(mix(*parts, (thump(0.2, 180, 70, 0.14), 0.7, 0.8)), 1.4)


def fx_fuse():
    # A warning, and two or three can burn at once, so it is spitting hiss with only a thread of tone: copies don't clash.
    d = 2.6
    n = int(d * SR)
    x = tt(d) / d
    spit = np.exp(-2.5 * (np.cumsum(np.interp(x, [0, 0.7, 1], [13, 22, 42]) * (1 + 0.5 * bandpass(rng.standard_normal(n), 0, 12) * 25)) / SR % 1))
    hiss = noise(d, 1100, 2300) * (1 - x) + noise(d, 1500, 2700) * x
    whine = np.sin(2 * np.pi * np.cumsum(740 * (1760 / 740) ** (x ** 1.6)) / SR)
    env = np.interp(x, [0, 0.004, 0.75, 0.985, 1], [0, 0.75, 0.9, 1.15, 0])
    return drive(mix((hiss * (0.35 + 0.65 * spit) * env, 0.9, 0), (whine * spit * env, 0.3, 0), (noise(0.05, 700, 3600) * decay(1600, 0.02), 0.6, 0)), 4.0)


def fx_noose():
    # A warning: thread drawn through pearls. The pitch and the clicking both tighten.
    d = 0.8
    t = tt(d)
    f = np.interp(t, [0, 0.7, d], [466, 1175, 1175])
    ph = np.cumsum(f) / SR
    thread = bandpass(np.where(ph % 1 < 0.2, 1.0, -0.25), 400, 3000) * (0.75 + 0.25 * np.sin(2 * np.pi * 24 * t))
    parts = [(thread * np.interp(t, [0, 0.015, 0.7, d], [0, 0.8, 1, 0]), 0.45, 0)]
    for i in range(12):
        k = 880 + 45 * i
        parts.append((clang(0.05, [k, k * 1.6], 0.03), 0.5, 0.7 * (i / 11) ** 0.7))
    return drive(mix(*parts), 1.4)


def fx_thread_snap():
    parts = [(noise(0.03, 700, 3800) * decay(960, 0.01), 1.0, 0), (np.sin(glide(0.2, 1175, 392, 2)) * decay(6400, 0.12), 0.7, 0), (thump(0.1, 260, 120, 0.06), 0.8, 0)]
    for i in range(7):  # pearls going everywhere
        f = 784 + rng.random() * 700
        parts.append((clang(0.05, [f, f * 1.52], 0.03), 0.4 * (1 - i / 10), 0.05 + i * 0.036 + rng.random() * 0.012))
    return drive(mix(*parts), 1.4)


def fx_thunderclap():
    # Comes round every second, so the crack is short and the roll is gone before the next.
    return drive(mix((noise(0.08, 350, 3200) * decay(2560, 0.025), 1.1, 0), (thump(0.5, 200, 38, 0.33, 4), 1.4, 0), (noise(0.5, 60, 900) * decay(16000, 0.3), 0.8, 0),
                     (clang(0.4, [165, 262, 417], 0.25), 0.4, 0), (noise(0.35, 120, 600) * bell_env(11200, 0.3), 0.3, 0.15)), 1.9)


def fx_wave_rise():
    # A warning: the water leaves. A long breath in, stones dragged after it, and a moan that climbs under everything.
    d = 1.4
    n = int(d * SR)
    env = np.interp(tt(d), [0, 0.03, 1.2, d], [0, 0.8, 1, 0])
    moan = whale(d, [0, 0.2, 1.25, d], [330, 349, 740, 760], (1, 0.55, 0.4, 0.2))
    drag = droplets(26, 0.05, 1.25, 500, 1100)[:n]
    return drive(mix((sweep_noise(d, 450, 2400) * env, 0.85, 0), (moan * env, 0.55, 0), (noise(d, 50, 260) * env, 0.6, 0), (drag, 0.25, 0)), 1.6)


def fx_wave_crash():
    d = 0.9
    return drive(mix((splash(d, 0.7), 1.1, 0), (thump(0.8, 150, 30, 0.6, 4), 1.4, 0), (noise(d, 40, 520) * decay(int(d * SR), 0.6, 0.01), 1.0, 0),
                     (noise(0.6, 500, 2200) * bell_env(19200, 0.3), 0.35, 0.2), (droplets(12, 0.35, 0.82), 0.25, 0)), 2.0)


def fx_ink_spread():
    d = 0.8
    n = int(d * SR)
    parts = [(noise(d, 60, 420) * bell_env(n, 0.45), 0.7, 0), (np.sin(glide(d, 130, 78)) * bell_env(n, 0.4), 0.5, 0)]
    for i in range(7):  # thick bubbles, turning over
        f = 170 + rng.random() * 170
        parts.append((blip(0.14, f * 1.5, f, 0.12), 0.6, 0.04 + i * 0.09 + rng.random() * 0.03))
    return drive(mix(*parts), 1.4)


def fx_flash():
    # A warning. Struck glass, all there in the first instant, where sight climbs.
    d = 0.4
    n = int(d * SR)
    glass = sum(g * np.sin(2 * np.pi * f * tt(d)) for f, g in ((988, 1.0), (1480, 0.8), (1492, 0.5), (2093, 0.4), (2637, 0.15)))
    return drive(mix((glass * decay(n, 0.36, 0.001), 0.5, 0), (noise(0.05, 900, 4200) * decay(1600, 0.014), 0.9, 0), (thump(0.1, 280, 150, 0.06), 0.5, 0)), 1.4)


def fx_warm_light():
    d = 1.2
    n = int(d * SR)
    chord_ = (lamp([220, 220], [0, d], d) + 0.7 * lamp([277.2, 277.2], [0, d], d) + 0.6 * lamp([329.6, 329.6], [0, d], d) + 0.35 * lamp([554.4, 554.4], [0, d], d))
    return mix((chord_ * bell_env(n, 0.55), 0.3, 0), (noise(d, 300, 1200) * bell_env(n, 0.5), 0.08, 0), (chime([659.3, 880.0], 0.16, 0.5, 0.4, 2200), 0.2, 0.4))


def fx_grave():
    parts = []
    for at, g in ((0, 0.9), (0.24, 1.0)):  # two bites of a spade, each with its load thrown clear
        parts += [(thump(0.16, 190, 65, 0.12), 1.0 * g, at), (noise(0.07, 400, 2400) * decay(2240, 0.025), 0.7 * g, at),
                  (noise(0.26, 120, 1100) * bell_env(int(0.26 * SR), 0.25), 0.7 * g, at + 0.05)]
    return drive(mix(*parts, (rubble(5, 0.36, 0.5, 0.5), 0.5, 0)), 1.6)


def fx_gnaw():
    # Something under the floor with shell for teeth: slow bites that grate, and crumbs falling.
    parts = []
    for i in range(4):
        n = int(0.17 * SR)
        rasp = noise(0.17, 260, 1900) * (0.35 + 0.65 * (np.sin(2 * np.pi * (34 + i * 3) * tt(0.17)) > 0)) * bell_env(n, 0.4)
        parts += [(rasp, 0.9, i * 0.21), (thump(0.12, 120, 60, 0.08), 0.7, i * 0.21 + 0.05)]
    return drive(mix(*parts, (rubble(7, 0.8, 0.4, 0.4), 0.35, 0.1)), 1.7)


def slab(d, f0, f1):
    """Stone dragged against stone: grit that turns over faster or slower as it moves."""
    n = int(d * SR)
    turn = 0.4 + 0.6 * np.sin(np.pi * np.cumsum(np.linspace(f0, f1, n)) / SR) ** 2
    return noise(d, 90, 480) * turn + noise(d, 380, 1500) * turn ** 2 * 0.45


def fx_plate_down():
    d = 0.3
    return drive(mix((slab(d, 34, 16) * np.interp(tt(d), [0, 0.01, 0.2, d], [0, 1, 0.8, 0.2]), 0.8, 0), (thump(0.12, 170, 80, 0.08), 0.7, 0),
                     (thump(0.18, 130, 40, 0.14), 1.4, 0.24), (noise(0.1, 120, 900) * decay(3200, 0.04), 0.7, 0.24)), 1.6)


def fx_plate_up():
    d = 0.3
    return drive(mix((slab(d, 16, 38) * np.interp(tt(d), [0, 0.01, 0.25, d], [0, 0.8, 1, 0.2]), 0.8, 0), (thump(0.1, 120, 90, 0.07), 0.6, 0),
                     (thump(0.12, 260, 120, 0.08), 1.0, 0.27), (clang(0.1, [349, 562, 880], 0.05), 0.4, 0.27)), 1.5)


def fx_sunbeam():
    # Played again every 0.8 s while the beam is there, like ball_roll. Every tone fits 0.8 s a whole number of times, so the copies join up.
    d = 0.9
    t = tt(d)
    warm = sum(g * np.sin(2 * np.pi * f * t + i) for i, (f, g) in enumerate(((175, 0.9), (176.25, 0.2), (350, 0.7), (440, 0.5), (523.75, 0.45), (700, 0.25), (1047.5, 0.14))))
    shimmer = 0.8 + 0.2 * np.sin(2 * np.pi * 7.5 * t)
    env = np.sin(np.clip(np.minimum(t, d - t) / 0.1, 0, 1) * np.pi / 2) ** 1.5
    return (warm * shimmer * 0.4 + noise(d, 700, 2400) * 0.12 * shimmer ** 2) * env


def fx_spears_ready():
    # A warning: points knocking against the underside of the floor, closer and closer together.
    parts = [(thump(0.1, 200, 110, 0.07), 0.6, 0)]
    for i, at in enumerate((0, 0.13, 0.24, 0.33, 0.40, 0.46)):
        f = 880 * 1.06 ** i
        parts.append((clang(0.07, [f, f * 1.51, f * 2.37], 0.045) + noise(0.07, 900, 3800) * decay(2240, 0.006) * 0.6, 0.6 + i * 0.07, at))
    return drive(mix(*parts, (noise(0.5, 80, 340) * bell_env(16000, 0.8), 0.3, 0)), 1.4)


def fx_spears_up():
    d = 0.3
    blade = sum(np.sin(2 * np.pi * f * tt(d) + f) for f in (1245, 1262, 1868, 2490)) * decay(int(d * SR), 0.22, 0.002) / 4
    return drive(mix((sweep_noise(0.16, 700, 3200) * decay(int(0.16 * SR), 0.12, 0.003), 0.9, 0), (blade, 0.6, 0.02), (thump(0.2, 230, 62, 0.14), 1.2, 0),
                     (clang(0.2, [311, 497, 784], 0.12), 0.5, 0.01)), 1.8)


def fx_hoplite_step():
    # Bronze on marble, with a scale or two shaking after it. Heard constantly, so it is short and dull.
    return mix((thump(0.1, 170, 85, 0.07), 1.0, 0), (noise(0.03, 250, 1500) * decay(960, 0.012), 0.6, 0), (clang(0.07, [587, 941], 0.035), 0.22, 0.012),
               (clang(0.05, [784, 1243], 0.025), 0.14, 0.05))


def fx_hoplite_thrust():
    n = int(0.2 * SR)
    return drive(mix((sweep_noise(0.2, 500, 2100) * bell_env(n, 0.35), 0.9, 0), (thump(0.14, 210, 85, 0.1), 0.9, 0),
                     (clang(0.18, [659, 1050, 1661], 0.1), 0.45, 0.07)), 1.5)


def fx_ray_glide():
    d = 0.7
    n = int(d * SR)
    wing = 0.6 + 0.4 * np.sin(2 * np.pi * 3 * tt(d))
    return mix((sweep_noise(d, 620, 260) * bell_env(n, 0.2) * wing, 0.8, 0), (np.sin(glide(d, 294, 220)) * bell_env(n, 0.2), 0.25, 0))


def fx_ray_zap():
    # Cleaner than zap: one bright snap, then a buzz that slides away.
    d = 0.32
    ph = glide(d, 1319, 330, 2.2)
    buzz = bandpass(np.sign(np.sin(ph)) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 55 * tt(d)))), 250, 3200)
    return drive(mix((buzz * decay(int(d * SR), 0.22), 0.6, 0), (noise(0.03, 900, 4600) * decay(960, 0.012), 0.9, 0), (thump(0.12, 260, 90, 0.08), 0.7, 0)), 1.6)


def rubber(d, f, bounce, rate):
    """A big belly set swinging: a low note that wobbles less and less."""
    t = tt(d)
    ph = 2 * np.pi * np.cumsum(f * (1 + bounce * np.exp(-t * 5 / d) * np.sin(2 * np.pi * rate * t))) / SR
    return np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)


def fx_flop():
    # The slap of skin comes first, then all the rest of him.
    d = 0.9
    slap = noise(0.07, 450, 3000) * decay(2240, 0.025) + noise(0.07, 200, 1100) * decay(2240, 0.045)
    return drive(mix((slap, 1.1, 0), (thump(d, 160, 28, 0.6, 4), 1.5, 0), (noise(0.6, 45, 700) * decay(19200, 0.3), 1.0, 0),
                     (rubber(0.6, 92, 0.3, 11) * decay(19200, 0.5, 0.03), 0.4, 0.07), (splash(0.7, 0.4), 0.5, 0.04), (droplets(9, 0.35, 0.8, 300, 800), 0.25, 0)), 2.0)


def fx_belly_bounce():
    d = 0.42
    return drive(mix((rubber(d, 150, 0.42, 15) * decay(int(d * SR), 0.36, 0.002), 0.7, 0), (thump(0.14, 190, 70, 0.1), 1.0, 0),
                     (noise(0.04, 300, 1900) * decay(1280, 0.014), 0.6, 0), (blip(0.12, 210, 430, 0.1), 0.35, 0.16)), 1.4)


def fx_munch():
    # Three bites, crust first, and a swallow.
    parts = []
    for i, at in enumerate((0, 0.17, 0.33)):
        n = int(0.11 * SR)
        chew = noise(0.11, 350, 2700) * (0.25 + 0.75 * (rng.random(12).repeat(n // 12 + 1)[:n] > 0.45)) * decay(n, 0.09, 0.002)
        parts += [(chew, 0.9 - i * 0.15, at), (thump(0.09, 230, 105, 0.06), 0.8, at), (blip(0.06, 330, 240, 0.05), 0.35, at + 0.06)]
    return drive(mix(*parts, (blip(0.13, 300, 130, 0.11), 0.8, 0.5)), 1.5)


def fx_sandwich_drop():
    # A soft pat, then two small notes going the wrong way.
    d = 0.5
    t = tt(d)
    f = np.interp(t, [0, 0.16, 0.2, 0.32, d], [440, 440, 349.2, 349.2, 311]) * (1 + 0.012 * np.sin(2 * np.pi * 7 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    sad = (np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)) * np.interp(t, [0, 0.02, 0.14, 0.18, 0.21, d], [0, 1, 0.7, 0.35, 0.9, 0])
    return mix((thump(0.1, 190, 85, 0.07), 1.0, 0), (noise(0.07, 200, 1300) * decay(2240, 0.03), 0.6, 0), (sad, 0.38, 0.1))


def voice(times, freqs, formants, breath=0.1):
    """A throat without words. formants: (Hz, gain)."""
    d = times[-1]
    n = int(d * SR)
    ph = np.cumsum(np.interp(tt(d), times, freqs) * (1 + 0.012 * bandpass(rng.standard_normal(n), 0, 30) * 20)) / SR % 1
    src = np.exp(-6 * ph) - 0.166 + noise(d, 300, 3000) * breath
    out = sum(bandpass(src, f * 0.82, f * 1.2, 2) * g for f, g in formants)
    return out / np.abs(out).max()


def fx_okay():
    # One dry grunt, lips shut at the end. He has seen worse.
    d = 0.27
    hm = voice([0, 0.07, d], [118, 132, 88], [(300, 1.0), (560, 0.9), (1050, 0.45), (2200, 0.15)], 0.06)
    return drive(hm * np.interp(tt(d), [0, 0.012, 0.09, 0.17, d], [0, 1, 0.85, 0.4, 0]), 1.4)


TRANSFORM_HIT = 2.7  # seconds


def fx_transform():
    # Light climbing through an F major chord for 2.7 s, a held breath, and he is gold.
    up = TRANSFORM_HIT - 0.08
    n = int(up * SR)
    x = tt(up) / up
    rise = np.zeros(n)
    for k, f in enumerate((87.3, 130.8, 174.6, 261.6, 349.2, 440.0, 523.3)):  # each note joins later and all of them end an octave up
        ph = 2 * np.pi * np.cumsum(f * 2 ** (x ** 2.5)) / SR
        rise += (np.sin(ph) + 0.35 * np.sin(2.004 * ph)) * np.clip((x + 0.1 - k * 0.09) / 0.2, 0, 1) / (1 + 0.15 * k)
    rise *= (0.8 + 0.2 * np.sin(2 * np.pi * np.cumsum(np.linspace(4, 17, n)) / SR)) * (0.55 + 0.45 * x ** 1.5) * np.minimum(1, np.arange(n)[::-1] / 1200)
    parts = [(rise, 0.13, 0), (sweep_noise(up, 300, 3200) * x ** 2 * np.minimum(1, np.arange(n)[::-1] / 1200), 0.2, 0), (thump(0.4, 110, 45, 0.3), 0.35, 0)]
    for i in range(16):  # sparks, closer and closer together
        f = (698.5, 880.0, 1046.5, 1396.9)[i % 4]
        parts.append((clang(0.3, [f, f * 2.01], 0.2), 0.05 + 0.008 * i, up * (i / 16) ** 0.6))
    ring = sum(tone(0.8, f, None, 0.4, 2800) for f in (174.6, 261.6, 349.2, 440.0, 523.3)) * decay(int(0.8 * SR), 0.8, 0.004)
    parts += [(thump(0.8, 190, 32, 0.6, 4), 1.4, TRANSFORM_HIT), (noise(0.5, 200, 3400) * decay(16000, 0.2), 0.8, TRANSFORM_HIT), (ring, 0.22, TRANSFORM_HIT),
              (clang(0.8, [698.5, 1046.5, 1396.9, 2093], 0.8), 0.6, TRANSFORM_HIT)]
    return drive(mix(*parts), 1.5)


def fx_flex():
    # The last hit of transform, small: brass, a struck gong and the air leaving.
    d = 0.7
    n = int(d * SR)
    horns = sum(tone(d, f, None, 0.4, 2600) for f in (174.6, 261.6, 349.2, 440.0)) * decay(n, 0.5, 0.008)
    return drive(mix((horns, 0.26, 0), (clang(d, [698.5, 1046.5, 1568, 2093], 0.5), 0.6, 0), (thump(0.4, 210, 46, 0.28), 1.1, 0),
                     (sweep_noise(0.4, 1800, 500) * decay(12800, 0.25, 0.004), 0.5, 0)), 1.6)


def fx_punch():
    # A fist of bronze: tighter and deeper than smack.
    return drive(mix((thump(0.28, 240, 44, 0.18, 4), 1.4, 0), (noise(0.05, 350, 2800) * decay(1600, 0.02), 1.0, 0), (noise(0.18, 80, 800) * decay(5760, 0.08), 0.8, 0),
                     (clang(0.2, [220, 353, 587], 0.11), 0.4, 0.003)), 2.3)


def fx_pant():
    # In, and out. He should have warmed up.
    ah = ((640, 1.0), (1100, 0.8), (2300, 0.4))
    out = []
    for d, peaks, peak in ((0.33, ((900, 0.8), (1700, 1.0), (2900, 0.5)), 0.6), (0.42, ah, 0.2)):
        src = rng.standard_normal(int(d * SR))
        x = sum(bandpass(src, f * 0.8, f * 1.25) * g for f, g in peaks)
        out.append(x / np.abs(x).max() * bell_env(len(x), peak) ** 0.7)
    groan_ = voice([0, 0.1, 0.42], [128, 118, 86], ah, 0.2) * bell_env(int(0.42 * SR), 0.2)
    return mix((out[0], 0.6, 0), (out[1], 0.8, 0.37), (groan_, 0.4, 0.37))


def fx_pop_back():
    # Pop, and then the air goes out of him.
    d = 0.6
    t = tt(d)
    flap = 0.4 + 0.6 * np.exp(-3 * (np.cumsum(np.linspace(46, 17, len(t))) / SR % 1))
    f = 330 * (92 / 330) ** (t / d) * (1 + 0.07 * np.sin(2 * np.pi * 9 * t))
    ph = np.cumsum(f) / SR % 1
    raspberry = bandpass(np.where(ph < 0.3, 1.0, -0.4), 90, 1700) * flap * np.interp(t, [0, 0.02, 0.35, d], [0, 1, 0.8, 0])
    return drive(mix((blip(0.09, 260, 880, 0.07), 1.0, 0), (noise(0.03, 500, 3400) * decay(960, 0.01), 0.9, 0), (thump(0.1, 260, 110, 0.07), 0.8, 0),
                     (raspberry, 0.5, 0.07), (noise(d, 500, 2000) * decay(len(t), 0.5, 0.02), 0.2, 0.07)), 1.4)


def fx_wave_bye():
    # The first notes of his own tune, on something small.
    notes = ((523.3, 0), (523.3, 0.15), (698.5, 0.23), (784.0, 0.38), (880.0, 0.46), (698.5, 0.61), (1046.5, 0.69))
    return mix(*((chime([f], 0, 0.3, 0.2, 2800), 0.6, at) for f, at in notes), (blip(0.09, 420, 800, 0.07), 0.25, 0.8))


def horns(d, freqs, time, attack=0.02, bend=1.0):
    """A few horns on one chord. bend is where the pitch ends up."""
    return sum(tone(d, f, f * bend, 0.4, 2400) for f in freqs) * decay(int(d * SR), time, attack) / len(freqs)


def fx_spear_thrust():
    n = int(0.26 * SR)
    return drive(mix((sweep_noise(0.26, 420, 2400) * bell_env(n, 0.3), 1.0, 0), (thump(0.2, 230, 70, 0.14), 1.0, 0),
                     (clang(0.35, [880, 1322, 1985], 0.22), 0.45, 0.06)), 1.6)


def fx_spear_land():
    # Point first into the marble; the shaft goes on humming.
    d = 0.7
    shaft = (np.sin(2 * np.pi * 147 * tt(d)) + 0.6 * np.sin(2 * np.pi * 441 * tt(d))) * (0.6 + 0.4 * np.sin(2 * np.pi * 19 * tt(d))) * decay(int(d * SR), 0.6)
    return drive(mix((thump(0.7, 210, 38, 0.42, 4), 1.4, 0), (noise(0.06, 400, 3600) * decay(1920, 0.02), 1.1, 0), (clang(0.5, [659, 1050, 1661], 0.3), 0.55, 0),
                     (shaft, 0.35, 0.02), (rubble(6, 0.08, 0.5, 0.5), 0.4, 0)), 2.0)


def sparks(count, start, end, gain=0.5):
    """Small dry snaps, all over the place."""
    parts = []
    for _ in range(count):
        f = rng.uniform(900, 2200)
        parts.append((noise(0.03, 800, 4600) * decay(960, 0.006) + 0.5 * np.sin(2 * np.pi * f * tt(0.03)) * decay(960, 0.012), gain * rng.uniform(0.3, 1.0), rng.uniform(start, end)))
    return mix(*parts)


def arc(d, f0, f1, rate):
    """Lightning that is held: a buzz that jumps about and stutters."""
    n = int(d * SR)
    jump = np.repeat(rng.uniform(0.75, 1.3, int(d * 70) + 1), SR // 70 + 1)[:n]
    ph = np.cumsum(np.linspace(f0, f1, n) * jump) / SR % 1
    return bandpass(np.where(ph < 0.3, 1.0, -0.4), 250, 3200) * (0.45 + 0.55 * (np.sin(2 * np.pi * rate * tt(d)) > -0.2))


def fx_bowl_fork():
    # One crack, then the smaller branches after it.
    parts = [(noise(0.06, 600, 4800) * decay(1920, 0.018), 1.2, 0), (thump(0.3, 260, 55, 0.2, 4), 1.1, 0), (arc(0.45, 420, 190, 47) * decay(14400, 0.35), 0.6, 0)]
    for at, g in ((0.07, 0.7), (0.13, 0.5), (0.22, 0.35)):
        parts.append((noise(0.05, 900, 4800) * decay(1600, 0.014), g, at))
    return drive(mix(*parts, (sparks(9, 0.1, 0.45), 0.5, 0)), 1.8)


def fx_bowl_ring():
    # A warning: it runs round once, tighter and higher, before it closes.
    d = 1.0
    t = tt(d)
    turn = 0.35 + 0.65 * np.sin(np.pi * np.cumsum(np.linspace(5, 15, len(t))) / SR) ** 2
    ph = 2 * np.pi * np.cumsum(np.interp(t, [0, 0.85, d], [523, 1047, 1047])) / SR
    env = np.interp(t, [0, 0.012, 0.85, d], [0, 0.85, 1, 0])
    return drive(mix(((np.sin(ph) + 0.4 * np.sin(1.5 * ph)) * turn * env, 0.45, 0), (arc(d, 260, 520, 38) * env, 0.3, 0), (sparks(22, 0, 0.92), 0.55, 0)), 1.5)


def fx_king_down():
    parts = [(thump(0.5, 190, 42, 0.36, 4), 1.3, 0), (noise(0.16, 150, 1500) * decay(5120, 0.07), 0.8, 0), (horns(0.6, (330, 392), 0.6, 0.01, 0.63), 0.45, 0)]
    for at, f, g in ((0.3, 1175, 0.5), (0.46, 1245, 0.4), (0.57, 1175, 0.3), (0.65, 1319, 0.22), (0.71, 1245, 0.15)):  # the crown, rolling to a stop
        parts.append((clang(0.25, [f, f * 1.48, f * 2.1], 0.14), g, at))
    return drive(mix(*parts), 1.6)


def fx_king_up():
    d = 0.5
    rise = sum(np.sin(k * glide(d, 165, 330, 0.7)) / k for k in (1, 2, 3)) * bell_env(int(d * SR), 0.7)
    return drive(mix((rise, 0.4, 0), (thump(0.12, 150, 90, 0.08), 0.8, 0), (fx_catch(), 0.7, 0.36), (horns(0.45, (330, 415.3, 493.9), 0.4), 0.5, 0.38),
                     (clang(0.4, [1319, 1976], 0.25), 0.3, 0.38)), 1.3)


def fx_bind():
    # Links running round and round, then all of it goes tight at 0.42 s.
    return drive(mix((rattle(0.42, 16, True, 430), 0.7, 0), (sweep_noise(0.42, 260, 1400) * np.linspace(0.2, 1, int(0.42 * SR)), 0.5, 0), (thump(0.1, 200, 110, 0.07), 0.7, 0),
                     (fx_thunk(), 1.3, 0.42), (clang(0.5, [294, 466, 740, 1174], 0.3), 0.7, 0.42), (tone(0.35, 92, 124, 0.15, 1500) * decay(11200, 0.3), 0.4, 0.43)), 1.8)


def fx_crown_pass():
    # Gold changing heads: a shimmer that travels, and lands.
    return mix((chime([659.3, 830.6, 987.8, 1318.5], 0.06, 0.5, 0.35, 3400), 0.5, 0), (sweep_noise(0.35, 700, 2600) * bell_env(int(0.35 * SR), 0.5), 0.3, 0),
               (clang(0.6, [1319, 1976, 2637], 0.45), 0.35, 0.2), (horns(0.5, (329.6, 493.9), 0.45), 0.3, 0.2))


def fx_dome_groan():
    # Glass over bronze: the metal gives, and the panes sing about it.
    d = 2.0
    n = int(d * SR)
    at = [0, 0.7, 1.1, d]
    env = np.interp(tt(d), [0, 0.03, 0.7, 1.0, 1.5, d], [0, 0.7, 1, 0.6, 0.9, 0])
    bronze = groan(d, at, [34, 58, 40, 66], [(196, 1.0), (311, 0.9), (587, 0.6), (932, 0.3)])
    ph = 2 * np.pi * np.cumsum(np.interp(tt(d), at, [740, 831, 784, 698])) / SR
    glass = (np.sin(ph) + 0.6 * np.sin(1.507 * ph) + 0.3 * np.sin(2.02 * ph)) * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * tt(d)))
    return drive(mix((bronze * env, 0.8, 0), (whale(d, at, [82, 73, 78, 62]) * env, 0.6, 0), (glass * env, 0.16, 0), (noise(d, 45, 260) * bell_env(n, 0.4), 0.4, 0)), 1.7)


def fx_dome_fall():
    # A slab turning as it comes, then the floor at 0.3 s.
    parts = [(np.sin(glide(0.3, 1047, 392, 0.8)) * np.linspace(0.3, 1, 9600), 0.25, 0), (sweep_noise(0.3, 1800, 500) * np.linspace(0.2, 1, 9600), 0.4, 0),
             (thump(0.6, 210, 38, 0.4, 4), 1.4, 0.3), (noise(0.09, 500, 4600) * decay(2880, 0.03), 1.1, 0.3), (clang(0.7, [784, 1244, 1995, 2793], 0.4), 0.7, 0.3)]
    for i in range(16):  # pieces
        f = rng.uniform(1100, 2600)
        parts.append((clang(0.12, [f, f * 1.47], 0.06), 0.4 * (1 - i / 20), 0.34 + (i / 16) ** 1.5 * 0.55 + rng.random() * 0.02))
    return drive(mix(*parts), 1.8)


def fx_pillar_rise():
    d = 0.75
    n = int(d * SR)
    climb = sum(np.sin(k * glide(d, 73, 147, 0.8)) / k for k in (1, 2, 3, 4)) * bell_env(n, 0.75)
    return drive(mix((slab(d, 12, 30) * np.interp(tt(d), [0, 0.01, 0.6, d], [0, 0.8, 1, 0]), 0.9, 0), (climb, 0.4, 0), (thump(0.2, 130, 60, 0.15), 0.8, 0),
                     (thump(0.35, 190, 52, 0.25), 1.3, 0.72), (clang(0.8, [220, 349, 554, 880], 0.6), 0.7, 0.72)), 1.6)


def fx_pillar_crack():
    parts = [(clang(0.5, [196, 311, 523, 831], 0.3), 0.7, 0), (thump(0.3, 230, 55, 0.2), 1.2, 0), (noise(0.05, 500, 4000) * decay(1600, 0.02), 1.1, 0)]
    for at in (0.09, 0.16, 0.2, 0.27):  # it runs up the bronze
        parts.append((noise(0.04, 500, 3600) * decay(1280, 0.01) + clang(0.04, [rng.uniform(500, 900), 1500], 0.02), 0.55, at))
    return drive(mix(*parts, (rubble(10, 0.15, 0.6, 0.6), 0.6, 0)), 1.8)


def fx_atlas_slam():
    return drive(mix((thump(1.3, 165, 24, 1.0, 5), 1.7, 0), (noise(0.9, 40, 700) * decay(28800, 0.45), 1.0, 0), (noise(0.09, 300, 2800) * decay(2880, 0.035), 0.8, 0),
                     (clang(0.9, [110, 175, 277, 440], 0.6), 0.35, 0.004), (rubble(14, 0.15, 1.1), 0.45, 0), (clang(0.8, [1175, 1760], 0.5), 0.08, 0.12)), 2.5)


def fx_atlas_flick():
    # A finger let go, and a boulder on its way.
    return drive(mix((thump(0.3, 260, 50, 0.2, 4), 1.3, 0), (noise(0.04, 400, 3000) * decay(1280, 0.014), 1.0, 0), (fx_crate()[:4800], 0.5, 0.01),
                     (sweep_noise(0.5, 900, 220) * decay(16000, 0.4, 0.02), 0.8, 0.03)), 1.8)


def sigh(d, f0, f1, big=1.0):
    """A long breath out of a very large chest."""
    n = int(d * SR)
    air = rng.standard_normal(n)
    air = bandpass(air, 280, 620) + bandpass(air, 700, 1250) * 0.7
    throat = growl(d, f0 / big, f1 / big, 0.35)
    return air / np.abs(air).max() * 0.8 + throat / np.abs(throat).max() * 0.6


def fx_atlas_slump():
    # The load comes off: a groan he has kept in for a thousand years, and at 1.0 s his head on the floor.
    d = 1.2
    n = int(d * SR)
    return drive(mix((sigh(d, 98, 52) * np.interp(tt(d), [0, 0.04, 0.6, d], [0, 1, 0.8, 0]), 0.8, 0), (clang(0.5, [220, 349, 554], 0.35), 0.4, 0),
                     (thump(1.1, 150, 26, 0.85, 4), 1.6, 1.0), (noise(0.7, 45, 700) * decay(22400, 0.35), 0.9, 1.0), (rubble(9, 1.05, 1.9, 0.6), 0.5, 0)), 1.8)


def fx_atlas_rest():
    # He sits, breathes out, and nothing is asked of him.
    d = 2.6
    n = int(d * SR)
    warm = sum(g * np.sin(2 * np.pi * f * tt(d)) * (1 + 0.1 * np.sin(2 * np.pi * 4 * tt(d) + f)) for f, g in ((116.5, 1.0), (174.6, 0.8), (233.1, 0.8), (293.7, 0.6), (349.2, 0.35)))
    return mix((thump(0.7, 110, 34, 0.5), 1.0, 0), (noise(0.3, 60, 500) * decay(9600, 0.15), 0.5, 0), (sigh(1.7, 82, 55) * bell_env(int(1.7 * SR), 0.25), 0.4, 0.25),
               (warm * bell_env(n, 0.5), 0.16, 0.3))


def fx_trident_throw():
    d = 0.5
    n = int(d * SR)
    spin = 0.4 + 0.6 * np.sin(np.pi * 13 * tt(d)) ** 2
    three = sum(np.sin(2 * np.pi * f * tt(d)) for f in (587, 740, 880)) * decay(n, 0.4, 0.004) / 3
    return drive(mix((sweep_noise(d, 420, 1900) * decay(n, 0.45, 0.03) * spin, 1.1, 0), (thump(0.35, 220, 48, 0.25), 1.3, 0), (three, 0.35, 0), (splash(0.4, 0.2), 0.4, 0)), 1.7)


def fx_trident_stick():
    # Three points at once, and three notes that shiver against each other.
    d = 1.1
    n = int(d * SR)
    tines = sum(np.sin(2 * np.pi * f * tt(d)) for f in (294, 299, 440, 446, 587, 594)) * decay(n, 0.95, 0.002) / 5
    return drive(mix((thump(0.8, 220, 34, 0.5, 4), 1.5, 0), (noise(0.07, 400, 3800) * decay(2240, 0.022), 1.1, 0), (clang(0.6, [587, 932, 1480, 2217], 0.35), 0.5, 0),
                     (tines, 0.6, 0.01), (rubble(8, 0.08, 0.6, 0.5), 0.4, 0)), 1.9)


def fx_trident_haul():
    # The chain strains and the stone holds, until at 0.6 s it doesn't.
    d = 0.6
    n = int(d * SR)
    pull = np.linspace(0.45, 1, n)
    strain = groan(d, [0, d], [48, 150], [(392, 1.0), (740, 0.9), (1320, 0.5)])
    return drive(mix((strain * pull, 0.7, 0), (tone(d, 98, 175, 0.18, 1500) * pull, 0.35, 0), (thump(0.1, 200, 110, 0.07), 0.8, 0), (rattle(0.55, 8, True, 380), 0.25, 0),
                     (thump(0.45, 260, 46, 0.3, 4), 1.4, d), (noise(0.06, 400, 3600) * decay(1920, 0.02), 1.0, d), (clang(0.7, [587, 932, 1480], 0.45), 0.7, d),
                     (sweep_noise(0.35, 500, 1900) * bell_env(11200, 0.3), 0.6, d), (rubble(7, d, d + 0.45, 0.5), 0.4, 0)), 1.8)


def fx_shark_pass():
    d = 0.9
    n = int(d * SR)
    tail = 0.45 + 0.55 * np.sin(np.pi * 6.5 * tt(d)) ** 2
    return drive(mix((sweep_noise(d, 900, 260) * bell_env(n, 0.22) * tail, 1.0, 0), (noise(d, 45, 260) * bell_env(n, 0.25), 0.9, 0), (np.sin(glide(d, 98, 58)) * bell_env(n, 0.22), 0.6, 0),
                     (droplets(8, 0.4, 0.85, 300, 700), 0.2, 0)), 1.6)


def fx_whale_taken():
    # Her call starts as it always does. Then something takes hold of it, and the end is not hers.
    d = 2.7
    n = int(d * SR)
    hold = np.interp(tt(d), [0, 0.8, 1.3, 2.3, d], [0, 0, 1, 1, 0])
    shake = 1 - 0.8 * hold * (np.sin(2 * np.pi * 11 * tt(d)) > 0)
    low = whale(d, [0, 0.45, 0.95, 1.4, d], [92, 147, 139, 78, 65]) * bell_env(n, 0.35) ** 0.7 * shake
    high = whale(d, [0, 0.6, 1.0, 1.5, d], [349, 247, 233, 139, 98], (1, 0.35, 0.12)) * bell_env(n, 0.4) * shake
    his = choir(d, (65.4, 98.0, 103.8, 155.6), 0.94) * hold
    return drive(far(mix((low, 1.0, 0), (high, 0.36, 0), (his, 0.6, 0), (rattle(0.9, 12, True, 260), 0.12, 0.8), (thump(0.8, 130, 32, 0.6), 0.9, 1.25)), [(0.31, 0.25), (0.62, 0.14), (0.95, 0.08)]), 1.6)


def fx_whale_freed():
    # The same call, let go: it breaks out upwards and settles on a clean fifth.
    d = 2.8
    n = int(d * SR)
    low = whale(d, [0, 0.3, 0.8, 1.5, d], [82, 98, 147, 196, 131]) * bell_env(n, 0.4) ** 0.7
    high = whale(2.1, [0, 0.5, 1.0, 2.1], [262, 392, 523, 392], (1, 0.35, 0.12)) * bell_env(int(2.1 * SR), 0.4)
    glow = sum(np.sin(2 * np.pi * f * tt(1.9)) for f in (261.6, 392.0, 523.3, 659.3)) * bell_env(int(1.9 * SR), 0.4) / 4
    return drive(far(mix((low, 1.0, 0), (high, 0.5, 0.5), (glow, 0.4, 0.9), (clang(0.4, [466, 740, 1174], 0.2), 0.4, 0.02), (rattle(0.35, 7, False, 420), 0.25, 0.03),
                         (droplets(12, 0.6, 2.2, 400, 1100), 0.15, 0)), [(0.31, 0.42), (0.62, 0.27), (0.95, 0.17)]), 1.4)


def fx_flood_rise():
    # Three pushes, each higher up the walls than the last.
    d = 3.0
    n = int(d * SR)
    x = tt(d) / d
    env = np.interp(x, [0, 0.01, 0.85, 1], [0, 0.45, 1, 0])
    push = 0.55 + 0.45 * np.abs(np.sin(np.pi * 3 * x)) ** 0.7
    moan = whale(d, [0, 1.0, 2.0, 2.7, d], [65, 98, 131, 196, 208], (1, 0.7, 0.5, 0.3)) * env
    return drive(mix((sweep_noise(d, 260, 1700) * env * push, 1.0, 0), (noise(d, 40, 300) * env * push, 1.0, 0), (moan, 0.6, 0), (thump(0.8, 120, 32, 0.6), 0.9, 0),
                     (droplets(34, 0.2, 2.8, 260, 900), 0.22, 0)), 1.8)


def fx_current_turn():
    # A warning: the water stops, thinks, and goes the other way.
    d = 1.3
    t = tt(d)
    n = len(t)
    there = np.interp(t, [0, 0.02, 0.3, 0.55, 0.6, 1.0, d], [0, 0.9, 0.7, 0.15, 0.15, 1, 0])
    ph = 2 * np.pi * np.cumsum(np.interp(t, [0, 0.55, 1.0, d], [392, 196, 523, 523])) / SR
    src = np.concatenate([sweep_noise(0.55, 1500, 350), sweep_noise(d - 0.55, 350, 1700)])
    return drive(mix((np.pad(src, (0, n))[:n] * there, 1.0, 0), (noise(d, 50, 280) * there, 0.7, 0), ((np.sin(ph) + 0.4 * np.sin(2 * ph)) * there, 0.35, 0)), 1.5)


def fx_poseidon_roar():
    # A voice used to being heard over storms, with the horns of the hall answering it.
    d = 2.6
    n = int(d * SR)
    env = np.interp(tt(d), [0, 0.08, 0.5, 1.7, d], [0, 0.95, 1, 0.8, 0])
    return drive(mix(((growl(d, 118, 62, 0.8) + growl(d, 59, 39, 0.7)) * env, 1.0, 0), (choir(d, (130.8, 196.0, 261.6, 311.1), 0.89) * env, 0.6, 0),
                     (horns(2.0, (130.8, 196.0, 261.6), 2.2, 0.08), 0.6, 0.25), (sweep_noise(d, 380, 1600) * env, 0.5, 0), (thump(1.4, 110, 28, 1.1), 1.2, 0)), 2.4)


def fx_poseidon_fall():
    # His own trident at 0 s, the last roar, the hall emptying of water at 2.6 s, and then calm water in C major.
    d = 2.8
    n = int(d * SR)
    env = np.interp(tt(d), [0, 0.06, 1.8, d], [0, 1, 0.7, 0])
    parts = [(fx_trident_stick(), 1.0, 0), (thump(1.4, 150, 26, 1.1, 4), 0.8, 0), ((growl(d, 124, 34, 1.0) + growl(d, 62, 24, 0.8)) * env, 0.3, 0.12),
             (choir(d, (130.8, 155.6, 207.7, 311.1), 0.5) * env, 0.3, 0.12), (fx_boss_slam(), 0.6, 1.1), (fx_boss_slam(), 1.8, 2.6), (fx_wave_crash(), 0.9, 2.62),
             (sweep_noise(3.0, 1500, 180) * decay(int(3.0 * SR), 2.4, 0.05), 0.7, 2.7), (droplets(30, 2.9, 5.4, 300, 1000), 0.22, 0),
             (choir(2.8, (130.8, 196.0, 261.6, 329.6, 392.0)) * bell_env(int(2.8 * SR), 0.35), 0.6, 3.0), (horns(2.4, (130.8, 261.6, 329.6), 2.4, 0.3), 0.3, 3.2),
             (chime([523.3, 659.3, 784.0, 1046.5], 0.16, 1.2, 1.0, 2600), 0.25, 3.7)]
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
    "whistle": -14, "gun_out": -8, "broadside": -2, "spit_back": -8, "cloak_shut": -6, "cloak_open": -10, "countess_laugh": -9,
    "candle": -14, "pearl_roll": -11, "pearl_crack": -4, "lure_on": -8, "lure_out": -8, "jaws": -3, "trawl": -6, "latch": -11,
    "whirlpool": -11, "cork": -6, "spout": -5, "weakness": -8, "skill_ready": -24, "skill_wait": -24,
    "laser_charge": -5, "laser": -7, "star_spin": -7, "arm_off": -6, "mirage": -10, "vampire": -6, "drink": -6,
    "eye_turn": -7, "sight": -7, "shaft": -5, "dome_crack": -5, "string_cut": -9, "clank": -6, "curl": -5, "ball_roll": -9,
    "flip": -5, "dig": -9, "shed": -7, "moult": -8,
    "fuse": -10, "noose": -5, "thread_snap": -8, "thunderclap": -5, "wave_rise": -5, "wave_crash": -3, "ink_spread": -9, "flash": -6,
    "warm_light": -11, "grave": -8, "gnaw": -8,
    "plate_down": -8, "plate_up": -10, "sunbeam": -12, "spears_ready": -9, "spears_up": -6, "hoplite_step": -17, "hoplite_thrust": -8,
    "ray_glide": -15, "ray_zap": -8, "flop": -3, "belly_bounce": -7, "munch": -9, "sandwich_drop": -11, "okay": -9, "transform": -3,
    "flex": -5, "punch": -5, "pant": -11, "pop_back": -7, "wave_bye": -10,
    "spear_thrust": -7, "spear_land": -4, "bowl_fork": -5, "bowl_ring": -8, "king_down": -5, "king_up": -7, "bind": -4, "crown_pass": -8,
    "dome_groan": -6, "dome_fall": -4, "pillar_rise": -6, "pillar_crack": -5, "atlas_slam": -2.5, "atlas_flick": -5, "atlas_slump": -3, "atlas_rest": -6,
    "trident_throw": -5, "trident_stick": -3, "trident_haul": -4, "shark_pass": -7, "whale_taken": -3, "whale_freed": -3, "flood_rise": -4,
    "current_turn": -7, "poseidon_roar": -2, "poseidon_fall": -1.5,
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
        "horn": (lambda k: (0.8, 1.0, 0.85, 0.6, 0.45, 0.3, 0.2, 0.12, 0.07, 0.04)[k - 1] if k <= 10 else 0, 3600),
        "tuba": (lambda k: (1.0, 0.85, 0.5, 0.3, 0.16, 0.08, 0.04)[k - 1] if k <= 7 else 0, 900),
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
    if voice == "glass":  # a wet rim, slow to start and slow to stop
        return go(adsr(held, 0.07, 0.8, 0.6, 0.5), ("sine", 1, 0.8, 0.005, 0), ("sine", 1.006, 0.35, 0.005, 0.3), ("sine", 2.003, 0.22, 0.004, 0),
                  ("sine", 3.01, 0.07, 0, 0))
    if voice == "harpsi":  # plucked, thin and a little cruel
        return go(adsr(held, 0.002, 0.45, 0.06, 0.1), ("pulse", 1, 0.7, 0, 0), ("pulse", 2.003, 0.3, 0, 0.3))
    if voice == "harp":  # a plucked string that is left to ring
        return go(adsr(held, 0.002, 0.8, 0.1, 0.45), ("tri", 1, 0.8, 0, 0), ("sine", 2.001, 0.3, 0, 0), ("sine", 3.003, 0.1, 0, 0.2))
    if voice == "brass":  # soft horns: the edge of the note arrives a little after the note
        env = adsr(held, 0.03, 0.5, 0.8, 0.12)
        edge = np.clip(np.arange(len(env)) / SR / 0.09, 0, 1)
        return env * (0.45 * osc("sine", f, len(env), 0.003) + (osc("horn", f, len(env), 0.003) * 0.4 + osc("horn", f * 1.005, len(env), 0.003, 4.6, phase=0.4) * 0.3) * edge)
    if voice == "tuba":
        return go(adsr(held, 0.018, 0.22, 0.6, 0.06), ("tuba", 1, 0.9, 0, 0), ("sine", 1, 0.3, 0, 0))
    if voice == "spark":  # a thin pulse with the current cutting in and out
        env = adsr(held, 0.002, 0.3, 0.45, 0.05)
        cut = 0.68 + 0.32 * np.sign(np.sin(2 * np.pi * 29 * np.arange(len(env)) / SR))
        return env * (0.7 * osc("pulse", f, len(env), 0.004) + 0.35 * osc("pulse", f * 2.004, len(env), phase=0.3)) * np.convolve(cut, np.ones(40) / 40, "same")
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
    if kind == "z":  # finger cymbals
        return clang(0.5, [2093, 3151, 4710], 0.35) * 0.3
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


def m_countess():
    """A waltz that trips. Four bars make 23 beats instead of 24: the last bar always comes in short."""
    s = Song(0.18, 1, 23 * 12)
    a1 = [(6, "Gm", "D5:2 G5:2 Bb5:2"), (6, "D", "A5:1 Bb5:1 A5:1 F#5:1 D5:2"), (6, "Gm", "G5:3 D5:1 Eb5:2"), (5, "Cm", "C5:2 Eb5:1 G5:2")]
    a2 = [(6, "D7", "F#5:2 A5:2 C6:2"), (6, "Gm", "Bb5:2 G5:2 D5:2"), (6, "Cm", "Eb5:1 D5:1 C5:1 Bb4:1 A4:2"), (5, "Gm", "G4:3 D5:1 F#5:1")]
    b1 = [(7, "Eb", "G5:3 Bb5:2 Eb6:2"), (5, "Bb", "D6:2 Bb5:3"), (6, "F#m", "C#6:3 A5:3"), (5, "D", "F#5:2 A5:3")]
    b2 = [(7, "Eb", "G5:2 F5:1 Eb5:2 D5:2"), (5, "Cm", "Eb5:3 G5:2"), (6, "Cm", "C6:2 Bb5:1 A5:1 G5:2"), (5, "D", "F#5:2 D5:3")]
    c1 = [(6, "Gm", "D5:6"), (6, "Eb", "Eb5:6"), (6, "A", "C#5:6"), (5, "D", "D5:5")]
    c2 = [(6, "Gm", "Bb5:6"), (6, "D", "A5:6"), (6, "Ab", "Ab5:6"), (5, "Gm", "G5:5")]
    form = [(a1, 0), (a2, 0), (a1, 1), (a2, 1), (b1, 2), (b2, 2), (b1, 3), (b2, 3), (c1, 4), (c2, 4), (a1, 5), (a2, 5)]
    at = 0
    for phrase, part in form:
        for k, (beats, ch, notes) in enumerate(phrase):
            v = s.meter(beats, at)
            third = 5 if beats == 7 else 4
            if part == 4:  # she stops, and a music box goes on without her
                v.tune(notes, 0, "memory", 0.32, 0, 0.6)
                v.arp([ch], 0, [None, None, 3, None, 5, None][:beats], 1, 0.1, "harpsi")
                v.comp([ch], 0, [0], beats, 0.07, "pad", 53)
                v.bass([ch], 0, [(0, "r", beats)], 0.36)
                v.drums(0, 1, {"w": "x" + "." * (beats - 1)}, 0.24)
            else:
                v.tune(notes, 0, "reed" if part in (2, 3) else "harpsi", 0.33, 0, 0.25)
                if part in (1, 3, 5):
                    v.tune(notes, 0, "lead" if part == 3 else "reed", 0.17, 0, 0.2, harmony=[ch])
                if part == 5:
                    v.tune(notes, 0, "lead", 0.16, 0, 0.2)
                v.bass([ch], 0, [(0, "r", 2)], 0.6, "bass", 31)
                v.comp([ch], 0, [2, third], 0.9, 0.09, "chop", 55)
                row = ["."] * beats
                row[2] = row[third] = "x"
                v.drums(0, 1, {"K": "X" + "." * (beats - 1), "s": "".join(row)}, 0.36 if part == 0 else 0.46)
                if part >= 2:
                    v.drums(0, 1, {"h": "x" * beats}, 0.36)
                if k == 3:  # the stumble
                    v.drums(0, 1, {"t": "...xx"}, 0.5)
            at += beats
    return s.finish(2, 0.32)


def m_lantern():
    """Almost silent, then dread. Kept low and dull on purpose: what little there is above 900 Hz leaves room for the lure and the jaws."""
    s = Song(0.25, 12, 18)
    x = np.arange(s.n) / s.n
    s.tune("r:4 E4:8 | r:12 | r:4 E4:4 F4:4 | r:12", 0, "memory", 0.16, 0, 0.6)
    s.drums(2, 2, {"K": "x-.........."}, 0.22)
    ch = ["Em", "Em", "F", "Em", "Em", "F"]
    s.comp(ch, 4, [0], 12, 0.1, "choir", 40, 0.3)
    s.bass(ch, 4, [(0, "r", 2), (3, "r", 2), (10, 1, 2)], 0.5, "growl", 28)
    s.tune("r:12 | r:6 B3:3 C4:3 | A3:12 | r:6 G3:3 F#3:3 | E3:6 B3:6 | C4:9 r:3", 4, "reed", 0.22, 0, 0.5)
    s.drums(4, 6, {"K": "x-....x-....", "a": "........-..."}, 0.36)
    cd = ["Em", "F", "Em", "Bb", "Am", "B"]
    hunt = [(0, "r", 1), (1, "r", 1), (2, 1, 1), (3, "r", 1), (4, "r", 1), (5, 1, 1), (6, "r", 1), (7, "r", 1), (8, "f", 1), (9, 1, 1), (10, "r", 2)]
    s.comp(cd, 10, [0, 6], 5, 0.12, "choir", 43, 0.3)
    s.bass(cd, 10, hunt, 0.5, "growl", 28)
    s.tune("E3:3 B3:3 C4:4 B3:2 | A3:3 C4:3 F4:6 | E4:3 D#4:3 B3:4 G3:2 | F4:6 D4:3 Bb3:3 | E4:4 C4:4 A3:4 | D#4:6 F#4:6", 10, "reed", 0.32, 0, 0.35)
    s.drums(10, 6, {"G": "X...........", "K": "x..x..x...x.", "a": "......x....."}, 0.44, {"G": "X.....X.....", "K": "x..x..xx.xxx", "t": "...x..x.xxxx"})
    s.comp(["Em", "Em"], 16, [0], 12, 0.07, "choir", 40, 0.5)
    s.drums(16, 1, {"G": "X..........."}, 0.5)
    s.drums(17, 1, {"K": "x-.........."}, 0.22)
    swell = np.interp(x * 18, [0, 4, 10, 16, 17.5, 18], [0.35, 0.6, 1, 1, 0.4, 0.35])
    drone = sum(g * np.sin(2 * np.pi * round(f * s.n / SR) * x) for f, g in ((41.2, 0.5), (82.4, 0.4), (82.9, 0.35), (123.5, 0.14), (174.6, 0.05)))
    return s.finish(4, 0.5, 2600) + (drone * 0.2 + noise(s.n / SR, 60, 300)[:s.n] * 0.1) * swell


def m_starfish():
    """The Reef's own mode, but in fives, one beat for each arm. Bright on top, a half step of menace underneath."""
    s = Song(0.2, 10, 28)
    ca = ["Em", "A", "C", "B", "Em", "G", "A", "B"]
    a = ("E5:3 B5:3 A5:2 F#5:2 | E5:3 C#5:3 E5:2 A5:2 | G5:3 E5:3 G5:2 C6:2 | B5:3 F#5:3 D#5:2 F#5:2 | "
         "E5:3 G5:3 B5:2 D6:2 | D6:3 B5:3 A5:2 G5:2 | C#6:3 A5:3 E5:2 F#5:2 | D#5:3 F#5:3 B5:4")
    cb = ["Em", "F", "Em", "F", "Am", "B7", "C", "B"]
    b = ("E5:1 F5:1 E5:1 B4:2 E5:1 G5:2 F5:2 | F5:3 A5:3 C6:2 A5:2 | E5:1 F5:1 E5:1 B4:2 E5:1 G5:2 B5:2 | A5:3 F5:3 E5:2 F5:2 | "
         "C6:3 A5:3 E5:2 A5:2 | B5:3 A5:3 F#5:2 D#5:2 | G5:3 E5:3 C6:2 E6:2 | D#6:5 B5:5")
    cc = ["Em", "C", "Am", "B"]
    c = "E6:2 B5:2 G5:2 F#5:2 B4:2 | E6:2 C6:2 G5:2 E5:2 C5:2 | E6:2 C6:2 A5:2 E5:2 C5:2 | D#6:2 B5:2 A5:2 F#5:2 D#5:2"
    push = [(0, "r", 1.5), (1.5, "r", 1.5), (3, "r", 1.5), (4.5, "r", 1.5), (6, "o", 1), (7, "r", 1), (8, "f", 1), (9, "o", 1)]
    creep = [(0, "r", 1), (1, 1, 1), (2, "r", 1), (3, "r", 1), (4, 1, 1), (5, "r", 1), (6, "o", 1), (7, "r", 1), (8, 1, 1), (9, "r", 1)]
    beat = {"k": "X..x..x.x.", "s": "...X....X.", "h": "x-xx-xx-x-"}
    fill = {"k": "X..x..X.X.", "s": "...X..xxXX", "t": "....xx.x.x"}
    bub = [0, 2, 4, 3, 5, 4, 3, 5, 2, 4]
    for bar, full in ((0, 0), (16, 1)):
        s.tune(a, bar, "lead", 0.25)
        if full:
            s.tune(a, bar, "reed", 0.18, 0, 0.2, harmony=ca)
        s.arp(ca, bar, bub, 1, 0.09 if full else 0.13)
        s.comp(ca, bar, [3, 6, 8], 0.8, 0.055)
        s.bass(ca, bar, push, 0.46)
        s.drums(bar, 8, beat, 0.52, fill)
    s.tune(b, 8, "reed", 0.32)
    s.tune(b, 8, "lead", 0.17, 0, 0.2, harmony=cb)
    s.comp(cb, 8, [0], 10, 0.05, "choir", 52)
    s.bass(cb, 8, creep, 0.46, "growl")
    s.drums(8, 8, {"K": "X..x..x.x.", "s": "...X....X.", "h": "xxxxxxxxxx", "a": "x........."}, 0.5, fill)
    s.tune(c, 24, "bell", 0.34, 0, 0.5)  # five notes, five arms
    s.comp(cc, 24, [0], 10, 0.07, "choir", 50, 0.3)
    s.bass(cc, 24, [(k * 2, "r", 1.5) for k in range(5)], 0.44)
    s.drums(24, 4, {"K": "x.x.x.x.x."}, 0.46, {"K": "X.X.X.X.X.", "s": "--xxxxxXXX"})
    return s.finish(3, 0.34)


def m_midnight(calm=False):
    """One ping and its answer, over and over, in a very large dark. The pings fall on the same beats in both mixes."""
    s = Song(0.25, 16, 16)
    ch = ["F#m", "F#m", "D", "F#m", "F#m", "Bm", "D", "C#"]
    ping = ("C#6:7 r:9 | r:6 F#5:6 r:4 | C#6:7 r:9 | r:6 A5:4 G#5:6 | C#6:7 r:9 | r:6 D5:6 r:4 | C#6:7 r:9 | r:6 E#5:10").replace("E#", "F")
    low = ("r:16 | r:8 F#3:4 G#3:4 | A3:10 F#3:6 | r:16 | C#4:6 B3:4 A3:6 | B3:10 F#3:6 | A3:6 G#3:4 F#3:6 | F3:8 G#3:8")
    for bar in (0, 8):
        s.tune(ping, bar, "bell", 0.42 if calm else 0.36, 0, 1.0)
        s.comp(ch, bar, [0], 16, 0.1 if calm else 0.09, "choir", 42, 0.3)
        if calm:
            s.bass(ch, bar, [(0, "r", 12)], 0.42, "bass", 30)
            s.drums(bar, 8, {"K": "x-.............."}, 0.26)
            if bar:
                s.tune(low, bar, "memory", 0.18, 1, 0.5)
        else:
            s.tune(low, bar, "reed", 0.3, 0, 0.35)
            s.bass(ch, bar, [(0, "r", 1), (1, "r", 1), (3, "r", 1), (4, "r", 1), (6, "o", 1), (7, "r", 1), (9, "r", 1), (10, "f", 1), (12, "r", 1), (13, "r", 1),
                             (14, 1, 1), (15, "r", 1)], 0.48, "growl", 30)
            if bar:
                s.arp(ch, bar, [0, None, 2, None, 4, None, 3, None, 0, None, 2, None, 5, None, 3, None], 1, 0.09, "pluck", 54)
            s.drums(bar, 8, {"K": "X.....x...x.....", "a": "............x...", "w": "...-..-..-..-.--"} if bar == 0 else
                    {"K": "X..x..x...x.x...", "s": "....x.......X...", "a": "x...............", "h": "x-x-x-x-x-x-x-x-"}, 0.5,
                    {"K": "X..X..X...X.X.X.", "t": "....x..x.xx.xxxx", "a": "x..............."})
    x = np.arange(s.n) / s.n
    drone = sum(g * np.sin(2 * np.pi * round(f * s.n / SR) * x) for f, g in ((46.25, 0.5), (92.5, 0.4), (92.9, 0.35), (138.6, 0.12)))
    return s.finish(5, 0.55, 5000 if calm else 7000) + drone * (0.16 if calm else 0.1)


def m_midnight_calm():
    return m_midnight(True)


def m_isopod():
    """A funeral march. Then the pallbearers start to run, with the same tune, until the bell stops them."""
    s = Song(0.15, 1, 352)
    march, run, halt = s.meter(16, 0), s.meter(6, 128), s.meter(16, 320)
    cm = ["Bm", "Bm", "G", "F#", "Em", "Bm", "C", "F#"]
    m = ("B3:6 D4:2 F#4:6 E4:2 | D4:4 C#4:4 B3:8 | D4:6 E4:2 G4:6 F#4:2 | E4:4 D4:4 C#4:8 | "
         "E4:6 G4:2 B4:6 A4:2 | F#4:6 D4:2 B3:8 | C4:6 E4:2 G4:8 | F#4:6 E4:2 Bb3:8")
    g = ("B4:2 D5:1 F#5:2 E5:1 | D5:1 C#5:1 B4:1 B4:3 | D5:2 E5:1 G5:2 F#5:1 | E5:1 D5:1 C#5:1 C#5:3 | "
         "E5:2 G5:1 B5:2 A5:1 | F#5:2 D5:1 B4:3 | C5:2 E5:1 G5:2 E5:1 | F#5:1 E5:1 C#5:1 Bb4:3")
    ch = ["Em", "Bm", "C", "Bm", "Em", "C", "F#", "F#"]
    h = ("G5:3 B5:3 | F#5:2 G5:1 F#5:2 D5:1 | E5:3 G5:3 | F#5:1 E5:1 D5:1 B4:3 | "
         "B5:2 A5:1 G5:2 E5:1 | C6:3 G5:3 | Bb5:2 C#6:1 F#5:3 | E5:1 D5:1 C#5:1 Bb4:3")
    march.tune(m, 0, "reed", 0.38, 0, 0.35)
    march.tune(m, 0, "lead", 0.13, 1, 0.4)
    march.comp(cm, 0, [0, 8], 6, 0.08, "choir", 47, 0.3)
    march.bass(cm, 0, [(0, "r", 5), (6, "r", 2), (8, "f", 5), (14, "r", 2)], 0.5, "bass", 28)
    march.drums(0, 4, {"K": "X.....x.x.......", "a": "........x......."}, 0.5)
    march.drums(4, 4, {"K": "X.....x.x.....x.", "a": "........x.......", "s": "-..---..-...----"}, 0.5, {"K": "X...X...X.X.X.X.", "s": "--------xxxxxxXX"})
    march.tune("B4:16 | r:16 | B4:16 | r:16 | B4:16 | r:16 | B4:16 | r:16", 0, "bell", 0.2, 0, 0.6)  # tolling
    beat = {"k": "X.xX.x", "s": "...X.-", "h": "x-xx-x"}
    fill = {"k": "X..X..", "s": "..xXxX", "t": "xxx..."}
    for bar, tune, chords, full in ((0, g, cm, 0), (8, g, cm, 1), (16, h, ch, 1), (24, g, cm, 1)):
        run.tune(tune, bar, "reed" if bar == 16 else "lead", 0.3 if bar == 16 else 0.27, 0, 0.2)
        if full:
            run.tune(tune, bar, "lead" if bar == 16 else "reed", 0.17, 0, 0.15, harmony=chords)
        if bar == 24:
            run.tune(tune, bar, "reed", 0.18, -1, 0.1)
        run.bass(chords, bar, GALLOP, 0.46, "growl", 28)
        run.comp(chords, bar, [2, 5], 0.8, 0.06)
        run.drums(bar, 8, dict(beat, a="x.....") if bar >= 16 else beat, 0.52, fill)
    halt.tune("B3:8 F#3:8 | G3:6 F#3:2 F#3:8", 0, "reed", 0.32, 0, 0.5)
    halt.tune("B4:16 | Bb4:16", 0, "bell", 0.3, 0, 0.7)
    halt.comp(["Bm", "F#"], 0, [0], 15, 0.1, "choir", 47, 0.3)
    halt.bass(["Bm", "F#"], 0, [(0, "r", 12)], 0.5, "bass", 28)
    halt.drums(0, 2, {"G": "X..............."}, 0.5, {"K": "X.......x.....x."})
    return s.finish(4, 0.34)


def m_barreleye():
    """It hangs there and looks up. The same three rising notes in every part; what changes is how much time there is between them."""
    s = Song(0.2, 12, 24)
    c1 = ["F", "F", "G", "G", "Em", "Em", "F", "E"]
    t1 = ("C5:3 F5:3 B5:6 | r:12 | D5:3 G5:3 C#6:6 | r:6 B5:6 | B5:6 G5:3 F#5:3 | E5:12 | A5:3 C6:3 B5:6 | G#5:12")
    c2 = ["Am", "F", "Dm", "E", "Am", "F", "Dm", "E"]
    t2 = ("E5:3 A5:3 C6:4 B5:2 | A5:4 F5:2 C5:6 | F5:3 A5:3 D6:4 C6:2 | B5:4 G#5:2 E5:6 | "
          "A5:3 C6:3 E6:6 | D6:2 C6:4 A5:6 | F5:3 D5:3 A5:3 G5:3 | G#5:6 B5:6")
    t3 = ("A5:1 E5:1 A5:1 C6:3 B5:1 A5:1 B5:1 E5:3 | F5:1 C5:1 F5:1 A5:3 C6:3 A5:3 | D5:1 A4:1 D5:1 F5:3 A5:3 F5:3 | E5:1 G#5:1 B5:1 D6:3 B5:3 G#5:3 | "
          "A5:1 E5:1 A5:1 C6:3 B5:1 A5:1 B5:1 E5:3 | F5:1 A5:1 C6:1 E6:3 C6:3 A5:3 | D6:3 C6:1 A5:1 F5:1 D5:3 F5:3 | E5:1 F5:1 G#5:1 B5:3 E6:6")
    s.tune(t1, 0, "glass", 0.4, 0, 0.8)
    s.arp(c1, 0, [None, None, 3, None, None, 5, None, None, 4, None, None, 2], 1, 0.1, "bell", 60, 0.7)
    s.comp(c1, 0, [0], 12, 0.09, "pad", 50, 0.3)
    s.bass(c1, 0, [(0, "r", 5), (6, "r", 5)], 0.42)
    s.drums(0, 8, {"K": "x-....x-...."}, 0.34)
    s.tune(t2, 8, "glass", 0.36, 0, 0.6)
    s.tune(t2, 8, "reed", 0.17, -1, 0.3)
    s.arp(c2, 8, [0, None, 2, 3, None, 4, 5, None, 4, 3, None, 2], 1, 0.11, "pluck", 60, 0.5)
    s.comp(c2, 8, [0, 6], 5, 0.07, "choir", 50, 0.3)
    s.bass(c2, 8, [(0, "r", 2), (3, "r", 2), (6, "f", 2), (9, "r", 2)], 0.44)
    s.drums(8, 8, {"K": "X.....x.....", "w": "...x..-..x..", "h": "..x..x..x..x"}, 0.46, {"K": "X..x..X..x..", "s": "......xxxxxX"})
    s.tune(t3, 16, "lead", 0.25, 0, 0.3)
    s.tune(t3, 16, "glass", 0.22, 0, 0.4, harmony=c2)
    s.arp(c2, 16, [0, 2, 4, 5, 4, 2, 1, 3, 5, 4, 3, 1], 1, 0.09, "pluck", 60)
    s.comp(c2, 16, [0, 6], 3, 0.08, "choir", 50, 0.2)
    s.bass(c2, 16, [(k, {2: "o", 5: 1, 8: "o", 10: "f"}.get(k, "r"), 1) for k in range(12)], 0.46, "growl")
    s.drums(16, 8, {"k": "X..x.xX..x.x", "s": "...X.....X..", "h": "x-xx-xx-xx-x"}, 0.52, {"k": "X..x..X.....", "s": "...x..xxxxXX", "t": "xx.xx......."})
    return s.finish(4, 0.45)


def m_atlantis(calm=False):
    """A city that still stands, on a bright morning. D major with a raised fourth, horns for the tune, harps for the water, and a bass that walks."""
    s = Song(0.25, 8, 36)
    ca = ["D", "E", "G", "D", "Bm", "E", "A", "D"]
    a1 = ("D5:3 E5:1 F#5:2 A5:2 | G#5:3 F#5:1 E5:4 | B5:3 A5:1 G5:2 D5:2 | F#5:6 r:2 | "
          "D6:3 C#6:1 B5:2 F#5:2 | G#5:3 A5:1 B5:4 | C#6:2 B5:1 A5:1 E5:2 G5:2 | F#5:3 E5:1 D5:2 A4:2")
    a2 = ("D5:3 E5:1 F#5:2 A5:2 | G#5:3 F#5:1 E5:4 | B5:3 A5:1 G5:2 D5:2 | F#5:6 r:2 | "
          "D6:3 C#6:1 B5:2 F#5:2 | G#5:3 A5:1 B5:4 | C#6:2 B5:1 A5:1 E5:2 C#6:2 | D6:6 r:2")
    cb = ["G", "D", "A", "Bm", "G", "D", "E", "A"]
    b = ("D6:4 B5:2 D6:2 | A5:6 F#5:2 | E5:2 A5:2 C#6:3 B5:1 | B5:4 F#5:4 | "
         "B5:3 A5:1 G5:2 B5:2 | A5:4 D5:2 F#5:2 | G#5:3 B5:1 E6:4 | C#6:2 B5:2 A5:4")
    cc = ["D", "C", "G", "A"]
    c = "A5:4 D6:4 | G5:4 E6:4 | D6:4 B5:4 | C#6:4 E6:4"
    walk = [(0, "r", 2), (2, "t", 2), (4, "f", 2), (6, "t", 2)]
    stride = [(0, "r", 1.5), (2, "t", 1), (3, "f", 1), (4, "o", 1.5), (6, "f", 1), (7, "t", 1)]
    peal = [5, None, 3, None, 4, None, 2, None]
    water = [0, 1, 2, 3, 4, 5, 4, 3, 2, 3, 4, 5, 4, 3, 2, 1]
    form = ((0, ca, a1), (8, ca, a2), (16, cb, b), (24, ca, a2))
    if calm:
        for bar, ch, tune in form:
            s.tune(tune, bar, "harp" if bar in (0, 16) else "bell", 0.34 if bar in (0, 16) else 0.22, 0, 0.6)
            s.arp(ch, bar, [0, None, 2, None, 3, None, 4, None], 1, 0.15, "harp", 57, 0.6)
            s.comp(ch, bar, [0], 8, 0.05, "pad", 57)
            s.bass(ch, bar, [(0, "r", 3), (4, "f", 3)], 0.36)
            s.drums(bar, 8, {"K": "x.......", "z": "....-..."}, 0.22)
        s.tune(c, 32, "bell", 0.26, 0, 0.8)
        s.arp(cc, 32, water, 0.5, 0.11, "harp", 57, 0.6)
        s.comp(cc, 32, [0], 8, 0.06, "pad", 57)
        s.bass(cc, 32, [(0, "r", 6)], 0.36)
        s.drums(32, 4, {"z": "x..."}, 0.2)
        return s.finish(3, 0.5, 7500)
    beat = {"k": "X...x.x.", "s": "..x...X.", "h": "x-x-x-xx", "z": "x...-..."}
    fill = {"k": "X...x...", "s": "..x.xxXX", "t": "..x..xx."}
    for bar, ch, tune in form:
        full = bar >= 16
        s.tune(tune, bar, "brass", 0.33, 0, 0.3)
        s.tune(tune, bar, "lead", 0.1 if bar else 0.06, 0, 0.3)
        if bar:
            s.tune(tune, bar, "brass", 0.2, 0, 0.2, harmony=ch)
        if full:
            s.tune(tune, bar, "bell", 0.12, 1 if bar == 24 else 0, 0.5)
        s.arp(ch, bar, water, 0.5, 0.15, "harp", 62, 0.4)
        s.arp(ch, bar, peal, 1, 0.09, "bell", 74, 0.5)
        s.comp(ch, bar, [0, 4], 3, 0.07, "pad", 57)
        s.bass(ch, bar, stride if full else walk, 0.58, "bass", 31)
        s.drums(bar, 8, beat if bar else {"k": "X...x...", "s": "..-...x.", "h": "x-x-x-x-", "z": "x...-..."}, 0.72, fill)
    s.tune(c, 32, "bell", 0.36, 0, 0.7)
    s.tune(c, 32, "brass", 0.24, -1, 0.3)
    s.arp(cc, 32, water, 0.5, 0.17, "harp", 57, 0.5)
    s.comp(cc, 32, [0], 8, 0.08, "pad", 57)
    s.bass(cc, 32, walk, 0.58, "bass", 31)
    s.drums(32, 4, {"K": "X...x...", "z": "x.x.x.x."}, 0.7, {"K": "X...X...", "s": "x.xxxxXX", "z": "x...x..."})
    return s.finish(3, 0.36, 9500)


def m_atlantis_calm():
    return m_atlantis(True)


def m_merman():
    """Announced like an emperor, and then he turns out to be this. A shuffle for tuba and band, with a few steps he doesn't quite make."""
    s = Song(60 / 132 / 3, 12, 34)
    ca = ["F", "F", "Bb", "F", "F", "Dm", "G7", "C7"]
    a1 = ("C5:2 C5:1 F5:2 G5:1 A5:3 F5:3 | C6:2 A5:1 F5:2 A5:1 C5:3 r:3 | D5:2 D5:1 Bb5:2 A5:1 G5:3 F5:3 | A5:3 F5:2 G5:1 A5:3 r:3 | "
          "C5:2 C5:1 F5:2 G5:1 A5:3 F5:3 | D6:2 C6:1 A5:2 F5:1 D5:3 r:3 | B4:2 D5:1 G5:2 A5:1 B5:3 G5:3 | Bb5:2 G5:1 E5:2 D5:1 C5:3 r:3")
    ce = ["F", "F", "Bb", "F", "F", "Bb", "C7", "F"]
    a2 = ("C5:2 C5:1 F5:2 G5:1 A5:3 F5:3 | C6:2 A5:1 F5:2 A5:1 C5:3 r:3 | D5:2 D5:1 Bb5:2 A5:1 G5:3 F5:3 | A5:3 F5:2 G5:1 A5:3 r:3 | "
          "C5:2 C5:1 F5:2 G5:1 A5:3 F5:3 | D6:2 C6:1 Bb5:2 A5:1 G5:3 r:3 | E5:2 G5:1 Bb5:2 A5:1 G5:3 E5:3 | F5:3 r:3 F5:3 r:3")
    cb = ["Dm", "Dm", "A7", "A7", "Bb", "F", "G7", "C7"]
    call = ("D3:3 E3:3 F3:3 A3:3 | r:12 | C#3:3 E3:3 G3:3 A3:3 | r:12 | Bb2:3 D3:3 F3:3 D3:3 | A2:3 C3:3 F3:3 A3:3 | G3:3 F3:3 D3:3 B2:3 | C3:3 r:3 C3:2 C3:1 C3:3")
    answer = ("r:12 | r:3 F5:2 E5:1 D5:3 A4:3 | r:12 | r:3 G5:2 F5:1 E5:3 C#5:3 | D5:6 F5:6 | C5:6 A5:6 | B5:6 G5:6 | E5:3 r:3 G5:2 A5:1 Bb5:3")
    pomp = "C5:3 C5:2 C5:1 F5:3 A5:3 | G5:3 G5:2 G5:1 C6:4 r:2"
    oom = [(0, "r", 2.4), (6, "f", 2.4)]
    beat = {"k": "X.....x.....", "s": "...x.....x..", "h": "x.xx.xx.xx.x"}
    trip = {"k": "X.....x.....", "s": "...x........", "w": "......x.x.xx", "t": "........x..x"}  # he misses a step
    s.tune(pomp, 0, "brass", 0.3, 0, 0.3)
    s.tune(pomp, 0, "brass", 0.24, 0, 0.2, harmony=["F", "C"])
    s.tune(pomp, 0, "brass", 0.2, -1, 0.2)
    s.bass(["F", "C"], 0, [(0, "r", 3), (3, "r", 2), (5, "r", 1), (6, "r", 5)], 0.55, "tuba", 29)
    s.drums(0, 2, {"K": "X..x.xX.....", "s": "x..x.xxxxxxx"}, 0.5)
    s.add(tone(0.34, 98, 58, 0.35, 700) * bell_env(int(0.34 * SR), 0.3), 22, 0.3)  # and somebody in the back row comes in late
    for bar, ch, tune, part in ((2, ca, a1, 0), (10, ce, a2, 1), (26, ce, a2, 2)):
        s.tune(tune, bar, "reed" if part == 0 else "brass", 0.38 if part == 0 else 0.32, 0, 0.15, 0.75)
        if part:
            s.tune(tune, bar, "reed", 0.2, 0, 0.1, 0.75, harmony=ch)
            s.tune(tune, bar, "lead", 0.1, 0, 0.1, 0.7)
        if part == 2:
            s.tune(tune, bar, "pluck", 0.2, 1, 0.2, 0.6)
        s.bass(ch, bar, oom, 0.9, "tuba", 29, 0.85)
        s.comp(ch, bar, [3, 9], 1.6, 0.1)
        for half in (0, 4):
            s.drums(bar + half, 4, beat, 0.62, trip)
    s.tune(call, 18, "tuba", 0.68, 0, 0.1, 0.8)
    s.tune(answer, 18, "reed", 0.36, 0, 0.25, 0.8)
    s.tune(answer, 18, "pluck", 0.16, 1, 0.3, 0.7)
    s.bass(cb[4:], 22, [(0, "r", 2.4), (6, "r", 2.4)], 0.45, "bass", 29)
    s.comp(cb, 18, [3, 9], 1.6, 0.09)
    s.drums(18, 4, {"k": "X.....x.....", "w": "...x.....x.x"}, 0.62, trip)
    s.drums(22, 4, beat, 0.62, trip)
    for bar in (9, 25):  # a slide into the tune
        s.add(tone(0.36, 131, 262, 0.35, 1300, 0.8) * bell_env(int(0.36 * SR), 0.7), bar * 12 + 9, 0.26, 0.2)
    return s.finish(3, 0.24)


def m_merman_strong():
    """The same tune, note for note where it can be, in the minor and at a run. Everything lands on the first beat, because silence comes before it."""
    s = Song(60 / 160 / 4, 16, 42)
    ca = ["Fm", "Fm", "Bbm", "Db", "Fm", "Db", "Eb", "C7"]
    a1 = ("C5:3 C5:1 F5:3 G5:1 Ab5:4 F5:4 | C6:3 Ab5:1 F5:3 Ab5:1 C5:8 | Db5:3 Db5:1 Bb5:3 Ab5:1 G5:4 F5:4 | Ab5:4 F5:3 G5:1 Ab5:8 | "
          "C5:3 C5:1 F5:3 G5:1 Ab5:4 F5:4 | Db6:3 C6:1 Ab5:3 F5:1 Db5:8 | Bb4:3 Eb5:1 G5:3 Ab5:1 Bb5:4 G5:4 | Bb5:3 G5:1 E5:3 G5:1 C5:8")
    ce = ["Fm", "Fm", "Bbm", "Db", "Fm", "Db", "Eb", "F"]
    a2 = ("C5:3 C5:1 F5:3 G5:1 Ab5:4 F5:4 | C6:3 Ab5:1 F5:3 Ab5:1 C5:8 | Db5:3 Db5:1 Bb5:3 Ab5:1 G5:4 F5:4 | Ab5:4 F5:3 G5:1 Ab5:8 | "
          "C5:3 C5:1 F5:3 G5:1 Ab5:4 F5:4 | Db6:3 C6:1 Bb5:3 Ab5:1 F5:8 | Eb5:3 G5:1 Bb5:3 Ab5:1 G5:4 Eb5:4 | F5:12 r:4")
    cb = ["Db", "Db", "Eb", "Eb", "Fm", "Fm", "Db", "C"]
    b = ("Ab4:6 Ab4:2 Db5:6 Eb5:2 | F5:8 Db5:8 | Bb4:6 Bb4:2 Eb5:6 F5:2 | G5:8 Eb5:8 | "
         "C5:6 C5:2 F5:6 G5:2 | Ab5:8 F5:8 | Db6:6 C6:2 Ab5:8 | G5:8 E5:8")
    cc = ["Fm", "Fm", "C7", "C7", "Db", "Ab", "Bb", "C7"]
    call = ("F3:4 G3:4 Ab3:4 C4:4 | r:16 | E3:4 G3:4 Bb3:4 C4:4 | r:16 | Db3:4 F3:4 Ab3:4 F3:4 | C3:4 Eb3:4 Ab3:4 C4:4 | Bb3:4 Ab3:4 F3:4 D3:4 | C3:4 r:4 C3:3 C3:1 C3:4")
    answer = ("r:16 | r:4 Ab5:3 G5:1 F5:4 C5:4 | r:16 | r:4 Bb5:3 Ab5:1 G5:4 E5:4 | F5:8 Ab5:8 | Eb5:8 C6:8 | D6:8 Bb5:8 | G5:4 r:4 Bb5:3 C6:1 Bb5:4")
    pomp = "C5:4 C5:3 C5:1 F5:4 Ab5:4 | G5:4 G5:3 G5:1 C6:8"
    charge = [(at + k, step, 1) for at, step in ((0, "r"), (4, "r"), (8, "r"), (12, "f")) for k in (0, 2, 3)]
    beat = {"k": "X..xX.xxX..xX.xx", "s": "....X.......X...", "h": "x.xxx.xxx.xxx.xx"}
    hard = dict(beat, a="x...............")
    fill = {"k": "X...X...X...X...", "s": "....x.xxxxxxXXXX", "t": "xxx.x..........."}
    s.tune(pomp, 0, "brass", 0.42, 0, 0.3)
    s.tune(pomp, 0, "brass", 0.32, 0, 0.2, harmony=["Fm", "C"])
    s.tune(pomp, 0, "lead", 0.16, 0, 0.3)
    s.comp(["Fm", "C"], 0, [0], 14, 0.13, "brass", 48)
    s.bass(["Fm", "C"], 0, charge, 0.5, "growl", 29)
    s.drums(0, 1, {"G": "X...............", "s": "X..............."}, 0.8)
    s.drums(0, 2, {"K": "X...X..xX...X...", "a": "x..............."}, 0.52, fill)
    for bar, ch, tune, part in ((2, ca, a1, 0), (10, ce, a2, 1), (34, ce, a2, 2)):
        s.tune(tune, bar, "brass", 0.32, 0, 0.2)
        s.tune(tune, bar, "lead", 0.17, 0, 0.2)
        if part:
            s.tune(tune, bar, "brass", 0.22, 0, 0.15, harmony=ch)
        if part == 2:
            s.tune(tune, bar, "reed", 0.16, 1, 0.2)
            s.comp(ch, bar, [0], 16, 0.06, "choir", 53)
        s.comp(ch, bar, [0, 6, 12], 1.6, 0.075)
        s.bass(ch, bar, charge, 0.62, "growl", 29)
        s.drums(bar, 8, hard if part else beat, 0.58, fill)
    s.tune(b, 18, "brass", 0.34, 0, 0.35)
    s.tune(b, 18, "lead", 0.14, 1, 0.35)
    s.tune(b, 18, "brass", 0.26, 0, 0.2, harmony=cb)
    s.arp(cb, 18, [0, 1, 2, 3, 4, 5, 4, 3, 2, 3, 4, 5, 4, 3, 2, 1], 1, 0.1, "harp", 65, 0.3)
    s.comp(cb, 18, [0], 16, 0.07, "choir", 53)
    s.bass(cb, 18, charge, 0.62, "growl", 29)
    s.drums(18, 8, {"K": "X.......X.......", "k": "....x.xx....x.xx", "s": "....X.......X..-", "h": "x.x.x.x.x.x.x.x."}, 0.58, fill)
    s.tune(call, 26, "brass", 0.44, 0, 0.15)
    s.tune(call, 26, "growl", 0.45, -1, 0.0)
    s.tune(answer, 26, "brass", 0.34, 0, 0.3)
    s.tune(answer, 26, "lead", 0.18, 0, 0.3)
    s.bass(cc, 26, [(k * 2, "r", 1.5) for k in range(8)], 0.4, "growl", 29)
    s.comp(cc, 26, [0, 6, 12], 1.6, 0.075)
    s.drums(26, 4, {"K": "X...X...X...X...", "a": "x...............", "h": "..x...x...x...x."}, 0.52)
    s.drums(30, 4, {"K": "X...X...X...X...", "s": "----x-------x-xx", "h": "..x...x...x...x."}, 0.52, fill)
    return s.finish(3, 0.28)


def m_kings():
    """A duel in E major. The spear is brass, the lightning is a stuttering pulse. They cut into each other, finish each other's phrases, and then sing together."""
    s = Song(0.09, 16, 40)
    ca = ["E", "E", "D", "A", "C#m", "C#m", "B", "B"]
    spear = ("E5:3 B5:1 B5:4 A5:2 G#5:2 F#5:2 G#5:2 | B5:4 G#5:4 r:8 | r:16 | r:12 E5:2 G#5:2 | "
             "C#6:3 G#5:1 E5:4 F#5:2 G#5:2 C#6:4 | B5:4 G#5:4 r:8 | r:16 | r:8 B5:2 A5:2 G#5:2 F#5:2")
    bowl = ("r:16 | r:8 E6:1 B5:1 G#5:1 E5:1 B5:4 | D6:3 A5:1 A5:4 F#5:2 A5:2 D6:2 E6:2 | C#6:4 A5:4 E5:1 A5:1 C#6:1 E6:1 r:4 | "
            "r:16 | r:8 G#5:1 C#6:1 E6:1 C#6:1 G#5:4 | B5:3 F#5:1 D#5:4 F#5:2 B5:2 C#6:2 D#6:2 | F#6:4 D#6:4 r:8")
    cb = ["A", "B", "G#m", "C#m", "A", "B", "E", "E"]
    both = ("E5:4 A5:4 C#6:6 B5:2 | D#6:6 B5:2 F#5:8 | D#5:4 G#5:4 B5:6 A5:2 | G#5:8 E5:8 | "
            "E5:4 A5:4 C#6:6 E6:2 | D#6:6 C#6:2 B5:8 | G#5:4 B5:4 E6:8 | E6:8 r:8")
    cc = ["E", "E", "D", "D", "C#m", "C#m", "B", "B"]
    first, second = [], []  # the clash: the same blow, struck half a bar apart
    for r, t, f, o in (("E5", "G#5", "B5", "E6"), ("D5", "F#5", "A5", "D6"), ("C#5", "E5", "G#5", "C#6"), ("B4", "D#5", "F#5", "B5")):
        first.append(f"{r}:2 {r}:2 {t}:2 {f}:2 {o}:4 {f}:4 | {t}:2 {f}:2 {o}:2 {f}:2 {t}:8")
        second.append(f"r:8 {r}:2 {r}:2 {t}:2 {f}:2 | {o}:4 {f}:4 {t}:2 {f}:2 {o}:2 {f}:2")
    charge = [(at + k, step, 1) for at, step in ((0, "r"), (4, "r"), (8, "r"), (12, "f")) for k in (0, 2, 3)]
    beat = {"k": "X..x..x.X..x..x.", "s": "....X.......X...", "h": "x.xxx.xxx.xxx.xx"}
    hard = {"k": "X..x..x.X.xx..x.", "s": "....X..-....X.-x", "h": "x.xxx.xxx.xxx.xx", "z": "x.......x......."}
    fill = {"k": "X...X...X...X...", "s": "....x.xxx.xxXXXX", "t": "xxx.x....x......"}
    for bar in (0, 8):
        s.tune(spear, bar, "brass", 0.34, 0, 0.25)
        s.tune(spear, bar, "lead", 0.13, 0, 0.2)
        s.tune(bowl, bar, "spark", 0.27, 0, 0.25)
        if bar:
            s.tune(spear, bar, "brass", 0.24, 0, 0.15, harmony=ca)
            s.tune(bowl, bar, "spark", 0.14, 0, 0.15, harmony=ca)
        s.comp(ca, bar, [0, 6, 12], 1.6, 0.06)
        s.bass(ca, bar, charge, 0.66, "growl", 28)
        s.drums(bar, 8, hard if bar else beat, 0.58, fill)
    for bar in (16, 32):
        s.tune(both, bar, "brass", 0.32, 0, 0.25)
        s.tune(both, bar, "spark", 0.2, 0, 0.2, harmony=cb)
        if bar == 32:
            s.tune(both, bar, "lead", 0.13, 0, 0.25)
            s.tune(both, bar, "bell", 0.12, 1, 0.4)
        s.arp(cb, bar, [0, 2, 3, 5, 4, 3, 2, 3, 0, 2, 3, 5, 4, 3, 2, 1], 1, 0.09, "harpsi", 64, 0.2)
        s.comp(cb, bar, [0], 16, 0.07, "pad", 56)
        s.bass(cb, bar, charge, 0.66, "growl", 28)
        s.drums(bar, 8, hard, 0.6, fill)
    s.tune(" | ".join(first), 24, "brass", 0.4, 0, 0.1)
    s.tune(" | ".join(second), 24, "spark", 0.28, 0, 0.1)
    s.bass(cc, 24, [(k * 2, "r", 1.5) for k in range(8)], 0.52, "growl", 28)
    s.drums(24, 4, {"K": "X...x...X...x...", "a": "x.......x......."}, 0.5)
    s.drums(28, 4, {"K": "X...x...X...x...", "s": "--x---x---x---xx", "a": "x.......x......."}, 0.54, fill)
    return s.finish(3, 0.26)


def m_atlas():
    """A working song for one man. The load comes down on the first beat of every bar and he lifts it again on the third. From the ninth bar the whole city helps him carry the tune."""
    s = Song(0.25, 12, 22)
    ca = ["Bbm", "Gb", "Db", "Ab", "Bbm", "Gb", "Ebm", "F"]
    a = ("Bb3:6 F4:4 Eb4:2 | Db4:9 Bb3:3 | F4:6 Ab4:4 Gb4:2 | Eb4:9 r:3 | "
         "Bb3:6 F4:4 Ab4:2 | Bb4:6 Gb4:3 Db4:3 | Eb4:6 Gb4:3 Bb4:3 | A4:9 r:3")
    cc = ["Db", "Ab", "Gb", "Db", "Ebm", "F"]
    c = "Ab4:6 Db5:6 | C5:9 Eb5:3 | Db5:6 Bb4:6 | Ab4:9 F4:3 | Gb4:6 Bb4:3 Eb5:3 | C5:6 A4:6"
    lift = [(0, "r", 5), (6, "r", 2.5), (9, "f", 2.5)]
    haul = [(0, "r", 2), (2, "r", 1), (3, "r", 2), (5, "r", 1), (6, "r", 2), (8, "f", 1), (9, "o", 2), (11, "f", 1)]
    s.tune(a, 0, "brass", 0.27, 0, 0.4)
    s.tune(a, 0, "tuba", 0.22, -1, 0.2)
    s.comp(ca, 0, [0], 12, 0.09, "choir", 46, 0.3)
    s.bass(ca, 0, lift, 0.6, "tuba", 29)
    s.drums(0, 8, {"G": "X...........", "K": "......x..-..", "a": ".........x.."}, 0.5, {"G": "X...........", "K": "......x..x..", "t": "......x.xxxx"})
    s.tune(a, 8, "brass", 0.32, 1, 0.35)
    s.tune(a, 8, "choir", 0.3, 0, 0.3)
    s.tune(a, 8, "brass", 0.19, 1, 0.2, harmony=ca)
    s.comp(ca, 8, [0, 6], 6, 0.14, "choir", 50, 0.3)
    s.bass(ca, 8, haul, 0.78, "growl", 29)
    s.drums(8, 8, {"G": "X...........", "K": "...x..x..x.x", "s": "......X....-", "a": "x..........."}, 0.68, {"G": "X.....X.....", "s": "......xxxxxX", "t": "..xxxx......"})
    s.tune(c, 16, "brass", 0.38, 0, 0.35)
    s.tune(c, 16, "lead", 0.13, 0, 0.35)
    s.tune(c, 16, "brass", 0.24, 0, 0.2, harmony=cc)
    s.tune(c, 16, "bell", 0.15, 1, 0.6)
    s.comp(cc, 16, [0, 6], 6, 0.17, "choir", 50, 0.3)
    s.arp(cc, 16, [0, 1, 2, 3, 4, 5, 5, 4, 3, 2, 1, 0], 1, 0.1, "harp", 61, 0.4)
    s.bass(cc, 16, haul, 0.82, "growl", 29)
    s.drums(16, 6, {"G": "X.....x.....", "K": "...x.x...x.x", "s": "......X....x", "a": "x..........."}, 0.72, {"G": "X...........", "K": "......x....."})
    for bar in (3, 7, 11, 15, 21):  # bronze and glass, giving a little
        d = 2.2
        s.add(groan(d, [0, 1.0, d], [30, 46, 26], [(233, 1.0), (415, 0.7), (830, 0.35)]) * bell_env(int(d * SR), 0.45), bar * 12 + 2, 0.12, 0.5)
    x = np.arange(s.n) / s.n
    drone = sum(g * np.sin(2 * np.pi * round(f * s.n / SR) * x) for f, g in ((58.27, 0.5), (58.6, 0.35), (116.5, 0.25), (174.6, 0.08)))
    return s.finish(3, 0.42, 7000) + drone * 0.12 * np.interp(x * 22, [0, 8, 16, 21, 22], [1, 0.8, 0.5, 0.8, 1])


POSEIDON_UNIT, POSEIDON_OPENING, POSEIDON_BARS = 0.145, 8, 48  # seconds, then bars of 12. The opening plays once


def m_poseidon(calm=False):
    """Everything the Sleeper's music is not: awake, in tune and very sure of itself. Four beats of three to the bar, so it rolls like a swell, and a real wave breaks every second bar."""
    cp = ["Cm", "Ab", "Eb", "Bb", "Cm", "Ab", "Fm", "G"]
    p = ("C5:6 G5:5 F5:1 | Eb5:6 C5:3 Eb5:3 | G5:6 Bb5:5 Ab5:1 | F5:9 r:3 | "
         "C5:6 G5:5 Bb5:1 | C6:6 Ab5:3 Eb5:3 | F5:3 Ab5:3 C6:3 Ab5:3 | B5:6 G5:3 D5:3")
    ce = ["Cm", "Ab", "Eb", "Bb", "Ab", "Bb", "C", "C"]
    e = ("C5:6 G5:5 F5:1 | Eb5:6 C5:3 Eb5:3 | G5:6 Bb5:5 Ab5:1 | F5:6 Bb5:6 | "
         "C6:6 Ab5:3 C6:3 | D6:6 Bb5:3 D6:3 | E6:9 D6:1 C6:1 G5:1 | C6:9 r:3")
    cw = ["Cm", "Bb", "Ab", "G", "Cm", "Bb", "Ab", "G"]
    w = ("C5:1 D5:1 Eb5:1 G5:3 Eb5:1 D5:1 C5:1 G4:3 | Bb4:1 C5:1 D5:1 F5:3 D5:1 C5:1 Bb4:1 F4:3 | Ab4:1 C5:1 Eb5:1 Ab5:3 G5:1 F5:1 Eb5:1 C5:3 | B4:1 D5:1 G5:1 B5:3 G5:3 D5:3 | "
         "C5:1 Eb5:1 G5:1 C6:3 G5:1 F5:1 Eb5:1 C5:3 | D5:1 F5:1 Bb5:1 D6:3 C6:1 Bb5:1 F5:1 D5:3 | Eb5:1 Ab5:1 C6:1 Eb6:3 D6:1 C6:1 Ab5:1 Eb5:3 | D5:1 G5:1 B5:1 D6:3 B5:3 G5:3")
    cs = ["Cm", "Cm", "Ab", "Ab", "Fm", "Fm", "G", "G"]
    st = ("C4:4 C4:4 Eb4:4 | G4:4 F4:4 Eb4:4 | C4:4 C4:4 Eb4:4 | Ab4:4 G4:4 Eb4:4 | F4:4 F4:4 Ab4:4 | C5:4 Bb4:4 Ab4:4 | G4:4 G4:4 B4:4 | D5:4 F5:4 G5:4")
    cq = ["Eb", "Bb", "Fm", "Cm", "Ab", "Eb", "Bb", "G"]
    q = ("G5:9 F5:3 | D5:6 F5:6 | Ab5:9 G5:3 | Eb5:6 G5:6 | C6:9 Bb5:3 | G5:6 Bb5:6 | F5:6 Bb5:6 | B5:6 D6:6")
    s = Song(POSEIDON_UNIT, 12, POSEIDON_BARS)
    first = Song(POSEIDON_UNIT, 12, POSEIDON_OPENING, 1.0)
    roll = [0, 1, 2, 3, 4, 5, 5, 4, 3, 2, 1, 0]
    call = "r:12 | r:6 G4:3 C5:3 | G5:12 | r:6 Eb5:3 G5:3 | C6:12 | r:12 | Ab5:6 F5:6 | G5:12"
    co = ["Cm", "Cm", "Cm", "Ab", "Ab", "Fm", "Fm", "G"]
    form = ((0, cp, p), (8, ce, e), (16, cw, w), (24, cs, st), (32, cq, q), (40, ce, e))
    if calm:  # the same tide, seen from the shore
        for bar, ch, tune in form:
            low = bar == 24
            s.tune(tune, bar, "glass" if bar in (0, 16, 40) else "brass", 0.24 if bar in (0, 16, 40) else 0.2, 0 if low or bar in (0, 16, 40) else -1, 0.6)
            s.comp(ch, bar, [0], 12, 0.08, "choir", 48, 0.3)
            s.arp(ch, bar, [0, None, 2, None, 4, None, 5, None, 3, None, 1, None], 1, 0.08, "harp", 60, 0.5)
            s.bass(ch, bar, [(0, "r", 9)], 0.42, "bass", 29)
            s.drums(bar, 8, {"K": "x-.........."}, 0.24)
        first.comp(co, 0, [0], 12, 0.08, "choir", 48, 0.3)
        first.tune(call, 0, "glass", 0.2, 0, 0.6)
        first.bass(co, 0, [(0, "r", 9)], 0.4, "bass", 29)
        first.drums(0, 8, {"K": "x-.........."}, 0.24)
    else:
        charge = [(0, "r", 1), (2, "r", 1), (3, "r", 1), (5, "r", 1), (6, "r", 1), (8, "r", 1), (9, "f", 1), (11, "o", 1)]
        beat = {"K": "X.....X..x..", "s": "...X.....X..", "h": "x.xx.xx.xx.x", "t": "..........xx"}
        big = {"G": "X...........", "k": "X.x...X.xx..", "s": "...X.....X.x", "h": "x.xx.xx.xx.x", "a": "x..........."}
        fill = {"G": "X...........", "K": "X..X..X..X..", "s": "......xxxxXX", "t": "..xxxx......"}
        for bar, ch, tune in form:
            if bar == 24:
                s.tune(tune, bar, "brass", 0.46, 0, 0.2)
                s.tune(tune, bar, "growl", 0.4, -1, 0.0)
                s.tune(tune, bar, "lead", 0.12, 1, 0.25)
                s.comp(ch, bar, [0, 4, 8], 2, 0.1, "choir", 50, 0.2)  # three across the four
                s.bass(ch, bar, [(0, "r", 2), (2, "r", 1), (4, "r", 2), (6, "r", 1), (8, "r", 2), (10, "o", 1)], 0.54, "growl", 29)
                s.drums(bar, 8, {"G": "X...........", "K": "X...X...X...", "s": "..-...-...xx", "a": "x...x...x..."}, 0.5, fill)
                continue
            hymn = bar == 32
            s.tune(tune, bar, "brass", 0.31, 0, 0.3)
            s.tune(tune, bar, "choir" if hymn else "lead", 0.26 if hymn else 0.13, 0, 0.3)
            if bar != 0:
                s.tune(tune, bar, "brass", 0.24, 0, 0.2, harmony=ch)
            if bar == 40:
                s.tune(tune, bar, "reed", 0.16, 1, 0.25)
            s.comp(ch, bar, [0, 6] if bar != 16 else [0], 6 if bar != 16 else 12, 0.15, "choir", 50, 0.3)
            if bar != 16:
                s.arp(ch, bar, roll, 1, 0.12, "harp", 60, 0.3)
            s.bass(ch, bar, charge, 0.7, "growl", 29)
            s.drums(bar, 8, beat if bar in (0, 16) else big, 0.52, fill)
        first.tune(call, 0, "brass", 0.42, 0, 0.5)
        first.tune(call, 0, "brass", 0.26, -1, 0.3)
        first.comp(co, 0, [0], 12, 0.12, "choir", 48, 0.3)
        first.bass(co, 0, [(0, "r", 5), (6, "r", 5)], 0.5, "growl", 29)
        first.drums(0, 4, {"G": "X...........", "t": ".........xxx"}, 0.44)
        first.drums(4, 4, {"G": "X.....x.....", "t": "...xxx...xxx", "s": "......--xxxx"}, 0.48, fill)

    def sea(n):
        """One wave every two bars: it draws back, gathers and breaks on the beat."""
        x = np.arange(n) / (POSEIDON_UNIT * 24 * SR) % 1
        gather, broken = np.clip((x - 0.45) / 0.55, 0, 1) ** 2.2, np.exp(-x * 5) * np.minimum(1, x * 60)
        d = n / SR
        return noise(d, 220, 1100)[:n] * gather * 0.3 + (noise(d, 300, 2600)[:n] * 0.34 + noise(d, 50, 300)[:n] * 0.4) * broken

    level, echo, hi = (0.9, 0.5, 6000) if calm else (1.3, 0.36, 8500)
    a = int(round(POSEIDON_OPENING * 12 * POSEIDON_UNIT * SR))
    loop = s.finish(3, echo, hi) + sea(s.n) * level
    opening = first.finish(3, echo, hi)[:a] + sea(a) * level
    fade = np.linspace(0, 1, 1600)
    opening[-1600:] = opening[-1600:] * (1 - fade) + loop[-1600:] * fade  # the last 50 ms turn into what comes before the loop point
    opening[:3200] *= np.linspace(0, 1, 3200)
    return np.concatenate([opening, loop])


def m_poseidon_calm():
    return m_poseidon(True)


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


def a_midnight():
    s = Song(1.0, 1, 28)
    x = np.arange(s.n) / s.n
    for at, f in ((3.2, 70), (11.8, 54), (19.5, 63)):  # old bone taking the weight
        d = rng.uniform(1.2, 2.0)
        n = int(d * SR)
        s.add(groan(d, [0, d], [15, 9], [(f * 3.1, 1.0), (f * 5.7, 0.6), (f * 9.4, 0.25)]) * bell_env(n, 0.4), at, 0.22, 0.8)
    for _ in range(12):  # small lights, each with a small sound
        f = rng.choice([554.4, 740.0, 830.6, 1108.7])
        s.add(np.sin(2 * np.pi * f * tt(0.5)) * decay(16000, 0.4, 0.02), rng.uniform(0, 28), rng.uniform(0.015, 0.05), 1.0)
    for at in (7.5, 23.6):  # something passes, far above
        s.add(whale(3.0, [0, 1.3, 3.0], [82, 98, 61], (1, 0.5, 0.25)) * bell_env(int(3.0 * SR), 0.5), at, 0.16, 0.6)
    drone = sum(g * np.sin(2 * np.pi * round(f * 28) * x) for f, g in ((46.25, 0.6), (46.8, 0.5), (92.5, 0.3), (139, 0.12)))
    return (s.finish(0.7, 0.62, 3000) + drone * 0.16 * slow(s.n, 3, 0, 0.5) + noise(28, 36, 130) * 0.4 * slow(s.n, 2, 0.3, 0.45)
            + noise(28, 160, 480) * 0.07 * slow(s.n, 5, 0.1, 0.1))


def a_atlantis():
    s = Song(1.0, 1, 28)
    x = np.arange(s.n) / s.n
    for at, f, g in ((3.0, 587.3, 0.1), (4.1, 440.0, 0.07), (13.4, 659.3, 0.08), (20.6, 587.3, 0.1), (21.5, 880.0, 0.05), (22.7, 493.9, 0.07)):  # bells, some streets away
        toll = play_note("bell", midi("A4") + round(12 * np.log2(f / 440)), 2.2)
        s.add(bandpass(np.pad(toll, (0, 8000)), 200, 1500), at, g, 1.0)
    for _ in range(7):  # small bubbles going up past the windows
        at, f = rng.uniform(0, 28), rng.uniform(520, 900)
        for i in range(rng.integers(3, 6)):
            s.add(blip(0.07, f * 1.09 ** i, f * 1.09 ** i * 1.5, 0.05), at + i * rng.uniform(0.06, 0.1), rng.uniform(0.04, 0.1), 0.6)
    light = sum(g * np.sin(2 * np.pi * round(f * 28) * x) * slow(s.n, k, 0.13 * k, 0.1) for f, g, k in ((293.7, 0.5, 2), (440, 0.4, 3), (587.3, 0.25, 5), (740, 0.12, 4)))
    return (s.finish(0.6, 0.6, 5000) + light * 0.022 + noise(28, 260, 1100) * 0.24 * slow(s.n, 5, 0, 0.25) + noise(28, 900, 2600) * 0.1 * slow(s.n, 4, 0.4, 0.15)
            + noise(28, 60, 240) * 0.14 * slow(s.n, 3, 0.2))


def a_tide():
    s = Song(1.0, 1, 30)
    x = np.arange(s.n) / s.n
    for _ in range(150):  # water running down gold: every drop rings a little
        f = rng.uniform(700, 1500)
        s.add(blip(0.05, f, f * 1.35, 0.03) + clang(0.05, [f * 1.5, f * 2.38], 0.03) * 0.25, rng.uniform(0, 30), rng.uniform(0.015, 0.07), 0.7)
    for at in (6.0, 19.5):  # the hall answers with one very low note
        s.add(clang(3.0, [65.4, 98.6, 156, 247], 2.4) * decay(3 * SR, 2.6, 0.3), at, 0.16, 0.8)
    surf = (0.5 - 0.5 * np.cos(2 * np.pi * (x * 4 - 0.12 * np.sin(2 * np.pi * x * 4)))) ** 1.6  # four waves, quicker in than out
    drone = sum(g * np.sin(2 * np.pi * round(f * 30) * x) for f, g in ((65.4, 0.5), (65.9, 0.4), (98, 0.25), (130.8, 0.1)))
    return (s.finish(0.47, 0.6, 5500) + noise(30, 45, 260) * 0.5 * (0.2 + 0.8 * surf) + noise(30, 220, 1000) * 0.2 * (0.12 + 0.88 * surf)
            + noise(30, 900, 2600) * 0.035 * slow(s.n, 3, 0.3, 0.4) + drone * 0.08 * slow(s.n, 2, 0.2, 0.5))


AMBIENCE = {"wreck": -32, "reef": -35, "trench": -32, "city": -32, "midnight": -33, "atlantis": -34, "tide": -32}


# Loudness target in LUFS. Combat music leaves room for the anchor to be heard.
MUSIC = {"title": -21, "wreck": -21, "reef": -21, "trench": -21, "boss": -20, "shop": -21, "victory": -18, "defeat": -20,
         "wreck_calm": -25, "reef_calm": -25, "trench_calm": -25, "drop": -22, "sleeper": -18.5, "sleeper_calm": -24,
         "countess": -20, "lantern": -21, "starfish": -20, "midnight": -21, "midnight_calm": -25,
         "isopod": -20, "barreleye": -20.5,
         "atlantis": -21, "atlantis_calm": -25, "merman": -20.5, "merman_strong": -20,
         "kings": -20, "atlas": -20, "poseidon": -18.5, "poseidon_calm": -24}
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
