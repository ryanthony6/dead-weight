"""The Sleeper and its drowned city.

Everything big is sculpted: shapes are added to a height field, lit from the upper left and from the
creature's own eyes, then cut down to the palette with ordered dithering."""
import math
import os
import random
import numpy as np
from PIL import Image
from pix import Cv, RAMP, RGB, curve, strip
from make_world import OUT, TAU, Tile, alpha, save, specks
from make_extra import BAYER, depth_inside, dither, whale_body, whale_fin

TONES = {
    # skin awake, skin asleep, shadow, stone, shell, glow
    "sk0": "060a12", "sk1": "0b161e", "sk2": "10262c", "sk3": "173b3d", "sk4": "21534b", "sk5": "34705a", "sk6": "58946e", "sk7": "94c48a",
    "sl0": "070a12", "sl1": "0c131c", "sl2": "13202a", "sl3": "1c3038", "sl4": "284249", "sl5": "3b5a5c", "sl6": "597a74", "sl7": "86a294",
    "sv0": "120d20", "sv1": "22173a", "sv2": "3a2757", "sv3": "5c3f7e",
    "st0": "090e13", "st1": "131b20", "st2": "1f2b2e", "st3": "30403c", "st4": "4a5d50", "st5": "748668",
    "cf0": "0f191e", "cf1": "18262b", "cfa": "1c2c30", "cf2": "1f3033", "cf3": "293d3d", "cf4": "395350",
    "cw0": "070c10", "cw1": "0f181c", "cw2": "1b2a2c", "cw3": "2c423f", "cw4": "47645a", "cg0": "243a22", "cg1": "44602c",
}
for _i in range(8):  # hands belong to the sleeping head and the waking one, so their skin sits between the two
    _a, _b = TONES["sk%d" % _i], TONES["sl%d" % _i]
    TONES["sh%d" % _i] = "".join("%02x" % round(int(_a[j:j + 2], 16) * 0.48 + int(_b[j:j + 2], 16) * 0.52) for j in (0, 2, 4))
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

SKIN = ["sk0", "sk1", "sk2", "sk3", "sk4", "sk5", "sk6", "sk7"]
HAND = ["sh0", "sh1", "sh2", "sh3", "sh4", "sh4", "sh5", "sh6", "sh7"]
SLEEP = ["sl0", "sl1", "sl2", "sl3", "sl4", "sl5", "sl6", "sl7"]
DIM_SKIN = ["sk0", "sk1", "sk1", "sk2", "sk3", "sk4", "sk5", "sk6"]
SHADE = ["sv0", "sv1", "sv2", "sv3"]
STONE = ["st0", "st1", "st2", "st3", "st4", "st5"]
SHELL = ["st1", "st3", "st4", "st5", "bone"]
CLAW = ["dusk", "bark", "sand", "bone", "cream", "white"]
LIME = ["cg0", "cg1", "leaf", "lime", "lemon"]
WEB = ["sv0", "sv1", "sv2", "sv3", "violet"]
MEMBRANE = ["sv0", "sv1", "sv1", "sv2", "sv2", "sv3"]


# ------------------------------------------------------------------ sculpting
def blur(a, r):
    k = np.exp(-(np.arange(-3 * r, 3 * r + 1) / r) ** 2 / 2)
    k /= k.sum()
    p = 3 * r
    a = np.pad(a, p, mode="edge")
    a = np.apply_along_axis(lambda m: np.convolve(m, k, "valid"), 0, a)
    return np.apply_along_axis(lambda m: np.convolve(m, k, "valid"), 1, a)


def smooth_max(a, b, k):
    if a is None:
        return b
    if k <= 0:
        return np.maximum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return a * (1 - h) + b * h + k * h * (1 - h)


class Sculpt:
    """Model units are sprite pixels at scale 1. Positive z comes toward the viewer."""

    def __init__(self, w, h, scale=1.0, ox=0.0, oy=0.0):
        self.w, self.h, self.s, self.ox, self.oy = w, h, scale, ox, oy
        yy, xx = np.mgrid[0:h, 0:w]
        self.X, self.Y = (xx + 0.5 - ox) / scale, (yy + 0.5 - oy) / scale
        self.z = np.full((h, w), -999.0)
        self.part = np.zeros((h, w), int)
        self.ramps = [None]
        self.paints = []
        self.lights = []
        self.shades = []  # (x, y, rx, ry, how dark) pools of shadow
        self.spot = None  # (x, y, rx, ry, how much is lost at the rim)
        self.bay = np.array(BAYER)[yy % 4, xx % 4] / 16 - 0.47

    # shapes return fields; commit() puts one into the scene
    def ell(self, cx, cy, rx, ry, rz, cz=0.0, rot=0.0):
        dx, dy = self.X - cx, self.Y - cy
        ca, sa = math.cos(rot), math.sin(rot)
        q = ((dx * ca + dy * sa) / rx) ** 2 + ((-dx * sa + dy * ca) / ry) ** 2
        return np.where(q < 1, cz + rz * np.sqrt(np.maximum(0, 1 - q)), cz - (rz * 0.9 + abs(cz) * 7) * (q - 1))

    def dist(self, pts, per=8):
        """Distance to a curve, and how far along it the nearest point is."""
        path = np.array(curve(pts, per))
        best, at = np.full(self.X.shape, 1e9), np.zeros(self.X.shape)
        for i, (x, y) in enumerate(path):
            d = (self.X - x) ** 2 + (self.Y - y) ** 2
            m = d < best
            best[m], at[m] = d[m], i / (len(path) - 1)
        return np.sqrt(best), at

    def bump(self, f, pts, depth, width, taper=False):
        """Raises (or cuts, with a negative depth) a line in a field."""
        d, u = self.dist(pts)
        k = depth * np.exp(-(d / width) ** 2)
        return f + (k * (1 - u * 0.8) if taper else k)

    def height(self, x, y):
        X, Y = int(x * self.s + self.ox), int(y * self.s + self.oy)
        return self.z[Y, X] if 0 <= X < self.w and 0 <= Y < self.h else -999.0

    def commit(self, f, ramp, cut=0.0, mask=None):
        self.ramps.append(ramp)
        pid = len(self.ramps) - 1
        m = (f > cut) & (f > self.z)
        if mask is not None:
            m &= mask
        self.z[m], self.part[m] = f[m], pid
        return pid

    def tube(self, pts, rad, ramp, cz=0.0, suckers=0, per=9, cup=("cg1", "lime", "cream")):
        """A tendril. suckers is the side (-1 or 1) they sit on, 0 for none."""
        long = sum(math.hypot(q[0] - p[0], q[1] - p[1]) for p, q in zip(pts, pts[1:])) * self.s
        path = np.array(curve(pts, max(per, int(long / max(1, len(pts) - 1)))))
        n = len(path) - 1
        best, at = np.full(self.X.shape, 9.0), np.zeros(self.X.shape, int)
        rs = [max(0.3, rad(i / n)) for i in range(n + 1)]
        zs = [cz(i / n) if callable(cz) else cz for i in range(n + 1)]
        for i, (x, y) in enumerate(path):
            d = np.sqrt((self.X - x) ** 2 + (self.Y - y) ** 2) / rs[i]
            m = d < best
            best[m], at[m] = d[m], i
        R, Z = np.array(rs)[at], np.array(zs)[at]
        f = np.where(best < 1, Z + R * np.sqrt(np.maximum(0, 1 - best ** 2)), -999)
        pid = self.commit(f, ramp, cut=-900)
        if suckers:
            i = 2.0
            while i < n - 1:
                a, b = path[int(i) - 1], path[int(i) + 1]
                l = math.hypot(*(b - a)) or 1
                r = rs[int(i)]
                nx, ny = -(b[1] - a[1]) / l * suckers, (b[0] - a[0]) / l * suckers
                self.paints.append((pid, path[int(i)][0] + nx * r * 0.42, path[int(i)][1] + ny * r * 0.42, r * 0.44, cup))
                step = l / 2
                i += max(1, r * 1.05 / max(step, 0.02))
        return pid

    def polygon(self, pts):
        inside = np.zeros(self.X.shape, bool)
        j = len(pts) - 1
        for i in range(len(pts)):
            (xi, yi), (xj, yj) = pts[i], pts[j]
            if yi != yj:
                inside ^= ((yi > self.Y) != (yj > self.Y)) & (self.X < (xj - xi) * (self.Y - yi) / (yj - yi) + xi)
            j = i
        return inside

    def plate(self, pts, z, tx, ty, ramp):
        """A flat tilted slab: one even tone, hard edges."""
        cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
        return self.commit(z + (self.X - cx) * tx + (self.Y - cy) * ty, ramp, cut=-900, mask=self.polygon(pts))

    def render(self, key=(-0.46, -0.74, 0.5), gain=1.0, base=0.0, amp=0.62, violet=0.5, sink=0.0, edge=5.0, cavity=0.035):
        z, S = self.z, self.s
        solid = z > -900
        big = edge

        def slope(axis):
            f, b = np.zeros_like(z), np.zeros_like(z)
            sl = [slice(None)] * 2
            sh = [slice(None)] * 2
            sl[axis], sh[axis] = slice(0, -1), slice(1, None)
            d = z[tuple(sh)] - z[tuple(sl)]
            f[tuple(sl)], b[tuple(sh)] = d, d
            bad_f, bad_b = np.abs(f) > big, np.abs(b) > big
            both = np.where(bad_f & bad_b, 0, np.where(bad_f, b, np.where(bad_b, f, (f + b) / 2)))
            return both * S

        gx, gy = slope(1), slope(0)
        n = np.sqrt(gx ** 2 + gy ** 2 + 1)
        nx, ny, nz = -gx / n, -gy / n, 1 / n
        kl = math.sqrt(sum(c * c for c in key))
        lam = (nx * key[0] + ny * key[1] + nz * key[2]) / kl
        flat = np.where(solid, z, np.where(solid, z, 0).sum() / max(1, solid.sum()))
        hollow = blur(np.clip(flat, -20, 90), max(2, int(4 * S))) - flat
        v = np.clip(lam * 0.5 + 0.5, 0, 1) ** 1.35 * gain + base - np.clip(hollow, -5, 9) * cavity
        v -= sink * np.clip((np.arange(self.h)[:, None] + 0.5) / self.h, 0, 1) ** 2
        for sx, sy, rx, ry, k in self.shades:
            v *= 1 - k * np.exp(-(((self.X - sx) / rx) ** 2 + ((self.Y - sy) / ry) ** 2) ** 1.5)
        if self.spot:
            sx, sy, rx, ry, k = self.spot
            v *= 1 - k * np.clip(np.sqrt(((self.X - sx) / rx) ** 2 + ((self.Y - sy) / ry) ** 2) - 0.35, 0, 1)
        glow = np.zeros_like(z)
        for lx, ly, lz, reach, power in self.lights:
            dx, dy, dz = lx - self.X, ly - self.Y, lz - z
            d = np.sqrt(dx ** 2 + dy ** 2 + dz ** 2) + 1e-3
            facing = np.clip((nx * dx + ny * dy + nz * dz) / d, 0, 1) * 0.8 + 0.2
            glow += power * facing / (1 + (d / reach) ** 2.4)
        c = Cv(self.w, self.h)
        nbr = np.full_like(z, -999)  # tallest neighbour, for contour lines
        pn = np.zeros_like(self.part)
        for ax, st in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r, q = np.roll(z, st, ax), np.roll(self.part, st, ax)
            m = r > nbr
            nbr[m], pn[m] = r[m], q[m]
        line = solid & (nbr - z > 2.2) & (pn != self.part)
        for y, x in zip(*np.nonzero(solid)):
            ramp = self.ramps[self.part[y, x]]
            b = self.bay[y, x]
            if line[y, x]:
                c.p[int(x), int(y)] = RGB[ramp[0]]
                continue
            t = v[y, x]
            i = int(max(0, min(len(ramp) - 1, math.floor(t * len(ramp) + b * amp))))
            col = ramp[i]
            if ramp in (SKIN, SLEEP, HAND) and nx[y, x] > 0.34 + b * 0.3 and i < 4 and violet:
                col = SHADE[min(3, i)]
            g = glow[y, x]
            if g + b * 0.22 > 0.34:
                col = LIME[max(0, min(4, int((g * 0.9 + t * 0.55) * 3.6 + b * 0.5)))]
            c.p[int(x), int(y)] = RGB[col]
        for pid, px, py, r, cup in self.paints:
            X, Y = px * S + self.ox, py * S + self.oy
            q = max(0.8, r * S)
            for y in range(int(Y - q) - 1, int(Y + q) + 2):
                for x in range(int(X - q) - 1, int(X + q) + 2):
                    if 0 <= x < self.w and 0 <= y < self.h and self.part[y, x] == pid and not line[y, x]:
                        d = math.hypot(x + 0.5 - X, y + 0.5 - Y) / q
                        if d <= 1:
                            k = 0 if d < 0.45 and q > 1.3 else 2 if (x + 0.5 - X) + (y + 0.5 - Y) < -q * 0.3 else 1
                            c.px(x, y, cup[k])
        self.v = v
        return c

    def at(self, x, y):
        return x * self.s + self.ox, y * self.s + self.oy


