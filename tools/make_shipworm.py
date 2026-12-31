"""The Shipworm, the masts it eats through, its portrait and its weakness. Runs last: it adds frames to sheets the others write."""
import math
import numpy as np
from pix import Cv, RGB
from make_world import TAU, save
from make_extra import backdrop, dither
from make_sleeper import Sculpt, extend

TONES = {
    "wm0": "2a1a26", "wm1": "573441", "wm2": "8f5f66", "wm3": "c29188", "wm4": "e4c0a8", "wm5": "f5e2c8", "wm6": "fffaee",
    "sh0": "24150f", "sh1": "4f311f", "sh2": "85552e", "sh3": "bb8443", "sh4": "e3b96e", "sh5": "fbe7ac",
    "gu0": "2a0912", "gu1": "5e1424", "gu2": "9c2a38", "gu3": "d65a56",
    "tb0": "1c1119", "tb1": "3a2528", "tb2": "5f3f34", "tb3": "865c41", "tb4": "ad8058", "tb5": "d0a878",
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
SKIN = ["wm0", "wm1", "wm2", "wm3", "wm4", "wm5", "wm6"]
SHELL = ["sh0", "sh1", "sh2", "sh3", "sh4", "sh5"]
GUM = ["gu0", "gu1", "gu2", "gu3"]
TIMBER = ["tb0", "tb1", "tb2", "tb3", "tb4", "tb5"]


# ------------------------------------------------------------------ the worm
def body(c, pts, rad, rings=6.0):
    """A soft pale tube, pinched into rings."""
    long = sum(math.hypot(q[0] - p[0], q[1] - p[1]) for p, q in zip(pts, pts[1:]))
    g = Cv(c.w, c.h)
    g.tube(pts, lambda u: rad(u) * (1 - 0.09 * (math.cos(u * long / rings * TAU) > 0.72)), SKIN,
           paint=lambda u, v, x, y: ("wm1" if abs(v) > 0.5 else "wm2") if math.cos((u * long + v * v * 2.2) / rings * TAU) > 0.82 else None)
    c.paste(g.outline("wm0"), 0, 0)


def head(c, x, y, ang, r, gape=0.0, dull=False):
    """Two shell plates that grind against each other. ang is where the bit points, gape 0..1 how far they are apart."""
    fx, fy = math.cos(ang), math.sin(ang)
    P = lambda u, v: (x + u * fx - v * fy, y + u * fy + v * fx)
    g = Cv(c.w, c.h)
    g.blob(*P(-r * 0.5, 0), r * 0.95, r * 0.95, SKIN, bias=-0.06)  # the collar they sit in
    if gape > 0.05:
        g.blob(*P(r * 0.35, 0), r * 0.78, r * 0.78, GUM, bias=-0.10)
    for sd in (-1, 1):
        turn = sd * gape * 0.62
        hx, hy = P(-r * 0.35, sd * r * 0.30)
        cs, sn = math.cos(ang + turn), math.sin(ang + turn)
        Q = lambda u, v: (hx + u * cs - v * sn, hy + u * sn + v * cs)
        inv = lambda X, Y: ((X - hx) * cs + (Y - hy) * sn, -(X - hx) * sn + (Y - hy) * cs)
        for Y in range(c.h):
            for X in range(c.w):
                u, v = inv(X + 0.5, Y + 0.5)
                w = v * sd
                # half of a pointed dome, flat where it meets the other half
                if u < -r * 0.35 or u > r * 1.5 or w < -r * 0.26:
                    continue
                wide = r * 0.92 * math.sqrt(max(0.0, 1 - ((u + r * 0.05) / (r * 1.52)) ** 2))
                if w > wide:
                    continue
                k = max(0.0, 1 - (w / max(wide, 0.1)) ** 2)
                ridge = math.sin((u * 0.86 + abs(w) * 0.55) / r * 13.0)  # rows of teeth running round it
                light = 0.30 + 0.40 * k + 0.17 * ridge - 0.13 * (v * fx + u * 0.0) / r * (1 if fy < 0 else 0.4) + dither(X, Y) * 0.22
                if dull:
                    light -= 0.16
                g.px(X, Y, SHELL[max(0, min(5, int(light * 6)))])
        for i in range(5):  # the cutting edge
            u = r * (0.10 + 0.28 * i)
            tx, ty = Q(u, -sd * r * 0.30)
            if gape > 0.05:
                g.px(tx, ty, "wm6")
                g.px(*Q(u + 0.9, -sd * r * 0.30), "sh4")
    c.paste(g.outline("sh0"), 0, 0)


W, H, FX, FY = 72, 92, 36, 82  # the foot of the sheet's figure is the middle of its hole


def worm(kind):
    c = Cv(W, H)
    up = {"low": 22, "up": 46, "lean": 42, "spit": 47, "pull": 60, "bite": 34}[kind]
    if kind == "low":
        body(c, [(FX, FY + 4), (FX, FY - 10), (FX, FY - up)], lambda u: 10.5)
        head(c, FX, FY - up - 3, -math.pi / 2, 11.5)
    elif kind == "up":
        body(c, [(FX, FY + 4), (FX - 5, FY - 16), (FX + 3, FY - 32), (FX, FY - up)], lambda u: 11.4 - 1.6 * u)
        head(c, FX, FY - up - 3, -math.pi / 2 + 0.08, 11.6)
    elif kind == "lean":
        body(c, [(FX - 2, FY + 4), (FX - 6, FY - 16), (FX + 2, FY - 34), (FX + 11, FY - up)], lambda u: 11.4 - 1.6 * u)
        head(c, FX + 13, FY - up - 1, -0.95, 11.6)
    elif kind == "spit":
        body(c, [(FX, FY + 4), (FX - 7, FY - 17), (FX - 6, FY - 34), (FX + 4, FY - up)], lambda u: 11.8 - 1.6 * u)
        head(c, FX + 7, FY - up, -0.55, 12.4, gape=1.0)
    elif kind == "pull":
        body(c, [(FX, FY + 4), (FX + 2, FY - 20), (FX + 8, FY - 42), (FX + 17, FY - up)], lambda u: 11.0 - 3.4 * math.sin(u * math.pi) - 1.0 * u, rings=7.6)
        head(c, FX + 19, FY - up - 2, -0.75, 11.4, gape=0.55)
    elif kind == "bite":
        body(c, [(FX - 4, FY + 4), (FX - 11, FY - 16), (FX - 6, FY - 36), (FX + 8, FY - up)], lambda u: 11.4 - 1.6 * u)
        head(c, FX + 14, FY - up + 6, 0.95, 11.8, gape=0.7)
    for y in range(FY + 3, H):  # nothing shows below the rim of the hole
        for x in range(W):
            c.px(x, y, None)
    return c


def shipworm():
    save("shipworm", [worm(k) for k in ("low", "up", "lean", "spit", "pull", "bite")])


def lying(i):
    """All of it, out on the deck. 0 and 1 thrash, 2 has stopped."""
    c = Cv(136, 60)
    s = [1, -1, 0.25][i]
    body(c, [(9, 40 + 3 * s), (28, 40 - 9 * s), (50, 40 + 8 * s), (74, 38 - 8 * s), (94, 36 + 4 * s), (106, 36)], lambda u: 5.0 + 7.6 * min(1.0, u * 2.4) - 1.0 * u)
    for sd in (-1, 1):  # the paddles it shuts its hole with
        g = Cv(136, 60)
        g.limb(10, 40 + 3 * s, 2, 40 + 3 * s + sd * 8, 2.6, 1.6, SHELL)
        c.paste(g.outline("sh0"), 0, 0)
    head(c, 109, 36, [0.25, -0.3, 0.5][i], 12.0, gape=[0.9, 0.3, 0.6][i], dull=i == 2)
    return c


def shipworm_out():
    save("shipworm_out", [lying(i) for i in range(3)])


def tail(i):
    """The other end: two horny paddles on a thin neck. 0 and 1 wave, 2 is swinging."""
    c = Cv(72, 72)
    bend = [(-3, -4), (4, 5), (7, 9)][i]
    x, y = 36 + bend[1], 24 + (8 if i == 2 else 0)
    body(c, [(36, 66), (36 + bend[0] * 2, 50), (36 + bend[0], 38), (x, y)], lambda u: 9.6 - 4.6 * u, rings=5.0)
    ang = [-1.7, -1.35, -0.25][i]
    for sd in (-1, 1):
        t = ang + sd * 0.50
        g = Cv(72, 72)
        for k in range(5):  # a feather of stacked cups
            q = 4.0 + k * 4.2
            g.blob(x + math.cos(t) * q, y + math.sin(t) * q, 5.4 - k * 0.35, 3.3, SHELL, rot=t + math.pi / 2, bias=0.05 - 0.04 * (k % 2))
        c.paste(g.outline("sh0"), 0, 0)
    for yy in range(65, 72):
        for xx in range(72):
            c.px(xx, yy, None)
    return c


def shipworm_tail():
    save("shipworm_tail", [tail(i) for i in range(3)])


# ------------------------------------------------------------------ the masts
def timber(c, x0, x1, y, r, lit=0.0):
    """A round spar lying flat."""
    for x in range(x0, x1):
        for yy in range(int(y - r), int(y + r) + 1):
            v = (yy + 0.5 - y) / r
            if abs(v) > 1:
                continue
            grain = 0.07 * math.sin(x * 0.21 + yy * 2.1) + 0.05 * math.sin(x * 0.06 + yy * 5)
            t = 0.62 - 0.46 * v + grain + lit + dither(x, yy) * 0.18
            c.px(x, yy, TIMBER[max(0, min(5, int(t * 6)))])


def band(c, x, y, r, w=4):
    for yy in range(int(y - r) - 1, int(y + r) + 2):
        for k in range(w):
            c.px(x + k, yy, "steel" if yy < y - r * 0.3 else ("iron" if yy < y + r * 0.6 else "deep"))


def mast_down():
    """The whole spar, its foot at the left end."""
    c = Cv(272, 44)
    timber(c, 3, 268, 22, 8)
    for x in (14, 78, 150, 222):
        band(c, x, 22, 8)
    for k in range(9):  # torn off at the foot
        c.poly([(5, 14 + k * 2), (0 - k % 3, 15 + k * 2), (5, 16 + k * 2)], "tb5")
    g = Cv(272, 44)  # what is left of a yard, and rags of sail
    g.limb(186, 2, 190, 42, 3.2, 2.6, TIMBER)
    c.paste(g.outline("tb0"), 0, 0)
    for x, l in ((118, 12), (126, 17), (134, 9), (198, 15), (206, 10)):
        c.poly([(x, 28), (x + 7, 28), (x + 5, 28 + l), (x + 3, 25 + l), (x + 1, 28 + l * 0.8)], "bone", "cream")
    save("mast_down", [c.outline("tb0")])


def mast(i):
    """Standing: 0 sound, 1 half eaten, 2 a stump."""
    c = Cv(48, 112)
    top = 0 if i < 2 else 78
    for y in range(top, 100):
        for x in range(13, 36):
            v = (x + 0.5 - 24.5) / 9.5
            if abs(v) > 1:
                continue
            grain = 0.07 * math.sin(y * 0.21 + x * 2.1) + 0.05 * math.sin(y * 0.06 + x * 5)
            t = 0.62 - 0.44 * v + grain + dither(x, y) * 0.18
            c.px(x, y, TIMBER[max(0, min(5, int(t * 6)))])
    if i < 2:
        for y in (18, 58):
            c.rect(15, y, 19, 4, "iron")
            c.rect(15, y, 19, 1, "steel")
            c.rect(15, y, 5, 4, "steel")
    else:
        for k, l in enumerate((9, 4, 12, 6, 14, 3, 8, 5, 10)):
            c.poly([(15 + k * 2, 80), (16 + k * 2, 80 - l), (18 + k * 2, 80)], "tb4" if k % 2 else "tb5")
    if i == 1:  # chewed to a waist
        for y in range(70, 94):
            bite = 7.6 * math.sin((y - 70) / 24 * math.pi) + 1.4 * math.sin(y * 1.9)
            for k in range(int(max(0, bite))):
                c.px(15 + k, y, None)
                c.px(33 - k, y, None)
            if bite > 1:
                c.px(15 + bite, y, "tb5")
                c.px(33 - bite, y, "tb1")
    g = Cv(48, 112)  # the step it stands in
    g.rect(6, 97, 37, 11, "tb2")
    g.rect(6, 97, 37, 2, "tb4")
    g.rect(6, 106, 37, 2, "tb1")
    for x in (9, 38):
        g.rect(x, 101, 2, 2, "steel")
    g.rect(12, 94, 26, 4, "iron")
    g.rect(12, 94, 26, 1, "silver")
    c.paste(g, 0, 0)
    c.outline("tb0")
    for y in range(34):  # the top is lost in the dark
        for x in range(48):
            r, gr, b, a = c.p[x, y]
            if a:
                c.p[x, y] = (r, gr, b, int(255 * max(0.0, min(1.0, (y + dither(x, y) * 8 - 3) / 30))))
    return c


def masts():
    save("mast", [mast(i) for i in range(3)])


# ------------------------------------------------------------------ card and icon
def portrait_shipworm():
    """Straight down the bit, planks flying."""
    c = backdrop(["black", "tb0", "tb1"], ["tb1", "tb2"], 58, 46, 66)
    for k in range(9):  # planks, broken outwards
        t = k / 9 * TAU + 0.2
        a, b = (56 + math.cos(t) * 44, 48 + math.sin(t) * 38), (56 + math.cos(t) * 78, 48 + math.sin(t) * 70)
        n = (-math.sin(t) * 9, math.cos(t) * 9)
        g = Cv(112, 96)
        g.poly([(a[0] - n[0] * 0.7, a[1] - n[1] * 0.7), (a[0] + math.cos(t) * -7, a[1] + math.sin(t) * -7), (a[0] + n[0] * 0.8, a[1] + n[1] * 0.8),
                (b[0] + n[0] * 1.3, b[1] + n[1] * 1.3), (b[0] - n[0] * 1.3, b[1] - n[1] * 1.3)], ["tb2", "tb3"][k % 2], "tb4")
        g.line(a[0] + n[0] * 0.2, a[1] + n[1] * 0.2, b[0], b[1], "tb1")
        c.paste(g.outline("tb0"), 0, 0)
    a = Sculpt(112, 96)
    for k, (r, y) in enumerate(((46, 52), (41, 50), (36, 48.5))):  # rings of neck, one inside the other
        d = np.hypot((a.X - 56) / r, (a.Y - y) / (r * 0.93))
        a.commit(np.where(d < 1, k * 7 + 13 * np.sqrt(np.maximum(0, 1 - np.clip((d - 0.72) / 0.28, 0, 1) ** 2)), -999.0), SKIN, cut=-900)
    c.paste(a.render(gain=0.96, base=-0.03, amp=0.4, edge=7.0, violet=0).outline("wm0"), 0, 0)
    g = Cv(112, 96)
    for y in range(16, 80):  # between the plates, darkest in the middle
        for x in range(44, 69):
            if math.hypot((x + 0.5 - 56) / 31, (y + 0.5 - 47) / 29) > 1:
                continue
            t = math.hypot((x + 0.5 - 56) / 9, (y + 0.5 - 47) / 34) * 3.6 + dither(x, y) * 0.8
            g.px(x, y, GUM[max(0, min(3, int(t)))])
    for sd in (-1, 1):
        for y in range(12, 84):
            for x in range(16, 98):
                u, v = (x + 0.5 - 56) * sd, y + 0.5 - 47
                edge = 3.6 + 1.7 * (int((v + 40) / 5) % 2) + 2.4 * math.exp(-(v / 9) ** 2)  # the teeth they meet on
                d = math.hypot(u / 31, v / 29)
                if u < edge or d > 1:
                    continue
                turn = math.atan2(v, u - 2)
                swirl = math.sin(d * 21 + sd * turn * 1.5)  # filed grooves, spiralling out
                lam = -0.5 * (u * sd / 31) - 0.62 * v / 29
                t = 0.42 + 0.30 * lam + 0.17 * swirl + 0.14 * (1 - d) + dither(x, y) * 0.20
                g.px(x, y, SHELL[max(0, min(5, int(t * 6)))])
        for k in range(12):  # bright cutting points
            y = 24 + k * 4.1
            u = 4.4 + 1.7 * (int((y - 47 + 40) / 5) % 2) + 2.4 * math.exp(-((y - 47) / 9) ** 2)
            g.px(56 + sd * u - (sd < 0), y, "wm6")
            g.px(56 + sd * (u + 1) - (sd < 0), y, "sh5")
    c.paste(g.outline("sh0"), 0, 0)
    for x, y, w, t in ((12, 16, 9, 0.6), (95, 12, 8, 2.3), (101, 74, 10, 1.2), (8, 80, 8, 2.6), (30, 4, 6, 0.2), (80, 90, 7, 2.9)):  # splinters
        g = Cv(112, 96)
        g.poly([(x - math.cos(t) * w, y - math.sin(t) * w), (x + math.sin(t) * 1.8, y - math.cos(t) * 1.8), (x + math.cos(t) * w, y + math.sin(t) * w), (x - math.sin(t) * 1.8, y + math.cos(t) * 1.8)], "tb5", "wm5")
        c.paste(g.outline("tb0"), 0, 0)
    return c


def frayed():
    """A line gnawed through, coming apart in strands."""
    c = Cv(12, 12)
    for k in range(7):  # laid rope, down from the corner
        for w in range(3):
            c.px(1 + k + w * 0.9, 3 + k - w * 0.9, "bone" if (k + w) % 3 else "wood")
    for pts in ([(8, 7), (9, 5), (11, 5)], [(8, 8), (10, 8), (11, 9)], [(7, 9), (8, 10), (7, 11)]):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            c.line(x0, y0, x1, y1, "cream")
    c.outline()
    c.px(4, 9, "gold")
    c.px(2, 10, "gold")
    return c


def shared():
    extend("portraits", 112, 9, [portrait_shipworm()])
    extend("weaknesses", 12, 9, [frayed()])


if __name__ == "__main__":
    for f in (shipworm, shipworm_out, shipworm_tail, mast_down, masts, shared):
        f()
