"""The Morning Star, the snare, and the stage called the Midnight. Runs last: it adds frames to sheets the others write."""
import math
import os
import random
import numpy as np
from PIL import Image
from pix import Cv, RGB, curve
from make_world import OUT, TAU, Tile, alpha, save, specks
from make_extra import backdrop, depth_inside, dither
from make_sleeper import Sculpt, extend, soften
from make_bosses import GLASS, HIDE, smooth

TONES = {
    "co0": "240c1a", "co1": "4a1624", "co2": "812a2c", "co3": "b94632", "co4": "e2693a", "co5": "f59a55", "co6": "fcc98a",
    "sp0": "120b16", "sp1": "231622", "sp2": "3a222b", "sp3": "523336", "sp4": "6d4943", "sp5": "8a675a", "sp6": "a88a78",
    "kn0": "5a2c2c", "kn1": "a56a50", "kn2": "dcb48a", "kn3": "f8e8c6",
    "mf0": "0a0f1b", "mf1": "0f1727", "mf2": "141e32", "mf3": "1b283f", "mf4": "273a53", "mf5": "3f6f8f",
    "mw0": "04060c", "mw1": "090e1a", "mw2": "15202f", "mw3": "26374a", "mw4": "4a6880",
    "bo0": "2b2f38", "bo1": "5a5a58", "bo2": "938c7c", "bo3": "c9c0a4", "bo4": "efe8d0",
    "br0": "08080c", "br1": "141210", "br2": "241d18", "br3": "3a2e22", "br4": "574530", "br5": "7d6844", "br6": "ab9665",
    "eg0": "06281c", "eg1": "0c5a38", "eg2": "18a058", "eg3": "4fe07c", "eg4": "b4ffb0", "eg5": "f2ffe4",
    "is0": "14141c", "is1": "2a2a34", "is2": "4a474f", "is3": "746e6c", "is4": "a2988a", "is5": "cfc4ac", "is6": "f0e9d4",
    "fl0": "3a1424", "fl1": "7a2c3c", "fl2": "c05a5c", "fl3": "ee9084", "fl4": "ffc4b0", "fl5": "ffe8d8",
    "cy0": "14404e", "cy1": "2b8aa0", "cy2": "7fe0ea", "cy3": "e0fcff",
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
CORAL = ["co0", "co1", "co2", "co3", "co4", "co5", "co6"]
SPENT = ["sp0", "sp1", "sp2", "sp3", "sp4", "sp5", "sp6"]
KNOB = ["kn0", "kn1", "kn2", "kn3", "white"]
DULL = ["sp1", "sp3", "sp5", "sp6"]
BONE = ["bo0", "bo1", "bo2", "bo3", "bo4"]
SCALE = ["br0", "br1", "br2", "br3", "br4", "br5", "br6"]
IVORY = ["is0", "is1", "is2", "is3", "is4", "is5", "is6"]
FLESH = ["fl0", "fl1", "fl2", "fl3", "fl4", "fl5"]


# ------------------------------------------------------------------ the Morning Star
class Turned(Sculpt):
    """Shapes are given as if the arm pointed right; the light still falls from the upper left of the screen."""

    def __init__(self, w, h, ang, scale=1.0):
        super().__init__(w, h, scale, w / 2, h / 2)
        self.ca, self.sa = math.cos(ang), math.sin(ang)
        x, y = self.X, self.Y
        self.X, self.Y = x * self.ca + y * self.sa, -x * self.sa + y * self.ca

    def at(self, x, y):
        return ((x * self.ca - y * self.sa) * self.s + self.ox, (x * self.sa + y * self.ca) * self.s + self.oy)


EYE_AT, EYE_R = 38.0, 5.2  # the eye on the end of every arm; the tip is 44 out


def arm_knobs():
    """Spines: a proud row down the ridge, a few strays beside it. (x, y, size)"""
    return [(12, 0.3, 2.3), (17.6, -0.4, 2.2), (22.8, 0.3, 2.0), (27.6, 0.0, 1.7),
            (14, 7.4, 1.5), (20.6, 6.0, 1.4), (26.6, 4.6, 1.1), (15.4, -7.6, 1.5), (21.8, -5.8, 1.3), (27.4, -4.4, 1.1)]


def star_arm(ang, mood, scale=1.0, size=96):
    a = Turned(size, size, ang, scale)
    dull = mood == "spent"
    skin, knob = (SPENT, DULL) if dull else (CORAL, KNOB)
    # half width along the arm: broad at the root, waisted before the eye
    t = np.clip(a.X / 38, 0, 1)
    half = 17.4 - 12.0 * t ** 1.05
    v = np.abs(a.Y) / half
    f = np.where((a.X > -6) & (a.X < 39) & (v < 1), 4 + half * 0.62 * np.sqrt(np.maximum(0, 1 - v ** 2)), -999.0)
    f = np.where(f > -900, f + 1.4 * np.exp(-(a.Y / 1.9) ** 2), f)  # ridge down the middle
    a.commit(f, skin, cut=-900)
    a.commit(a.ell(EYE_AT, 0, EYE_R + 1.0, EYE_R + 1.0, 7.5, 3), skin, cut=2.0)
    c = a.render(gain=0.98 if mood != "hot" else 1.12, base=-0.02, edge=3.0, violet=0, amp=0.34)
    X, Y = a.at(EYE_AT, 0)
    q = scale
    for y in range(size):  # pale plates along both edges
        for x in range(size):
            if c.p[x, y][3] and 9 < a.X[y, x] < 33.5 and v[y, x] > 0.80:
                c.px(x, y, knob[2] if math.sin(a.X[y, x] * 1.75) > -0.25 else skin[2])
    if mood == "hot":  # light runs up the ridge into the eye
        for k in range(int(30 * q * 2)):
            x, y = a.at(10 + k / (2 * q), 0)
            if k / (60 * q) + dither(x, y) * 0.6 > 0.30:
                c.px(x, y, "lemon" if k > 34 * q else "gold")
    for x, y, r in arm_knobs():
        kx, ky = a.at(x, y)
        c.blob(kx + 0.7 * q, ky + 1.0 * q, r * q, r * q, [skin[1], skin[1]])
        c.blob(kx, ky, r * q, r * q, knob)
    c.outline("co0" if not dull else "sp0")
    if dull:
        for k in range(-3, 4):  # shut tight
            x, y = a.at(EYE_AT + 1.4 - (k / 3.2) ** 2 * 1.4, k)
            c.px(x, y, "sp0")
        return c
    if mood == "hot":
        for y in range(size):
            for x in range(size):
                d = math.hypot(x + .5 - X, y + .5 - Y) / q
                if d < 9.4 and not c.p[x, y][3]:
                    alpha(c, x, y, "gold" if d > 7.6 else "lemon", 90 if d > 7.6 else 150)
        c.blob(X, Y, 4.9 * q, 4.9 * q, ["orange", "orange"])
        c.blob(X, Y, 4.1 * q, 4.1 * q, ["lemon", "lemon"])
        c.blob(X, Y, 2.8 * q, 2.8 * q, ["white", "white"])
        return c
    c.blob(X, Y, 4.0 * q, 4.0 * q, ["co0", "co0"])
    c.blob(X, Y, 3.1 * q, 3.1 * q, ["orange", "gold", "lemon"])
    px, py = a.at(EYE_AT + 0.9, 0)
    c.blob(px, py, 1.3 * q, 1.3 * q, ["ink", "ink"])
    c.px(X - 1.4 * q, Y - 1.8 * q, "white")
    return c


def starfish_arm():
    im = Image.new("RGBA", (96 * 40, 96 * 3), (0, 0, 0, 0))
    for r, mood in enumerate(("calm", "hot", "spent")):
        for k in range(40):
            im.paste(star_arm(k * TAU / 40, mood).im, (k * 96, r * 96))
    im.save(os.path.join(OUT, "starfish_arm.png"))


def star_pupil(cx, cy, r, turn=-math.pi / 2, inner=0.42):
    return [(cx + math.cos(turn + k * TAU / 10) * r * (1 if k % 2 == 0 else inner), cy + math.sin(turn + k * TAU / 10) * r * (1 if k % 2 == 0 else inner)) for k in range(10)]


def star_core(i, scale=1.0, size=48):
    """0 shut, 1 half open, 2 open, 3 glaring, 4 dazed, 5 dead."""
    a = Sculpt(size, size, scale, size / 2, size / 2)
    dead = i == 5
    skin, knob = (SPENT, DULL) if dead else (CORAL, KNOB)
    metal = ["sp0", "sp2", "sp4", "sp5", "bo2"] if dead else ["bark", "rust", "orange", "gold", "lemon"]
    rust = ["sp0", "sp1", "sp3", "sp4", "sp5"] if dead else ["dusk", "bark", "bark", "rust", "sand"]
    ang = np.arctan2(a.Y, a.X)
    d = np.hypot(a.X, a.Y)
    r = 21.3 + 0.6 * np.sin(ang * 11)
    f = np.where(d < r, 7 + 9 * np.sqrt(np.maximum(0, 1 - (d / r) ** 2)), -999.0)
    a.commit(f, skin, cut=-900)
    rng = random.Random(3)
    knobs = []
    for k in range(16):  # spines crowding round the brass
        t = k / 16 * TAU + rng.uniform(-0.06, 0.06)
        if k % 4 == 0:
            continue
        knobs.append((math.cos(t) * 19.2, math.sin(t) * 19.2))
    # a ship's compass: ring, then the points of the rose
    a.commit(np.where((d > 12.8) & (d < 16.8), 17 + 1.6 * np.sin((d - 12.8) / 4.0 * math.pi) + 0.5 * np.sin(ang * 7), -999.0), rust, cut=-900)
    for k in range(8):
        t = k * TAU / 8 - math.pi / 2
        L, w = (22.0, 3.0) if k % 2 == 0 else (17.6, 2.1)
        for sd in (-1, 1):
            tri = [(math.cos(t) * 9.6, math.sin(t) * 9.6), (math.cos(t) * L, math.sin(t) * L), (math.cos(t + sd * 0.26) * 11.5 * (1 if w > 2.5 else 0.96), math.sin(t + sd * 0.26) * 11.5)]
            a.commit(20 + (-a.X * math.sin(t) + a.Y * math.cos(t)) * sd * -0.55, metal, cut=-900, mask=a.polygon(tri))
    a.commit(np.where(d < 10.6, 21 + 3 * np.sqrt(np.maximum(0, 1 - (d / 10.6) ** 2)), -999.0), skin, cut=-900)
    c = a.render(gain=1.0, base=0.0, edge=3.0, violet=0, amp=0.34)
    s, m = scale, size / 2
    for x, y in knobs:
        c.blob(m + (x + 0.6) * s, m + (y + 0.9) * s, 1.7 * s, 1.7 * s, [skin[1], skin[1]])
        c.blob(m + x * s, m + y * s, 1.7 * s, 1.7 * s, knob)
    for k in range(32):  # degree marks
        t = k / 32 * TAU
        if k % 4:
            c.px(m + math.cos(t) * 14.8 * s, m + math.sin(t) * 14.8 * s, "sp0" if dead else "co0")
    if not dead:
        c.poly([(m, m - 22 * s), (m + 1.6 * s, m - 17 * s), (m - 1.6 * s, m - 17 * s)], "red", "coral")  # north
    c.outline("sp0" if dead else "co0")
    R = 9.0 * s
    gap = (0.0, 0.42, 0.84, 0.66, 0.62, 0.70)[i]
    for y in range(size):
        for x in range(size):
            u, v = (x + .5 - m) / R, (y + .5 - m) / R
            if abs(u) >= 1 or abs(v) > 1.2:
                continue
            arch = math.sqrt(1 - u * u) * 0.92
            if gap == 0:
                if abs(v - arch * 0.28) < 0.09:
                    c.px(x, y, "co0")
                elif 0 < v - arch * 0.28 < 0.22:
                    c.px(x, y, "co2")
                continue
            up, dn = -arch * gap, arch * (0.30 + gap * 0.62)
            if not up <= v <= dn:
                if up - 0.15 < v < dn + 0.15:
                    c.px(x, y, "sp0" if dead else "co0")
                continue
            q = math.hypot(u, v)
            e = dither(x, y) * 0.14
            ray = math.sin(math.atan2(v, u) * 13) * 0.07
            if dead:
                col = "bo1" if q + e > 0.62 else "bo0"
            elif i == 3:
                col = "red" if q + e > 0.86 else "orange" if q + ray + e > 0.62 else "gold" if q + ray + e > 0.40 else "lemon"
            else:
                col = "cream" if q + e > 0.80 else "bone" if q > 0.74 else "teal" if q > 0.68 else "sea" if q + ray + e > 0.44 else "foam"
            if v < up + 0.18 and not dead:
                col = {"cream": "bone", "foam": "sea", "sea": "teal", "lemon": "orange", "gold": "orange"}.get(col, col)
            c.px(x, y, col)
    if i in (1, 2, 3):
        c.poly(star_pupil(m, m + (0.8 if i == 1 else 0.2) * s, (3.4, 4.6, 3.0)[i - 1] * s), "ink")
        c.rect(m - 4.4 * s, m - (3.4 if i > 1 else 1.4) * s, 2 * s, 1.4 * s, "white")
    elif i == 4:  # going round and round
        for k in range(int(46 * s)):
            t = k / (46 * s) * TAU * 2.1
            q = 0.5 + t * 0.40
            c.px(m + math.cos(t) * q * s, m + 0.4 + math.sin(t) * q * s, "ink")
    elif dead:
        for x, y in ((-3, -3), (-2, -2), (-1, -1), (0, 0), (1, 1), (2, 2), (3, 3), (3, -3), (2, -2), (1, -1), (-1, 1), (-2, 2), (-3, 3)):
            c.rect(m + x * s, m + y * s, s, s, "sp0")
    if i == 3:
        for k in range(-7, 8):  # brow drawn down
            c.rect(m + k * s, m - (6.4 - abs(k) * 0.42) * s, s, 1.8 * s, "co1")
    return c


def starfish_core():
    save("starfish_core", [star_core(i) for i in range(6)])


# ------------------------------------------------------------------ the snare
def snare():
    fr = []
    silt = ["mf0", "mf1", "mf3", "mf4", "mf5"]
    for i in range(6):
        c = Cv(32, 32)
        rng = random.Random(12)
        rx, ry = ((8, 4), (8, 4), (11, 7), (14, 12), (13, 9), (12, 8))[i]
        # disturbed silt around it
        c.blob(16, 17, rx + 1.6, ry + 2.0, silt, bias=-0.14 if i < 2 else -0.04)
        if i < 2:  # hardly there: a dent with a light in it
            c.blob(16, 17.4, 5.4, 2.2, ["mf0", "mf0", "mf1"])
            y = 13 if i == 0 else 10
            for k in range(y + 2, 18):
                c.px(16 + (k % 4 == 0), k, "hi5")
        elif i == 2:  # the lip parts
            c.blob(16, 17, 9.4, 4.6, ["hi1", "hi3", "hi4", "hi5"])
            c.blob(16, 17.4, 7.8, 2.7, ["black", "black"])
            for k in range(7):
                x = 9.6 + k * 2.1
                c.rect(x, 15 + abs(k - 3) * 0.3, 1, 2, "gl2")
            y = 10
            for k in range(y + 2, 17):
                c.px(16, k, "hi5")
        elif i in (3, 5):
            big = i == 3
            q = Sculpt(32, 32)
            d = np.hypot((q.X - 16) / rx, (q.Y - 16.5) / ry)
            q.commit(np.where(d < 1, 3 + 5 * np.sqrt(np.maximum(0, 1 - ((d - 0.84) / 0.16) ** 2)), -999.0), HIDE[1:], cut=-900)
            c.paste(q.render(gain=1.2, base=0.04, edge=5, violet=0), 0, 0)
            for y in range(32):
                for x in range(32):
                    e = math.hypot((x + .5 - 16) / (rx * 0.80), (y + .5 - 16.5) / (ry * 0.78))
                    if e < 1:
                        t = e + dither(x, y) * 0.3
                        c.px(x, y, "black" if t < 0.52 else "ve1" if t < 0.78 else "ve2")
            for sd in (-1, 1):  # needles from both jaws, long ones at the front, all of them crooked
                n = 9 if sd < 0 else 8
                for k in range(n):
                    u = (k + 0.5 + rng.uniform(-0.22, 0.22)) / n * 2 - 1
                    x0 = 16 + u * rx * 0.80
                    y0 = 16.5 + sd * math.sqrt(max(0, 1 - u * u)) * ry * 0.84
                    l = (rng.choice((3.0, 4.6, 6.6, 7.6)) if big else rng.uniform(2, 3.4)) * (1 - abs(u) * 0.45)
                    c.limb(x0, y0, x0 - u * 1.6 + rng.uniform(-0.8, 0.8), y0 - sd * l, 1.0, 0.45, GLASS, 0.05)
            for x in (11, 21):  # its eyes, set on the upper lip
                Y = 16.5 - ry * 0.98
                c.blob(x, Y, 1.7, 1.6, ["hi0", "hi0"])
                c.px(x, Y, "gl3" if big else "hi5")
            y = 5 if big else 16
            if big:  # the light swings back out of the way
                c.tube([(16, 5), (18, 3), (20, 4)], 0.7, ["hi4", "hi6"])
        else:  # shut, teeth laced over the seam
            q = Sculpt(32, 32)
            q.commit(q.ell(16, 16.5, 12.6, 7.6, 9), HIDE[1:], cut=0)
            c.paste(q.render(gain=1.2, base=0.04, edge=5, violet=0), 0, 0)
            for x in range(5, 28):
                c.px(x, 16.6 + math.sin(x * 0.9) * 0.8, "black")
                c.px(x, 17.6 + math.sin(x * 0.9) * 0.8, "hi1")
            for k in range(10):
                x = 6.6 + k * 2.1
                c.limb(x, 17, x + 0.4, 17 + (-4 if k % 2 else 4) * rng.uniform(0.7, 1.1), 0.9, 0.45, GLASS, 0.05)
            for x in (11, 21):
                c.px(x, 11, "gl3")
            for x, y_, r in ((3, 12, 1.7), (28, 13, 1.9), (5, 24, 1.5), (27, 24, 1.6), (16, 27, 1.4)):  # silt thrown out
                c.blob(x, y_, r, r * 0.8, ["mf4", "mf5"])
            fr.append(c.outline("black"))
            continue
        if i < 4:
            r = 1.9
            for yy in range(-5, 6):
                for xx in range(-5, 6):
                    e = math.hypot(xx, yy)
                    if r < e < 5.2:
                        X, Y = 16 + xx, y + yy
                        if not c.get(X, Y)[3]:
                            alpha(c, X, Y, "gold", 80 if e < 3.8 else 36)
                        elif dither(X, Y) + 0.5 < (5.2 - e) / 7:
                            c.px(X, Y, "bark")
            c.blob(16, y, r, r, ["orange", "gold", "lemon", "white"])
        else:
            c.limb(16, 16, 20, 20, 0.7, 0.6, ["hi4", "hi6"])
            c.blob(20.4, 20.4, 1.7, 1.7, ["hi2", "hi4"])
        fr.append(c.outline("black") if i > 2 else c)
    save("snare", fr)


# ------------------------------------------------------------------ the Midnight
def silt_floor(v, rng):
    t = Tile("mf2")
    for k in range(2):  # long soft drifts that carry on into the next tile
        for x in range(16):
            y = 4 + k * 8 + math.sin(x / 16 * TAU + v * 1.7 + k * 2.4) * 1.3
            if (x * 3 + v * 5 + k * 7) % 16 < 9:
                t.px(x, y, "mf1")
                t.px(x, y - 1, "mf3")
    specks(t, rng, "mf3", 2)
    specks(t, rng, "mf1", 3)
    if v == 2:
        t.px(4, 9, "mf4")
    elif v == 4:  # manganese nodules
        for x, y, r in ((4, 6, 1.9), (9, 4, 1.4), (8, 9, 2.3), (12, 11, 1.7), (3, 12, 1.3)):
            t.blob(x, y + 1, r, r * 0.8, ["mf0", "mf0"])
            t.blob(x, y, r, r * 0.84, ["mw0", "mw2", "mf4", "mw4"])
    elif v == 5:  # a vertebra, mostly buried
        t.blob(8, 8, 3.4, 2.6, ["mf4", "bo0", "bo0", "bo1"])
        t.blob(8, 8, 1.4, 1.0, ["bo0", "bo0"])
        t.rect(3, 8, 2, 1, "bo0")
        t.rect(11, 8, 3, 1, "bo0")
        t.rect(4, 11, 9, 1, "mf0")
    elif v == 6:  # lights no bigger than a pinhead
        for x, y, col, dim in ((4, 5, "cy2", "cy0"), (11, 9, "gold", "bark"), (7, 13, "cy1", "cy0")):
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                t.px(x + a, y + b, dim)
            t.px(x, y, col)
    elif v == 7:  # something dragged itself through here
        for x in range(16):
            y = 8 + math.sin(x / 16 * TAU) * 2
            t.px(x, y, "mf0")
            t.px(x, y + 3, "mf0")
            t.px(x, y + 1, "mf1")
            if x % 3 == 0:
                t.px(x, y + 2, "mf0")
            t.px(x, y + 4, "mf4")
    return t


def bone_wall(v, rng):
    if v < 4:  # tops: packed clay
        t = Tile("mw1")
        for _ in range(3):
            t.blob(rng.randrange(16), rng.randrange(16), 3, 1.4, ["mw0", "mw0"])
        specks(t, rng, "mw2", 3)
        return t
    t = Tile("mw2")
    for y in range(16):  # strata
        for x in range(16):
            q = y + math.sin(x / 16 * TAU) * 1.2
            if int(q) % 5 == 4:
                t.px(x, y, "mw1")
            elif int(q) % 5 == 0:
                t.px(x, y, "mw3")
    t.rect(0, 0, 16, 1, "mw4")
    t.rect(0, 1, 16, 1, "mw3")
    if v != 6:  # a rib in the clay, and the worn-down stump of the next one
        for y in range(0, 15):
            b = 3 + round(math.sin(y / 14 * math.pi) * 1.8)
            t.px(b, y, "bo4" if y < 2 else "bo3" if y < 9 else "bo1")
            t.px(b + 1, y, "bo3" if y < 6 else "bo2" if y < 11 else "bo0")
            t.px(b + 2, y, "bo1" if y < 11 else "mw1")
            t.px(b + 3, y, "mw0")
        for y in range(8 if v != 7 else 11, 14):
            t.px(12, y, "bo1")
            t.px(13, y, "bo0")
    t.rect(0, 14, 16, 2, "mw1")
    t.rect(0, 15, 16, 1, "mw0")
    if v == 5:  # nodules in the bank
        for x, y in ((10, 6), (14, 8), (9, 11)):
            t.blob(x, y, 1.7, 1.5, ["mw0", "mw3", "mw4"])
    elif v == 6:  # an empty socket, and a tenant
        t.blob(8, 7.6, 5.2, 5.0, ["bo0", "bo1", "bo3", "bo4"])
        t.blob(8, 8, 3.6, 3.4, ["mw0", "mw0"])
        t.px(7, 8, "cy2")
        t.px(9, 8, "cy2")
    elif v == 7:  # amber beads on threads
        for x, l in ((9, 8), (11, 5), (14, 7)):
            for y in range(1, l):
                t.px(x, y, "mw4")
            t.px(x, l, "gold")
            t.px(x, l + 1, "rust")
    return t


def silt_decal(k):
    c = Cv(16, 16)
    B = ["bo0", "bo0", "bo1", "bo2", "bo3"]
    if k == 0:  # vertebra
        c.limb(3, 9, 13, 9, 1.2, 1.2, B)
        c.limb(8, 4, 8, 9, 1.0, 1.4, B)
        c.blob(8, 9, 3.4, 3.0, B)
        c.blob(8, 9.2, 1.2, 1.0, ["mw0", "mw0"])
    elif k == 1:  # nodules
        for x, y, r in ((5, 10, 2.6), (10, 11, 2.0), (9, 6, 1.6)):
            c.blob(x, y, r, r * 0.86, ["mw0", "mw2", "mw3", "mw4"])
    elif k == 2:  # a length of rib
        c.tube([(2, 12), (6, 7), (14, 5)], lambda u: 1.7 - u * 0.8, B)
    elif k == 3:  # broken sponge
        c.poly([(4, 13), (5, 6), (8, 8), (10, 5), (12, 13)], "bo1", "bo2")
        for x, y in ((6, 9), (9, 9), (7, 11), (10, 11)):
            c.px(x, y, "mw1")
    elif k == 4:  # cold points
        for x, y in ((3, 6), (9, 3), (12, 10), (6, 12)):
            c.px(x, y, "cy1")
            c.px(x, y + 1, "cy0")
            c.px(x + 1, y, "cy0")
        return c
    elif k == 5:  # brittle star, dead a long while
        for q in range(5):
            t = q / 5 * TAU + 0.3
            c.tube([(8, 8), (8 + math.cos(t) * 3, 8 + math.sin(t) * 3), (8 + math.cos(t + 0.5) * 6, 8 + math.sin(t + 0.5) * 6)], lambda u: 1.0 - u * 0.4, ["bo0", "bo1"])
    elif k == 6:  # jaw of something with too many teeth
        c.tube([(3, 6), (6, 11), (13, 11)], 1.3, B)
        for x in (6, 8, 10, 12):
            c.rect(x, 8, 1, 2, "bo3")
    else:  # half a ship's lamp, still warm
        c.rect(5, 7, 6, 6, "bark")
        c.rect(6, 8, 4, 4, "mw0")
        c.px(7, 10, "orange")
        c.px(8, 10, "rust")
        c.rect(5, 6, 6, 1, "wood")
    return c.outline("mf0")


def midnight_tiles():
    im = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
    for v in range(8):
        im.paste(silt_floor(v, random.Random(800 + v)).im, (v * 16, 0))
        im.paste(bone_wall(v, random.Random(900 + v)).im, (v * 16, 16))
        im.paste(silt_decal(v).im, (v * 16, 32))
    im.save(os.path.join(OUT, "tiles_midnight.png"))

    RGB["pit"], RGB["pith"] = (2, 3, 8, 255), (6, 10, 19, 255)

    def base():
        t = Tile("pit")
        t.blob(4, 5, 3, 1.4, ["pith", "pith"])
        t.blob(12, 11, 3, 1.4, ["pith", "pith"])
        t.px(12, 4, "cy0")
        t.px(5, 13, "bark")
        return t

    def top(t):
        for x in range(16):
            l = 7 + round(math.sin(x / 16 * TAU) * 1.3 + math.sin(x / 8 * TAU + 1) * 0.8)
            for y in range(l):
                t.px(x, y, "mf5" if y == 0 else "mw3" if y < 3 else "mw2" if y < 5 else "mw1")
                if y > 3 and dither(x, y) + 0.5 < (y - 3) / 6:
                    t.px(x, y, "pit")
        for y in range(1, 10):  # a rib end sticking out of the cut
            t.px(11 + (y > 5), y, "bo3" if y < 5 else "bo1")
            t.px(12 + (y > 5), y, "bo1" if y < 5 else "bo0")

    def side(t, left):
        for y in range(16):
            w = 3 + round(math.sin(y / 16 * TAU) * 0.8)
            for k in range(w):
                t.px(k if left else 15 - k, y, "mf5" if k == 0 else "mw3" if k < w - 1 else "mw1")

    ts = [base() for _ in range(5)]
    top(ts[1])
    side(ts[2], True)
    side(ts[3], False)
    side(ts[4], True)
    side(ts[4], False)
    weak = silt_floor(1, random.Random(801))  # a crust over nothing
    runs = [[(0, 8), (4, 9), (8, 7), (12, 8), (16, 8)], [(8, 7), (6, 3), (8, 0)], [(8, 7), (10, 12), (8, 16)], [(4, 9), (3, 13)], [(12, 8), (14, 4)]]
    for off, col in ((1, "mf5"), (0, "pit")):
        for r in runs:
            for (x0, y0), (x1, y1) in zip(r, r[1:]):
                for i in range(9):
                    weak.px(x0 + (x1 - x0) * i / 8, y0 + (y1 - y0) * i / 8 + off, col)
    weak.rect(7, 6, 3, 2, "pit")
    save("pit_midnight", ts + [weak])


def midnight_plants():
    out = []
    pale = ["bo0", "bo1", "bo2", "bo3", "bo4"]
    c = Cv(16, 24)  # glass sponge: a goblet on a stalk
    c.tube([(8, 23), (7, 17), (8, 12)], 1.1, pale[:4])
    c.poly([(3, 3), (13, 3), (11.4, 10), (9, 13), (7, 13), (4.6, 10)], "bo2", "bo4")
    for y in range(4, 13):
        for x in range(16):
            if c.get(x, y)[3] and (x + y) % 3 == 0:
                c.px(x, y, "bo1")
    c.blob(8, 3.4, 4.6, 1.4, ["mw1", "mw1"])
    c.px(8, 8, "gold")
    out.append(c.outline("mf0"))
    c = Cv(16, 24)  # sea pen with cold lights
    c.tube([(8, 23), (8.6, 14), (7.4, 3)], 1.0, ["cy0", "mw4", "cy1"])
    for k in range(6):
        y = 18 - k * 2.6
        for sd in (-1, 1):
            l = 5.6 - abs(k - 2) * 0.9
            c.tube([(8, y), (8 + sd * l * 0.6, y - 1), (8 + sd * l, y - 3)], 0.8, ["cy0", "mw4"])
            c.px(8 + sd * l, y - 3, "cy2" if (k + (sd > 0)) % 2 else "cy1")
    c.px(7, 2, "cy3")
    out.append(c.outline("mf0"))
    c = Cv(16, 24)  # a rib tip with bone worms feeding on it
    c.tube([(4, 23), (5, 14), (9, 6), (14, 3)], lambda u: 2.6 - u * 1.5, pale)
    for x, y in ((5, 15), (6, 11), (8, 8), (5, 19)):
        c.rect(x, y, 1, 1, "blood")
        for d in (-1, 0, 1):
            c.line(x, y, x - 3 + abs(d), y - 2 + d * 1.6, "red" if d else "coral")
    out.append(c.outline("mf0"))
    c = Cv(16, 24)  # sea lilies holding up warm crumbs of light
    for x, h, l in ((5, 14, -1.4), (10, 19, 1.0)):
        c.tube([(x, 23), (x - l, 23 - h * 0.5), (x + l, 23 - h)], 0.9, ["bo0", "bo1", "bo2"])
        for k in range(5):
            t = -math.pi / 2 + (k - 2) * 0.52
            c.line(x + l, 23 - h, x + l + math.cos(t) * 4, 23 - h + math.sin(t) * 4, "bo3" if k % 2 else "bo2")
        c.rect(x + l - 0.5, 22 - h, 2, 2, "gold")
        c.px(x + l - 0.5, 22 - h, "lemon")
    out.append(c.outline("mf0"))
    save("plants_midnight", out)


def midnight_foreground():
    R = ["black", "black"]
    out = []
    c = Cv(96, 96)  # ribs standing out of the silt
    for x, h, l in ((6, 92, 22), (26, 74, 24), (46, 54, 22), (64, 34, 17)):
        c.tube([(x, 100), (x - 4, 96 - h * 0.55), (x + l * 0.4, 96 - h * 0.92), (x + l, 96 - h)], lambda u: 5.4 - u * 3.6, R)
    c.blob(30, 100, 58, 12, R)
    out.append(soften(c))
    c = Cv(96, 96)  # a jawbone hung overhead, threads trailing from it
    c.tube([(-6, 6), (30, 16), (62, 12), (92, -4)], lambda u: 9 - u * 5, R)
    for x, l in ((8, 58), (22, 34), (38, 66), (50, 30), (66, 44), (78, 18)):
        c.tube([(x, 8), (x + math.sin(x) * 3, l * 0.5), (x + math.cos(x) * 4, l)], 1.4, R)
        c.blob(x + math.cos(x) * 4, l + 2, 3.0, 3.4, R)
    out.append(soften(c))
    c = Cv(96, 96)  # a spine along the edge, each bone as big as the diver
    for k in range(5):
        y = 6 + k * 21
        c.blob(4, y, 13, 9, R)
        c.tube([(8, y), (30, y - 5), (56 - abs(k - 2) * 9, y + 2)], lambda u: 4.4 - u * 3.0, R)
    c.rect(0, 0, 6, 96, "black")
    out.append(soften(c))
    save("foreground_midnight", out)


# ------------------------------------------------------------------ frames for shared sheets
def dazzled():
    c = Cv(12, 12)  # a flash you can't blink away
    for k in range(8):
        t = k / 8 * TAU
        l = 5.6 if k % 2 == 0 else 4.4
        c.line(6 + math.cos(t) * 2, 6 + math.sin(t) * 2, 5.5 + math.cos(t) * l, 5.5 + math.sin(t) * l, "gold" if k % 2 == 0 else "orange")
    c.blob(6, 6, 2.9, 2.9, ["gold", "lemon", "white", "white"])
    extend("weaknesses", 12, 6, [c.outline()])


def portrait_starfish():
    c = backdrop(["mf0", "teal", "mf0"], ["deep", "teal", "sea", "foam"], 92, 14, 78, 11)
    k, cx, cy, size = 2.05, 41, 56, 230
    for q in (1, 2, 3):  # four arms spread, the fifth comes at you
        arm = star_arm((0.13 + q * 0.2) * TAU, "calm", k, size)
        im = arm.im.crop((size // 2 - cx, size // 2 - cy, size // 2 - cx + 112, size // 2 - cy + 96))
        c.im.alpha_composite(im)
    c.p = c.im.load()
    core = star_core(3, k, 112)
    pad = Cv(170, 170)
    pad.paste(core, 29, 29)
    c.im.alpha_composite(pad.im.crop((85 - cx, 85 - cy, 85 - cx + 112, 85 - cy + 96)))
    c.p = c.im.load()
    lx, ly = 87, 21
    a = Sculpt(112, 96)
    a.tube([(84, 104), (97, 78), (97, 48), (lx, ly)], lambda u: 19 - u * 7.0, CORAL, lambda u: u * 20)
    a.commit(a.ell(lx, ly, 15.5, 15.5, 18, 22), CORAL)
    arm = a.render(gain=1.04, base=0.0, edge=7.0, violet=0, amp=0.4)
    for x, y, r in ((93, 86, 3.6), (97, 73, 3.4), (97, 60, 3.0), (94, 48, 2.6), (83, 80, 2.6), (86, 66, 2.4), (87, 53, 2.0), (106, 80, 2.6), (108, 66, 2.4), (106, 53, 2.0)):
        arm.blob(x + 1, y + 1.6, r, r, ["co1", "co1"])
        arm.blob(x, y, r, r, KNOB)
    c.paste(arm.outline("co0"), 0, 0)
    for y in range(96):  # the light leaves it in blades
        for x in range(112):
            dx, dy = x + .5 - lx, y + .5 - ly
            d, t = math.hypot(dx, dy), math.atan2(dy, dx)
            blade = max(0.0, math.cos(t * 4)) ** 30 * 46 + max(0.0, math.cos(t * 4 + math.pi)) ** 30 * 24
            v = (14 + blade - d) / 12 + dither(x, y) * 0.8
            if d < 11.4 + dither(x, y):
                c.px(x, y, "white" if d < 7.4 else "lemon")
            elif v > 0.7:
                c.px(x, y, "lemon")
            elif v > 0.2:
                c.px(x, y, "gold")
            elif d < 30 and dither(x, y) + 0.5 < (30 - d) / 40:
                c.px(x, y, "orange")
    return c


def seventh_portrait():
    extend("portraits", 112, 6, [portrait_starfish()])


# ------------------------------------------------------------------ the Stargazer
DOME = (86, 38, 25, 22)  # the glass forehead never moves in the cell, so body, eyes and glints always line up


def in_dome(x, y, grow=0.0):
    return math.hypot((x - DOME[0]) / (DOME[2] + grow), (y - DOME[1]) / (DOME[3] + grow))


def web(a, root, pts, z, wave=1.2, ramp=None):
    """A ribbed fin: a polygon from the root to a row of points."""
    w = np.arctan2(a.Y - root[1], a.X - root[0])
    a.commit(z + np.sin(w * 22) * wave, ramp or SCALE[:5], cut=-900, mask=a.polygon([root] + pts))


def barreleye(pose, i=0, scale=1.0, w=128, h=96, ox=0.0, oy=0.0):
    a = Sculpt(w, h, scale, ox, oy)
    ph = i / 4 * TAU
    sw = {"swim": math.sin(ph) * 5, "dart": 0, "dazed": 4, "dead": -4}[pose]
    fl = {"swim": math.sin(ph + 1) * 4, "dart": -11, "dazed": 7, "dead": 9}[pose]
    # tail and the big quiet fins behind him
    r = (17, 50 + sw * 0.5)
    web(a, r, [(3, 30 + sw), (7, 38 + sw), (4, 45 + sw), (8, 51 + sw), (3, 59 + sw), (7, 65 + sw), (4, 74 + sw), (12, 62 + sw * 0.7)], -8)
    web(a, (48, 34), [(56, 30), (44, 12 - fl * 0.3), (38, 17 - fl * 0.3), (30, 13 - fl * 0.2), (28, 22), (18, 22), (22, 32), (26, 40)], -6)
    web(a, (44, 66), [(52, 68), (46, 86 + fl * 0.3), (39, 81 + fl * 0.3), (32, 87 + fl * 0.2), (30, 78), (22, 78), (28, 66)], -6)
    f = a.ell(48, 51, 37, 19, 24)
    f = smooth(f, a.ell(26, 50 + sw * 0.35, 17, 9, 14), 8)
    f = smooth(f, a.ell(78, 58, 30, 17, 23, 1), 8)
    f = smooth(f, a.ell(103, 60, 13, 10, 17, 3), 6)
    row = np.floor(a.Y / 4.0)  # big soft scales, as on an old carp
    sx = (a.X + (row % 2) * 2.7) % 5.4 - 2.7
    sy = a.Y % 4.0 - 2.0
    f = f + np.where(a.X < 72, 1.3 * np.sqrt(np.clip(1 - (sx / 2.8) ** 2 - ((sy + 0.6) / 2.6) ** 2, 0, 1)), 0)
    f = a.bump(f, [(70, 38), (66, 50), (69, 64), (76, 73)], -3.6, 1.5)  # gill
    f = a.bump(f, [(74, 44), (71, 54), (74, 64)], -2.0, 1.1)
    f = a.bump(f, [(98, 70), (108, 68), (115, 65)], -4.0, 1.3)  # a mouth that expects the worst
    a.commit(f, SCALE)
    fin = {"swim": [(66, 64), (60, 86 + fl), (52, 84 + fl), (45, 89 + fl * 0.6), (40, 79 + fl * 0.6), (32, 78 + fl * 0.4), (44, 66)],
           "dart": [(64, 62), (46, 74), (38, 71), (28, 74), (28, 67), (18, 64), (42, 58)],
           "dazed": [(66, 64), (72, 88), (62, 86), (55, 91), (49, 82), (40, 82), (46, 66)],
           "dead": [(66, 64), (74, 86), (66, 85), (60, 91), (53, 83), (46, 84), (48, 66)]}[pose]
    web(a, (62, 60), fin, 22, 1.4, SCALE[1:6])
    a.shades.append((84, 50, 24, 9, 0.5))
    a.spot = (62, 34, 74, 50, 0.45)
    c = a.render(gain=0.86, base=-0.05, amp=0.5, edge=4.0, violet=0)
    s = a.s
    for k, (x, y) in enumerate(((30, 57), (37, 61), (45, 64), (53, 66), (61, 68), (88, 70), (94, 72))):  # lamps along the belly
        X, Y = a.at(x, y + (sw * 0.2 if x < 40 else 0))
        c.blob(X, Y, 1.5 * s, 1.5 * s, ["br0", "br0"])
        c.rect(X - 0.5 * s, Y - 0.5 * s, s, s, "bo1" if pose == "dead" else "cy2" if k % 2 else "cy1")
    X, Y = a.at(109, 54)  # nostrils where you'd expect eyes
    c.blob(X, Y, 1.9 * s, 1.5 * s, ["br0", "br0"])
    c.rect(X - s, Y - s, s, s, "br5")
    X, Y = a.at(107.6, 61.6)
    for k in range(int(10 * s)):  # the lips
        c.px(X - 1 + k * 0.72, Y + (k / (10 * s)) ** 2 * 3 * s + 1.6 * s, "br6" if k % 5 else "br5")
    c.outline("br0")
    # the dome: hollow, with water in it that is not quite dark
    glass = pose != "dead"
    for y in range(c.h):
        for x in range(c.w):
            u, v = (x + .5 - ox) / s, (y + .5 - oy) / s
            d = in_dome(u, v)
            floor = 53 + 3.4 * math.sin((u - 62) * 0.11)  # where the glass is set in his head
            if d >= 1 or v > floor:
                continue
            e = dither(x, y)
            if d > 1 - 0.052 / s ** 0.4:
                c.px(x, y, "eg2" if glass else "bo1")
            elif floor - v < 5 + e * 3:
                c.px(x, y, "br1" if e < 0 else "eg0")
            else:
                t = d + e * 0.3
                c.p[x, y] = RGB["eg1" if t > 0.80 else "eg0"][:3] + ((150 if t > 0.80 else 120) if glass else 90,)
    if pose == "dazed":  # it leaks
        for x, y, l in ((102, 57, 12), (72, 55, 8), (92, 58, 16)):
            for k in range(int(l * s)):
                X, Y = a.at(x + math.sin(k * 0.5) * 0.6, y + k / s)
                c.px(X, Y, "eg3" if k % 5 else "eg4")
            c.blob(*a.at(x, y + l), 1.5 * s, 2 * s, ["eg2", "eg3", "eg4"])
    return c


def barreleye_sheet():
    save("barreleye", [barreleye("swim", i) for i in range(4)] + [barreleye(p) for p in ("dart", "dazed", "dead")])


def tube_eye(c, x, y, ang, l, r, s=1.0, wide=False):
    """One barrel eye: a green tube on a silver foot, with the lens at the far end."""
    dx, dy = math.cos(ang), math.sin(ang)
    g = Cv(c.w, c.h)
    g.limb(x, y, x + dx * l * s, y + dy * l * s, r * 1.06 * s, r * s, ["eg0", "eg1", "eg1", "eg2", "eg3"], 0.02)
    g.limb(x - dx * 2 * s, y - dy * 2 * s, x + dx * 1.5 * s, y + dy * 1.5 * s, r * 1.16 * s, r * 1.16 * s, ["br1", "bo0", "bo1", "bo3"])
    for q in (0.45, 0.68):  # rings round the barrel
        for k in range(int(-r * s), int(r * s) + 1):
            g.px(x + dx * l * q * s - dy * k, y + dy * l * q * s + dx * k, "eg1")
    c.paste(g.outline("eg0"), 0, 0)
    X, Y = x + dx * (l + 0.6) * s, y + dy * (l + 0.6) * s
    lx, ly = max(0.62, abs(dy) * 1.0 + abs(dx) * 0.62), max(0.62, abs(dx) * 1.0 + abs(dy) * 0.62)
    R = r * (1.34 if wide else 1.14) * s
    c.blob(X, Y, R * lx + s, R * ly + s, ["eg0", "eg0"])
    c.blob(X, Y, R * lx, R * ly, ["eg3", "eg4", "eg5", "white"] if wide else ["eg2", "eg3", "eg4", "eg5"], bias=0.1)
    return X, Y, R * lx, R * ly


EYE_FEET = ((94, 45), (80, 49))  # far eye, near eye


def barrel_eyes(i, s=1.0, w=128, h=96, ox=0.0, oy=0.0):
    c = Cv(w, h)
    feet = [(x * s + ox, y * s + oy) for x, y in EYE_FEET]
    if i in (0, 1):
        ang = -math.pi / 2 if i == 0 else -math.pi / 4
        for (x, y), q in zip(feet, (0.92, 1.0)):
            X, Y, rx, ry = tube_eye(c, x, y, ang, 17 * q if i == 0 else 14 * q, 6.0 * q, s)
            if i == 0:  # the light goes straight up and stays inside the glass
                for k in range(4, 9):
                    for d in range(-3, 4):
                        if dither(X + d, Y - k) + 0.5 < (9 - k) / 7:
                            alpha(c, X + d * s, Y - k * s, "eg3", 150)
            else:
                c.blob(X + s, Y - s, rx * 0.36, ry * 0.36, ["eg0", "eg0"])
    elif i in (2, 3):  # side by side, both lenses on you
        for (x, y), q in (((86 * s + ox, 29 * s + oy), 0.94), ((79 * s + ox, 44 * s + oy), 1.0)):
            X, Y, rx, ry = tube_eye(c, x, y, 0.0, 15 * q, 6.2 * q, s, i == 3)
            pr = 0.30 if i == 3 else 0.44
            c.blob(X + 0.6 * s, Y, rx * pr + 0.4, ry * pr + 0.4, ["black", "black"])
            c.rect(X - rx * 0.4, Y - ry * 0.55, s, s, "white")
            if i == 3:
                for yy in range(int(Y - 13 * s), int(Y + 13 * s)):
                    for xx in range(int(X - 8 * s), int(X + 14 * s)):
                        d = math.hypot(xx + .5 - X, yy + .5 - Y) / s
                        if d < 12 and 0 <= xx < w and 0 <= yy < h and not c.p[xx, yy][3] and in_dome((xx - ox) / s, (yy - oy) / s) < 0.95:
                            alpha(c, xx, yy, "eg3", 120 if dither(xx, yy) + 0.5 < (12 - d) / 8 else 0)
    else:
        for n, ((x, y), q) in enumerate(zip(feet, (0.92, 1.0))):
            ang = (-2.2, -0.75)[n] if i == 4 else -math.pi / 2 + (0.2, -0.1)[n]
            X, Y, rx, ry = tube_eye(c, x, y, ang, 13 * q, 6.0 * q, s)
            if i == 4:  # each one off on its own, going round
                for k in range(int(30 * s)):
                    t = k / (30 * s) * TAU * 1.7
                    c.px(X + math.cos(t) * t * 0.42 * s, Y + math.sin(t) * t * 0.42 * s, "eg0")
            else:  # lids down
                c.blob(X, Y, rx + 0.6, ry + 0.6, ["br1", "br2", "br3", "br4"])
                for k in range(int(-rx), int(rx) + 1):
                    c.px(X + k, Y + ry * 0.3 + (1 - (k / rx) ** 2) * s, "br0")
    return c


def barreleye_eyes():
    save("barreleye_eyes", [barrel_eyes(i) for i in range(6)])


def dome_glass(i, s=1.0, w=128, h=96, ox=0.0, oy=0.0):
    c = Cv(w, h)
    cx, cy, rx, ry = DOME[0] * s + ox, DOME[1] * s + oy, DOME[2] * s, DOME[3] * s
    P = lambda t, q: (cx + math.cos(t) * rx * q, cy + math.sin(t) * ry * q)
    if i < 3:
        for k in range(int(200 * s)):  # one long window of light, one small one opposite
            t = -2.65 + k / (200 * s) * 1.15
            for q in range(int(3 * s)):
                if q < 2.6 * s * math.sin(k / (200 * s) * math.pi) + 0.3:
                    x, y = P(t, 0.88 - q / (rx * 1.0))
                    alpha(c, x, y, "white" if q < 1.6 * s else "eg5", 235 if q < 1.6 * s else 130)
            t = -0.55 + k / (200 * s) * 0.5
            alpha(c, *P(t, 0.86), "eg4", 190)
        for x, y in ((-0.52, -0.30), (-0.60, -0.16)):
            c.rect(cx + x * rx, cy + y * ry, s, s, "white")
    cracks = [[(-1.15, 1.0), (-1.2, 0.72), (-0.95, 0.52), (-1.25, 0.28), (-0.9, 0.05)], [(-0.95, 0.52), (-0.55, 0.60), (-0.40, 0.84)], [(-1.2, 0.72), (-1.55, 0.62)],
              [(-2.35, 1.0), (-2.2, 0.70), (-2.5, 0.46), (-2.0, 0.22)], [(-2.2, 0.70), (-1.8, 0.66)], [(-2.5, 0.46), (-2.95, 0.55)], [(-0.1, 0.95), (-0.3, 0.6), (0.1, 0.4)]]
    for r in cracks[:(0, 3, 7, 0)[i]]:
        for (t0, q0), (t1, q1) in zip(r, r[1:]):
            (x0, y0), (x1, y1) = P(t0, q0), P(t1, q1)
            for k in range(int(math.hypot(x1 - x0, y1 - y0)) + 2):
                t = k / (math.hypot(x1 - x0, y1 - y0) + 1)
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                c.rect(x + s, y + s, s, s, "eg0")
                c.rect(x, y, s, s, "white")
    if i == 3:  # nothing left but the rim
        rng = random.Random(4)
        for k in range(15):
            t = -math.pi - 0.35 + k / 15 * (math.pi + 0.7)
            q = 1.0 - rng.uniform(0.16, 0.42) * (1 if k % 2 else 0.5)
            t2 = t + (math.pi + 0.7) / 15
            c.poly([P(t, 1.02), P(t2, 1.02), P((t + t2) / 2, q)], "eg3" if k % 3 else "eg4", "white")
        for x, y, r in ((72, 11, 3.0), (101, 10, 2.6), (114, 27, 2.4), (58, 24, 2.6), (88, 7, 2.2)):
            X, Y = x * s + ox, y * s + oy
            c.poly([(X - r * s, Y + r * s), (X + r * 0.2 * s, Y - r * s), (X + r * s, Y + r * 0.6 * s)], "eg4", "white")
    return c


def barreleye_dome():
    save("barreleye_dome", [dome_glass(i) for i in range(4)])


# ------------------------------------------------------------------ the Undertaker
def hook_leg(c, pts, r, ramp, claw=True):
    """A jointed leg ending in a black hook."""
    g = Cv(c.w, c.h)
    for k, (p, q) in enumerate(zip(pts, pts[1:])):
        last = k == len(pts) - 2
        g.limb(*p, *q, r * (1 - k * 0.2), r * (0.35 if last else 0.84 - k * 0.2), ["is0", "is1", "is2", "is3"] if last and claw else ramp)
    c.paste(g.outline("is0"), 0, 0)


def nameplate(c, x, y, s=1.0, tilt=0.0):
    """Brass off some ship's bow, letters worn to dots."""
    P = lambda u, v: (x + (u * math.cos(tilt) - v * math.sin(tilt)) * s, y + (u * math.sin(tilt) + v * math.cos(tilt)) * s)
    c.poly([P(-6, -2.6), P(6, -2.6), P(6, 2.6), P(-6, 2.6)], "orange", "gold")
    for k in range(-4, 5, 2):
        c.rect(*P(k, -0.4), s, 1.6 * s, "bark")


def grave_goods(c, a, dy=0.0):
    """What he has carried off: a lantern that went out, a coil of rope, two names."""
    s = a.s
    nameplate(c, *a.at(39, 45 + dy), s, -0.10)
    nameplate(c, *a.at(60, 42 + dy), s, 0.08)
    g = Cv(c.w, c.h)
    g.tube([a.at(19, 60 + dy), a.at(26, 52 + dy), a.at(28, 42 + dy), a.at(26, 39 + dy)], 1.2 * s, ["bark", "wood", "sand", "bone"])
    x, y = a.at(19, 65 + dy)
    g.rect(x, y - 7 * s, s, 4 * s, "iron")
    g.rect(x - 3 * s, y - 3 * s, 7 * s, 2 * s, "rust")
    g.rect(x - 2 * s, y - s, 5 * s, 6 * s, "ink")
    g.rect(x - 2 * s, y - s, s, 6 * s, "bark")
    g.rect(x + 2 * s, y - s, s, 6 * s, "bark")
    g.rect(x, y + 2 * s, s, 2 * s, "orange")
    g.rect(x - 3 * s, y + 5 * s, 7 * s, s, "rust")
    c.paste(g.outline("is0"), 0, 0)


PLATES = [(17, 13), (25, 18), (34, 22), (43, 24.4), (52, 25), (61, 23.6), (69, 20.6)]  # x and height of each plate


def mirror_eye(c, a, x, y, k=1.0, dead=False):
    s = a.s
    c.poly([a.at(x - 5.4 * k, y + 2.4 * k), a.at(x + 5.4 * k, y + 0.4 * k), a.at(x - 1.4 * k, y - 4.8 * k)], "black")
    if dead:
        c.line(*a.at(x - 3, y + 1), *a.at(x + 1, y - 2), "is2")
        return
    c.poly([a.at(x - 3.6 * k, y + 1.2 * k), a.at(x + 0.4 * k, y + 0.4 * k), a.at(x - 1.8 * k, y - 2.8 * k)], "deep")
    c.rect(*a.at(x - 2.6 * k, y - 1.4 * k), 1.6 * s, s, "cy3")
    c.rect(*a.at(x + 1.6 * k, y - 0.2 * k), s, s, "cy1")


def isopod(pose, i=0, scale=1.0, w=96, h=80, ox=0.0, oy=0.0):
    a = Sculpt(w, h, scale, ox, oy)
    s = a.s
    ph = i / 4 * TAU
    c = Cv(w, h)
    leg = ["is1", "is2", "is3", "is4", "is5"]
    P = a.at
    up = {"walk": -abs(math.sin(ph)) * 1.2, "raise": -5, "reap": 1, "dig": 9}[pose]
    base = 57 + up
    if pose != "dig":  # the far legs
        for k in range(6):
            x = 26 + k * 9
            t = math.sin(ph + k * 1.9 + 2.4) if pose == "walk" else 0
            hook_leg(c, [P(x, 54 + up), P(x + 4 + t * 2, 60 + up * 0.5), P(x + 5 + t * 5, 70)], 2.0 * s, ["is0", "is1", "is1", "is2"])
    # tail fan
    for k in range(4):
        y = 44 + k * 4 + up
        a.commit(np.where(a.polygon([(16, 40 + up + k * 2), (3 + k * 1.2, y + 2), (4 + k * 1.4, y + 5), (17, 47 + up + k * 2.4)]), 3.0 + k, -999.0), IVORY[:6], cut=-900)
    for k, (x, H) in enumerate(PLATES):  # each plate slides under the next, points hanging over the legs
        if pose == "raise":
            y = base - max(0, x - 40) * 0.26
        else:
            y = base
        rx = 10.5
        d = np.hypot((a.X - x) / rx, (a.Y - y) / H)
        arch = np.where((a.Y < y) & (d < 1), np.sqrt(np.maximum(0, 1 - d ** 2)), 0)
        skirt = (a.Y >= y) & (np.abs(a.X - x + 3 + (a.Y - y) * 0.5) < 7.6 * (1 - (np.maximum(0, a.Y - y) / 8.5) ** 1.6)) & (a.Y < y + 8.5)
        bow = -0.10 * (a.X - (x - 7.0)) ** 2  # every plate is a shallow gutter, so its back edge catches the light
        body = np.where(arch > 0, 8 + k * 3.0 + 15 * arch + bow, np.where(skirt, 22 + k * 3.0 + bow - (a.Y - y) * 0.5, -999.0))
        a.commit(body, IVORY, cut=-900)
    hy = 46 + up - (8 if pose == "raise" else 0)
    f = a.ell(79, hy, 11, 12.5, 14, 22)
    f = smooth(f, a.ell(84, hy + 6, 7, 6, 9, 24), 4)
    f = a.bump(f, [(72, hy - 8), (78, hy - 4), (86, hy - 5)], -2.4, 1.1)
    a.commit(f, IVORY)
    a.spot = (52, 26, 66, 56, 0.40)
    r = a.render(gain=0.96, base=-0.05, amp=0.42, edge=5.0, violet=0)
    for k, (x, H) in enumerate(PLATES[1:], 1):  # the joints
        y = base - (max(0, x - 40) * 0.26 if pose == "raise" else 0)
        for j in range(int((H + 6) * s * 1.5)):
            v = y + 6 - j / (1.5 * s)
            u = x - 10.5 * math.sqrt(max(0, 1 - (min(0, v - y) / H) ** 2)) + max(0, v - y) * 0.2
            X, Y = P(u, v)
            if r.get(int(X), int(Y))[3] and a.X[min(h - 1, int(Y)), min(w - 1, int(X))] < 70:
                r.px(X, Y, "is1")
                r.px(X - s, Y, "is2")
    if pose == "dig":  # only his back above the silt
        for y in range(h):
            for x in range(w):
                u, v = (x + .5 - ox) / s, (y + .5 - oy) / s
                if v > 60 + math.sin(u * 0.35) * 1.4:
                    r.px(x, y, None)
    c.paste(r.outline("is0"), 0, 0)
    if pose == "dig":
        nameplate(c, *P(39, 54), s, -0.10)
        nameplate(c, *P(60, 51), s, 0.08)
    mirror_eye(c, a, 81, hy - 0.5)
    ant = Cv(w, h)  # antennae, one pair long enough to be somewhere else
    sway = math.sin(ph) * 2 if pose == "walk" else 0
    ant.tube([P(85, hy + 1), P(91, hy - 12), P(86, hy - 26 + sway), P(74, hy - 34 + sway)], lambda u: (1.5 - u * 0.9) * s, IVORY[1:6])
    ant.tube([P(87, hy + 4), P(93, hy + 1), P(94, hy - 9 - sway)], lambda u: (1.3 - u * 0.7) * s, IVORY[1:6])
    c.paste(ant.outline("is0"), 0, 0)
    if pose == "dig":
        rng = random.Random(6)
        for k in range(15):
            x = 8 + k * 5.8
            c.blob(*P(x, 61 + rng.uniform(-1, 2)), rng.uniform(4, 6.4) * s, rng.uniform(2.2, 3.6) * s, ["mf0", "mf1", "mf3", "mf4", "mf5"], bias=-0.08)
        return c
    near = 7 if pose == "walk" else 5
    for k in range(near):
        x = 20 + k * 9
        t = math.sin(ph + k * 1.9) if pose == "walk" else 0
        lift = max(0.0, math.cos(ph + k * 1.9)) * 3 if pose == "walk" else 0
        hook_leg(c, [P(x + 2, base + 3), P(x + 6 + t * 2, base + 9 - lift), P(x + 6 + t * 5, 76 - lift)], 2.5 * s, leg)
    if pose == "raise":  # a hearse with its doors open
        for pts in ([(60, 56), (76, 64), (91, 58)], [(66, 53), (83, 55), (93, 42)], [(72, 49), (87, 43), (92, 23)]):
            hook_leg(c, [P(*q) for q in pts], 3.2 * s, leg)
    elif pose == "reap":
        for pts in ([(58, 59), (72, 66), (85, 76)], [(64, 57), (80, 60), (92, 68)], [(70, 54), (84, 51), (94, 56)]):
            hook_leg(c, [P(*q) for q in pts], 3.2 * s, leg)
    grave_goods(c, a, up)
    return c


def isopod_back(i, dead=False, scale=1.0, w=96, h=80, ox=0.0, oy=0.0):
    """Belly up. Everything soft is in the light."""
    a = Sculpt(w, h, scale, ox, oy)
    s, P = a.s, a.at
    skin = ["is1", "is2", "is3", "is4", "is5"] if dead else FLESH
    c = Cv(w, h)
    rock = (0, 0) if dead else ((-1.5, 0), (1.5, 1))[i]
    for k, (x, H) in enumerate(PLATES):  # the shell is a cradle under him now
        X = 14 + k * 11.2
        d = np.hypot((a.X - X) / 11.5, (a.Y - 52) / (22 - abs(k - 3) * 2.6))
        a.commit(np.where((a.Y > 44) & (d < 1), 4 + k + 12 * np.sqrt(np.maximum(0, 1 - d ** 2)), -999.0), IVORY, cut=-900)
    c.paste(a.render(gain=1.05, base=0.04, amp=0.42, edge=5.0, violet=0).outline("is0"), 0, 0)
    b = Sculpt(w, h, scale, ox, oy)
    f = b.ell(47, 52, 38, 14.5, 15)
    for k in range(8):
        x = 16 + k * 9
        f = b.bump(f, [(x, 38), (x + 1.6, 50), (x, 62)], -3.6, 1.2)
    f = b.bump(f, [(14, 49), (47, 50), (82, 49)], -1.8, 1.5)
    b.commit(f, skin)
    b.commit(b.ell(82, 49, 9, 9, 11, 8), IVORY)
    belly = b.render(gain=1.16 if not dead else 0.92, base=0.04, amp=0.4, edge=5.0, violet=0)
    for row in (0, 1):  # legs in the air, all fourteen of them
        for k in range(7):
            x = 19 + k * 9.4 + row * 3
            t = math.sin(k * 2.3 + row * 1.7 + i * math.pi)
            y0 = 43 if row == 0 else 44.5
            if dead:
                pts = [P(x, y0), P(x + (47 - x) * 0.10 + 3, y0 - 13), P(x + (47 - x) * 0.22 - 2, y0 - 7)]
            else:
                pts = [P(x, y0), P(x + t * 4, y0 - 13), P(x + t * 9 + (3 if k % 2 else -3), y0 - 25 - (k % 3) * 3 + row * 3)]
            if row == 0:
                hook_leg(c, pts, 2.3 * s, ["is0", "is1", "is2", "is3"])
            else:
                if k == 0:
                    c.paste(belly.outline("is0"), 0, 0)
                hook_leg(c, pts, 2.3 * s, ["is1", "is2", "is3", "is4", "is5"])
    X, Y = P(83, 48)
    c.poly([P(77, 45), P(88, 47), P(81, 53)], "black")
    if dead:
        c.line(*P(80, 47), *P(83, 50), "is2")
    else:  # seeing stars
        for k in range(int(26 * s)):
            t = k / (26 * s) * TAU * 1.5 + i * math.pi
            c.px(P(82, 48.4)[0] + math.cos(t) * t * 0.34 * s, P(82, 48.4)[1] + math.sin(t) * t * 0.30 * s, "cy3")
    g = Cv(w, h)
    q = rock[0]
    g.tube([P(89, 47), P(94, 56), P(90, 68 + q)], lambda u: (1.4 - u * 0.8) * s, IVORY[1:6])
    c.paste(g.outline("is0"), 0, 0)
    return c


def isopod_ball(turn, r=26.0, size=56, shell=False, gap=0.0, w=None, h=None, cx=None, cy=None):
    """Rolled up. The seam where head meets tail and one brass plate show how he is turning."""
    w, h = w or size, h or size
    cx, cy = w / 2 if cx is None else cx, h / 2 if cy is None else cy
    a = Sculpt(w, h, 1.0, cx, cy)
    d = np.hypot(a.X, a.Y) / r
    ang = (np.arctan2(a.Y, a.X) - turn) % TAU
    n = 9
    lap = ang / TAU * n - (1 - d) * 0.55  # plates lean into each other
    q = lap % 1
    rim = 1 - 0.045 * (q > 0.86)
    f = np.where(d < rim, r * 0.86 * np.sqrt(np.maximum(0, 1 - np.minimum(d, 1) ** 2)) + q * 4.4, -999.0)
    if gap:
        f = np.where((ang > TAU - gap) & (d > 0.16), -999.0, f)
    ramp = ["is1", "is2", "is3", "is4", "is5", "is6", "is6"] if shell else IVORY
    a.commit(f, ramp, cut=-900)
    c = a.render(gain=1.0 if not shell else 0.94, base=0.0, amp=0.42, edge=7.0, violet=0)
    D = lambda t, k: (cx + math.cos(turn + t) * r * k, cy + math.sin(turn + t) * r * k)
    for y in range(h):  # joints between plates
        for x in range(w):
            if c.p[x, y][3] and q[y, x] > 0.90 and d[y, x] > 0.14:
                c.px(x, y, "is0" if q[y, x] > 0.95 else "is1")
    if not gap:
        for k in range(int(r * 1.8)):  # the seam: legs and dark behind it
            t = k / (r * 1.8)
            x, y = D(-0.10 + math.sin(t * 9) * 0.05, t)
            wd = 0.9 + t * 1.4 if not shell else 3 + t * 4
            c.blob(x, y, wd, wd, ["black", "black"])
            if k % 6 == 3 and t > 0.3 and not shell:
                c.blob(x, y, 1.1, 1.1, ["is2", "is4"])
    for y in range(h):  # nothing past the edge of the shell
        for x in range(w):
            if d[y, x] > 0.985:
                c.px(x, y, None)
    if not shell:
        x, y = D(2.35, 0.66)
        nameplate(c, x, y, 0.9, turn + 2.35 + math.pi / 2)
        x, y = D(4.3, 0.70)
        c.blob(x, y, 3.0, 3.0, ["bark", "rust", "orange"])
        c.rect(x, y, 1, 1, "ink")
    else:
        for t, k in ((1.4, 0.7), (2.9, 0.62), (4.2, 0.74)):  # split where he climbed out
            x, y = D(t, k)
            for j in range(9):
                c.px(x + math.sin(j * 1.9) * 1.4 + j * 0.5, y - 4 + j, "is0")
    return c.outline("is0")


def isopod_curl():
    """Half way into the ball: head going under, legs folding."""
    turn = 1.02
    c = Cv(96, 80)
    ball = isopod_ball(turn, 29, 0, False, 1.5, 96, 80, 47, 43)
    in_ = Cv(96, 80)
    in_.blob(52, 46, 19, 18, ["fl0", "fl1", "fl2", "fl3"], bias=-0.12)
    for k in range(5):
        t = turn - 0.18 - k * 0.27
        x, y = 47 + math.cos(t) * 25, 43 + math.sin(t) * 25
        hook_leg(in_, [(52, 46), (47 + math.cos(t) * 16, 43 + math.sin(t) * 16), (x, y)], 2.2, ["is1", "is2", "is3", "is4", "is5"])
    c.paste(in_.outline("is0"), 0, 0)
    c.paste(ball, 0, 0)
    a = Sculpt(96, 80)
    a.commit(a.ell(77, 44, 9.4, 10, 12), IVORY)
    c.paste(a.render(gain=1.0, amp=0.42, violet=0).outline("is0"), 0, 0)
    mirror_eye(c, a, 79, 46, 0.9)
    g = Cv(96, 80)
    g.tube([(84, 48), (90, 56), (86, 68)], lambda u: 1.4 - u * 0.8, IVORY[1:6])
    c.paste(g.outline("is0"), 0, 0)
    return c


def isopod_sheet():
    save("isopod", [isopod("walk", i) for i in range(4)] + [isopod("raise"), isopod("reap"), isopod_curl(), isopod_back(0), isopod_back(1), isopod("dig"), isopod_back(0, True)])


def isopod_ball_sheet():
    save("isopod_ball", [isopod_ball(k * TAU / 8) for k in range(8)] + [isopod_ball(0.6, shell=True)])


def pillbug():
    fr = []
    for i in (0, 1):
        c = Cv(16, 16)
        for k in range(4):
            x = 4 + k * 2.6 + (i if k % 2 else -i) * 0.8
            c.rect(x, 12, 1, 2, "is3")
        c.blob(7.4, 9, 5.6, 4.8, IVORY[1:], clip=lambda x, y: y < 12)
        for x in (4, 7, 10):
            for y in range(5, 12):
                if c.get(x, y)[3]:
                    c.px(x - (y < 7), y, "is2")
        c.blob(12, 10, 2.0, 2.0, IVORY[2:])
        c.px(12, 9, "black")
        c.px(13, 9, "black")
        c.px(14, 7 + i, "is5")
        fr.append(c.outline("is0"))
    for i in range(4):
        c = Cv(16, 16)
        c.blob(8, 8, 5.9, 5.9, IVORY[1:])
        for k in range(5):
            t = i * TAU / 4 + k * TAU / 5
            for q in range(2, 6):
                c.px(8 + math.cos(t + q * 0.10) * q, 8 + math.sin(t + q * 0.10) * q, "black" if k == 0 else "is2")
        fr.append(c.outline("is0"))
    save("pillbug", fr)


def isopod_plate():
    fr = []
    for i in range(4):
        a = Turned(20, 20, i * TAU / 4)
        d = np.hypot(a.X + 6, a.Y)
        t = np.arctan2(a.Y, a.X + 6)
        wide = 4.2 * np.cos(np.clip(t / 0.92, -1, 1) * math.pi / 2) ** 0.6  # broad in the middle, a hook at each end
        a.commit(np.where((np.abs(d - 9.6) < wide) & (np.abs(t) < 0.92), 6 + 3.4 * np.sqrt(np.maximum(0, 1 - ((d - 9.6) / np.maximum(wide, 0.1)) ** 2)), -999.0), IVORY, cut=-900)
        c = a.render(gain=1.12, base=0.04, amp=0.4, edge=4.0, violet=0)
        for k in range(-6, 7):
            x, y = a.at(-6 + math.cos(k * 0.11) * 9.4, math.sin(k * 0.11) * 9.4)
            c.px(x, y, "is2")
        c.outline("is0")
        for k in range(16):  # it hums as it turns
            q = 1.25 + k / 16 * 1.3
            x, y = a.at(math.cos(q) * 8.4, math.sin(q) * 8.4)
            if not c.get(int(x), int(y))[3]:
                alpha(c, x, y, "is6", 150 - k * 8)
        fr.append(c)
    save("isopod_plate", fr)


def watched():
    c = Cv(12, 12)  # one round eye, wide open
    c.blob(6, 6, 5.0, 5.0, ["eg1", "eg2", "eg3", "eg4"])
    c.blob(6, 6, 3.5, 3.5, ["eg4", "eg5", "white"])
    c.blob(6, 6, 1.9, 1.9, ["black", "black"])
    c.px(5, 5, "white")
    d = Cv(12, 12)  # a link rusting through
    d.rect(3, 1, 6, 10, "rust")
    d.rect(3, 1, 1, 10, "orange")
    d.rect(3, 1, 6, 1, "orange")
    d.rect(5, 3, 2, 6, None)
    for x, y in ((3, 1), (8, 1), (3, 10), (8, 10), (8, 5), (7, 6)):
        d.px(x, y, None)
    for x, y in ((4, 9), (7, 2), (7, 9), (4, 4)):
        d.px(x, y, "bark")
    d.px(3, 5, "silver")
    d.outline()
    for x, y in ((10, 6), (11, 8), (10, 10)):  # flakes
        d.px(x, y, "orange")
    extend("weaknesses", 12, 7, [c.outline(), d])


def portrait_stargazer():
    """Face to face with it: two lenses the size of dinner plates behind one pane of glass."""
    c = backdrop(["black", "mf0", "mf1"], ["eg0", "eg0", "eg1"], 56, -14, 84)
    for x0, wd in ((8, 6), (103, 7)):
        for y in range(96):
            for x in range(112):
                e = 1 - abs(x - x0) / (wd * (0.7 + y / 160))
                if e > 0 and dither(x, y) + 0.5 < e * (0.9 - y / 170):
                    c.px(x, y, "eg3" if e > 0.6 and y < 30 else "eg1")
    a = Sculpt(112, 96)  # shoulders, fins and a small sorry face
    for sd in (-1, 1):
        web(a, (56 + sd * 34, 84), [(56 + sd * (52 + k * 3), 58 + k * 7 + (k % 2) * 5) for k in range(6)], -4, 2.0)
    f = a.ell(56, 100, 58, 34, 30)
    f = smooth(f, a.ell(56, 84, 24, 13, 20, 18), 8)
    f = a.bump(f, [(43, 91), (49, 87.6), (56, 86.6), (63, 87.6), (69, 91)], -7, 1.5)
    f = a.bump(f, [(40, 94), (47, 95), (56, 94.4), (65, 95), (72, 94)], 3, 2.0)
    a.commit(f, SCALE)
    a.spot = (50, 82, 52, 30, 0.5)
    c.paste(a.render(gain=0.80, base=-0.07, amp=0.5, edge=7.0, violet=0).outline("br0"), 0, 0)
    for y in range(68, 96):  # lit from above by its own eyes
        for x in range(112):
            if c.p[x, y] in (RGB["br4"], RGB["br5"], RGB["br6"], RGB["br3"]) and dither(x, y) + 0.5 < (92 - y) / 22 - abs(x - 56) / 110:
                c.px(x, y, "eg2" if c.p[x, y] in (RGB["br5"], RGB["br6"]) else "eg1")
    for sd in (-1, 1):  # nostrils, which look like eyes and are not
        c.blob(56 + sd * 11, 79.6, 2.6, 2.0, ["br0", "br0"])
        c.px(56 + sd * 11 - 1, 78.6, "br6")
    for k in range(-13, 14):
        c.px(56 + k, 87.4 + (k / 13) ** 2 * 3.6, "br0")
        c.px(56 + k, 88.4 + (k / 13) ** 2 * 3.6, "br6" if k % 4 else "br5")
    DX, DY, RX, RY = 56, 45, 53, 43
    for y in range(96):  # green water in the dome
        for x in range(112):
            u, v = (x + .5 - DX) / RX, (y + .5 - DY) / RY
            d = math.hypot(u, v)
            if d < 1 and y < 77 - (1 - u * u) * 3:
                t = 1 - d + dither(x, y) * 0.22
                c.px(x, y, "eg2" if d > 0.972 else "eg1" if t < 0.13 or v > 0.55 and t < 0.40 else "eg0" if t < 0.62 else "br0")
    rng = random.Random(8)
    for sd in (-1, 1):
        X, Y, R = 56 + sd * 24, 43, 21.5
        c.blob(X, Y + 3, R + 3.6, R + 3.0, ["br0", "br1", "br2", "br3"])  # the barrel it sits in
        c.blob(X, Y, R + 2.2, R + 2.2, ["br0", "bo0", "bo1", "bo3", "bo4"])
        c.blob(X, Y, R + 0.4, R + 0.4, ["black", "black"])
        for y in range(int(Y - R), int(Y + R) + 1):
            for x in range(int(X - R), int(X + R) + 1):
                dx, dy = x + .5 - X, y + .5 - Y
                d, t = math.hypot(dx, dy) / R, math.atan2(dy, dx)
                if d >= 1:
                    continue
                e = dither(x, y)
                pupil = 0.47
                if d < pupil:  # the whole night sky, one lens at a time
                    c.px(x, y, "eg0" if d > pupil - 0.06 else "black")
                    continue
                q = (d - pupil) / (1 - pupil)
                ray = math.sin(t * 23 + math.sin(q * 6) * 1.3) * 0.13 + math.sin(t * 9) * 0.06
                v = q + ray + e * 0.24 + dy / R * 0.16
                c.px(x, y, "eg5" if v < 0.12 else "eg4" if v < 0.34 else "eg3" if v < 0.58 else "eg2" if v < 0.86 else "eg1")
        for k in range(9):  # stars
            t, q = rng.uniform(0, TAU), rng.uniform(0.06, 0.36) * R
            c.px(X + math.cos(t) * q, Y + math.sin(t) * q, ("white", "cy2", "eg4")[k % 3])
        for d in range(-2, 3):
            c.px(X - sd * 1 + d, Y - 2, "white")
            c.px(X - sd * 1, Y - 2 + d, "white")
        c.blob(X - 11, Y - 10.6, 4.4, 2.8, ["white", "white"], rot=-0.6)
        c.blob(X + 10, Y + 12, 2.0, 1.2, ["eg5", "eg5"], rot=-0.6)
        for k in range(int(R * 2)):  # a tired upper lid
            u = k - R
            top = Y - math.sqrt(max(0, R * R - u * u))
            for y in range(int(top) - 1, int(Y - R * 0.58 - u * sd * -0.16)):
                c.px(X + u, y, "br3" if y < Y - R * 0.80 else "br2")
    for k in range(260):  # window light on the glass
        t = -2.62 + k / 260 * 1.0
        for q in range(4):
            if q < 3.4 * math.sin(k / 260 * math.pi):
                alpha(c, DX + math.cos(t) * RX * (0.93 - q * 0.018), DY + math.sin(t) * RY * (0.93 - q * 0.018), "white", 255)
        if k < 150:
            t = -0.62 + k / 260 * 0.8
            c.px(DX + math.cos(t) * RX * 0.93, DY + math.sin(t) * RY * 0.93, "eg4")
    return c


def portrait_undertaker():
    """He has brought a light to see who it is."""
    c = backdrop(["black", "mf0", "mf1"], ["mf1", "mf3"], 24, 20, 60)
    a = Sculpt(112, 96)
    for k, (rx, ry, y) in enumerate(((66, 66, 74), (55, 54, 70), (45, 44, 66), (36, 36, 63))):  # plates like a hood
        d = np.hypot((a.X - 54) / rx, (a.Y - y) / ry)
        ripple = 1.6 * np.sin(np.arctan2(a.Y - y, a.X - 54) * 7 + k)
        a.commit(np.where(d < 1, k * 7 + 15 * np.sqrt(np.maximum(0, 1 - np.clip((d - 0.80) / 0.20, 0, 1) ** 2)) + ripple * (d > 0.8), -999.0), IVORY, cut=-900)
    f = a.ell(54, 58, 27, 25, 20, 34)
    f = smooth(f, a.ell(54, 76, 15, 12, 12, 38), 6)
    f = a.bump(f, [(32, 44), (44, 47), (54, 55), (64, 47), (76, 44)], 5.0, 3.0)  # a frown, in bone
    f = a.bump(f, [(54, 34), (54, 50)], -3.0, 1.6)
    f = a.bump(f, [(38, 38), (54, 42), (70, 38)], -2.6, 1.3)
    a.commit(f, IVORY)
    a.spot = (60, 60, 78, 74, 0.5)
    c.paste(a.render(gain=0.92, base=-0.04, amp=0.42, edge=7.0, violet=0).outline("is0"), 0, 0)
    for sd in (-1, 1):  # black mirrors
        P = lambda u, v: (54 + sd * u, v)
        c.poly([P(28, 42.4), P(3.4, 57), P(21, 68)], "is1")
        c.poly([P(26.2, 44.6), P(5.6, 57), P(20.6, 65.8)], "black")
        for y in range(42, 68):
            for x in range(4, 28):
                X, Y = P(x, y)
                X = int(X if sd > 0 else X - 1)
                if c.get(X, y) == RGB["black"] and (x + (y // 3 % 2) * 2) % 4 == 0 and y % 3 == 0:
                    c.px(X, y, "navy")
        x0 = 54 + sd * 17 - 3
        c.poly([(x0 - 2, 53), (x0 + 5, 49.4 + (sd < 0) * 1.4), (x0 + 1, 57)], "deep")
        c.rect(x0 + 1, 52, 3, 1, "cy3")
        c.rect(x0 + 1, 53, 1, 2, "cy2")
        c.rect(54 + sd * 13 + 2, 59, 2, 3, "gold")  # his lantern, and you
        c.px(54 + sd * 13 + 2, 59, "white")
        c.rect(54 + sd * 13 - 1, 60, 1, 2, "orange")
    for sd in (-1, 1):  # what he eats with
        for k in range(3):
            g = Cv(112, 96)
            g.tube([(54 + sd * (13 - k * 4), 77 + k * 1.4), (54 + sd * (14 - k * 3.4), 87), (54 + sd * (6 - k * 2.4), 94 - k)], lambda u: 3.4 - u * 1.8, IVORY[1:6])
            c.paste(g.outline("is0"), 0, 0)
        g = Cv(112, 96)  # antennae
        g.tube([(54 + sd * 13, 41), (54 + sd * 22, 22), (54 + sd * 33, 6), (54 + sd * 47, -8)], lambda u: 3.0 - u * 1.2, IVORY[1:6],
               paint=lambda u, v, x, y: "is1" if int(u * 26) % 3 == 0 else None)
        g.tube([(54 + sd * 8, 40), (54 + sd * 11, 28), (54 + sd * 20, 18)], lambda u: 2.0 - u * 1.0, IVORY[1:6])
        c.paste(g.outline("is0"), 0, 0)
    nameplate(c, 21, 79, 1.5, -0.42)
    lx, ly = 92, 63
    warm = {"is6": "cream", "is5": "co6", "is4": "sand", "is3": "wood", "is2": "bark", "is1": "bark"}
    table = {RGB[k]: v for k, v in warm.items()}
    for y in range(96):
        for x in range(112):
            d = math.hypot(x - lx, y - ly)
            if c.p[x, y] in table and dither(x, y) + 0.5 < (50 - d) / 40:
                c.px(x, y, table[c.p[x, y]])
            elif 10 < d < 26 and c.p[x, y] in (RGB["black"], RGB["mf0"], RGB["mf1"]) and x > 84 and dither(x, y) + 0.5 < (26 - d) / 26:
                c.px(x, y, "bark")
    hook_leg(c, [(116, 92), (107, 62), (99, 38), (92, 45)], 5.6, ["is1", "bark", "wood", "sand", "co6"])
    g = Cv(112, 96)  # the lantern that went out is lit again
    g.ring(lx, 48, 4.4, "rust", 1.6)
    g.rect(lx - 7, 52, 14, 3, "rust")
    g.rect(lx - 7, 52, 14, 1, "orange")
    g.rect(lx - 9, 55, 18, 19, "bark")
    g.rect(lx - 7, 56, 14, 17, "orange")
    g.blob(lx, 65, 6.6, 8.4, ["orange", "gold", "lemon", "white"], bias=0.16)
    g.rect(lx - 2, 56, 1, 17, "bark")
    g.rect(lx + 3, 56, 1, 17, "bark")
    g.rect(lx - 10, 74, 20, 4, "rust")
    g.rect(lx - 10, 74, 20, 1, "orange")
    for x, y in ((lx - 8, 60), (lx + 8, 68), (lx - 4, 76), (lx + 5, 53)):
        g.px(x, y, "wood")
    c.paste(g.outline("is0"), 0, 0)
    return c


def last_portraits():
    extend("portraits", 112, 7, [portrait_stargazer(), portrait_undertaker()])


# ------------------------------------------------------------------ skills
def headstone(c, x, y, tilt):
    """Three planks off a ship, nailed together by somebody with claws. (x, y) is where it stands."""
    P = lambda u, v: (x + u * math.cos(tilt) - v * math.sin(tilt), y + u * math.sin(tilt) + v * math.cos(tilt))
    g = Cv(c.w, c.h)
    for u, top, col, lit in ((-4.2, -10.5, "wood", "sand"), (0, -13, "sand", "bone"), (4.2, -9.4, "wood", "sand")):
        g.poly([P(u - 2.1, 1), P(u - 2.1, top + 1), P(u + 0.4, top), P(u + 2.1, top + 1.6), P(u + 2.1, 1)], col, lit)
    g.poly([P(-7.4, -7.4), P(7.4, -8.4), P(7.4, -5.4), P(-7.4, -4.4)], "bark", "wood")
    for u in (-5, 0, 5):
        g.px(*P(u, -6.4), "silver")
    c.paste(g.outline("black"), 0, 0)


def grave():
    fr = []
    rng = random.Random(14)
    cx, cy, rx, ry = 24, 21, 18.5, 8.6  # the hole; the same in every frame

    def edge(t):
        return 1 + 0.05 * math.sin(t * 3 + 1) + 0.03 * math.sin(t * 7)

    def heap(c, x, y, r, h, seed=3):
        g = Cv(48, 32)
        q = random.Random(seed)
        for k in range(9):
            g.blob(x + q.uniform(-r, r), y - q.uniform(0, h), q.uniform(2.4, 4), q.uniform(1.6, 2.6), ["mf1", "mf3", "mf4", "mf5", "bo2"])
        c.paste(g.outline("mf0"), 0, 0)

    for i in range(4):
        c = Cv(48, 32)
        if i == 2:
            headstone(c, 25, 14, -0.20)
        elif i == 3:
            headstone(c, 26, 16, 0.24)
        if i == 0:  # paced out, with four claw marks across it
            for k in range(72):
                t = k / 72 * TAU
                if k % 6 < 4:
                    x, y = cx + math.cos(t) * rx * edge(t), cy + math.sin(t) * ry * edge(t)
                    c.px(x, y, "bo3" if k % 6 < 3 else "bo2")
                    c.px(x, y + 1, "mf0")
            for k in range(4):
                for j in range(9):
                    x, y = 15 + k * 5 + j * 0.7, 17 + j
                    if j < 8 - k % 2:
                        c.px(x, y, "mf0")
                        c.px(x + 1, y, "mf5")
        elif i in (1, 2):
            deep = i == 2
            for y in range(32):
                for x in range(48):
                    u, v = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                    d = math.hypot(u, v) / edge(math.atan2(v, u))
                    if d > 1.0:
                        continue
                    if d > (0.87 if deep else 0.89):
                        c.px(x, y, "bo4" if v > 0.35 and d < 0.96 else "bo3" if v > -0.2 else "bo2")
                        continue
                    wall = (y + .5 - (cy - ry * math.sqrt(max(0, 1 - u * u)) * 0.88)) / (7.0 if deep else 3.4)
                    e = dither(x, y) * 0.24
                    if wall + e < 1:  # the far side, cut straight down through the silt
                        c.px(x, y, "mf5" if wall + e < 0.22 else "mf4" if wall + e < 0.5 else "mf3" if wall + e < 0.8 else "mf1")
                        if deep and x in (13, 31) and wall < 0.7:
                            c.px(x, y, "bo2")
                    else:
                        c.px(x, y, "black" if deep else "mf0" if dither(x, y) < 0.2 else "mf1")
            heap(c, 41, 27, 4.5, 3.5) if deep else heap(c, 38, 25, 5.5, 3.0)
        else:  # somebody is in it
            m = Cv(48, 32)
            m.blob(cx, cy + 1, rx, ry - 0.6, ["mf0", "mf1", "mf3", "mf4", "mf5", "bo2"], bias=0.02)
            for k in range(26):
                t, q = rng.uniform(0, TAU), math.sqrt(rng.random()) * 0.85
                m.rect(cx + math.cos(t) * rx * q, cy + 1 + math.sin(t) * ry * q, 2, 1, rng.choice(("mf5", "mf1", "mf3")))
            c.paste(m.outline("mf0"), 0, 0)
            for x, y in ((12, 24), (30, 26), (35, 21)):
                c.px(x, y, "bo3")
        fr.append(c)
    save("grave", fr)


def wave_front():
    """A wall of water coming down the screen. Everything repeats every 32 px sideways."""
    fr = []
    W = 32
    for i in range(4):
        c = Cv(32, 48)
        ph = i / 4 * TAU
        w = lambda x, n, p: math.sin(x / W * TAU * n + p)
        for x in range(32):
            crest = 13 + 1.7 * w(x, 1, 0.6) + 1.3 * w(x, 2, ph) + 0.8 * w(x, 5, -ph)
            foot = 43 + 1.6 * w(x, 1, 2.0) + 1.3 * w(x, 3, ph + 1)
            for y in range(48):
                e = dither(x, y)
                if y < crest - 4:  # the long back of it, thinning out
                    t = (crest - 4 - y) / 10
                    if e + 0.5 > t * 1.1 and y >= 0:
                        alpha(c, x, y, "teal" if t < 0.45 else "blue", int(190 * (1 - min(1, t) * 0.75)))
                elif y < crest + 2.5 + 1.4 * w(x, 4, ph * 2):  # foam along the top
                    t = y - crest
                    c.px(x, y, "white" if t > -2.6 + e * 2 else "mint")
                elif y < foot - 3:  # the face: steep, dark under the lip, lit lower down
                    t = (y - crest) / (foot - crest)
                    col = 0.95 if t < 0.24 else 0.95 - (t - 0.24) * 0.95
                    rib = w(x + (y - crest) * 0.22, 4, 0.7) * 0.10 + w(x - (y - crest) * 0.15, 7, 2.1) * 0.06
                    v = 1 - col + rib + e * 0.16
                    k = ("deep", "navy", "teal", "sea", "sea", "foam")[max(0, min(5, int(v * 6.6)))]
                    c.px(x, y, k)
                    fall = (y * 0.5 + w(x, 3, 0) * 4 - i * 4) % 16  # threads of foam sliding down it
                    if fall < 1 and w(x, 6, y * 0.12) > 0.25:
                        c.px(x, y, "foam" if t < 0.5 else "mint")
                elif y < foot:
                    c.px(x, y, "white" if y > foot - 2 - e else "mint")
                elif y < foot + 2.6:  # and the wet shadow it pushes ahead
                    alpha(c, x, y, "black", 150 if y < foot + 1.4 else 80)
            n = (x * 7 + 3) % 32  # spray thrown off the lip
            if n < 6:
                c.px(x, crest - 6 - (n * 5 + i * 2) % 5, "white" if n % 2 else "mint")
        fr.append(c)
    save("wave_front", fr)


def ink_pool():
    ink = ["black", "sv0", "sv1", "sv2", "sv3"]
    fr = []
    cx, cy = 40, 33

    def edge(t):
        return 1 + 0.075 * math.sin(t * 3 + 0.8) + 0.05 * math.sin(t * 5 + 2) + 0.03 * math.sin(t * 9)

    for i in range(5):
        c = Cv(80, 56)
        rx, ry = ((15, 8), (25, 13.5), (34, 18.6), (34, 18.6), (34, 18.6))[i]
        for y in range(56):
            for x in range(80):
                u, v = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                d = math.hypot(u, v) / edge(math.atan2(v, u))
                if i == 4:  # dragged through from left to right: a clean lane, what is left curls away
                    lane = (y + .5 - (cy - 1 + 5 * math.sin((x - 8) * 0.045))) / (6.4 + 1.2 * math.sin(x * 0.4))
                    if abs(lane) < 1 or d > 0.96 - 0.16 * math.sin(math.atan2(v, u) * 6):
                        continue
                if d < 1:
                    c.px(x, y, "sv0")
        inside = depth_inside(c, 9)
        for y in range(56):
            for x in range(80):
                if not c.p[x, y][3]:
                    continue
                k = inside(x, y)
                u, v = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                if k == 1:
                    c.px(x, y, "lilac" if v > -0.55 or i == 4 else "pink")
                elif k == 2:
                    c.px(x, y, "violet")
                else:  # glossy: slow bands of light lying on it
                    g = math.sin(u * 3.0 + v * 5.4 + math.sin(u * 4) * 0.7) + dither(x, y) * 0.5
                    c.px(x, y, "sv2" if g > 0.94 else "sv1" if g > 0.35 or k == 3 else "black" if g < -0.55 else "sv0")
        if i < 4:
            for x0, y0, l in ((cx - rx * 0.52, cy - ry * 0.52, rx * 0.42), (cx + rx * 0.22, cy + ry * 0.50, rx * 0.26)):
                for k in range(int(l)):  # wet highlights
                    q = math.sin(k / l * math.pi)
                    c.px(x0 + k, y0 - q * 1.6, "lilac" if q > 0.55 else "violet")
                    if q > 0.8:
                        c.px(x0 + k, y0 - q * 1.6 + 1, "violet")
        else:
            for x, y, r in ((17, 40, 1.6), (30, 32, 1.3), (47, 34, 1.5), (62, 27, 1.2)):  # drops left in the lane
                c.blob(x, y, r + 0.6, r * 0.7 + 0.4, ["sv1", "sv2", "violet"])
                c.px(x, y - 1, "lilac")
        if i == 3:  # small hands, feeling about for an ankle
            for n, (x, y, h) in enumerate(((17, 32, 13), (29, 27, 19), (41, 35, 21), (53, 28, 18), (64, 34, 13))):
                s = -1 if n % 2 else 1
                g = Cv(80, 56)
                g.tube([(x, y + 1), (x + s * 1.6, y - h * 0.45), (x - s * 0.6, y - h * 0.72)], lambda u: 2.5 - u * 0.9, ink, bias=0.10)
                X, Y = x - s * 0.6, y - h * 0.74
                g.blob(X, Y, 1.9, 1.6, ink, bias=0.12)
                for q in range(3):  # three long fingers, spread wide
                    t = -math.pi / 2 + (q - 1) * 0.82 + s * 0.12
                    L = 7.6 if q == 1 else 6.8
                    g.tube([(X, Y), (X + math.cos(t) * L * 0.7, Y + math.sin(t) * L * 0.7), (X + math.cos(t) * L + s * 1.2, Y + math.sin(t) * L + 0.6)], lambda u: 0.95 - u * 0.4, ink, bias=0.14)
                g.outline("lilac")
                c.paste(g, 0, 0)
                for k in range(-4, 5):  # where it breaks the surface
                    c.px(x + k, y + 2 - (abs(k) > 2), "lilac")
        fr.append(c)
    save("ink_pool", fr)


SHEETS = [starfish_arm, starfish_core, snare, midnight_tiles, midnight_plants, midnight_foreground,
          barreleye_sheet, barreleye_eyes, barreleye_dome, isopod_sheet, isopod_ball_sheet, pillbug, isopod_plate,
          grave, wave_front, ink_pool]
SHARED = [dazzled, seventh_portrait, watched, last_portraits]  # run after make_bosses.py, which writes these sheets first

if __name__ == "__main__":
    import sys
    for f in SHEETS + SHARED:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