# ------------------------------------------------------------------ the head
DIM_CUP = ("sl1", "sl4", "sl5")
LIT_CUP = ("sv1", "sk5", "sk7")


EYES = [(71, 71.5, 12.6, 7.6, 0.30), (121, 71.5, 12.6, 7.6, -0.30)]
SMALL = [(54, 50, 3.8), (62, 41, 3.0), (72, 35, 2.4), (138, 50, 3.8), (130, 41, 3.0), (121, 34, 2.4)]


def branch(rng, x, y, ang, n, out, step=5.0, wander=0.42):
    """A vein that wanders, forks and thins out."""
    pts = [(x, y)]
    for i in range(n):
        ang += rng.uniform(-wander, wander)
        x, y = x + math.cos(ang) * step, y + math.sin(ang) * step
        pts.append((x, y))
        if i in (1, 4) and n > 3:
            branch(rng, x, y, ang + rng.choice((-1, 1)) * rng.uniform(0.6, 1.0), n - i - 2, out, step * 0.85, wander)
    if len(pts) > 2:
        out.append(pts)


def head(state, scale=1.0, w=192, h=136, ox=0.0, oy=0.0, beard=True):
    """state: asleep, half, awake, roar, stun."""
    a = Sculpt(w, h, scale, ox, oy)
    rng = random.Random(77)
    skin = SLEEP if state in ("asleep", "half") else SKIN
    cup = DIM_CUP if skin is SLEEP else LIT_CUP

    # skull: a swollen, lopsided mantle over a narrow face
    f = a.ell(97, 36, 71, 33, 52)
    f = smooth_max(f, a.ell(56, 36, 34, 27, 46), 14)
    f = smooth_max(f, a.ell(139, 34, 37, 28, 47), 14)
    f = smooth_max(f, a.ell(101, 17, 38, 14, 40), 12)
    f = smooth_max(f, a.ell(96, 66, 47, 28, 50, 2), 16)
    for s in (-1, 1):  # cheeks, and gill folds behind them
        f = smooth_max(f, a.ell(96 + s * 32, 82, 17, 11, 16, 25), 9)
        for k in range(3):
            x = 96 + s * (43 + k * 4.4)
            f = a.bump(f, [(x - s * 2, 66 + k * 2), (x + s * 2, 76 + k), (x - s * 3, 88 - k * 2)], -5.5, 1.5)
    f = smooth_max(f, a.ell(74, 24, 17, 12, 16, 36, 0.5), 10)  # lobes of the brain pushing through
    f = smooth_max(f, a.ell(117, 21, 19, 12, 16, 37, -0.4), 10)
    f = smooth_max(f, a.ell(95, 38, 13, 15, 13, 44), 9)
    veins = []
    for x, y, ang, n in ((90, 50, -1.9, 8), (103, 50, -1.2, 8), (60, 56, -2.3, 6), (132, 56, -0.9, 6), (80, 54, -2.4, 7), (114, 54, -0.7, 7)):
        branch(rng, x, y, ang, n, veins)
    for p in veins:
        f = a.bump(f, p, 2.2, 1.5, True)
    for k in range(4):  # folds pressed down over the brow
        y = 55 - k * 4.6
        f = a.bump(f, [(63 + k * 3, y - 9), (80, y - 4), (96, y + 4 - k), (112, y - 4), (129 - k * 3, y - 9)], -3.0 + k * 0.5, 1.5)
    for _ in range(40):  # warts
        x, y = rng.uniform(34, 160), rng.uniform(8, 56)
        r = rng.uniform(1.0, 2.6)
        d2 = ((a.X - x) ** 2 + (a.Y - y) ** 2) / r ** 2
        f = f + np.where(d2 < 1, 1.3 * np.sqrt(np.maximum(0, 1 - d2)), 0)
    # sockets cut deep, then the brow hanging over them
    for s in (-1, 1):
        d2 = ((a.X - (96 + s * 25)) / 18) ** 2 + ((a.Y - 72) / 12) ** 2
        f = f - 20 * np.exp(-d2 ** 1.7)
    lift = {"asleep": 0, "half": -0.5, "awake": -1, "roar": -3, "stun": 1}[state]
    for s in (-1, 1):
        d, u = a.dist([(96 + s * 45, 53 + lift), (96 + s * 34, 55 + lift), (96 + s * 19, 61 + lift * 0.7), (96 + s * 5, 71)])
        r = 4.2 + 4.6 * np.sin(np.clip(u * 1.15, 0, 1) * math.pi * 0.72 + 0.35)
        q = d / r / 1.7
        f = smooth_max(f, 42 + u * 9 + np.where(q < 1, np.sqrt(np.maximum(0, 1 - q ** 2)) * r * 1.25, -70 * (q - 1)), 7)
        f = a.bump(f, [(96 + s * 40, 50 + lift), (96 + s * 27, 54 + lift), (96 + s * 12, 62 + lift * 0.5)], -3.2, 1.3)
        f = a.bump(f, [(96 + s * 36, 84), (96 + s * 26, 86), (96 + s * 12, 81)], -3.0, 1.3)  # bag under the eye
    d, u = a.dist([(96, 56), (96, 70), (96, 84)])
    f = smooth_max(f, np.where(d < 8, 51 + np.sqrt(np.maximum(0, 1 - (d / 8) ** 2)) * 7, -99), 6)
    for s in (-1, 1):
        f = a.bump(f, [(96 + s * 2.4, 76), (96 + s * 4.6, 83)], -7, 1.2)
    # collars of flesh healed around the stones
    for x, y, r in ((37, 35, 11), (65, 14, 9), (130, 13, 9), (161, 40, 11)):
        f = smooth_max(f, a.ell(x, y, r, r * 0.62, 11, 22), 6)
    a.commit(f, skin)

    # broken monoliths grown into the skull: a crown nobody made
    for face, side in (([(26, 37), (22, 10), (32, 4), (41, 35)], [(32, 4), (39, 9), (47, 35), (41, 35)]),
                       ([(57, 15), (58, 2), (66, 0), (68, 13)], [(66, 0), (72, 5), (74, 13), (68, 13)]),
                       ([(121, 13), (124, 1), (132, -1), (133, 13)], [(132, -1), (138, 4), (138, 14), (133, 13)]),
                       ([(151, 40), (160, 8), (168, 11), (164, 41)], [(168, 11), (174, 19), (171, 41), (164, 41)])):
        base = max(q[1] for q in face)
        for pts, lean, top in ((face, -0.35, 60), (side, 0.9, 58)):
            cx = sum(q[0] for q in pts) / 4
            plane = top + (a.X - cx) * lean - np.maximum(0, a.Y - base + 7) * 3.0
            a.commit(plane, STONE, cut=-900, mask=a.polygon(pts))
    for cx, cy, n in ((147, 57, 7), (42, 56, 6), (104, 9, 4), (88, 30, 3), (130, 80, 4), (60, 82, 3), (118, 34, 3)):  # barnacles
        for k in range(n):
            x, y = cx + rng.uniform(-7, 7), cy + rng.uniform(-4.4, 4.4)
            r = rng.uniform(1.3, 2.2)
            pid = a.commit(a.ell(x, y, r, r * 0.9, 2.4, a.height(x, y) + 0.4), SHELL, cut=1)
            a.paints.append((pid, x + 0.2, y - 0.3, r * 0.45, ("ink", "ink", "ink")))

    if state == "roar":
        beak(a)
    if beard:
        tendrils(a, state, skin, cup, random.Random(31))

    power = {"asleep": 0, "half": 0.5, "awake": 0.8, "roar": 1.0, "stun": 0.2}[state]
    if power:
        for x, y, *_ in EYES:
            a.lights.append((x, y + 1, 60, 10, power))
        if state in ("awake", "roar"):
            a.lights += [(x, y, 64, 2.4, 0.55) for x, y, r in SMALL]
    for x, y, *_ in EYES:
        a.shades.append((x, y - 1, 17, 11, 0.62 if state != "asleep" else 0.3))
    a.spot = (92, 58, 92, 86, 0.75 if state != "asleep" else 0.6)
    for x, y, r in SMALL:  # they only look like wrinkles until it wakes
        d2 = ((a.X - x) / (r + 1.8)) ** 2 + ((a.Y - y) / (r + 0.8)) ** 2
        a.z += np.where((d2 < 1) & (a.z > 0), 2.6 * np.sqrt(np.maximum(0, 1 - d2)), 0)
    c = a.render(gain={"asleep": 1.0, "half": 1.0, "awake": 1.03, "roar": 1.08, "stun": 0.97}[state], base=-0.03)

    if state in ("awake", "roar"):  # veins light up once it is awake
        for p in veins:
            n = int(12 * scale)
            path = curve(p, n)
            for i, (x, y) in enumerate(path):
                X, Y = a.at(x, y)
                if 0 <= X < w and 0 <= Y < h and a.part[int(Y), int(X)] == 1 and dither(X, Y) + 0.5 > i / len(path) * 0.8:
                    c.px(X, Y, "sv3" if (i // 4) % 4 else "violet")
    eye_paint(c, a, EYES, SMALL, state)
    stone_marks(c, a, state)
    return c, a


def beak(a):
    a.commit(a.ell(96, 108, 30, 25, 20, 40), ["black", "ink", "sv0", "sv1"])
    for r, n, z in ((25, 19, 64), (17.5, 14, 63), (11.5, 10, 62)):  # rings of teeth going down
        for k in range(n):
            t = k / n * TAU + r
            p = [(96 + math.cos(t) * q, 109 + math.sin(t) * q * 0.86) for q in (r, r - 5.6)]
            a.tube(p, lambda u, q=r: (0.9 + q * 0.05) * (1 - u * 0.8), CLAW, z, per=5)
    horn = ["black", "ink", "dusk", "bark", "bark", "wood", "sand", "bone"]
    for root, tip, wide in ((86, 107, 19.0), (131, 117, 13.0)):  # two hooked plates, agape
        t = np.clip((a.Y - root) / (tip - root), 0, 1)
        w = wide * (1 - t) ** 0.62 + 0.01
        d = (a.X - 96 - 1.8 * t ** 2) / w
        side = (a.Y > root - 4) if tip > root else (a.Y < root + 4)
        body = 64 + 15 * (1 - np.abs(d) ** 1.5) + t * 9
        a.commit(np.where((np.abs(d) < 1) & (t < 0.99) & side, body, -999), horn, cut=-900)
    a.shades.append((96, 112, 21, 15, 0.4))
    a.lights.append((96, 112, 66, 8, 0.8))


def tendrils(a, state, skin, cup, rng):
    """Three layers, uneven on purpose: a few trunks, many ropes, thin ones tangled between."""
    calm = state in ("asleep", "half")
    layers = [(9, 5.4, 46, 0.96, 40), (8, 7.0, 56, 0.86, 52), (7, 8.6, 66, 0.72, 62)]
    for li, (n, r0, L0, span, z0) in enumerate(layers):
        order = sorted(range(n), key=lambda k: -abs(k / (n - 1) * 2 - 1))
        for k in order:
            t = (k / (n - 1) * 2 - 1) * span + rng.uniform(-0.05, 0.05)
            if state == "roar":  # torn open around the beak
                if li == 2 and abs(t) < 0.5:
                    t = math.copysign(0.52 + rng.uniform(0, 0.12), t or rng.choice((-1, 1)))
                elif abs(t) < 0.42:
                    t = math.copysign(0.5 + li * 0.04, t or 1)
            sg = 1 if t >= 0 else -1
            j, q = rng.uniform(-1, 1), rng.uniform(-1, 1)
            x0, y0 = 96 + t * 40, 84 - abs(t) * 5 + li * 1.5
            L = (L0 - 6) * (1 - abs(t) * 0.22) + j * 4
            L = min(L, 134 - y0 - 2)
            if calm:
                pts = [(x0, y0), (x0 + t * 7 + q * 2, y0 + L * 0.3), (x0 + t * 11 - q * 4, y0 + L * 0.62), (x0 + t * 9 + q * 3, y0 + L * 0.86), (x0 + t * 6 + q * 7, y0 + L)]
            elif state == "stun":
                pts = [(x0, y0), (x0 + t * 10, y0 + L * 0.3), (x0 + t * 22 + q * 4, y0 + L * 0.68), (x0 + t * 30 + q * 9, y0 + L * 0.94), (x0 + t * 36 + q * 13, y0 + L)]
            else:
                wide = 1.0 if state == "awake" else 1.3
                cu = sg if (k + li) % 3 else -sg
                r = rng.uniform(3.4, 7.5) + li
                ex, ey = x0 + t * 34 * wide + q * 5, y0 + L * 0.84
                pts = [(x0, y0), (x0 + t * 10 * wide - q * 3, y0 + L * 0.32), (x0 + t * 25 * wide + q * 5, y0 + L * 0.62), (ex, ey),
                       (ex + cu * r, ey + r * 0.55), (ex + cu * r * 1.7, ey - r * 0.5), (ex + cu * r * 1.0, ey - r * 1.1)]
            show = (1 if (k + li) % 2 else -1) if li else 0
            a.tube(pts, lambda u, r0=r0 * (1 - abs(t) * 0.2): r0 * (1 - u * 0.78), skin, lambda u, z=z0 - abs(t) * 9: z - u * 5, suckers=show, cup=cup)
    for k in range(8):  # folded lip they grow from
        t = k / 7 * 2 - 1
        if state == "roar" and abs(t) < 0.4:
            continue
        a.commit(a.ell(96 + t * 38, 82 - abs(t) * 5 + (k % 2), 7.6, 4.6, 9, 62 - abs(t) * 6), skin)


def eye_paint(c, a, eyes, small, state):
    S = a.s
    gap = {"asleep": 0.0, "half": 0.36, "awake": 0.86, "roar": 1.0, "stun": 0.7}[state]
    for n, (ex, ey, rx, ry, rot) in enumerate(eyes):
        X, Y = a.at(ex, ey)
        g = gap * (0.45 if state == "stun" and n else 1)
        RX, RY = rx * S, ry * S
        ca, sa = math.cos(rot), math.sin(rot)
        for y in range(int(Y - RX) - 2, int(Y + RX) + 3):
            for x in range(int(X - RX) - 3, int(X + RX) + 4):
                if not (0 <= x < c.w and 0 <= y < c.h):
                    continue
                dx, dy = x + 0.5 - X, y + 0.5 - Y
                u, v = (dx * ca + dy * sa) / RX, (-dx * sa + dy * ca) / RY
                arch = math.sqrt(max(0, 1 - u * u))
                if abs(u) >= 1:
                    continue
                up, dn = -arch * (0.1 + 0.72 * g), arch * (0.1 + 0.62 * g)
                if g == 0:  # sealed lids: a heavy swell and one dark seam
                    seam = 0.34 * arch
                    if abs(v - seam) < 0.62 / RY:
                        c.px(x, y, "sl0")
                    elif 0 < v - seam < 1.8 / RY:
                        c.px(x, y, "sl2")
                    elif -arch * 0.8 < v < seam:
                        t = (seam - v) / (seam + arch * 0.8)
                        c.px(x, y, ("sl2", "sl3", "sl4", "sl5", "sl4", "sl2")[min(5, int(t * 6 + dither(x, y) * 0.7 + 0.2))])
                    continue
                if not up <= v <= dn:
                    if up - 1.5 / RY < v < dn + 1.5 / RY:
                        c.px(x, y, "sk0")
                    continue
                d = math.hypot(u * RX / RY, v) + dither(x, y) * 0.14
                if state == "stun":
                    cols = ("lime", "leaf", "leaf", "cg1", "cg0")
                else:
                    cols = ("lemon", "lemon", "lime", "leaf", "cg1")
                col = cols[max(0, min(4, int(abs(d) * 2.7)))]
                if v < up + 1.7 / RY:
                    col = "cg1"  # shadow of the lid
                look = {"stun": (-0.32 if n else 0.3, -0.1)}.get(state, (0, 0.12))
                pu, pv = (u - look[0]) * RX / S, (v - look[1]) * RY / S
                long = 8.2 if state != "stun" else 2.4
                bar = abs(pu) < long and abs(pv) < 0.35 + 1.75 * (1 - (pu / long) ** 2)
                if bar and state != "half" or state == "half" and abs(pu) < 2.4:
                    col = "ink"
                c.px(x, y, col)
        if state in ("awake", "roar"):
            c.rect(X - 6 * S, Y - 3.2 * S, 2 * S, 1 * S, "white")
    for x, y, r in small:
        X, Y = a.at(x, y)
        q = r * S
        for yy in range(int(Y - q) - 1, int(Y + q) + 2):
            for xx in range(int(X - q) - 1, int(X + q) + 2):
                dx, dy = xx + 0.5 - X, yy + 0.5 - Y
                d = math.hypot(dx, dy * 1.35) / q
                if state in ("awake", "roar"):
                    if d < 1:
                        c.px(xx, yy, "sk0" if d > 0.8 else "ink" if abs(dy) < 0.6 * S and abs(dx) < q * 0.5 else "lemon" if d < 0.5 else "lime")
                elif d < 1 and abs(dy + 0.2 * q - 0.55 * q * (1 - (dx / q) ** 2)) < 0.55 * S:
                    c.px(xx, yy, "sl0" if a.ramps[1] is SLEEP else "sk0")


def stone_marks(c, a, state):
    """Carvings on the crown stones. They light up with the eyes."""
    lit = state in ("awake", "roar")
    for x, y, k in ((26, 12, 0), (30, 20, 1), (60, 5, 2), (126, 4, 1), (160, 14, 0), (158, 23, 2)):
        X, Y = a.at(x, y)
        S = max(1, round(a.s))
        col = "lime" if lit else "st1"
        marks = (((0, 0), (1, 1), (2, 2), (3, 1), (4, 0), (2, 3), (2, 4)), ((0, 2), (1, 1), (2, 0), (3, 1), (4, 2), (2, 2)), ((2, 0), (2, 1), (2, 2), (1, 3), (3, 3), (0, 1), (4, 1)))[k]
        for mx, my in marks:
            c.rect(X + mx * S, Y + my * S, S, S, col)


def sleeper_head():
    fr = []
    for st in ("asleep", "half", "awake", "roar", "stun"):
        c, _ = head(st)
        fr.append(c.outline())
    save("sleeper_head", fr)


# ------------------------------------------------------------------ hands
def claw_hand(fingers, thumb, palm, wrist, scale=1.0, w=80, h=72, ox=0.0, oy=0.0, skin=HAND):
    """Each finger is (base, knuckle, joint, tip, claw point). Webbing is stretched between neighbours."""
    a = Sculpt(w, h, scale, ox, oy)
    every = fingers + [thumb]
    f = a.ell(*palm)
    (wx0, wy0), (wx1, wy1), wr = wrist
    d, u = a.dist([(wx0, wy0), (wx1, wy1)])
    f = smooth_max(f, np.where(d < wr, 8 + np.sqrt(np.maximum(0, 1 - (d / wr) ** 2)) * wr, 8 - 9 * (d / wr - 1) * wr), 7)
    for p in every:  # tendons on the back of the hand
        bx, by = p[0]
        f = a.bump(f, [(wx1, wy1 + 4), ((wx1 + bx) / 2, (wy1 + by) / 2), (bx, by)], 2.6, 2.0)
    for k in range(3):
        f = a.bump(f, [(wx1 - wr, wy1 - 6 + k * 5), (wx1, wy1 - 3 + k * 5), (wx1 + wr, wy1 - 6 + k * 5)], -1.8, 1.0)
    # webbing first, lower than everything
    order = [thumb] + fingers if thumb[0][0] < fingers[0][0][0] else fingers + [thumb]
    for p, q in zip(order, order[1:]):
        A = [p[0], p[1], p[2]]
        B = [q[2], q[1], q[0]]
        (x0, y0), (x1, y1) = A[-1], B[0]
        cx, cy = palm[0], palm[1]
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        dip = [(x0 + (x1 - x0) * t + (cx - mx) * 0.17 * 4 * t * (1 - t), y0 + (y1 - y0) * t + (cy - my) * 0.17 * 4 * t * (1 - t)) for t in (0.2, 0.4, 0.6, 0.8)]
        m = a.polygon([(cx, cy)] + A + dip + B)
        dA, _ = a.dist([p[0], p[1], p[2]])
        dB, _ = a.dist([q[0], q[1], q[2]])
        dd = np.minimum(dA, dB)
        a.commit(7 - 4.5 * (1 - np.exp(-dd / 5)), WEB, cut=-900, mask=m)
    for n, p in enumerate(every):
        base, knuckle, joint, tip, point = p
        r = 6.2 if n < len(fingers) else 5.4
        pid = len(a.ramps)
        z = lambda u: 10 + 6 * math.sin(min(1, u * 1.2) * math.pi) - u * 3
        a.tube([tip, ((tip[0] + point[0]) / 2 + (point[1] - tip[1]) * 0.08, (tip[1] + point[1]) / 2 - (point[0] - tip[0]) * 0.08), point],
               lambda u: 3.3 * (1 - u) ** 0.9 + 0.2, CLAW, 12, per=8)
        a.tube([base, knuckle, joint, tip], lambda u, r=r: r * (1.0 - 0.36 * u + 0.05 * math.cos((u * 3 - 1) * TAU)), skin, z)
        for q, k in ((knuckle, 0.9), (joint, 0.74)):  # knobbly joints
            a.z += np.where(a.part == len(a.ramps) - 1, 1.6 * np.exp(-((a.X - q[0]) ** 2 + (a.Y - q[1]) ** 2) / (r * k * 0.7) ** 2), 0)
    a.commit(f, skin, cut=2)
    return a


def finger(bx, by, ang, l1, l2, l3, claw, bend1=0.0, bend2=0.0, bend3=0.0):
    pts, x, y = [(bx, by)], bx, by
    for l, b in ((l1, 0), (l2, bend1), (l3, bend2), (claw, bend3)):
        ang += b
        x, y = x + math.cos(ang) * l, y + math.sin(ang) * l
        pts.append((x, y))
    return pts


HANDS = {
    # curled over the edge of the chasm, seen from in front of it
    "grip": dict(fingers=[finger(22, 27, 2.35, 9, 10, 9, 10, -0.75, -0.25, 0.1), finger(35, 32, 1.75, 11, 12, 9, 11, -0.2, -0.05, 0.05),
                          finger(48, 32, 1.40, 11, 12, 9, 11, 0.12, 0.05, -0.05), finger(60, 27, 0.95, 10, 10, 9, 10, 0.55, 0.2, -0.05)],
                 thumb=finger(17, 19, 2.9, 7, 7, 6, 8, -0.7, -0.5, 0.1), palm=(41, 21, 25, 15, 17, 4), wrist=((44, -14), (43, 10), 13)),
    # high over the floor, every claw spread
    "raised": dict(fingers=[finger(23, 28, 2.62, 12, 10, 8, 11, 0.32, 0.4, 0.45), finger(34, 34, 2.02, 13, 11, 8, 12, 0.12, 0.3, 0.45),
                            finger(48, 34, 1.24, 13, 11, 8, 12, -0.12, -0.3, -0.45), finger(59, 28, 0.62, 11, 9, 7, 10, -0.3, -0.4, -0.45)],
                   thumb=finger(20, 17, 3.35, 9, 7, 5, 8, -0.4, -0.5, -0.5), palm=(41, 22, 23, 16, 19, 4), wrist=((45, -14), (43, 9), 12)),
    # flat on the floor
    "slam": dict(fingers=[finger(24, 28, 2.55, 12, 11, 7, 9, 0, 0, 0), finger(35, 33, 1.95, 13, 11, 7, 9, 0, 0, 0),
                          finger(48, 33, 1.32, 13, 11, 7, 9, 0, 0, 0), finger(58, 28, 0.66, 11, 9, 5, 8, 0, 0, 0)],
                 thumb=finger(20, 18, 3.3, 8, 6, 4, 7, 0, 0, 0), palm=(41, 23, 25, 16, 13, 3), wrist=((45, -14), (43, 9), 13)),
    # dragged sideways, claws trailing in the stone
    "rake": dict(fingers=[finger(26, 22, 2.98, 10, 9, 6, 9, -0.25, -0.35, -0.3), finger(30, 31, 2.62, 12, 10, 7, 10, -0.2, -0.3, -0.3),
                          finger(38, 38, 2.3, 13, 10, 7, 10, -0.12, -0.25, -0.3), finger(48, 40, 1.95, 13, 9, 7, 9, -0.05, -0.2, -0.3)],
                 thumb=finger(58, 33, 1.15, 9, 7, 5, 8, 0.4, 0.5, 0.4), palm=(43, 25, 22, 18, 18, 4), wrist=((62, -14), (50, 11), 13)),
    # buried to the last joint
    "stuck": dict(fingers=[finger(23, 27, 2.45, 10, 9, 6, 1, -0.4, -0.3, 0), finger(35, 32, 1.88, 11, 10, 6, 1, -0.1, -0.1, 0),
                           finger(48, 32, 1.34, 11, 10, 6, 1, 0.1, 0.1, 0), finger(59, 27, 0.78, 10, 8, 6, 1, 0.4, 0.3, 0)],
                  thumb=finger(19, 18, 3.05, 7, 6, 4, 1, -0.4, -0.4, 0), palm=(41, 21, 24, 16, 20, 5), wrist=((46, -14), (43, 9), 13)),
}


def fit(pose, w=80, h=72, scale=0.86):
    """Keeps every claw inside the frame."""
    pts = [q for p in HANDS[pose]["fingers"] + [HANDS[pose]["thumb"]] for q in p]
    x0, x1, y1 = min(q[0] for q in pts), max(q[0] for q in pts), max(q[1] for q in pts)
    s = min(scale, (w - 9) / (x1 - x0), (h - 4) / y1)
    return s, w / 2 - s * (x0 + x1) / 2


def hand(pose, big=1.0, **kw):
    s, ox = fit(pose)
    a = claw_hand(**HANDS[pose], scale=s * big, ox=ox * big, **kw)
    for cx, cy, n in ((50, 14, 3), (34, 22, 2)):
        rng = random.Random(int(cx))
        for k in range(n):
            x, y, r = cx + rng.uniform(-6, 6), cy + rng.uniform(-3, 3), rng.uniform(1.2, 2.0)
            pid = a.commit(a.ell(x, y, r, r * 0.9, 2.4, a.height(x, y) + 0.4), SHELL, cut=1)
            a.paints.append((pid, x + 0.2, y - 0.2, r * 0.45, ("ink", "ink", "ink")))
    a.spot = (40, 34, 56, 56, 0.5)
    c = a.render(gain=1.06, base=-0.02, edge=4.0)
    for y in range(0, 9):  # the arm goes up into the dark
        for x in range(c.w):
            if c.p[x, y][3] and dither(x, y) + 0.5 > (y + 1) / 8:
                c.px(x, y, "sk0")
    return c


def sleeper_hand():
    fr = []
    for pose in ("grip", "raised", "slam", "rake", "stuck"):
        c = hand(pose)
        k0, o0 = fit(pose)
        ends = [[(q[0] * k0 + o0, q[1] * k0) for q in p] for p in HANDS[pose]["fingers"] + [HANDS[pose]["thumb"]]]
        if pose == "stuck":  # stone burst up around the fingertips
            under = Cv(80, 72)
            rng = random.Random(8)
            for p in ends:
                x, y = p[3]
                for k in range(6):
                    t = k / 6 * TAU + rng.uniform(-0.3, 0.3)
                    for s in range(rng.randrange(4, 8)):
                        under.px(x + math.cos(t) * s * 1.3, y + math.sin(t) * s, "black")
                under.blob(x, y + 1, 5.4, 3.6, ["black", "black"])
            under.paste(c.outline(), 0, 0)
            for p in ends:
                x, y = p[3]
                for k in range(5):
                    t = 0.1 + k / 4 * 2.9
                    rx, ry = x + math.cos(t) * 5.4, y + 2 + math.sin(t) * 2.8
                    under.poly([(rx - 2.4, ry + 1.6), (rx - 1 + rng.uniform(-1, 1), ry - 2.6), (rx + 2.4, ry + 1.6)], "st3", "st5")
                for d in (-1, 1):
                    under.px(x + d * 3, y + 5, "lime")
            c = under
        else:
            c.outline()
        if pose == "slam":
            for p in ends:
                (x0, y0), (x1, y1) = p[3], p[4]
                l = math.hypot(x1 - x0, y1 - y0)
                for s in (2, 3, 4):
                    c.px(x1 + (x1 - x0) / l * s, y1 + (y1 - y0) / l * s, "st5" if s < 4 else "st3")
        fr.append(c)
    save("sleeper_hand", fr)


def sleeper_tendril():
    fr = []
    for i, r in enumerate((8.8, 7.8, 6.8, 5.8, 4.8, 3.8, 2.8)):
        c = Cv(20, 20)
        c.blob(10, 10, r, r, ["sk1", "sk2", "sk3", "sk4", "sk5", "sk6"], bias=-0.02)
        for y in range(20):
            for x in range(20):
                if c.p[x, y][3] and (x - 10) + (y - 10) * 0.4 > r * 0.72 + dither(x, y):
                    c.px(x, y, "sv2")
        if r > 3:
            q = r * 0.44
            c.blob(10, 10 + r * 0.42, q, q * 0.84, ["sk5", "sk7", "sk7"])
            c.blob(10, 10 + r * 0.46, q * 0.5, q * 0.42, ["sv1", "sv1"])
        fr.append(c.outline("sk0"))
    save("sleeper_tendril", fr)


# ------------------------------------------------------------------ the star seal
def star_points(cx, cy, r, turn=-math.pi / 2, skew=0.34, inner=0.40):
    """Five hooked arms: every point leans the same way, so it never looks quite still."""
    pts = []
    for k in range(5):
        a = turn + k * TAU / 5
        pts.append((cx + math.cos(a + skew) * r, cy + math.sin(a + skew) * r))
        pts.append((cx + math.cos(a + TAU / 10 + 0.1) * r * inner, cy + math.sin(a + TAU / 10 + 0.1) * r * inner))
        pts.append((cx + math.cos(a + TAU / 10 + 0.42) * r * (inner + 0.12), cy + math.sin(a + TAU / 10 + 0.42) * r * (inner + 0.12)))
    return pts


def star_seal(c, cx, cy, r, state, disc=True):
    """state: 0 dormant, 1 glowing, 2 cracked."""
    if disc:
        c.blob(cx, cy, r, r, ["st0", "st1", "st2", "st3", "st4"], bias=0.02)
        c.blob(cx, cy, r * 0.88, r * 0.88, ["st1", "st1", "st2"])
        for k in range(20):
            a = k / 20 * TAU
            c.px(cx + math.cos(a) * r * 0.93, cy + math.sin(a) * r * 0.93, ("st5", "lime", "leaf")[state])
    s = Cv(c.w, c.h)
    s.poly(star_points(cx, cy, r * 0.84), "lime")
    d = depth_inside(s, 5)
    for y in range(c.h):
        for x in range(c.w):
            if s.p[x, y][3]:
                k = d(x, y)
                if state == 0:
                    c.px(x, y, "st0" if k > 1 else "cg0")
                else:
                    q = math.hypot(x + .5 - cx, y + .5 - cy) / r
                    c.px(x, y, "leaf" if k <= 1 else "lime" if k == 2 and q > 0.2 else "lemon" if k < 4 or state == 2 else "cream")
    # the eye in the middle
    c.blob(cx, cy, r * 0.30, r * 0.19, ["ink", "ink"])
    if state:
        c.blob(cx, cy, r * 0.20, r * 0.11, ["lemon", "white"])
        c.rect(cx - 0.5, cy - 1, 1, 2, "ink")
    else:
        c.rect(cx - r * 0.2, cy, r * 0.4, 1, "cg1")
    if state == 2:
        rng = random.Random(6)
        for k in range(4):
            a = 0.5 + k * 1.63
            x, y = cx + math.cos(a) * r * 0.16, cy + math.sin(a) * r * 0.16
            for i in range(int(r * 1.0)):
                c.rect(x, y, 2 if i < r * 0.75 else 1, 1, "black")
                c.px(x - 1, y, "cream" if i % 3 else "lemon")
                a += rng.uniform(-0.35, 0.35)
                x, y = x + math.cos(a), y + math.sin(a)


def seal():
    fr = []
    for i in range(3):
        c = Cv(32, 32)
        star_seal(c, 16, 16, 13.4, i)
        c.outline("black")
        if i == 1:
            for y in range(32):
                for x in range(32):
                    q = math.hypot(x + .5 - 16, y + .5 - 16)
                    if not c.p[x, y][3] and q < 16:
                        alpha(c, x, y, "lime", 110 if q < 15.2 else 60)
        if i == 2:  # a piece has come away
            for y in range(32):
                for x in range(32):
                    if (x - 25) + (8 - y) > 0.5 * dither(x, y):
                        c.px(x, y, None)
            c.poly([(26, 1), (31, 3), (29, 8), (25, 6)], "st2", "st4")
        fr.append(c)
    save("seal", fr)


# ------------------------------------------------------------------ body
def body(broken, scale=1.0, w=208, h=112, ox=0.0, oy=0.0):
    a = Sculpt(w, h, scale, ox, oy)
    rng = random.Random(15)
    f = a.ell(104, 76, 66, 66, 40)
    for s in (-1, 1):
        f = smooth_max(f, a.ell(104 + s * 66, 48, 33, 29, 34, 4), 12)  # shoulders
        f = smooth_max(f, a.ell(104 + s * 80, 92, 19, 42, 24, 4), 10)  # upper arms
        f = smooth_max(f, a.ell(104 + s * 25, 52, 30, 26, 8, 30), 12)  # chest
        f = a.bump(f, [(104 + s * 6, 32), (104 + s * 32, 26), (104 + s * 62, 26)], 6, 3.4)  # collarbone
        f = a.bump(f, [(104 + s * 47, 34), (104 + s * 51, 56), (104 + s * 58, 84), (104 + s * 59, 112)], -8, 3.0)  # armpit
        for k in range(6):  # cords pulled tight from the seal to the shoulders
            t = k / 5
            f = a.bump(f, [(104 + s * 21, 60 + k * 2.4), (104 + s * (34 + t * 3), 42 + t * 22), (104 + s * 50, 32 + t * 34)], -3.4, 1.5)
        for k in range(4):  # ribs
            y = 86 + k * 9
            f = a.bump(f, [(104 + s * 8, y - 2), (104 + s * 28, y - 1), (104 + s * 46, y - 9)], 4.4, 2.6)
        for k in range(5):  # stretched skin over the shoulder
            f = a.bump(f, [(104 + s * (48 + k * 7), 30 - k), (104 + s * (56 + k * 7), 44), (104 + s * (58 + k * 7), 60)], -1.6, 1.2)
    f = smooth_max(f, a.ell(104, 20, 34, 24, 34), 10)  # neck
    f = a.bump(f, [(104, 30), (104, 112)], -4, 3.4)
    for _ in range(54):
        x, y, r = rng.uniform(14, 194), rng.uniform(24, 108), rng.uniform(1.2, 2.8)
        d2 = ((a.X - x) ** 2 + (a.Y - y) ** 2) / r ** 2
        f = f + np.where(d2 < 1, 1.4 * np.sqrt(np.maximum(0, 1 - d2)), 0)
    veins = []
    for s in (-1, 1):
        for x, y, ang, n in ((24, 62, -0.6, 7), (26, 72, 0.5, 6), (20, 80, 1.2, 6)):
            branch(rng, 104 + s * x, y, ang if s > 0 else math.pi - ang, n, veins, 5.5)
    for p in veins:
        f = a.bump(f, p, 1.8, 1.4, True)
    d2 = ((a.X - 104) ** 2 + (a.Y - 68) ** 2) / 23 ** 2
    f = f - 9 * np.exp(-d2 ** 2)  # the hollow the seal sits in
    a.commit(f, SKIN)
    for pts, lean in (([(22, 34), (25, 4), (33, 0), (36, 30)], -0.3), ([(33, 0), (40, 7), (43, 32), (36, 30)], 0.9), ([(10, 46), (6, 22), (13, 17), (20, 42)], -0.3),
                      ([(170, 31), (176, 6), (184, 10), (182, 34)], -0.3), ([(184, 10), (190, 18), (188, 38), (182, 34)], 0.9), ([(192, 46), (199, 26), (204, 30), (200, 50)], 0.5)):
        cx, base = sum(q[0] for q in pts) / 4, max(q[1] for q in pts)
        a.commit(46 + (a.X - cx) * lean - np.maximum(0, a.Y - base + 8) * 3.4, STONE, cut=-900, mask=a.polygon(pts))
    for cx, cy, n in ((52, 40, 6), (150, 44, 6), (70, 92, 4), (142, 96, 4), (22, 66, 4), (186, 70, 4)):
        for k in range(n):
            x, y, r = cx + rng.uniform(-8, 8), cy + rng.uniform(-6, 6), rng.uniform(1.3, 2.3)
            pid = a.commit(a.ell(x, y, r, r * 0.9, 2.4, a.height(x, y) + 0.4), SHELL, cut=1)
            a.paints.append((pid, x + 0.2, y - 0.2, r * 0.45, ("ink", "ink", "ink")))
    a.lights.append((104, 68, 40, 15, 0.62 if not broken else 1.0))
    a.spot = (104, 58, 108, 78, 0.72)
    c = a.render(gain=1.0, base=-0.03, sink=0.34)
    for p in veins:
        path = curve(p, int(12 * scale))
        for i, (x, y) in enumerate(path):
            X, Y = a.at(x, y)
            if 0 <= X < w and 0 <= Y < h and a.part[int(Y), int(X)] == 1 and dither(X, Y) + 0.5 > i / len(path) * 0.8:
                c.px(X, Y, ("leaf" if i % 5 else "lime") if broken else ("cg1" if i % 5 else "leaf"))
    X, Y = a.at(104, 68)
    star_seal(c, X, Y, 20 * scale, 2 if broken else 1)
    if broken:
        r2 = random.Random(4)
        for k in range(9):  # light tears out along the ribs
            ang = k / 9 * TAU + 0.3
            x, y = X + math.cos(ang) * 19 * scale, Y + math.sin(ang) * 19 * scale
            for i in range(int(r2.uniform(12, 26) * scale)):
                c.rect(x, y, 2 if i < 9 * scale else 1, 1, "cream" if i < 6 * scale else "lemon" if i < 14 * scale else "lime")
                ang += r2.uniform(-0.3, 0.3)
                x, y = x + math.cos(ang), y + math.sin(ang)
    return c


def sleeper_body():
    fr = []
    for br in (False, True):
        c = body(br)
        for y in range(88, 112):  # sinks into the chasm
            for x in range(208):
                if c.p[x, y][3] and dither(x, y) + 0.5 < (y - 88) / 24:
                    c.p[x, y] = RGB["black"]
        for x in range(208):
            for y in range(103, 112):
                if c.p[x, y][3] and dither(x, y) + 0.5 < (y - 102) / 9:
                    c.px(x, y, None)
        fr.append(c.outline("black"))
    save("sleeper_body", fr)


# ------------------------------------------------------------------ wings
def wing(stage, scale=1.0, w=144, h=128, ox=0.0, oy=0.0):
    a = Sculpt(w, h, scale, ox, oy)
    rng = random.Random(23)
    shoulder = (4, 116)
    wrist = ((34, 26), (44, 36), (52, 36))[stage]
    elbow = ((8, 74), (14, 74), (18, 78))[stage]
    tips = ([(70, 66), (66, 86), (58, 102), (46, 114), (30, 122)], [(92, 6), (108, 36), (104, 70), (84, 100), (54, 118)], [(122, 5), (140, 34), (137, 74), (112, 104), (70, 122)])[stage]
    bones = []
    for i, t in enumerate(tips):
        bow = ((t[0] + wrist[0]) / 2 + (t[1] - wrist[1]) * 0.10, (t[1] + wrist[1]) / 2 - (t[0] - wrist[0]) * 0.10 - 3)
        bones.append([wrist, bow, t])
    # membrane between neighbouring fingers and back to the shoulder
    spokes = bones + [[wrist, elbow, shoulder]]
    near = np.full(a.X.shape, 99.0)
    for b in spokes:
        near = np.minimum(near, a.dist(b)[0])
    grain = np.sin(a.X * 0.5 + np.sin(a.Y * 0.23) * 3) * np.sin(a.Y * 0.4 + np.sin(a.X * 0.17) * 3)
    for i in range(len(spokes) - 1):
        A, B = curve(spokes[i], 8), curve(spokes[i + 1], 8)
        (x0, y0), (x1, y1) = A[-1], B[-1]
        cx, cy = wrist
        rim = []
        for k in range(1, 16):
            t = k / 16
            sag = 0.25 * 4 * t * (1 - t) * (1.0 if i < 4 else 1.3)
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            j = rng.uniform(-0.03, 0.06) + (0.26 if rng.random() < 0.16 else 0)  # rags and rips
            rim.append((x + (cx - x) * (sag + j), y + (cy - y) * (sag + j)))
        m = a.polygon(A + rim + B[::-1])
        for _ in range(3 if stage else 1):  # holes
            t, q = rng.uniform(0.25, 0.75), rng.uniform(0.35, 0.72)
            x = cx + ((x0 + (x1 - x0) * t) - cx) * q
            y = cy + ((y0 + (y1 - y0) * t) - cy) * q
            r = rng.uniform(1.6, 4.4) * (0.6 if stage == 0 else 1)
            ang = np.arctan2(a.Y - y, a.X - x)
            m &= np.hypot(a.X - x, (a.Y - y) * 1.3) > r * (1 + 0.35 * np.sin(ang * 3 + i))
        tone = [["sv0", "sv1", "sv2", "sv2", "sv3", "violet"], ["sk0", "sk1", "sv1", "sv2", "sv2", "sv3"]][i % 2]
        a.commit(12 - 7 * (1 - np.exp(-near / 7)) + grain * 0.5 + (i % 2) * 0.3, tone, cut=-900, mask=m)
    for b in bones:
        a.tube(b, lambda u: 3.0 * (1 - u * 0.66) + 0.5 * math.cos(u * 3 * TAU) * (1 - u), DIM_SKIN, 14)
        (x, y), (px, py) = b[-1], b[1]
        l = math.hypot(x - px, y - py)
        a.tube([(x, y), (x + (x - px) / l * 5, y + (y - py) / l * 5)], lambda u: 1.3 * (1 - u * 0.8), CLAW, 15, per=5)
    a.tube([shoulder, elbow, wrist], lambda u: 7.4 - u * 3.2 + 1.3 * math.sin(u * math.pi * 2.2), DIM_SKIN, 18)
    a.commit(a.ell(wrist[0], wrist[1], 5.4, 5.0, 8, 20), DIM_SKIN)
    a.tube([(wrist[0] - 1, wrist[1] - 4), (wrist[0] - 4, wrist[1] - 9), (wrist[0] - 1, wrist[1] - 15)], lambda u: 2.3 * (1 - u) ** 0.8 + 0.3, CLAW, 22)
    a.spot = (wrist[0], wrist[1] + 10, 120, 110, 0.45)
    return a.render(gain=1.0, base=0.0, edge=4.0)


def sleeper_wing():
    save("sleeper_wing", [wing(i).outline("black") for i in range(3)])


# ------------------------------------------------------------------ small horrors and doors
def spawnling(i, pose="walk"):
    c = Cv(28, 28)
    r = ["sk2", "sk4", "sk5", "sk6", "sk7"]
    ph = i / 4 * TAU
    a = math.sin(ph)
    cx, cy = 13, 12 + (1.4 if pose == "wind" else -0.6 if pose == "hit" else -abs(a) * 1.2)
    lean = {"walk": 1, "wind": -1.6, "hit": 2.6}[pose]
    for s in (-1, 1):  # stubs of wings
        up = -4 if pose == "hit" else a * 1.4
        c.poly([(cx + s * 2 - 2, 15), (cx + s * 9 - 3, 8 + up), (cx + s * 10 - 3, 13 + up), (cx + s * 7 - 3, 14 + up), (cx + s * 6 - 3, 18)], "violet", "lilac")
    for s, q in ((-1, a), (1, -a)):  # feet
        lift = max(0, q) * 2
        c.limb(cx + s * 2.4, 19, cx + s * 3.4, 23 - lift, 1.8, 1.6, r)
        c.rect(cx + s * 3.4 - 1, 24 - lift, 4, 1, "bone")
    c.blob(cx, 18, 4.6, 4.2, r)
    hx = cx + lean
    if pose == "hit":
        c.limb(cx + 2, 17, cx + 10, 14, 1.7, 1.4, r)
        c.limb(cx - 1, 18, cx + 8, 19, 1.7, 1.4, r)
        for x, y in ((11, 13), (12, 15), (9, 18), (10, 20)):
            c.px(cx + x, y, "cream")
    elif pose == "wind":
        for s in (-1, 1):
            c.limb(cx + s * 4, 17, cx + s * 8, 11, 1.6, 1.4, r)
            c.rect(cx + s * 8 - 1, 8, 1, 2, "cream")
            c.rect(cx + s * 8 + 1, 8, 1, 2, "cream")
    else:
        c.limb(cx + 3, 17, cx + 8, 18 + a, 1.6, 1.3, r)
        c.px(cx + 10, 18 + a, "cream")
    c.blob(hx - 0.6, cy - 1.4, 6.6, 6.4, r, rot=-0.3)
    c.blob(hx - 3, cy - 4.4, 3.4, 2.8, r, bias=0.08)
    for k in range(5):  # beard
        t = k - 1.4
        c.tube([(hx + t * 1.9, cy + 3), (hx + t * 2.5 + math.sin(ph + k) * 0.8, cy + 6), (hx + t * 2.6 + math.sin(ph + k + 1) * 1.6, cy + 8.6)], lambda u: 1.5 - u * 0.8, r, bias=0.03 if k % 2 else -0.12)
    for ex in (-1.6, 3.4):
        c.blob(hx + ex + 0.5, cy, 1.9, 1.7, ["ink", "ink"])
        c.rect(hx + ex - 0.5, cy - 0.5, 2, 2 if pose != "wind" else 1, "lemon")
        c.px(hx + ex + 0.5, cy + 0.5, "lime" if pose != "hit" else "red")
    return c.outline("black")


def spawnlings():
    save("spawnling", [spawnling(i) for i in range(4)] + [spawnling(0, "wind"), spawnling(0, "hit")])


def gate():
    fr = []
    for hue in (["cg0", "moss", "leaf", "lime", "lemon"], ["sv0", "plum", "violet", "lilac", "pink"]):
        for i in range(4):
            c = Cv(32, 40)
            inner = [(8, 37), (6.4, 12), (13, 6), (24, 9), (25.6, 37)]  # no two sides agree
            hole = Cv(32, 40)
            hole.poly(inner, "ink")
            for y in range(40):
                for x in range(32):
                    if hole.p[x, y][3]:
                        dx, dy = (x + .5 - 16) / 9, (y + .5 - 22.6) / 14.6
                        d = math.hypot(dx, dy)
                        sp = math.sin(math.atan2(dy, dx) * 2 + d * 7.0 - i * TAU / 4)
                        v = 0.34 + sp * 0.26 + (1 - d) * 0.42 + dither(x, y) * 0.22
                        c.px(x, y, "ink" if d < 0.16 else hue[max(0, min(4, int(v * 5)))])
            a = Sculpt(32, 40)
            rows = [([(0, 39), (1, 27), (8, 26), (9, 39)], 0.1), ([(1.4, 27), (0.4, 14), (6.6, 12), (8, 26)], -0.4), ([(0.6, 14), (5, 3), (13.4, 6.4), (6.8, 13)], 0.2),
                    ([(5, 3), (17, 0.4), (17.6, 6.6), (13, 6.6)], -0.2), ([(17, 0.4), (30, 4), (24.4, 9.6), (17.4, 6.4)], 0.4), ([(30, 4), (31.6, 18), (25, 19), (24, 9)], -0.2),
                    ([(31.6, 18), (30.6, 30), (25.4, 29), (25, 19)], 0.5), ([(30.6, 30), (31.8, 39), (25, 39), (25.4, 29)], 0.0)]
            for k, (pts, lean) in enumerate(rows):
                a.plate(pts, 10 + (k % 3) * 3, lean, -0.35 + (k % 2) * 0.3, STONE)
            f = a.render(gain=1.12, base=0.04, edge=2.0)
            c.paste(f, 0, 0)
            for x, y in ((3, 19), (4, 20), (3, 21), (15, 3), (16, 4), (17, 3), (28, 23), (27, 24), (28, 25), (4, 32), (28, 12)):
                c.px(x, y, hue[3])
            for y in range(40):  # light spilling on the jambs
                for x in range(32):
                    if f.p[x, y][3] and any(hole.get(x + q, y)[3] and not f.get(x + q, y)[3] for q in (-1, 1)):
                        c.px(x, y, hue[2])
            fr.append(c.outline("black"))
    save("gate", fr)


def pillar_city():
    fr = []
    for i in range(2):
        a = Sculpt(24, 44)
        a.plate([(1, 43), (2, 36), (17, 37), (17, 43.6)], 12, -0.1, -0.2, STONE)
        a.plate([(17, 43.6), (17, 37), (23, 34), (23, 40)], 11, 0.9, 0, STONE)
        a.plate([(4, 37), (6.4, 9), (15, 7), (16, 37.4)], 16, -0.24, -0.06, STONE)
        a.plate([(16, 37.4), (15, 7), (19.4, 10), (21, 34.6)], 15, 0.9, 0, STONE)
        a.plate([(6.4, 9), (11, 0.6), (15, 7)], 17, -0.3, -0.7, STONE)
        a.plate([(11, 0.6), (19.4, 10), (15, 7)], 16, 0.8, -0.3, STONE)
        c = a.render(gain=1.12, base=0.05, edge=2.0)
        for x, y in ((8, 15), (9, 14), (10, 14), (11, 14), (12, 15), (9, 16), (10, 16), (11, 16)):  # an eye, open
            c.px(x, y, "st0")
        c.px(10, 15, "lime")
        for k, y in enumerate((20, 24, 28, 32)):
            for dx in ((0, 1, 2, 4), (0, 2, 3, 5), (1, 2, 4, 5), (0, 1, 3, 4))[k]:
                c.px(7 + dx + (k % 2), y + (dx % 2), "st0")
        for y in range(12, 36, 5):
            c.px(18, y, "st0")
            c.px(19, y + 1, "st0")
        if i:  # split, and leaking light
            x, y = 13.0, 4
            rng = random.Random(3)
            while y < 38:
                c.rect(x, y, 2, 1, "black")
                c.px(x - 1, y, "leaf" if y % 3 else "lime")
                x += rng.choice((-1, -0.6, 0, 0.5))
                x = max(6, x)
                y += 1
            for px, py in ((13, 1), (14, 2), (15, 3), (16, 4), (17, 5), (18, 7), (15, 5), (16, 6), (14, 4), (17, 7), (18, 8), (19, 9), (19, 10), (5, 20), (5, 21), (6, 21), (20, 25), (20, 26)):
                c.px(px, py, None)
        fr.append(c.outline("black"))
    a = Sculpt(24, 44)
    for pts, z, lx, ly in (([(1, 43), (2, 35), (10, 34), (12, 43)], 10, -0.3, -0.3), ([(12, 43), (10, 35), (18, 32), (22, 38), (21, 43)], 9, 0.5, -0.4), ([(5, 36), (8, 28), (14, 30), (13, 37)], 14, -0.5, -0.2),
                           ([(14, 30), (18, 32), (17, 38), (13, 37)], 13, 0.8, 0)):
        a.plate(pts, z, lx, ly, STONE)
    c = a.render(gain=1.12, base=0.05, edge=2.0)
    for x, y in ((9, 32), (10, 32), (11, 33), (5, 39), (6, 40), (16, 40)):
        c.px(x, y, "st0")
    c.px(10, 33, "leaf")
    fr.append(c.outline("black"))
    save("pillar_city", fr)


# ------------------------------------------------------------------ the drowned city
def seam(t, pts, dark="cf1", light="cf3", glow=None):
    line = []
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)))
        line += [(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n)]
    steep = abs(pts[-1][1] - pts[0][1]) > abs(pts[-1][0] - pts[0][0])
    for x, y in line:
        t.px(x + (1 if steep else 0), y + (0 if steep else 1), light)
    for i, (x, y) in enumerate(line):
        t.px(x, y, glow if glow and 0.25 < i / len(line) < 0.75 else dark)


