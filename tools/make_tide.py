"""The Throne of Tides: the hall where Poseidon sits, half in the sea, and everything that is his. Runs after make_atlantis.py.

The king is sculpted like the Sleeper: shapes in a height field, lit from the upper left and cut down to the palette."""
import math
import os
import random
import sys
import numpy as np
from PIL import Image
from pix import Cv, RGB
from make_world import OUT, TAU, Tile, save, specks
from make_extra import dither, whale_body, whale_fin
from make_sleeper import Sculpt, extend, soften

TONES = {
    "tb0": "1c0f1c", "tb1": "3a1f2a", "tb2": "5e3431", "tb3": "8a4f3a", "tb4": "b57548", "tb5": "d9a066", "tb6": "f3cf98",  # old bronze skin
    "th0": "33507a", "th1": "5f86ab", "th2": "93b8cc", "th3": "c4dfe2", "th4": "ecf7f0", "th5": "ffffff",  # hair like foam
    "tr0": "061029", "tr1": "0a2150", "tr2": "0f3a72", "tr3": "175c92", "tr4": "1f86a8", "tr5": "46b8bb", "tr6": "b6ecdc",  # a robe of water
    "tg0": "4a2413", "tg1": "8a521f", "tg2": "c98a2c", "tg3": "f2c04e", "tg4": "fde79a", "tg5": "ffffff",  # gold
    "tc0": "4a0f24", "tc1": "8e1f38", "tc2": "d1424e", "tc3": "f67d72", "tc4": "ffc0a8",  # red coral, and everything he has taken
    "tm0": "0a1230", "tm1": "101c44", "tm2": "17285a", "tm3": "213874", "tm4": "34569a", "tm5": "6d94c8",  # dark blue marble
    "tf0": "182a4e", "tf1": "20345f", "tf2": "293f70", "tf3": "324c80", "tf4": "4a6da0", "tf5": "7d6a48",  # the floor, and the gold let into it
    "tp0": "04142e", "tp1": "072044", "tp2": "0c3160", "tp3": "1a5a86", "tp4": "5fb4c4",  # deep water
    "tw0": "0a2f55", "tw1": "15608a", "tw2": "3aa0bc", "tw3": "95dcdc", "tw4": "eefcf6",  # running water
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
SKIN = ["tb0", "tb1", "tb2", "tb3", "tb4", "tb5", "tb6"]
FOAM = ["th0", "th1", "th2", "th3", "th4", "th5"]
ROBE = ["tr0", "tr1", "tr1", "tr2", "tr2", "tr3", "tr3", "tr4", "tr5", "tr6"]
GOLD = ["tg0", "tg1", "tg2", "tg3", "tg4", "tg5"]
CORAL = ["tc0", "tc1", "tc2", "tc3", "tc4"]
MARBLE = ["tm0", "tm1", "tm2", "tm3", "tm4", "tm5"]

# ------------------------------------------------------------------ the king
KW, KH = 152, 150
FOOT = (76, 140)  # where he stands, inside a frame
## Per pose: near hand, far hand (from the middle of the body, which is 78 above the floor), lean, how far he sinks.
POSES = {
    "walk": ((-31, 18), (27, 24), 0.0, 0),
    "wind": ((-40, 0), (35, -6), -4.0, 1),
    "thrust": ((40, 2), (-30, 22), 6.0, 2),
    "hurl": ((-24, -46), (36, -8), -4.0, 0),
    "beckon": ((46, -6), (26, 24), 3.0, 0),
    "raise": ((-42, -38), (42, -38), 0.0, -1),
    "kneel": ((30, 46), (24, 34), 9.0, 22),
    "strain": ((42, 6), (38, -4), -7.0, 4),
    "sit": ((-30, 12), (31, 14), 0.0, 14),
    "pierced": ((-38, 10), (36, 2), -6.0, 18),
}


def king(pose="walk", i=0, scale=1.0, w=KW, h=KH, ox=None, oy=None, eyes="lit"):
    near, far, lean, low = POSES[pose]
    a = Sculpt(w, h, scale, w / 2 if ox is None else ox, h - 10 if oy is None else oy)
    t = i / 4 * TAU
    bob = math.sin(t) * 1.0
    by = -78 + low + bob  # the middle of the chest
    cx = lean * 0.55
    hx, hy = lean * 1.25 + 3, by - 31 + (7 if pose == "kneel" else -2 if pose == "pierced" else 0)
    floor = 0

    def arm(sx, hand, cz):
        hx1, hy1 = cx + hand[0], by + hand[1]
        dx, dy = hx1 - sx, hy1 - (by - 13)
        far_out = math.hypot(dx, dy)
        bend = max(0, 44 - far_out) * 0.55 + 4
        s = -1 if dx * (1 if hand[0] < 0 else -1) < 0 else 1
        nx, ny = -dy / (far_out or 1), dx / (far_out or 1)
        if ny < 0 and hand[1] > -20:
            nx, ny = -nx, -ny
        ex, ey = sx + dx * 0.5 + nx * bend, by - 13 + dy * 0.5 + ny * bend
        a.tube([(sx, by - 13), (sx + (ex - sx) * 0.55, by - 13 + (ey - by + 13) * 0.55), (ex, ey)], lambda u: 9.6 - 2.6 * u + 1.6 * math.sin(u * math.pi), SKIN, cz)
        a.tube([(ex, ey), (ex + (hx1 - ex) * 0.5, ey + (hy1 - ey) * 0.5), (hx1, hy1)], lambda u: 7.4 - 2.4 * u + 1.2 * math.sin(u * math.pi), SKIN, cz + 2)
        u0 = 0.52  # a gold cuff on the forearm
        a.tube([(ex + (hx1 - ex) * u0, ey + (hy1 - ey) * u0), (ex + (hx1 - ex) * 0.86, ey + (hy1 - ey) * 0.86)], lambda u: 7.2 - u * 0.6, GOLD, cz + 3)
        a.commit(a.ell(hx1, hy1, 6.4, 6.0, 7, cz + 6), SKIN)
        k = math.atan2(hy1 - ey, hx1 - ex)
        if pose in ("beckon", "raise", "strain", "pierced"):  # open fingers
            for f in range(4):
                q = k + (f - 1.5) * 0.42
                a.tube([(hx1 + math.cos(q) * 3, hy1 + math.sin(q) * 3), (hx1 + math.cos(q) * 7, hy1 + math.sin(q) * 7), (hx1 + math.cos(q * 0.9 + k * 0.1) * 10.5, hy1 + math.sin(q * 0.9 + k * 0.1) * 10.5)], lambda u: 2.1 - u * 0.5, SKIN, cz + 7)

    # the cloak behind him, a wave that never quite breaks
    long = min(66, floor - by - 8)
    for k in range(7):
        out = -20 - k * 4.2
        sway = math.sin(t + k * 0.9) * 2.6
        a.tube([(cx - 12 - k, by - 18 + k * 1.6), (cx + out * 0.86, by + long * 0.3), (cx + out + sway * 0.6, by + long * 0.66), (cx + out * 1.12 + sway, by + long * (1.0 - k * 0.05)), (cx + out * 1.3 - 5 + sway, by + long * (0.96 - k * 0.06))],
               lambda u: 5.6 * (1 - u ** 3 * 0.75), ROBE, -10 - k * 2)
    if pose != "sit":
        arm(cx + 19, far, 2)
    # legs under water: a column of robe that widens into surf
    wide = {"kneel": 34, "sit": 32, "pierced": 33}.get(pose, 27)
    f = a.ell(cx * 0.5, by + 34, 21, 34, 22)
    f = np.maximum(f, np.where(a.Y > by + 26, 0, -99) * 0 + a.ell(cx * 0.3, floor - 10, wide, 17, 22, 0) if low < 30 else f)
    d = np.clip((a.Y - (by + 14)) / max(1.0, floor - by - 14), 0, 1)
    half = 15 + (wide - 12) * d ** 1.4
    q = (a.X - cx * (1 - d) * 0.9) / half
    skirt = np.where((np.abs(q) < 1) & (a.Y > by + 10) & (a.Y < floor - 1 + np.sin(a.X * 0.5 + t) * 1.2), 17 * np.sqrt(np.maximum(0, 1 - q * q)) + d * 6, -999)
    for k in range(7):  # folds that run like water
        x0 = -12 + k * 4
        dd, _ = a.dist([(cx * 0.8 + x0, by + 16), (cx * 0.4 + x0 * 1.5 + math.sin(t + k) * 3, by + 44), (x0 * 2.1 + math.sin(t + k * 1.3) * 3, floor)], 34)
        skirt = skirt + 3.2 * np.exp(-(dd / 2.0) ** 2) - 2.6 * np.exp(-((dd - 3.6) / 1.6) ** 2)
    a.commit(skirt, ROBE, cut=-900)
    if pose in ("sit", "kneel"):  # knees pushing the cloth forward
        for s in ((-1, 1) if pose == "sit" else (1,)):
            a.commit(a.ell(cx * 0.5 + s * 14, by + 33, 12, 9, 14, 14), ROBE)
            a.tube([(cx * 0.5 + s * 14, by + 34), (s * 15, by + 46), (s * 16, floor - 11)], lambda u: 9.5 - u * 1.5, ROBE, 13)
    # chest and belly, heavy but strong
    f = a.ell(cx, by - 4, 24, 20, 23)
    f = np.maximum(f, a.ell(cx * 0.9, by + 9, 19, 16, 21))
    for s in (-1, 1):
        f = np.maximum(f, a.ell(cx + s * 9.5, by - 6, 11.5, 9, 9, 17))
        f = np.maximum(f, a.ell(cx + s * 21, by - 14, 11.5, 10.5, 16, 4))
    f = a.bump(f, [(cx + 1, by - 13), (cx + 1, by - 2), (cx, by + 16)], -3.4, 1.4)
    for k in range(3):
        f = a.bump(f, [(cx - 11, by + 4 + k * 5), (cx, by + 5.4 + k * 5), (cx + 11, by + 4 + k * 5)], -2.0, 1.1)
    a.commit(f, SKIN)
    # belt with a shell
    a.tube([(cx * 0.8 - 19, by + 16), (cx * 0.8, by + 20), (cx * 0.8 + 19, by + 16)], lambda u: 3.4, GOLD, 16)
    a.commit(a.ell(cx * 0.8, by + 20, 6.4, 5.4, 8, 18), GOLD)
    # the wave over his shoulder, foam along its crest
    a.tube([(cx + 23, by - 13), (cx + 11, by - 5), (cx - 4, by + 6), (cx - 17, by + 17)], lambda u: 5.8 + math.sin(u * 5 + t) * 1.0, ROBE, 21)
    a.tube([(cx + 26, by - 8), (cx + 15, by + 0), (cx + 1, by + 10), (cx - 12, by + 20)], lambda u: 2.0 + 0.7 * math.sin(u * 16 + t), FOAM, 25)

    # hair streaming behind
    for k in range(8):
        y0 = hy - 9 + k * 2.4
        sway = math.sin(t + k * 0.9) * 3.4
        a.tube([(hx - 6, y0), (hx - 17, y0 - 1 + sway * 0.4), (hx - 27 - k % 3 * 3, y0 + 3 + sway), (hx - 35 - k % 2 * 6, y0 + 9 + k * 1.6 + sway * 1.5)], lambda u: 4.8 * (1 - u) + 0.9, FOAM, 8 + k % 3 * 2)
    # the head
    f = a.ell(hx, hy, 12.6, 14.6, 17, 14)
    f = np.maximum(f, a.ell(hx + 1, hy + 7, 10, 9, 13, 16))
    for s in (-1, 1):
        d2 = ((a.X - (hx + 2 + s * 5.6)) / 4.2) ** 2 + ((a.Y - (hy + 0.6)) / 2.9) ** 2
        f = f - 8 * np.exp(-d2 ** 1.4)
        f = a.bump(f, [(hx + 2 + s * 11, hy - 3), (hx + 2 + s * 6, hy - 4.6), (hx + 2 + s * 1.6, hy - 1.6)], 4.4, 1.7)
        f = np.maximum(f, a.ell(hx + 1.5 + s * 7.6, hy + 5.0, 4.2, 3.0, 4, 26))
    f = a.bump(f, [(hx + 2, hy - 2), (hx + 2.6, hy + 3), (hx + 3, hy + 5.6)], 6.4, 2.2)
    a.commit(f, SKIN)
    for s in (-1, 1):  # brows
        a.tube([(hx + 2 + s * 12, hy - 5.6), (hx + 2 + s * 6.5, hy - 6.4), (hx + 2 + s * 1.8, hy - 2.8)], lambda u: 1.4 + 0.9 * math.sin(u * 3), FOAM, 36)
    # the beard, wave behind wave
    drop = 40 if pose not in ("kneel", "pierced") else 30
    for k, (x0, l, z) in enumerate(((-10, 0.72, 22), (11, 0.72, 22), (-7, 0.9, 25), (8.4, 0.9, 25), (-3.4, 1.0, 28), (5.2, 1.0, 28), (1, 1.12, 30))):
        sway = math.sin(t + k * 1.1) * 3.0
        a.tube([(hx + x0, hy + 7), (hx + x0 * 1.5 + 1, hy + 9 + drop * l * 0.34), (hx + x0 * 1.3 + sway * 0.6 + lean * 0.3, hy + 9 + drop * l * 0.7), (hx + x0 * 0.7 + sway + 4 * math.copysign(1, x0) + lean * 0.4, hy + 8 + drop * l)],
               lambda u: 5.4 - 4.2 * u ** 1.6, FOAM, z)
    for s in (-1, 1):  # moustache
        a.tube([(hx + 2.4, hy + 7.4), (hx + 2.4 + s * 6, hy + 8.4), (hx + 2 + s * 12, hy + 12.6), (hx + 2 + s * 16, hy + 10 + math.sin(t) * 1.4)], lambda u: 2.8 - 1.9 * u, FOAM, 38)
    # crown: a gold band, and living coral growing out of it
    tilt = 0.24 if pose == "kneel" else 0.0
    for k, (x0, l) in enumerate(((-11, 9), (-6, 13), (0.6, 17), (7, 13), (12.4, 9))):
        bx, bye = hx + x0, hy - 9.5 - (1 - abs(x0) / 13) * 2.4 + x0 * tilt
        top = (bx + x0 * 0.34 + tilt * 10, bye - l)
        a.tube([(bx, bye), (bx + x0 * 0.05, bye - l * 0.5), top], lambda u: 2.5 - u * 0.9, CORAL, 24)
        for s in (-1, 1):
            m = 0.5 + 0.12 * s
            jx, jy = bx + (top[0] - bx) * m, bye + (top[1] - bye) * m
            a.tube([(jx, jy), (jx + s * 3.4, jy - 2.4), (jx + s * 3.8, jy - 5.4)], lambda u: 1.6 - u * 0.4, CORAL, 25)
    a.tube([(hx - 13, hy - 7 - 13 * tilt), (hx - 6, hy - 10.4 - 6 * tilt), (hx + 1.4, hy - 11.4), (hx + 8, hy - 10.4 + 6 * tilt), (hx + 14, hy - 7 + 13 * tilt)], lambda u: 3.3, GOLD, 30)
    a.commit(a.ell(hx + 1.4, hy - 11.6, 3.2, 3.4, 5, 32), ["tr2", "tr4", "tr5", "tr6"])
    if pose == "sit":
        arm(cx + 19, far, 14)
    arm(cx - 19, near, 14 if pose not in ("thrust", "beckon", "strain") else 34)
    a.shades.append((hx + 2, hy + 0.5, 10, 4.0, 0.45))
    c = a.render(gain=1.06, base=0.0, edge=6.0, cavity=0.026)
    # surf round the hem
    rng = random.Random(5 + i)
    for k in range(int(wide * 2 * scale)):
        X, Y = a.at(-wide + k / scale + 1, floor - 2)
        up = (1.6 + 1.6 * math.sin(k * 0.7 + t * 1.0) + rng.random() * 1.4) * scale
        for j in range(int(up) + 1):
            c.px(X, Y - j, ("th4", "th3", "tr6", "tr5")[min(3, j)])
    # eyes, lit from inside
    if eyes:
        for s in (-1, 1):
            X, Y = a.at(hx + 2 + s * 5.6, hy + 0.8)
            r = max(1, round(1.9 * scale))
            if eyes == "lit":
                c.rect(round(X) - r, round(Y) - 1, r * 2 + (0 if scale < 1 else 1), 2, "tr6")
                c.rect(round(X) - r + 1 + (s < 0), round(Y) - 1, max(1, r), 1, "white")
            else:
                c.rect(round(X) - r, round(Y), r * 2, 1, "tb0")
    return c, a


def hand_of(pose, scale):
    """Where the near hand is, from the feet, in pixels. poseidon.gd has these in HANDS."""
    near, _, lean, low = POSES[pose]
    return round((lean * 0.55 + near[0]) * scale), round((-78 + low + near[1]) * scale)


SMALL, TALL = 0.8, 1.0


def poseidon():
    order = [("walk", 0), ("walk", 1), ("walk", 2), ("walk", 3), ("wind", 0), ("thrust", 0), ("hurl", 0), ("beckon", 0), ("raise", 0), ("raise", 2), ("strain", 0), ("kneel", 0), ("sit", 0), ("sit", 2), ("pierced", 0)]
    for name, scale in (("poseidon", SMALL), ("poseidon_tall", TALL)):
        save(name, [king(p, i, scale, eyes="shut" if p in ("kneel", "pierced") else "lit")[0].outline("black") for p, i in order])
        print(name, {p: hand_of(p, scale) for p in POSES})


# ------------------------------------------------------------------ what is his
def trident(w=112, h=26):
    """Lying flat, points to the right. The game turns it round its middle."""
    c = Cv(w, h)
    m = h / 2
    c.limb(5, m, w - 30, m, 1.7, 2.0, ["tg0", "tg1", "tg2", "tg3", "tg4"])
    for x in range(10, w - 34, 9):  # a strand of coral wound round the shaft
        c.line(x, m - 2, x + 5, m + 2, "tc2")
        c.px(x + 2, m - 1, "tc4")
    c.blob(5, m, 3.2, 3.0, GOLD)
    c.blob(w - 30, m, 4.2, 4.6, GOLD)
    c.blob(w - 30, m, 2.0, 2.0, ["tr3", "tr5", "tr6"])
    c.limb(w - 27, m, w - 10, m, 1.9, 1.5, GOLD)
    for s in (-1, 1):
        c.tube([(w - 27, m), (w - 26, m + s * 6), (w - 21, m + s * 8.6), (w - 12, m + s * 8.4)], lambda u: 1.9 - u * 0.4, GOLD)
        c.poly([(w - 13, m + s * 8.4 - 3), (w - 3, m + s * 8.4), (w - 13, m + s * 8.4 + 3), (w - 11, m + s * 8.4)], "tg4", "tg5")
    c.poly([(w - 12, m - 4), (w, m), (w - 12, m + 4), (w - 9, m)], "tg4", "tg5")
    return c.outline("black")


def shark(i):
    """From above, nose to the right."""
    c = Cv(76, 36)
    a = math.sin(i / 4 * TAU)
    m = 18
    skin = ["ink", "tm1", "tm2", "iron", "steel", "silver"]
    path = [(66, m), (52, m - a * 0.6), (36, m + a * 0.4), (20, m + a * 2.4), (9, m + a * 5.0)]
    for s in (-1, 1):  # fins
        c.poly([(48, m + s * 6), (34, m + s * 16.4), (30, m + s * 15.6), (38, m + s * 5)], "iron", "steel" if s < 0 else "iron")
        c.poly([(25, m + s * 3 + a * 1.6), (18, m + s * 8.4 + a * 2), (16, m + s * 7.6 + a * 2), (20, m + s * 2 + a * 2)], "iron")
    c.poly([(12, m + a * 4.6), (1, m + a * 7 - 7), (4, m + a * 6.6), (1, m + a * 7 + 7)], "iron", "steel")
    c.tube(path, lambda u: 0.6 + 8.0 * math.sin(math.pi * min(1, (0.16 + u * 0.86) ** 0.8)) ** 1.1 if u < 0.98 else 1.6, skin)
    c.poly([(41, m - 1), (30, m), (41, m + 1.6), (44, m)], "tm1", "silver")  # the back fin, seen from on top
    for s in (-1, 1):
        c.rect(58, m + s * 5 - (1 if s > 0 else 0), 2, 1, "tc3")  # his colour in their eyes
        for k in range(3):
            c.px(48 - k * 2, m + s * 5.4, "tm1")
    return c.outline("black")


def swordfish(i):
    c = Cv(52, 18)
    a = math.sin(i / 2 * TAU + 0.6) * 1.4
    m = 9
    c.poly([(10, m + a * 0.4), (1, m - 7 + a), (5, m + a * 0.4), (1, m + 7 + a)], "blue", "sky")
    c.poly([(30, m - 3), (22, 1), (19, 2), (22, m - 2)], "tm3", "sky")
    c.tube([(36, m), (24, m), (8, m + a * 0.4)], lambda u: 4.6 * (1 - u) ** 0.7 + 0.8, ["tm2", "blue", "sky", "th2", "th3", "th4"])
    c.poly([(37, m - 1.6), (51, m), (37, m + 1.6)], "th2", "white")
    c.rect(33, m - 2, 2, 2, "tc3")
    return c.outline("black")


def crew():
    save("poseidon_trident", [trident()])
    save("shark", [shark(i) for i in range(4)])
    save("swordfish", [swordfish(i) for i in range(2)])


def throne():
    """A shell as tall as a mast, gold at the rim, with steps the sea washes over."""
    c = Cv(120, 104)
    for k in range(4):  # steps
        c.rect(10 + k * 6, 98 - k * 5, 100 - k * 12, 6, ("tm2", "tm2", "tm3", "tm3")[k])
        c.rect(10 + k * 6, 98 - k * 5, 100 - k * 12, 1, "tg3" if k % 2 else "tm5")
    n = 11
    for k in range(n):  # ribs of the shell
        a = math.pi + (k + 0.5) / n * math.pi
        tip = (60 + math.cos(a) * 47, 52 + math.sin(a) * 47)
        c.tube([(60 + math.cos(a) * 8, 74), (60 + math.cos(a) * 30, 60 + math.sin(a) * 22), tip], lambda u: 2.4 + u * 4.8, ["tm1", "tr2", "tr3", "tr4", "tr5"] if k % 2 else ["tm1", "tm3", "tm4", "tm5", "th2"])
        c.blob(*tip, 4.4, 4.4, GOLD)
    c.poly([(30, 84), (32, 54), (88, 54), (90, 84)], "tm2", "tm4")
    for s in (-1, 1):  # arm rests: two dolphins' heads
        x = 60 + s * 33
        c.limb(x, 84, x, 66, 6, 5.4, GOLD, -0.06)
        c.blob(x - s, 63, 7.4, 6.0, GOLD)
        c.blob(x - s * 7, 66, 4.0, 2.6, GOLD)
        c.rect(x - s * 3, 61, 2, 2, "tr1")
        for t in range(3):  # coral grown over it
            c.tube([(x + s * 5, 86 - t * 4), (x + s * (12 + t), 76 - t * 7), (x + s * (11 + t * 2), 68 - t * 8)], lambda u: 2.0 - u * 0.8, CORAL)
    c.rect(33, 80, 54, 4, "tm4")
    save("throne", [c.outline("black")])


def his_whale():
    """The diver's whale in his colours, so nobody has to guess whose she is just now."""
    turn = {"teal": "tc0", "sea": "tc1", "foam": "tc2", "mint": "tc3", "white": "tc4"}
    table = {RGB[k][:3]: RGB[v][:3] for k, v in turn.items()}

    def dye(im):
        im = im.convert("RGBA")
        p = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, al = p[x, y]
                if al and (r, g, b) in table:
                    p[x, y] = table[r, g, b] + (al,)
                elif al and g > r + 12:  # everything between those tones
                    v = (r * 0.3 + g * 0.5 + b * 0.2) / 255
                    p[x, y] = RGB[CORAL[min(4, int(v * 5.2))]][:3] + (al,)
        return im

    dye(Image.open(os.path.join(OUT, "whale.png"))).save(os.path.join(OUT, "whale_his.png"))
    for name, w, keep, frame in (("whale_icon", 20, 2, 1), ("skills", 16, 3, 2)):
        im = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
        c = Cv(w, im.height)
        c.paste(dye(im.crop((frame * w, 0, frame * w + w, im.height))), 0, 0)
        extend(name, w, keep, [c])


# ------------------------------------------------------------------ the hall
def marble(v, rng):
    """Dark blue slabs with a pale vein. Quiet, so that red lanes and white shots show on it."""
    t = Tile("tf2")
    t.rect(0, 15, 16, 1, "tf1")
    t.rect(15, 0, 1, 16, "tf1")
    t.rect(0, 0, 15, 1, "tf3")
    specks(t, rng, "tf1", 3)
    specks(t, rng, "tf3", 2)
    if v in (1, 3):
        x, y = rng.uniform(2, 6), 1
        while y < 15:
            t.px(x, y, "tf3")
            if rng.random() < 0.3:
                t.px(x + 1, y, "tf4")
            x += rng.uniform(-0.6, 1.3) if v == 1 else rng.uniform(-1.0, 0.7)
            y += 1
    elif v == 2:  # moonlight caught in the polish
        for k in range(5):
            t.px(4 + k, 10 - k, "tf3")
    elif v == 4:  # a gold ring let into the floor
        t.ring(7.5, 7.5, 5.6, "tf5", 1)
        t.px(7, 7, "tg2")
    elif v == 5:  # a little trident
        for x in (5, 7, 9):
            t.rect(x, 4, 1, 4, "tf5")
        t.rect(5, 8, 5, 1, "tf5")
        t.rect(7, 9, 1, 4, "tf5")
    elif v == 6:  # a wave
        for x in range(2, 14):
            t.px(x, 8 + math.sin(x * 1.1) * 2, "tf5")
            t.px(x, 11 + math.sin(x * 1.1) * 2, "tf3")
    elif v == 7:  # a puddle the last tide left
        t.blob(7.5, 8, 5.2, 3.2, ["tp3", "tp3", "tp4"])
        t.px(6, 7, "tw4")
    return t


def tide_wall(v, rng):
    if v < 4:  # tops: black marble with a thin gold seam
        t = Tile("tm1")
        specks(t, rng, "tm0", 7)
        specks(t, rng, "tm2", 4)
        t.rect(0, 7 if v % 2 else 15, 16, 1, "tm0")
        if v == 2:
            for k in range(7):
                t.px(4 + k, 3 + (k * 3 % 4), "tm3")
        return t
    t = Tile("tm2")
    t.rect(0, 0, 16, 1, "tg4")
    t.rect(0, 1, 16, 1, "tg2")
    for x in range(0, 16, 4):  # a running wave in gold
        t.px(x, 3, "tg2")
        t.px(x + 1, 2, "tg3")
        t.px(x + 2, 3, "tg3")
        t.px(x + 3, 3, "tg1")
    t.rect(0, 4, 16, 1, "tm0")
    for x0 in (0, 13):  # fluted gold pilasters
        for k in range(3):
            t.rect(x0 + k, 5, 1, 9, ("tg2", "tg3", "tg1")[k])
    t.rect(0, 14, 16, 1, "tg1")
    t.rect(0, 15, 16, 1, "tm0")
    if v in (4, 5):  # water coming down between them
        for x in range(4, 12):
            for y in range(4, 16):
                k = (x * 7 + v * 3) % 5
                t.px(x, y, ("tw1", "tw2", "tw1", "tw3", "tw0")[k] if (y + x * 3) % 7 else "tw3")
        t.rect(3, 14, 10, 1, "tw3")
        t.rect(4, 15, 8, 1, "tw4")
    elif v == 6:  # a tall window, and the moon in it
        t.rect(5, 6, 6, 8, "tp2")
        t.rect(5, 5, 6, 1, "tg3")
        t.blob(8, 9, 2.2, 2.2, ["th3", "th5"])
    else:  # a shell lamp
        t.blob(8, 10, 3.6, 3.2, GOLD)
        t.blob(8, 9.4, 1.8, 1.6, ["tg4", "tg5"])
    return t


def tide_decal(k):
    c = Cv(16, 16)
    if k == 0:  # starfish
        for i in range(5):
            a = i / 5 * TAU - 1.57
            c.limb(8, 8, 8 + math.cos(a) * 5, 8 + math.sin(a) * 5, 1.7, 0.7, CORAL[1:4])
    elif k == 1:  # coins
        for x, y in ((5, 9), (8, 11), (10, 7), (11, 11)):
            c.blob(x, y, 1.8, 1.4, GOLD[1:5])
    elif k == 2:  # wet prints of somebody large
        for x, y in ((5, 5), (10, 11)):
            c.blob(x, y, 2.6, 1.8, ["tf1", "tf1"])
            c.px(x - 1, y - 1, "tf4")
        return c
    elif k == 3:  # a cracked slab
        c.line(3, 4, 8, 8, "tf0")
        c.line(8, 8, 13, 7, "tf0")
        c.line(8, 8, 7, 14, "tf0")
        c.line(4, 4, 8, 7, "tf4")
        return c
    elif k == 4:  # a fallen branch of coral
        c.tube([(3, 11), (8, 9), (13, 6)], 1.2, CORAL)
        c.line(7, 9, 8, 5, "tc2")
        c.line(10, 8, 12, 11, "tc2")
    elif k == 5:  # a puddle
        c.blob(8, 9, 6, 3.4, ["tp3", "tp3", "tp4"])
        c.px(6, 8, "tw4")
        return c
    elif k == 6:  # broken amphora
        c.poly([(3, 9), (7, 6), (9, 11), (5, 13)], "tg1", "tg2")
        c.poly([(10, 9), (13, 8), (12, 12)], "tg1", "tg2")
    else:  # weed
        for x, l in ((5, 6), (8, 8), (11, 5)):
            c.tube([(x, 14), (x + 1, 14 - l * 0.5), (x - 1, 14 - l)], 0.9, ["tr2", "tr4", "tr5"])
    return c.outline("tf0")


def tide_tiles():
    im = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
    for v in range(8):
        im.paste(marble(v, random.Random(1300 + v)).im, (v * 16, 0))
        im.paste(tide_wall(v, random.Random(1400 + v)).im, (v * 16, 16))
        im.paste(tide_decal(v).im, (v * 16, 32))
    im.save(os.path.join(OUT, "tiles_tide.png"))


def tide_pit():
    """The sea itself, black and moving, with a gold lip round the floor that is left."""
    def water():
        t = Tile("tp1")
        for x in range(16):
            for y0, ph in ((3, 0.0), (11, 2.0)):
                if (x * 5 + y0) % 16 < 9:
                    t.px(x, y0 + math.sin(x / 16 * TAU + ph) * 1.6, "tp2")
        for x, y in ((4, 7), (12, 14)):
            t.px(x, y, "tp3")
            t.px(x + 1, y, "tp4")
        t.px(8, 1, "tp0")
        return t

    def top(t):
        for x in range(16):
            l = 5 + (0, 0, 1, 1, 0, 2, 1, 0)[x // 2]
            t.px(x, 0, "tg3")
            t.px(x, 1, "tg1")
            for y in range(2, l):
                t.px(x, y, "tm0" if x % 8 == 7 else "tm3" if y == 2 else "tm2")
            t.px(x, l, "tp0")
            t.px(x, l + 1, "tw3" if x % 5 else "tp3")
            if dither(x, l) > 0:
                t.px(x, l + 2, "tp3")

    def side(t, left):
        for y in range(16):
            w = 3 if y % 8 < 5 else 2
            for k in range(w + 1):
                t.px(k if left else 15 - k, y, "tg2" if k == 0 else "tm3" if k < w - 1 else "tm1" if k < w else "tp0")

    ts = [water() for _ in range(5)]
    top(ts[1])
    side(ts[2], True)
    side(ts[3], False)
    side(ts[4], True)
    side(ts[4], False)
    weak = marble(0, random.Random(1301))  # a slab the sea is coming up through
    for run in ([(0, 7), (4, 9), (8, 7), (12, 10), (16, 8)], [(8, 7), (6, 3), (9, 0)], [(8, 7), (10, 12), (7, 16)]):
        for off, col in ((1, "tf4"), (0, "tp0")):
            for (x0, y0), (x1, y1) in zip(run, run[1:]):
                weak.line(x0, y0 + off, x1, y1 + off, col)
    weak.rect(7, 6, 3, 2, "tw2")
    save("pit_tide", ts + [weak])


def tide_plants():
    out = []
    c = Cv(16, 24)  # staghorn coral
    for x1, y1, m in ((3, 8, 4), (8, 3, 8), (13, 9, 12)):
        c.tube([(8, 24), ((8 + x1) / 2, 17), (x1, y1)], lambda u: 1.7 - u * 0.6, CORAL)
        c.line(m, 14, m + (2 if x1 < 8 else -2), 10, "tc3")
    out.append(c.outline("black"))
    c = Cv(16, 24)  # a tall lamp of glass and gold
    c.rect(7, 9, 2, 14, "tg2")
    c.rect(8, 9, 1, 14, "tg1")
    c.rect(5, 22, 6, 2, "tg3")
    c.blob(8, 6, 3.6, 4.0, ["tr3", "tr5", "tr6", "white"])
    c.rect(5, 9, 6, 1, "tg4")
    out.append(c.outline("black"))
    c = Cv(16, 24)  # blue weed
    for x, h, l in ((3, 11, -1), (6, 19, 2), (9, 15, -2), (12, 21, 2)):
        c.tube([(x, 24), (x + l, 24 - h * 0.5), (x - l * 0.5, 24 - h)], lambda u: 1.4 - u * 0.7, ["tr1", "tr3", "tr4", "tr5"])
    out.append(c.outline("black"))
    c = Cv(16, 24)  # white anemone
    c.limb(8, 23, 8, 15, 3.0, 3.6, ["tm2", "tm4", "tm5"])
    for k in range(7):
        a = math.pi * (0.1 + k / 7 * 0.94)
        c.tube([(8, 15), (8 - math.cos(a) * 4, 14 - math.sin(a) * 3), (8 - math.cos(a) * 6, 13 - math.sin(a) * 7)], 0.9, FOAM[1:5])
    out.append(c.outline("black"))
    save("plants_tide", out)


def tide_foreground():
    R = ["black", "black"]

    def lift(c):
        c = soften(c)
        for y in range(c.h):
            for x in range(c.w):
                if c.p[x, y][3]:
                    c.p[x, y] = (5, 12, 34, c.p[x, y][3])
        return c

    out = []
    c = Cv(96, 96)  # a broken trident of stone standing in weed
    c.poly([(24, 98), (40, 40), (51, 43), (36, 98)], "black")
    c.tube([(20, 8), (16, 34), (30, 46), (46, 44), (62, 46), (70, 26)], 4.4, R)
    c.limb(46, 44, 52, 14, 4.6, 4.0, R)
    for x, y in ((21, 4), (54, 6)):  # barbed points; the third has broken off
        c.poly([(x - 9, y + 12), (x + 1, y - 14), (x + 9, y + 13), (x, y + 7)], "black")
    for x0, x1, h in ((44, 58, 40), (56, 66, 26), (68, 84, 34), (84, 92, 18)):
        c.tube([(x0, 98), ((x0 + x1) / 2 + 5, 98 - h * 0.6), (x1, 98 - h)], lambda u: 4.4 - u * 3, R)
    out.append(lift(c))
    c = Cv(96, 96)  # water falling from a ledge
    c.rect(-2, -2, 100, 13, "black")
    for x, l, w in ((4, 74, 13), (24, 46, 9), (40, 86, 15), (64, 38, 10), (82, 60, 12)):
        c.rect(x, 8, w, l, "black")
        for k in range(4):
            c.rect(x + k * w / 4, 8 + l, max(1, w / 6), 4 + k * 3 % 7, "black")
    out.append(lift(c))
    c = Cv(96, 96)  # a fluted column with a shell on it
    c.rect(-2, 0, 24, 96, "black")
    for k in range(7):
        a = -1.1 + k * 0.36
        c.tube([(16, 48), (16 + math.cos(a) * 26, 48 + math.sin(a) * 26), (16 + math.cos(a) * 42, 48 + math.sin(a) * 40)], lambda u: 3 + u * 4, R)
    out.append(lift(c))
    save("foreground_tide", out)


# ------------------------------------------------------------------ frames added to shared sheets
def add_frame(name, w, at, c):
    """Puts one frame at its own place and leaves all others alone. Gaps before it are filled with plain dark ones."""
    path = os.path.join(OUT, name + ".png")
    im = Image.open(path).convert("RGBA")
    out = Image.new("RGBA", (max(im.width, (at + 1) * w), im.height), (0, 0, 0, 0))
    out.paste(Image.new("RGBA", (out.width - im.width, im.height), RGB["ink"]), (im.width, 0))
    out.paste(im, (0, 0))
    out.paste(c.im, (at * w, 0))
    out.save(path)


def trident_anchor(ang=0.0):
    """His own, small enough to throw."""
    c = Cv(24, 24)
    ca, sa = math.cos(ang), math.sin(ang)
    P = lambda x, y: (12 + (x - 12) * ca - (y - 12) * sa, 12 + (x - 12) * sa + (y - 12) * ca)
    c.limb(*P(5.6, 12), *P(20, 12), 1.3, 1.4, GOLD[1:], 0.05)
    for s in (-1, 1):
        for (x0, y0), (x1, y1) in zip([(12.4, 12), (12.8, 12 + s * 4.6)], [(12.8, 12 + s * 4.6), (20.4, 12 + s * 5.4)]):
            c.limb(*P(x0, y0), *P(x1, y1), 1.4, 1.1, GOLD[1:], 0.05)
        c.poly([P(18.4, 12 + s * 5.4 - 2.3), P(23.2, 12 + s * 5.4), P(18.4, 12 + s * 5.4 + 2.3)], "tg4", "tg5")
    c.poly([P(18.6, 9.4), P(23.8, 12), P(18.6, 14.6)], "tg4", "tg5")
    c.blob(*P(12.6, 12), 2.2, 2.2, ["tc1", "tc2", "tc3"])
    c.ring(*P(3.8, 12), 2.8, "tr5", 1.3)
    return c.outline()


def fifth_anchor():
    extend("anchor", 24, 4, [trident_anchor()])
    im = Image.open(os.path.join(OUT, "anchor_rot.png")).convert("RGBA").crop((0, 0, 24 * 16, 24 * 4))
    out = Image.new("RGBA", (24 * 16, 24 * 5), (0, 0, 0, 0))
    out.paste(im, (0, 0))
    for a in range(16):
        out.paste(trident_anchor(a * TAU / 16).im, (a * 24, 96))
    out.save(os.path.join(OUT, "anchor_rot.png"))


def outranked():
    """A crown over a whale's tail."""
    c = Cv(12, 12)
    c.poly([(1, 5), (1, 1), (4, 3), (6, 0), (8, 3), (11, 1), (11, 5)], "tg3", "tg4")
    c.poly([(6, 11.6), (5, 8.6), (1, 6.8), (3.4, 6.4), (6, 7.6), (8.6, 6.4), (11, 6.8), (7, 8.6)], "tc2", "tc3")
    add_frame("weaknesses", 12, 13, c.outline())


def portrait():
    k = 1.7
    out = Cv(112, 96)
    for y in range(96):  # a wall of water behind him, the moon coming through it
        for x in range(112):
            v = 4.6 - math.hypot((x - 78) / 58, (y - 20) / 50) * 3.0 + math.sin(x * 0.34 + math.sin(y * 0.11) * 1.6) * 0.55
            out.px(x, y, ("tr0", "tr1", "tr1", "tr2", "tr3", "tr4")[max(0, min(5, int(v + dither(x, y) + 0.5)))])
    c, a = king("walk", 0, k, 112, 96, 48, 78 * k + 31 * k + 46, eyes=None)
    out.paste(c, 0, 0)
    for s in (-1, 1):
        X, Y = a.at(3 + 2 + s * 5.6, -78 - 31 + 0.8)
        X, Y = round(X), round(Y)
        out.rect(X - 4, Y - 1, 8, 3, "tb0")
        out.rect(X - 3, Y - 1, 6, 2, "tr5")
        out.rect(X - 1, Y - 1, 3, 2, "white")
    out.im.alpha_composite(trident(112, 26).im.rotate(76, Image.NEAREST, expand=True).crop((0, 0, 40, 96)), (70, 2))
    add_frame("portraits", 112, 13, out)


def ending_tide():
    """The hall with nobody in it any more, and the whale carrying the diver home. The middle is kept calm for the results."""
    W, H = 640, 400
    c = Cv(W, H)
    rng = random.Random(77)
    shades = ("dff4ee", "9fdcdc", "5fb6c8", "3590b4", "236fa0", "1a5488", "143f70", "0f2f5a", "0b2145", "071530")
    for k, v in enumerate(shades):
        RGB["ez%d" % k] = tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
    for y in range(H):
        for x in range(W):
            v = math.hypot((x - 176) / 360, (y - 40) / 240) * 5.6 + 0.6  # the moon, seen from under the water
            for x0, w, q in ((30, 26, 0.9), (110, 60, 1.5), (210, 40, 1.1), (330, 46, 0.8), (470, 34, 0.6)):
                s = x0 + (x0 - 176) * y / 330
                if abs(x - s) < w * (0.4 + y / 300) / 2:
                    v -= q * max(0.0, 1 - y / 330)
            c.p[x, y] = RGB["ez%d" % max(0, min(9, int(v + dither(x, y) * 0.9 + 0.5)))]
    c.blob(166, 88, 17, 17, ["ez1", "th4", "white", "white"])
    # the hall: columns one behind the other, some of them down
    for tier, (base, col, hi, lo) in enumerate(((330, "ez6", "ez5", "ez7"), (352, "ez8", "ez6", "ez9"))):
        for k in range(8 + tier * 2):
            x = k * W / (7 + tier * 2) + rng.uniform(-12, 12)
            tall = rng.uniform(70, 190) if 180 < x < 420 else rng.uniform(130, 260)
            w = 20 - tier * 3
            c.rect(x - w / 2, base - tall, w, tall + 80, col)
            for j in range(0, w, 5):
                c.rect(x - w / 2 + j, base - tall, 1, tall + 80, lo)
            c.rect(x - w / 2, base - tall, 2, tall + 80, hi)
            c.poly([(x - w / 2 - 3, base - tall), (x - 3, base - tall - rng.uniform(4, 14)), (x + w / 2 + 3, base - tall), (x + w / 2, base - tall + 7), (x - w / 2, base - tall + 7)], hi)
    for x in range(W):  # the floor
        top = 352 + 3 * math.sin(x / 31) + 2 * math.sin(x / 9)
        for y in range(int(top), H):
            c.px(x, y, "ez6" if y == int(top) else "ez8" if dither(x, y) + 0.5 > (y - top) / 40 else "ez9")
    # his throne, empty, and the crown left on it
    th = Image.open(os.path.join(OUT, "throne.png")).convert("RGBA")
    px = th.load()
    for y in range(th.height):
        for x in range(th.width):
            r, g, b, al = px[x, y]
            if al:
                f = 0.74 - 0.2 * y / 104
                px[x, y] = (int(r * f), int(g * f + 8), int(b * f + 20), 255)
    c.im.alpha_composite(th, (440, 240))
    c.p = c.im.load()
    cr = Cv(30, 22)
    for k, (x0, l) in enumerate(((-11, 7), (-6, 11), (0, 14), (6, 11), (11, 7))):
        cr.tube([(15 + x0, 17), (15 + x0 * 1.1, 17 - l * 0.5), (15 + x0 * 1.3, 17 - l)], 1.5, CORAL)
        cr.line(15 + x0 * 1.1, 17 - l * 0.5, 15 + x0 * 1.1 + 3, 15 - l * 0.6, "tc3")
    cr.tube([(3, 17), (15, 19.4), (27, 17)], 2.2, GOLD)
    cr.blob(15, 19, 2.2, 2.2, ["tr4", "tr6"])
    cr.outline("black")
    c.im.alpha_composite(cr.im, (485, 297))
    c.p = c.im.load()
    # the whale, in her own colours again
    w = Cv(170, 150)
    whale_body(w, [(18, 136), (48, 116), (88, 84), (134, 36)], 1.3, 1)
    whale_fin(w, (92, 88), (106, 132), 9)
    w.outline("ez8")
    c.paste(w, 62, 186)
    # the diver on her back, his trident on the end of the chain
    d = Image.open(os.path.join(OUT, "diver.png")).convert("RGBA")
    d = d.crop((0, 0, 26, 26)).resize((52, 52), 0)
    c.im.alpha_composite(d, (98, 178))
    t = trident().im.rotate(62, Image.NEAREST, expand=True)
    c.im.alpha_composite(t, (116, 100))
    c.p = c.im.load()
    for _ in range(60):
        k = rng.random()
        x, y, r = 186 + rng.uniform(-50, 50) * (1.3 - k), 290 - k * 220, rng.choice((1.4, 2, 2.6, 3.4))
        c.ring(x, y, r, "th4", 1.0)
    for x, y, n in ((300, 60, 6), (520, 96, 5)):  # everything else swims where it likes again
        for k in range(n):
            X, Y = x + k * 12 + rng.uniform(-3, 3), y + rng.uniform(-9, 9)
            c.rect(X, Y, 5, 2, "ez4")
            c.rect(X - 2, Y - 1, 2, 4, "ez4")
    c.im.save(os.path.join(OUT, "ending_tide.png"))


SHEETS = [poseidon, crew, throne, his_whale, tide_tiles, tide_pit, tide_plants, tide_foreground, ending_tide]
SHARED = [fifth_anchor, outranked, portrait]  # each adds its own frame and touches no other

if __name__ == "__main__":
    for f in SHEETS + SHARED:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