def city_floor(v, rng):
    t = Tile("cf2")
    for _ in range(3):
        t.blob(rng.randrange(16), rng.randrange(16), rng.uniform(2, 4), rng.uniform(1.4, 2.6), ["cfa", "cfa"])
    specks(t, rng, "cf1", 2)
    specks(t, rng, "cf3", 1)
    # seams always leave a tile at the same places, but never take the straight way
    H = {0: [(0, 6), (9, 5), (16, 6)], 4: [(0, 6), (9, 10), (16, 6)], 7: [(0, 6), (8, 5), (16, 6)]}
    V = {1: [(10, 0), (9, 9), (10, 16)], 4: [(10, 0), (6, 8), (10, 16)]}
    if v in H:
        seam(t, H[v], glow="cg1" if v == 4 else None)
    if v in V:
        seam(t, V[v], glow="cg0" if v == 4 else None)
    if v == 5:  # a carved eye, worn almost flat
        for k in range(26):
            a = k / 26 * TAU
            t.px(8 + math.cos(a) * 6, 8 + math.sin(a) * 3, "cf1")
            t.px(8 + math.cos(a) * 6, 9 + math.sin(a) * 3, "cf3")
        t.blob(8, 8, 1.6, 1.8, ["cf0", "cf0"])
        t.px(8, 7, "cg1")
    elif v == 6:  # a star
        c = Cv(16, 16)
        c.poly(star_points(8, 8, 6.6), "cf0")
        for y in range(16):
            for x in range(16):
                if c.p[x, y][3]:
                    t.px(x, y, "cf1")
                    if not c.get(x, y + 1)[3]:
                        t.px(x, y + 1, "cf3")
        t.px(8, 8, "cg1")
    elif v == 7:  # slime in the joint
        for x in range(3, 13):
            if rng.random() < 0.7:
                t.px(x, 6, "moss")
            if rng.random() < 0.3:
                t.px(x, 7, "cg0")
    return t


def city_wall(v, rng):
    if v < 4:
        t = Tile("cw1")
        for _ in range(2):
            t.blob(rng.randrange(16), rng.randrange(16), 3, 2, ["cw0", "cw0"])
        seam(t, ([(0, 11), (8, 9), (16, 11)], [(4, 0), (6, 8), (4, 16)], [(0, 11), (6, 13), (16, 11)], [(4, 0), (3, 9), (4, 16)])[v], "cw0", "cw2")
        return t
    t = Tile("cw2")  # great courses that lean against each other
    for x in range(16):
        top = round(1 + math.sin(x / 16 * TAU) * 0.8)
        mid = round(8 + (x if x < 9 else 16 - x) * 0.22)
        for y in range(16):
            if y < top:
                t.px(x, y, "cw1")
            elif y == top:
                t.px(x, y, "cw4")
            elif y == mid:
                t.px(x, y, "cw0")
            elif y == mid + 1:
                t.px(x, y, "cw3")
    for x0, x1, a, b in ((11, 9, 2, 9), (4, 6, 10, 15)):
        for i in range(b - a):
            x = x0 + (x1 - x0) * i / (b - a)
            t.px(x, a + i, "cw0")
            t.px(x + 1, a + i, "cw3")
    specks(t, rng, "cw1", 5)
    t.rect(0, 14, 16, 2, "cw1")
    t.rect(0, 15, 16, 1, "cw0")
    if v == 5:  # an eye in relief
        t.blob(8, 7, 5.6, 3.6, ["cw0", "cw1"])
        t.blob(8, 7, 4.4, 2.6, ["cw3", "cw4"])
        t.blob(8, 7, 1.7, 2.3, ["cw0", "cw0"])
        t.px(8, 6, "lime")
        t.px(8, 7, "leaf")
    elif v == 6:  # lit star
        c = Cv(16, 16)
        c.poly(star_points(8, 7.6, 5.8), "ink")
        for y in range(16):
            for x in range(16):
                if c.p[x, y][3]:
                    t.px(x, y, "leaf" if abs(x - 8) + abs(y - 7.6) < 2.6 else "cg1")
        t.px(8, 7, "lime")
    elif v == 7:  # something has grown over it
        for x, l in ((2, 9), (4, 5), (7, 11), (10, 6), (13, 8)):
            for y in range(2, l):
                t.px(x + math.sin(y * 0.9 + x) * 0.8, y, "sk3")
            t.px(x, 2, "sk5")
    return t


def city_decal(k):
    c = Cv(16, 16)
    o = "cf0"
    if k == 0:  # broken tablet
        c.poly([(3, 4), (11, 3), (12, 8), (9, 10), (10, 13), (4, 13)], "st3", "st5")
        for x, y in ((5, 6), (7, 6), (8, 7), (5, 9), (6, 8), (7, 10), (5, 11)):
            c.px(x, y, "st1")
        c.poly([(12, 11), (15, 10), (14, 14)], "st3", "st5")
    elif k == 1:  # bones in an offering bowl
        c.blob(8, 11, 5.4, 3.0, ["st1", "st2", "st4"])
        c.blob(8, 9.6, 4.4, 1.6, ["ink", "ink"])
        c.line(5, 9, 10, 6, "st5")
        c.line(7, 6, 11, 9, "st5")
        c.px(10, 5, "st5")
    elif k == 2:  # curled severed tendril
        pts = [(8 + math.cos(t * 0.75) * (6 - t * 0.7), 8 + math.sin(t * 0.75) * (5.4 - t * 0.64)) for t in range(8)]
        c.tube(pts, lambda u: 1.9 - u * 1.2, ["cf1", "cf4", "cw4"])
    elif k == 3:  # small star stone
        c.poly(star_points(8, 8.4, 6.4), "st3", "st5")
        c.rect(7, 8, 2, 1, "leaf")
    elif k == 4:  # rubble
        c.poly([(2, 12), (4, 7), (8, 8), (9, 13)], "st3", "st5")
        c.poly([(9, 13), (10, 9), (14, 10), (14, 13)], "st2", "st4")
    elif k == 5:  # spores
        for x, y in ((3, 5), (8, 3), (12, 7), (5, 11), (10, 13)):
            c.px(x, y, "lime")
            c.px(x + 1, y, "cg1")
            c.px(x, y + 1, "cg1")
        return c
    elif k == 6:  # a skull with too many holes
        c.blob(8, 8, 4.8, 4.2, ["st2", "st3", "st4", "st5"])
        c.rect(5, 11, 6, 2, "st4")
        for x, y in ((5, 8), (9, 8), (7, 5)):
            c.rect(x, y, 2, 2, "ink")
        c.px(6, 12, "ink")
        c.px(8, 12, "ink")
    else:  # diver's helmet: somebody got here first
        c.blob(8, 9, 5.2, 5.0, ["bark", "bark", "rust", "sand"])
        c.blob(8.4, 9.6, 2.9, 2.6, ["ink", "ink"])
        c.px(7, 9, "cg1")
        c.px(4, 12, "moss")
        c.px(11, 5, "moss")
    return c.outline(o)


def city_tiles():
    im = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
    for v in range(8):
        im.paste(city_floor(v, random.Random(500 + v)).im, (v * 16, 0))
        im.paste(city_wall(v, random.Random(600 + v)).im, (v * 16, 16))
        im.paste(city_decal(v).im, (v * 16, 32))
    im.save(os.path.join(OUT, "tiles_city.png"))

    RGB["pit"], RGB["pith"] = (4, 8, 11, 255), (9, 17, 20, 255)

    def base():
        t = Tile("pit")
        t.blob(5, 6, 3, 1.6, ["pith", "pith"])
        t.blob(13, 13, 2.4, 1.4, ["pith", "pith"])
        t.px(11, 4, "cg0")
        t.px(3, 13, "sv1")
        return t

    def top(t):
        for x in range(16):
            l = 6 + (2, 2, 3, 3, 4, 1, 1, 0, 0, 0, 2, 3, 3, 4, 4, 1)[x]
            for y in range(l):
                t.px(x, y, "cw4" if y == 0 else "cw0" if x in (5, 10, 15) else "cw3" if y < 3 else "cw2" if y < 6 else "cw1")
            for y in range(4, l):
                if dither(x, y) + 0.5 < (y - 3) / 6:
                    t.px(x, y, "pit")

    def side(t, left):
        for y in range(16):
            w = 3 + (y // 5) % 2
            for k in range(w):
                t.px(k if left else 15 - k, y, "cw4" if k == 0 else "cw0" if y % 5 == 4 else "cw2" if k < w - 1 else "cw1")

    ts = [base() for _ in range(5)]
    top(ts[1])
    side(ts[2], True)
    side(ts[3], False)
    side(ts[4], True)
    side(ts[4], False)
    weak = city_floor(3, random.Random(503))
    runs = [[(0, 8), (4, 6), (8, 8), (12, 9), (16, 8)], [(8, 8), (10, 4), (8, 0)], [(8, 8), (6, 12), (8, 16)], [(4, 6), (2, 2)], [(12, 9), (14, 13)]]
    for r in runs:
        for (x0, y0), (x1, y1) in zip(r, r[1:]):
            for i in range(9):
                weak.px(x0 + (x1 - x0) * i / 8, y0 + (y1 - y0) * i / 8 + 1, "cw4")
    for r in runs:
        for (x0, y0), (x1, y1) in zip(r, r[1:]):
            for i in range(9):
                weak.px(x0 + (x1 - x0) * i / 8, y0 + (y1 - y0) * i / 8, "pit")
    weak.px(8, 8, "leaf")
    save("pit_city", ts + [weak])


def city_plants():
    out = []
    c = Cv(16, 24)  # it looks back
    c.tube([(8, 23), (6, 17), (9, 11), (8, 7)], lambda u: 2.0 - u * 0.6, ["sk1", "sk3", "sk4", "sk6"])
    c.blob(8, 5.4, 4.0, 3.8, ["sk2", "sk4", "sk5", "sk6"])
    c.blob(8.4, 5.6, 2.8, 2.3, ["leaf", "lime", "lemon"])
    c.rect(6, 5, 5, 1, "ink")
    c.tube([(6, 18), (3, 15), (2.6, 11)], lambda u: 1.2 - u * 0.6, ["sk1", "sk3", "sk5"])
    out.append(c.outline("cf0"))
    c = Cv(16, 24)  # black coral
    for pts, w in (([(8, 23), (7, 16), (3, 11), (3, 4)], 1.5), ([(8, 23), (9, 15), (13, 10), (12, 3)], 1.5), ([(7.6, 17), (8, 10), (7, 5)], 1.2), ([(3.4, 11), (1, 8)], 0.8), ([(12.4, 11), (15, 8)], 0.8)):
        c.tube(pts, lambda u, w=w: w * (1.1 - u * 0.45), ["sv0", "sv1", "sv3", "violet"], bias=0.04)
        c.px(*pts[-1], "lilac")
    out.append(c.outline("cf0"))
    c = Cv(16, 24)  # bulbs hanging from bent necks
    for x, h, l in ((5, 13, -2.4), (8, 19, 3.4), (11, 9, 3.0)):
        c.tube([(x, 23), (x, 23 - h * 0.7), (x + l * 0.5, 23 - h), (x + l, 23 - h + 2)], 0.9, ["cg0", "moss", "leaf"])
        c.blob(x + l, 23 - h + 4, 2.0, 2.4, ["cg1", "leaf", "lime", "lemon"])
    out.append(c.outline("cf0"))
    c = Cv(16, 24)  # tendrils that came up through the paving
    for x, h, s in ((4, 14, -1), (8, 20, 1), (12, 11, 1)):
        c.tube([(x, 23), (x - s, 23 - h * 0.5), (x + s * 0.6, 23 - h), (x + s * 3.4, 23 - h + 0.6), (x + s * 2.6, 23 - h + 3)], lambda u: 1.9 - u * 1.3, ["sk1", "sk3", "sk4", "sk6"])
        for k in range(3):
            c.px(x - s * 0.3, 21 - k * h * 0.2, "sk7")
    out.append(c.outline("cf0"))
    save("plants_city", out)


def soften(c):
    """Same out-of-focus edge as the other foreground sheets."""
    inside = depth_inside(c, 4)
    soft = Cv(c.w, c.h)
    for y in range(c.h):
        for x in range(c.w):
            if c.p[x, y][3]:
                soft.p[x, y] = RGB["black"][:3] + ((90, 150, 196, 222)[min(3, inside(x, y) - 1)],)
            elif sum(1 for a in (-2, -1, 0, 1, 2) for b in (-2, -1, 0, 1, 2) if 0 <= x + a < c.w and 0 <= y + b < c.h and c.p[x + a, y + b][3]) > 4:
                soft.p[x, y] = RGB["black"][:3] + (46,)
    return soft


def city_foreground():
    R = ["black", "black"]
    out = []
    c = Cv(96, 96)  # leaning monoliths
    for pts in ([(-6, 97), (2, 14), (12, 8), (24, 97)], [(20, 97), (38, 40), (46, 38), (44, 97)], [(46, 97), (50, 62), (60, 54), (68, 97)], [(66, 97), (82, 76), (88, 80), (86, 97)]):
        c.poly(pts, "black")
    c.poly([(4, 26), (12, 24), (11, 34), (5, 35)], None)
    out.append(soften(c))
    c = Cv(96, 96)  # tendrils let down from above
    for x, l, s in ((6, 78, 1), (22, 46, -1), (38, 62, 1), (56, 30, 1), (72, 44, -1), (88, 20, 1)):
        c.tube([(x, -6), (x + s * 5, l * 0.4), (x - s * 4, l * 0.8), (x + s * 3, l), (x + s * 9, l - 4)], lambda u, q=l: (3.5 + q * 0.05) * (1 - u * 0.72), R)
    out.append(soften(c))
    c = Cv(96, 96)  # a clawed hand resting on the edge of the picture
    for y, l, d in ((14, 62, -6), (34, 78, 0), (54, 74, 6), (72, 52, 12)):
        c.tube([(-6, 44 + (y - 44) * 0.6), (l * 0.4, y - 4), (l * 0.74, y + d * 0.4), (l * 0.86, y + d)], lambda u: 8.4 - u * 3.6, R)
        c.tube([(l * 0.86, y + d), (l, y + d + 5), (l * 1.04, y + d + 13)], lambda u: 4.4 * (1 - u) + 0.4, R)
    c.poly([(0, 10), (22, 16), (30, 46), (24, 74), (0, 84)], "black")
    out.append(soften(c))
    save("foreground_city", out)


# ------------------------------------------------------------------ frames added to shared sheets
def extend(name, w, keep, extra):
    """Keeps the first frames of a sheet and puts the new ones after them. Safe to run twice."""
    im = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
    out = Image.new("RGBA", ((keep + len(extra)) * w, im.height), (0, 0, 0, 0))
    out.paste(im.crop((0, 0, keep * w, im.height)), (0, 0))
    for i, c in enumerate(extra):
        out.paste(c.im, ((keep + i) * w, 0))
    out.save(os.path.join(OUT, name + ".png"))


def more_bullets():
    star = Cv(12, 12)
    star.poly(star_points(6, 6.2, 5.4, inner=0.46), "lime")
    star.blob(6, 6.2, 2.6, 2.6, ["lemon", "lemon"])
    star.blob(6, 6.2, 1.5, 1.5, ["white", "white"])
    star.outline("ink")
    glyph = Cv(12, 12)
    glyph.blob(6, 6, 4.7, 4.7, ["plum", "violet"])
    glyph.ring(6, 6, 4.8, "pink", 1.1)
    for x, y in ((6, 3), (6, 4), (6, 5), (6, 6), (6, 7), (6, 8), (4, 4), (4, 5), (5, 6), (8, 4), (8, 5), (7, 6)):
        glyph.px(x, y, "white")
    extend("bullets", 12, 6, [star, glyph.outline("ink")])


def more_rewards():
    up = Cv(16, 16)  # surface: the sun over the water
    for k in range(7):
        a = math.pi + k / 6 * math.pi
        up.line(8 + math.cos(a) * 5.4, 8 + math.sin(a) * 5.4, 8 + math.cos(a) * 7.4, 8 + math.sin(a) * 7.4, "gold")
    up.blob(8, 8, 3.9, 3.9, ["orange", "gold", "lemon", "white"], clip=lambda x, y: y < 9)
    for x in range(1, 15):
        up.px(x, 9 + (x // 2) % 2, "white")
        up.rect(x, 10 + (x // 2) % 2, 1, 3, "sky")
        up.rect(x, 13, 1, 2, "blue")
    deep = Cv(16, 16)  # deeper: an eye with a beard
    for k in range(5):
        x = 3 + k * 2.6
        deep.tube([(x, 8), (x + (k - 2) * 0.6, 11.6), (x + (k - 2) * 0.4 + (1 if k % 2 else -1), 14.6)], lambda u: 1.5 - u * 0.8, ["sk3", "sk5", "sk6"])
    deep.blob(8, 6.4, 7.0, 5.2, ["sk3", "sk4", "sk5", "sk6", "sk7"])
    deep.blob(8, 6.6, 4.8, 2.9, ["leaf", "lime", "lemon"])
    deep.rect(5, 6, 6, 1, "ink")
    extend("rewards", 16, 9, [up.outline(), deep.outline()])


def star_anchor(ang=0.0):
    """Star Iron: black metal out of the sky, still warm along the seams."""
    c = Cv(24, 24)
    ca, sa = math.cos(ang), math.sin(ang)
    P = lambda x, y: (12 + (x - 12) * ca - (y - 12) * sa, 12 + (x - 12) * sa + (y - 12) * ca)
    metal = ["violet", "lilac", "silver", "white"]
    c.limb(*P(6.4, 12), *P(16, 12), 1.5, 1.9, metal, 0.05)
    c.limb(*P(8.2, 8.8), *P(8.2, 15.2), 1.0, 1.0, ["steel", "silver"], 0.1)
    for s in (-1, 1):  # two long hooked arms, two short spurs
        pts = [(19.6, 12), (19.0, 12 + s * 4.4), (16.0, 12 + s * 7.6), (10.6, 12 + s * 9.2)]
        for (x0, y0), (x1, y1), r in zip(pts, pts[1:], (1.9, 1.6, 1.1)):
            c.limb(*P(x0, y0), *P(x1, y1), r, r * 0.72, metal, 0.1)
        c.poly([P(15.6, 12 + s * 2), P(12.4, 12 + s * 5.4), P(17.6, 12 + s * 3.4)], "steel", "silver")
    c.poly([P(18, 9.8), P(23, 12), P(18, 14.2)], "silver", "white")
    c.blob(*P(18, 12), 2.5, 2.5, ["leaf", "lime", "lemon"])
    c.px(*P(18, 12), "white")
    for x, y in ((10.5, 12), (12.5, 12), (14.4, 12), (17.6, 5.4), (17.6, 18.6)):
        c.px(*P(x, y), "lime")
    c.ring(*P(4.4, 12), 3.0, "foam", 1.4)
    return c.outline()


def fourth_anchor():
    extend("anchor", 24, 3, [star_anchor()])
    im = Image.open(os.path.join(OUT, "anchor_rot.png")).convert("RGBA").crop((0, 0, 24 * 16, 24 * 3))
    out = Image.new("RGBA", (24 * 16, 24 * 4), (0, 0, 0, 0))
    out.paste(im, (0, 0))
    for a in range(16):
        out.paste(star_anchor(a * TAU / 16).im, (a * 24, 72))
    out.save(os.path.join(OUT, "anchor_rot.png"))


def portrait_sleeper():
    k = 1.34
    face, a = head("awake", k, 112, 96, 56 - 96 * k, 37 - 71.5 * k)
    out = Cv(112, 96)
    out.rect(0, 0, 112, 96, "black")
    out.paste(face, 0, 0)
    near = lambda x, y: min(math.hypot(x - 56 - (ex - 96) * k, (y - 37) * 1.25) for ex, *_ in EYES)
    glow = {RGB[q] for q in ("lime", "lemon", "cream", "white", "leaf")}
    down = {RGB["sk%d" % i]: "sk%d" % max(0, i - 1) for i in range(8)}
    down.update({RGB["sv%d" % i]: "sv%d" % max(0, i - 1) for i in range(4)})
    for y in range(96):
        for x in range(112):
            d = near(x, y)
            for lim in (30, 44, 58):  # each step away from the eyes is one shade darker
                if d + dither(x, y) * 12 > lim and out.p[x, y] in down:
                    out.px(x, y, down[out.p[x, y]])
            if 15 < d < 27 and out.p[x, y] not in glow and dither(x, y) + 0.5 < (27 - d) / 26:
                out.px(x, y, "cg1")
    # a shaft of its gaze falls on somebody standing very still
    for y in range(58, 96):
        for x in range(112):
            w = 7 + (y - 58) * 0.36
            if abs(x - 56) < w and dither(x, y) + 0.5 < 0.34 * (y - 50) / 40 * (1 - abs(x - 56) / w) * 2:
                out.px(x, y, "cg1")
    ledge = []
    for x in range(112):  # the ledge he stands behind
        h = 93 + round(1.6 * math.sin(x * 0.21) + 1.2 * math.sin(x * 0.57 + 1)) + abs(x - 56) // 14
        ledge.append(h)
    him = Image.open(os.path.join(OUT, "diver.png")).convert("RGBA").crop((12 * 26, 0, 13 * 26, 26))
    dim = Cv(26, 26)
    dim.im.paste(him, (0, 0))
    dim.p = dim.im.load()
    swap = {"lemon": "gold", "gold": "orange", "orange": "rust", "rust": "bark", "sky": "navy", "blue": "navy", "navy": "deep", "coral": "red", "pink": "red", "red": "blood", "white": "lemon"}
    table = {RGB[a]: b for a, b in swap.items()}
    for y in range(26):
        for x in range(26):
            if dim.p[x, y] in table:
                dim.px(x, y, table[dim.p[x, y]])
    edge = Cv(26, 26)
    for y in range(26):  # lit from the front, so only his outline catches it
        for x in range(26):
            if dim.p[x, y][3] and dim.p[x, y][:3] == RGB["ink"][:3] and (dim.get(x, y - 1)[3] == 0 or dim.get(x - 1, y)[3] == 0 or dim.get(x + 1, y)[3] == 0) and y < 21:
                edge.px(x, y, "lime")
    dim.paste(edge, 0, 0)
    him_at = Cv(112, 101)
    him_at.paste(dim, 43, 75)
    out.im.alpha_composite(him_at.im.crop((0, 0, 112, 96)))
    out.p = out.im.load()
    for x, h in enumerate(ledge):
        out.rect(x, h, 1, 96 - h, "black")
        if abs(x - 56) < 26:
            out.px(x, h, "leaf" if abs(x - 56) < 13 else "cg1")
    return out


def fourth_portrait():
    extend("portraits", 112, 3, [portrait_sleeper()])


# ------------------------------------------------------------------ title and ending
def tone(h):
    RGB["_" + h] = tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
    return "_" + h


WATER = ["2b8a83", "237580", "1d5f74", "1a4a63", "183a55", "162d47", "131f38", "0f172b"]


def great_eye(W, H, cx, cy, k, gap):
    """The eye in the dark water. k scales it: at 1 the opening is 168 px wide. Drawn at size, never enlarged."""
    lid = [tone(h) for h in ("0a1122", "0e182d", "13233a", "17304a", "1d4259", "265a6a")]
    a = Sculpt(W, H, k, cx, cy)
    rng = random.Random(2)
    f = a.ell(0, 4, 156, 88, 50, 0, -0.06)
    rx, ry = 84, 36
    for j in range(5):  # folds of the lids, above and below
        q = 1 + j * 0.24
        f = a.bump(f, [(-rx * (1.02 + j * 0.1), 4), (-rx * 0.5, -ry * q * 0.86), (6, -ry * q - 6), (rx * 0.56, -ry * q * 0.78), (rx * (1.04 + j * 0.1), 2)], -7 + j, 3.2)
        if j < 3:
            f = a.bump(f, [(-rx, 8), (-rx * 0.4, ry * q * 0.9), (rx * 0.4, ry * q * 0.9), (rx, 8)], -5 + j, 3.0)
    f = a.bump(f, [(-108, -32), (-34, -62), (50, -60), (114, -28)], 12, 8)
    for _ in range(int(70 * k)):
        x, y, r = rng.uniform(-170, 170), rng.uniform(-92, 92), rng.uniform(2, 6)
        d2 = ((a.X - x) ** 2 + (a.Y - y) ** 2) / r ** 2
        f = f + np.where(d2 < 1, 2.4 * np.sqrt(np.maximum(0, 1 - d2)), 0)
    a.commit(f, lid)
    c = a.render(gain=0.98, base=-0.08, violet=0, edge=9, amp=0.8)
    for y in range(H):
        for x in range(W):
            dx, dy = (x + .5 - cx) / k, (y + .5 - cy) / k
            u, v = dx / rx, dy / ry
            if abs(u) >= 1 or abs(v) > 1.3:
                continue
            arch = math.sqrt(1 - u * u)
            up, dn = -arch * gap * 0.94, arch * (0.12 + gap * 0.68) if gap else arch * 0.2
            if gap == 0:
                if abs(v - dn) < 2.0 / ry:
                    c.px(x, y, lid[0])
                elif 0 < v - dn < 4.4 / ry:
                    c.px(x, y, lid[4])
            elif up - 3.4 / ry < v < dn + 3 / ry and not up < v < dn:
                c.px(x, y, lid[0])
            elif up < v < dn:
                d = math.hypot(dx / 38, (dy + 2) / 38)
                ang = math.atan2(dy + 2, dx)
                if d < 1:
                    t = d + math.sin(ang * 25 + math.sin(d * 10) * 1.6) * 0.10 + dither(x, y) * 0.12
                    col = "cg0" if d > 0.94 else "cg1" if t > 0.86 else "leaf" if t > 0.62 else "lime" if t > 0.36 else "lemon"
                    pu = dx / 28
                    if abs(pu) < 1 and abs(dy + 2 - pu * 1.5) < 1.4 + 6.6 * (1 - pu * pu):
                        col = "ink"
                else:
                    t = abs(u) + dither(x, y) * 0.2 + v * 0.1
                    col = "leaf" if t < 0.6 else "cg1" if t < 0.8 else "cg0"
                    if math.sin(ang * 31 + d * 7) > 0.93:
                        col = "moss"
                if v < up + (7 + 3 * dither(x, y)) / ry:  # lid shadow
                    col = {"lemon": "leaf", "lime": "cg1", "leaf": "cg0"}.get(col, "ink")
                c.px(x, y, col)
    if gap:  # light caught in it
        for hx, hy, r in ((-14, -13 * gap - 1, 4.2 * gap), (-7, -16.4 * gap, 1.9 * gap)):
            c.blob(cx + hx * k, cy + hy * k, r * 1.4 * k, r * 0.8 * k, ["cream", "white"], rot=-0.4)
    return c


def title_eye():
    """Three overlays for title_bg. The eye lies low behind the ship, clear of the logo and the menu."""
    W, H, cx, cy = 640, 400, 465, 221
    bg = Image.open(os.path.join(OUT, "title_bg.png")).convert("RGBA").load()
    sea = {RGB[tone(h)] for h in WATER} | {RGB[tone("183450")]}
    sail = RGB[tone("254a60")]
    lit = {RGB[q] for q in ("lemon", "lime", "leaf", "cg1", "cg0", "ink", "cream", "white", "moss")}
    out = Image.new("RGBA", (W * 3, H), (0, 0, 0, 0))
    for n, gap in enumerate((0.0, 0.46, 1.0)):
        c = great_eye(W, H, cx, cy, 1.0, gap)
        for y in range(H):
            for x in range(W):
                if not c.p[x, y][3]:
                    continue
                if bg[x, y] == sail and gap and c.p[x, y] in lit:  # torn canvas with the light behind it
                    c.p[x, y] = c.p[x, y][:3] + (120,)
                    continue
                d = math.hypot((x - cx) / 148, (y - cy) / 78) + (0.35 if y < 176 else 0)
                if bg[x, y] not in sea or (d > 0.56 and dither(x, y) + 0.5 < (d - 0.56) * 2.5):
                    c.p[x, y] = (0, 0, 0, 0)
        if gap:  # the ship catches the light
            for y in range(cy - 90, cy + 110):
                for x in range(cx - 150, cx + 160):
                    if bg[x, y] not in sea and 0 <= x < W:
                        d = math.hypot((x - cx) / 130, (y - cy) / 84)
                        near = any(bg[x + q, y + z] in sea for q, z in ((-1, 0), (1, 0), (0, -1)) if 0 <= x + q < W)
                        if d < 1 and near:
                            c.p[x, y] = RGB["leaf"][:3] + (int(150 * (1 - d) * gap),)
        out.paste(c.im, (n * W, 0))
    out.save(os.path.join(OUT, "title_eye.png"))


def city_eye():
    """The same eye with nothing in front of it, wider than the screen."""
    W, H, k = 560, 220, 2.6
    fr = []
    for gap in (0.0, 0.46, 1.0):
        c = great_eye(W, H, W // 2, 108, k, gap)
        for y in range(H):
            for x in range(W):
                d = math.hypot((x - W / 2) / 292, (y - 108) / 116)
                if c.p[x, y][3] and d > 0.6 and dither(x, y) + 0.5 < (d - 0.6) * 2.5:
                    c.p[x, y] = (0, 0, 0, 0)
        fr.append(c)
    save("city_eye", fr)


def ending_deep():
    W, H = 640, 400
    c = Cv(W, H)
    rng = random.Random(41)
    cols = [RGB[tone(h)] for h in ("8fd8bd", "4fae9b", "2b8a83", "237580", "1b5d6c", "17465a", "123346", "0e2434", "0a1824", "070f18")]
    for y in range(H):
        for x in range(W):
            v = (y / 300) ** 0.72 * 8.4 + abs(x - 130) / 640 * 2.2
            for x0, w, k in ((62, 30, 1.2), (120, 74, 2.6), (232, 34, 1.0), (330, 24, 0.7), (520, 30, 0.8)):
                s = x0 + (x0 - 118) * y / 520
                if abs(x - s) < w * (0.4 + y / 340) / 2:
                    v -= k * max(0.0, 1 - y / 290)
            c.p[x, y] = cols[max(0, min(9, int(v + dither(x, y) * 0.9 + 0.5)))]
    # the city, tier behind tier, nothing upright
    for tier, (base, col, hi, n, tall) in enumerate(((292, tone("15394b"), tone("1f5261"), 13, 120), (318, tone("102b3a"), tone("1a4350"), 11, 104), (346, tone("0b1d29"), tone("14343f"), 9, 84))):
        for k in range(n):
            x = k * W / (n - 1) + rng.uniform(-16, 16)
            far = min(1, max(0, 300 - x) / 260)
            h = tall * (0.25 + 0.85 * far) * rng.uniform(0.7, 1.15)
            w, lean = rng.uniform(15, 30), rng.uniform(-15, 15)
            pts = [(x - w, 402), (x - w * 0.62 + lean, base - h * 0.9), (x - w * 0.1 + lean * 1.3, base - h), (x + w * 0.62 + lean, base - h * 0.8), (x + w, 402)]
            c.poly(pts, col)
            c.poly([pts[2], pts[3], pts[4], (x + w * 0.35, 402)], hi if tier < 2 else col)
            for j in range(2):  # dead windows, one or two still lit
                wx, wy = x + lean * 0.8 - 4 + j * 6, base - h * 0.62 + j * 9
                c.rect(wx, wy, 2, 3, "leaf" if rng.random() < 0.22 else cols[8] and tone("0a1824"))
    # the Sleeper has turned over and gone back under
    k = 1.9
    hd, a = head("asleep", k, W, H, 548 - 96 * k, 150)
    hd.rim(0, -1, "sl6")
    hd.rim(-1, 0, "sl5")
    haze = [tone(h) for h in ("123346", "0e2434", "0a1824", "070f18")]
    for y in range(H):
        for x in range(W):
            if hd.p[x, y][3]:
                t = max(0, (y - 316) / 60) + max(0, (486 - x) / 150)
                if dither(x, y) + 0.5 < t:
                    hd.p[x, y] = RGB[haze[min(3, 1 + int((y - 270) / 45))]] if y > 270 else RGB[haze[0]]
    c.paste(hd, 0, 0)
    # silt closing over the shoulders
    for x in range(W):
        h = 356 + 9 * math.sin(x / 43) + 5 * math.sin(x / 15 + 1) - 10 * math.exp(-((x - 548) / 150) ** 2)
        for y in range(int(h), H):
            c.px(x, y, tone("14343f") if y == int(h) else tone("0b1d29") if dither(x, y) + 0.5 > (y - h) / 34 else "black")
    # pieces of the seal, still falling
    for x, y, r in ((96, 286, 7), (152, 318, 5), (506, 128, 5), (540, 104, 4), (68, 330, 6)):
        t = Cv(24, 24)
        t.poly(star_points(12, 12, r, turn=rng.uniform(0, 6))[: 9], "leaf", "lime")
        t.outline("black")
        c.paste(t, x - 12, y - 12)
    # two whales going home
    for x, y, sc, al in ((462, 72, 0.50, 150), (424, 84, 0.28, 110)):
        w = Cv(170, 90)
        whale_body(w, [(27, 56), (50, 40), (92, 32), (138, 40)], 0.96, 1)
        whale_fin(w, (94, 50), (76, 82), 6.8)
        im = w.im.resize((int(170 * sc), int(90 * sc)), Image.NEAREST)
        im.putalpha(im.split()[3].point(lambda q, al=al: min(q, al)))
        c.im.alpha_composite(im, (x, y))
    c.p = c.im.load()
    # and one small diver on his way up
    d = Image.open(os.path.join(OUT, "diver_sink.png")).convert("RGBA").crop((0, 0, 26, 26)).resize((52, 52), 0)
    dx, dy = 92, 132
    for y in range(-40, 72):  # light on him
        for x in range(-50, 102):
            q = math.hypot((x - 26) / 60, (y - 20) / 52)
            X, Y = dx + x, dy + y
            if q < 1 and dither(X, Y) + 0.5 < (1 - q) * 0.75 and c.p[X, Y] in cols:
                c.p[X, Y] = cols[max(0, cols.index(c.p[X, Y]) - 1)]
    for i in range(7):  # chain and the new anchor below
        X, Y = dx + 26 + math.sin(i * 0.5) * 2.4, dy + 52 + i * 6
        c.blob(X, Y, 3.2, 3.6, ["ink", "ink"])
        c.blob(X, Y, 2.1, 2.5, ["steel", "silver"] if i % 2 else ["silver", "white"])
    an = star_anchor(math.pi / 2 + 0.2).im.resize((48, 48), 0)
    c.im.alpha_composite(an, (dx + 3, dy + 90))
    c.im.alpha_composite(d, (dx, dy))
    c.p = c.im.load()
    for _ in range(46):
        t = rng.random()
        x, y, r = dx + 26 + rng.uniform(-9, 9) * (1 + t * 2), dy + 4 - t * 112, rng.choice((1.4, 2, 2.6, 3.2))
        if y > 3:
            c.ring(x, y, r, "mint", 1.0)
            c.px(x - 1, y - 1, "white")
    c.im.save(os.path.join(OUT, "ending_deep.png"))


SHEETS = [sleeper_head, sleeper_body, sleeper_wing, sleeper_hand, sleeper_tendril, seal, spawnlings, gate, pillar_city, city_tiles, city_plants, city_foreground,
          ending_deep, title_eye, city_eye]
SHARED = [more_bullets, more_rewards, fourth_anchor, fourth_portrait]  # run after the other generators, which write these sheets first

if __name__ == "__main__":
    import sys
    for f in SHEETS + SHARED:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
