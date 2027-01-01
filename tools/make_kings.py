"""The Twin Kings of Atlantis: their bodies, spear, crowns and thrones, the portrait and their weakness.
Runs after make_shipworm.py: it adds frames to sheets the others write."""
import math
import os
import numpy as np
from PIL import Image
from pix import Cv, RGB
from make_world import OUT, TAU, alpha, save
from make_extra import backdrop, dither
from make_sleeper import Sculpt, extend, smooth_max

TONES = {
    "kb0": "3a1a1c", "kb1": "6e3626", "kb2": "a45c34", "kb3": "cf8a4e", "kb4": "ecb878", "kb5": "ffe2b0",  # bronze skin
    "kg0": "4a2412", "kg1": "8a4a18", "kg2": "c67f24", "kg3": "f0b43c", "kg4": "fbdc78", "kg5": "fff6cc",  # the elder's gold
    "kt0": "0a2a3a", "kt1": "0f5264", "kt2": "15868e", "kt3": "2fbcb4", "kt4": "82e8d4", "kt5": "e0fff2",  # the younger's turquoise
    "kw0": "4c5a7c", "kw1": "8a9cbc", "kw2": "c4d2e2", "kw3": "eef4f6", "kw4": "ffffff",  # white linen
    "kh0": "1a1626", "kh1": "2e2a48", "kh2": "4c4a74", "kh3": "7472a4",  # the younger's hair
    "kq0": "8c4634", "kq1": "b86c48",  # lips
    "kl0": "3a78d8", "kl1": "8ad8ff", "kl2": "e6fbff",  # what is in the bowl
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
BRONZE = ["kb0", "kb1", "kb2", "kb3", "kb4", "kb5"]
GOLD = ["kg0", "kg1", "kg2", "kg3", "kg4", "kg5"]
AQUA = ["kt0", "kt1", "kt2", "kt3", "kt4", "kt5"]
LINEN = ["kw0", "kw1", "kw2", "kw3", "kw4"]
HAIR = ["kh0", "kh1", "kh2"]
MANE = ["kh0", "kh0", "kh1", "kh1", "kh2", "kh3"]  # the same hair, seen from close by
SKIN = ["kb0", "kb1", "kb2", "kb2", "kb3", "kb3", "kb4", "kb4", "kb5"]
BEARD = ["kw0", "kw1", "kw2", "kw3", "kw4"]

W, H, CX, GROUND = 72, 72, 34, 66

# frame order of king_elder.png and king_younger.png
POSES = [("walk", 0), ("walk", 1), ("walk", 2), ("walk", 3), ("wind", 0), ("strike", 0), ("air", 0), ("plant", 0), ("lift", 0), ("down", 0), ("bound", 0), ("end", 0)]
# where the top of the head is in each pose. The crowns go there, so King.HEADS has the same numbers, 3 px lower
HEADS = {"walk": (35, 13), "wind": (32, 14), "strike": (39, 15), "air": (35, 11), "plant": (36, 21), "lift": (40, 24), "down": (18, 41), "bound": (35, 15), "end": (36, 27)}


# ------------------------------------------------------------------ the bodies
def scales(ramp):
    """Rows of scales along a tail, with a pale belly on one side."""
    def paint(u, v, x, y):
        if v > 0.62:
            return ramp[4]
        row = int(u * 15)
        q = (v * 2.6 + (row % 2) * 0.5) % 1.0
        if (u * 15) % 1.0 < 0.26 and 0.2 < q < 0.8:
            return ramp[4] if v < 0 else ramp[3]
        if (u * 15) % 1.0 > 0.8:
            return ramp[1] if v > -0.4 else ramp[2]
        return None
    return paint


def fluke(c, x, y, ang, ramp, k=1.0):
    g = Cv(c.w, c.h)
    for sd in (-1, 1):
        a = ang + sd * 0.62
        tip = (x + math.cos(a) * 12 * k, y + math.sin(a) * 9 * k)
        mid = (x + math.cos(ang + sd * 0.15) * 7 * k, y + math.sin(ang + sd * 0.15) * 6 * k)
        g.poly([(x - math.cos(ang) * 2, y - math.sin(ang) * 2 - 1), tip, mid], ramp[2], ramp[4])
        g.line(x, y, (tip[0] + mid[0]) / 2, (tip[1] + mid[1]) / 2, ramp[1])
    c.paste(g.outline("ink"), 0, 0)


def arm(c, pts, elder, bangle=True):
    """Shoulder, elbow, hand."""
    (x0, y0), (x1, y1), (x2, y2) = pts
    r = 3.9 if elder else 3.1
    g = Cv(c.w, c.h)
    g.limb(x0, y0, x1, y1, r, r * 0.86, BRONZE)
    g.limb(x1, y1, x2, y2, r * 0.86, r * 0.72, BRONZE)
    if bangle:
        mx, my = x1 + (x2 - x1) * 0.62, y1 + (y2 - y1) * 0.62
        g.blob(mx, my, r * 1.02, r * 1.02, GOLD if elder else AQUA, bias=0.06)
    g.blob(x2, y2, r * 0.82, r * 0.80, BRONZE, bias=0.08)
    c.paste(g.outline("ink"), 0, 0)


def bowl(c, x, y, lit, k=1.0):
    """A shallow gold dish with a storm in it."""
    g = Cv(c.w, c.h)
    g.poly([(x - 7 * k, y - 2), (x + 7 * k, y - 2), (x + 4 * k, y + 3), (x - 4 * k, y + 3)], "kg2", "kg4")
    g.rect(x - 7 * k, y - 3, 14 * k + 1, 1, "kg5")
    g.rect(x - 2, y + 3, 4, 1, "kg1")
    c.paste(g.outline("ink"), 0, 0)
    for i in range(-5, 6):
        c.px(x + i * k, y - 4 - (i % 2), "kl1" if i % 3 else "kl2")
    if lit:
        for a, b in (((-4, -4), (-7, -10)), ((-7, -10), (-4, -11)), ((-4, -11), (-6, -16)), ((1, -4), (3, -9)), ((3, -9), (0, -11)), ((0, -11), (2, -17)), ((5, -4), (8, -8)), ((8, -8), (7, -12))):
            c.line(x + a[0], y + a[1], x + b[0], y + b[1], "kl2")
            c.line(x + a[0] + 1, y + a[1], x + b[0] + 1, y + b[1], "kl1")


def head(c, x, y, elder, mood="set", turn=1):
    """x, y is the middle of the face. mood: set, fierce, dazed, shut."""
    g = Cv(c.w, c.h)
    if not elder:  # long hair behind
        for k in range(4):
            g.limb(x - 3 - k, y - 4 + k, x - 8 - k * 0.6, y + 8 + k * 2.2, 3.4 - k * 0.4, 1.4, HAIR)
    g.blob(x, y, 6.6 if elder else 5.8, 7.2 if elder else 6.8, BRONZE, bias=0.05)
    if elder:
        for k, dx in enumerate((-5, 5, -3, 3, 0)):  # a beard in rolled curls
            g.limb(x + dx, y + 3, x + dx * 0.72, y + 10 - abs(dx) * 0.35, 2.7, 1.9, BEARD, bias=-0.04 if k % 2 else 0.05)
        for dx, dy in ((-4, 7), (0, 6), (4, 7), (-2, 10), (2, 10)):
            g.px(x + dx, y + dy, "kw1")
        for sd in (-1, 1):
            g.limb(x + sd * 6, y - 4, x + sd * 6.2, y + 3, 1.7, 1.6, BEARD)
        g.limb(x - 6, y - 6, x + 6, y - 6, 1.8, 1.8, BEARD)
        g.limb(x - 3, y + 2.6, x + 3, y + 2.6, 1.0, 1.0, BEARD, bias=0.1)
    else:
        g.limb(x - 5, y - 5.5, x + 5, y - 5.8, 2.3, 1.9, HAIR)
        g.limb(x - 6, y - 5, x - 6.4, y + 4, 1.9, 1.3, HAIR)
        g.limb(x + 5.6, y - 5, x + 6, y + 0, 1.5, 0.9, HAIR)
        g.px(x + turn, y + 4, "kb1")
        g.px(x + turn + 1, y + 4, "kb1")
    g.rect(x + turn, y - 0.4, 1, 3, "kb4")
    for sd in (-1, 1):
        ex, ey = x + turn + sd * 2.9, y - 1.4
        if mood == "dazed":
            g.px(ex - 1, ey - 1, "ink")
            g.px(ex, ey, "ink")
            g.px(ex + 1, ey + 1, "ink")
            g.px(ex + 1, ey - 1, "ink")
            g.px(ex - 1, ey + 1, "ink")
        elif mood == "shut":
            g.rect(ex - 1, ey + 0.5, 3, 1, "kb0")
        else:
            g.rect(ex - 1, ey, 2.4, 2, "kw4")
            g.px(ex, ey, "kg1" if elder else "kt1")
            g.px(ex, ey + 1, "ink")
            down = 1 if mood == "fierce" and sd < 0 else 0
            for dx in (-1.4, 0.2):
                g.rect(ex + dx, ey - 1.8 + down, 1.6, 1, "kw2" if elder else "kh0")
    if mood == "fierce" and not elder:
        g.rect(x + turn - 1, y + 4, 3, 1, "kb0")
    c.paste(g.outline("ink"), 0, 0)


def torso(c, x, y, elder, lean=0.0, bound=False):
    """x, y: the middle of the chest."""
    ramp = GOLD if elder else AQUA
    wide = 11.5 if elder else 8.8
    g = Cv(c.w, c.h)
    g.blob(x + lean, y - 2, wide, 8.2, BRONZE)
    g.limb(x + lean * 0.6, y + 2, x, y + 10, wide * 0.72, wide * 0.62, BRONZE)
    for dy in (2, 5):  # a belly like a shield
        g.rect(x + lean * 0.5 - 3, y + dy, 2, 1, "kb1")
        g.rect(x + lean * 0.5 + 2, y + dy, 2, 1, "kb1")
    g.rect(x + lean * 0.5, y - 3, 1, 9, "kb1")
    g.rect(x + lean - wide * 0.55, y - 0.5, wide * 0.42, 1, "kb1")
    g.rect(x + lean + wide * 0.18, y - 0.5, wide * 0.42, 1, "kb1")
    # linen over one shoulder, hemmed in his colour
    p = [(x + lean - wide * 0.95, y - 7), (x + lean - wide * 0.30, y - 9.5), (x + wide * 0.62, y + 9), (x - wide * 0.55, y + 10), (x + lean - wide * 0.9, y + 1)]
    g.poly(p, "kw3", "kw4")
    for k in range(3):
        g.line(x + lean - wide * (0.7 - k * 0.2), y - 6 + k, x - wide * (0.32 - k * 0.28), y + 9, "kw1" if k % 2 else "kw2")
    g.line(p[1][0], p[1][1], p[2][0], p[2][1], ramp[3])
    g.line(p[1][0] + 1, p[1][1], p[2][0] + 1, p[2][1], ramp[2])
    # collar and belt
    for k in range(-4, 5):
        g.rect(x + lean + k * wide * 0.13, y - 8.6 + abs(k) * -0.25 + 1.6, 2, 2, ramp[4] if k % 2 else ramp[3])
    g.limb(x - wide * 0.62, y + 10, x + wide * 0.62, y + 10, 2.0, 2.0, ramp, bias=0.05)
    g.blob(x, y + 10.4, 2.6, 2.4, GOLD, bias=0.18)
    c.paste(g.outline("ink"), 0, 0)
    for sd in (-1, 1):  # shells on his shoulders
        s = Cv(c.w, c.h)
        s.blob(x + lean + sd * wide * 0.92, y - 6, 4.6 if elder else 3.6, 3.7 if elder else 3.0, ramp, bias=0.04)
        for k in range(-1, 2):
            s.px(x + lean + sd * wide * 0.92 + k * 2, y - 5, ramp[1])
        c.paste(s.outline("ink"), 0, 0)
    if bound:
        chain(c, [(x - wide - 3, y - 1), (x, y + 2), (x + wide + 3, y - 2)])
        chain(c, [(x - wide - 2, y + 7), (x, y + 9), (x + wide + 2, y + 6)])


def chain(c, pts):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(math.hypot(x1 - x0, y1 - y0) / 2.4)
        for i in range(n + 1):
            t = i / n
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            c.rect(x - 1, y - 1, 3, 3, "ink")
        for i in range(n + 1):
            t = i / n
            c.rect(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 2 - i % 2, 1 + i % 2, "white" if i % 2 else "silver")


def cape(c, x, y, elder, sway, low):
    ramp = ["kg0", "kg1", "kg2", "kg2"] if elder else ["kt0", "kt1", "kt1", "kt2"]
    g = Cv(c.w, c.h)
    wide = 12 if elder else 9
    n = 7
    foot = [(x - wide - 5 + sway + k * (2 * wide + 6) / n, low - (3 if k % 2 else 0)) for k in range(n + 1)]
    g.poly([(x - wide * 0.8, y - 7), (x + wide * 0.8, y - 7)] + foot[::-1], ramp[1])
    for k in range(n):
        g.line(x - wide * 0.7 + k * wide * 0.23, y - 5, foot[k][0] + 1.5, foot[k][1] - 1, ramp[2] if k % 2 else ramp[0])
    c.paste(g.outline("ink"), 0, 0)


def king(elder, pose, i=0):
    c = Cv(W, H)
    ramp = GOLD if elder else AQUA
    ph = i / 4 * TAU
    s = math.sin(ph) if pose == "walk" else 0.0
    bob = math.cos(ph) * 1.0 if pose == "walk" else 0.0
    skin = scales(ramp)
    r = (7.4, 2.4) if elder else (6.0, 2.0)
    tail = lambda pts: c.tube(pts, lambda u: r[0] + (r[1] - r[0]) * u ** 1.25, ramp, paint=skin)

    if pose == "down":  # on his side, propped on one arm
        g = Cv(W, H)
        g.tube([(32, 56), (44, 60), (55, 59), (62, 53)], lambda u: r[0] + (r[1] - r[0]) * u, ramp, paint=skin)
        c.paste(g.outline("ink"), 0, 0)
        fluke(c, 63, 51, -0.9, ramp)
        g = Cv(W, H)
        g.poly([(16, 50), (30, 46), (40, 64), (12, 65)], ramp[1], ramp[2])
        c.paste(g.outline("ink"), 0, 0)
        g = Cv(W, H)
        g.limb(23, 54, 34, 57, 8.6 if elder else 6.8, 6.8 if elder else 5.4, BRONZE)
        g.poly([(17, 58), (24, 48), (38, 53), (36, 62)], "kw2", "kw4")
        g.line(24, 48, 38, 53, ramp[3])
        g.limb(36, 53, 35, 62, 2, 2, ramp)
        c.paste(g.outline("ink"), 0, 0)
        head(c, 18, 50, elder, "dazed", -1)
        arm(c, [(26, 53), (28, 62), (20, 65)], elder)
        return c

    if pose == "end":  # kneeling, head bowed, hands open on the floor
        cape(c, 35, 42, elder, -2, 65)
        g = Cv(W, H)
        g.tube([(35, 52), (30, 61), (20, 62), (11, 58)], lambda u: r[0] + (r[1] - r[0]) * u, ramp, paint=skin)
        c.paste(g.outline("ink"), 0, 0)
        fluke(c, 10, 56, -2.4, ramp)
        torso(c, 35, 43, elder, 1.5)
        arm(c, [(25 if elder else 27, 40), (22, 50), (27, 58)], elder)
        arm(c, [(46 if elder else 44, 40), (49, 50), (45, 58)], elder)
        head(c, 38, 35, elder, "shut")
        return c

    # upright: standing on a coil of tail
    top = {"walk": 31 + bob, "wind": 32, "strike": 33, "air": 28, "plant": 38, "lift": 41, "bound": 33}[pose]
    lean = {"walk": 0.0, "wind": -3.0, "strike": 4.0, "air": 0.5, "plant": 1.0, "lift": 4.0, "bound": 0.0}[pose]
    x = CX + (3 if pose == "lift" else 0)
    cape(c, x + lean * 0.3, top, elder, (-5 if pose in ("strike", "lift") else 3 if pose == "wind" else s * 2), {"air": 50, "plant": 62, "lift": 62}.get(pose, 58))
    g = Cv(W, H)
    if pose == "air":
        pts = [(x, 40), (x - 3, 49), (x - 11, 54), (x - 20, 52)]
        end = (x - 21, 51, 3.4)
    else:
        w = s * 2.5
        pts = [(x, top + 11), (x + 3 + w * 0.4, top + 20 if pose not in ("plant", "lift") else 58), (x - 4 + w * 0.3, 63), (x - 15, 63 - abs(w) * 0.5), (x - 23 - w * 0.4, 57 + w * 0.6)]
        end = (x - 24 - w * 0.4, 55 + w * 0.6, -2.1)
    g.tube(pts, lambda u: r[0] + (r[1] - r[0]) * u ** 1.25, ramp, paint=skin)
    c.paste(g.outline("ink"), 0, 0)
    fluke(c, *end, ramp)
    fin = Cv(W, H)  # a skirt of fins where the tail begins
    for sd in (-1, 1):
        fin.poly([(x + sd * 2, top + 11), (x + sd * (12 if elder else 9), top + 21 + s * sd), (x + sd * 4, top + 18)], ramp[3], ramp[4])
    c.paste(fin.outline("ink"), 0, 0)

    sh = 11 if elder else 8.5
    L, R = (x + lean - sh, top - 5), (x + lean + sh, top - 5)
    if elder:
        hands = {"walk": [((L[0] - 4, top + 3), (L[0] - 1, top + 10)), ((R[0] + 4, top + 1), (R[0] + 4, top - 5 - s * 0.6))],
                 "wind": [((L[0] - 5, top - 2), (L[0] - 7, top + 4)), ((R[0] + 2, top + 4), (R[0] - 4, top + 3))],
                 "strike": [((L[0] - 2, top + 4), (L[0] + 6, top + 5)), ((R[0] + 6, top - 1), (R[0] + 13, top + 1))],
                 "air": [((L[0] - 5, top - 10), (L[0] + 2, top - 17)), ((R[0] + 5, top - 10), (R[0] - 1, top - 17))],
                 "plant": [((L[0] + 2, top + 5), (x + 14, top + 5)), ((R[0] + 5, top - 1), (x + 17, top - 4))],
                 "lift": [((L[0] - 2, top + 6), (L[0] + 4, top + 14)), ((R[0] + 7, top + 2), (R[0] + 13, top + 9))],
                 "bound": [((L[0] - 1, top + 3), (L[0] + 4, top + 7)), ((R[0] + 1, top + 3), (R[0] - 4, top + 7))]}[pose]
    else:
        hands = {"walk": [((L[0] - 4, top + 2), (L[0] - 2, top + 8 + s)), ((R[0] + 4, top + 4), (R[0] + 9, top + 1 + s * 0.6))],
                 "wind": [((L[0] - 5, top - 9), (L[0] + 2, top - 17)), ((R[0] + 5, top - 9), (R[0] - 1, top - 17))],
                 "strike": [((L[0] + 2, top + 4), (R[0] + 3, top + 3)), ((R[0] + 5, top - 1), (R[0] + 11, top - 1))],
                 "air": [((L[0] - 5, top - 9), (L[0] + 2, top - 17)), ((R[0] + 5, top - 9), (R[0] - 1, top - 17))],
                 "plant": [((L[0], top + 5), (x + 9, top + 6)), ((R[0] + 5, top + 3), (x + 16, top + 5))],
                 "lift": [((L[0] - 2, top + 6), (L[0] + 4, top + 14)), ((R[0] + 7, top + 2), (R[0] + 13, top + 9))],
                 "bound": [((L[0] - 1, top + 3), (L[0] + 4, top + 7)), ((R[0] + 1, top + 3), (R[0] - 4, top + 7))]}[pose]
    arm(c, [L, *hands[0]], elder)
    raised = pose == "air" or (pose == "wind" and not elder)
    if raised and not elder:
        arm(c, [R, *hands[1]], elder)
    torso(c, x, top, elder, lean, pose == "bound")
    hx, hy = HEADS[pose]
    mood = {"walk": "set", "lift": "set", "bound": "dazed"}.get(pose, "fierce")
    head(c, hx, hy + 9 + (bob if pose == "walk" else 0), elder, mood)
    if not (raised and not elder):
        arm(c, [R, *hands[1]], elder)
    if not elder:
        if raised:
            bowl(c, x + lean, top - 21, True)
        elif pose == "walk":
            bowl(c, hands[1][1][0] + 1, hands[1][1][1] - 4, False)
        elif pose == "strike":
            bowl(c, hands[1][1][0] + 1, hands[1][1][1] - 4, True)
        elif pose == "plant":
            bowl(c, x + 13, top + 1, True)
    return c


def kings():
    save("king_elder", [king(True, p, i) for p, i in POSES])
    save("king_younger", [king(False, p, i) for p, i in POSES])


# ------------------------------------------------------------------ what they carry
def spear():
    """Points right. He holds it a third of the way up."""
    c = Cv(80, 16)
    for x in range(4, 58):
        c.px(x, 7, "kw3" if x % 9 else "kg3")
        c.px(x, 8, "kw1" if x % 9 else "kg1")
    for x in (20, 21, 36, 37, 54, 55):
        c.rect(x, 6, 1, 4, "kg3")
    c.blob(4, 8, 3.2, 3.2, GOLD, bias=0.1)
    c.poly([(56, 5), (62, 2), (77, 8), (62, 14), (56, 11), (60, 8)], "kg2", "kg4")  # a long leaf with barbs
    c.line(60, 8, 75, 8, "kg5")
    c.line(60, 7, 70, 6, "kg4")
    save("king_spear", [c.outline("ink")])


def crown(c, x, y, k, kind):
    """x, y: the middle of its lower rim."""
    ramp = {"elder": GOLD, "younger": AQUA, "one": ["kg1", "kg2", "kg3", "kg4", "kg5", "white"]}[kind]
    g = Cv(c.w, c.h)
    wide = 7.0 * k
    n = {"elder": 5, "younger": 3, "one": 5}[kind]
    for i in range(n):
        t = i / (n - 1) * 2 - 1
        tall = {"elder": 8 - abs(t) * 2, "younger": 5.5 + (1 - abs(t)) * 2.5, "one": 11 - abs(t) * 3}[kind] * k
        px = x + t * wide * 0.92
        g.poly([(px - 2.1 * k, y - 2 * k), (px + 2.1 * k, y - 2 * k), (px + t * 1.6 * k, y - 2 * k - tall)], ramp[3], ramp[5])
        g.blob(px + t * 1.6 * k, y - 2.4 * k - tall, 1.3 * k, 1.3 * k, ["coral", "pink"] if kind == "one" else ["kw2", "white"])
    for yy in range(int(3 * k)):
        for xx in range(int(-wide), int(wide) + 1):
            g.px(x + xx, y - yy - 1, ramp[2] if yy == 0 else ramp[4] if abs(xx) < wide * 0.6 else ramp[3])
    for t in (-0.6, 0, 0.6):
        g.px(x + t * wide, y - 2 * k, "kt3" if kind == "elder" else "red" if kind == "one" else "kg3")
    c.paste(g.outline("ink"), 0, 0)


CROWNS = [
    ["w......w......w", "y..w...y...w..y", "yl.y..yyy..y.ly", "yyyyyyyyyyyyyyy", "ylllyyytyyylllo", "ooooooooooooooo"],
    [".......w.......", ".......b.......", "w.....bbb.....w", "b....bbabb....b", "bbb.bbaaabb.bbb", "baaaabbybbaaabt", "ttttttttttttttt"],
    [".......r.......", "...r...l...r...", "r..l..lll..l..r", "l..ll.lll.ll..l", "ll.lllllllll.ll", "lwlllllllllllwl", "yllryylrlyyrlly", "yyyyyyyyyyyyyyy", "ooooooooooooooo"],
]
METALS = {"w": "white", "y": "kg3", "l": "kg4", "o": "kg2", "t": "kt2", "b": "kt3", "a": "kt4", "r": "coral"}


def crowns():
    """His, the other one's, and the one they end up sharing. The lower rim is at y 19."""
    fr = []
    for rows in CROWNS:
        c = Cv(24, 24)
        c.art(5, 19 - len(rows), rows, METALS)
        fr.append(c.outline("ink"))
    save("king_crowns", fr)


def throne(ramp):
    """Stands on the bottom edge, over a block of three tiles by two."""
    c = Cv(56, 80)
    g = Cv(56, 80)
    g.poly([(10, 66), (10, 22), (17, 11), (28, 5), (39, 11), (46, 22), (46, 66)], "kw2", "kw4")  # a shell for a back
    for k in range(-4, 5):
        g.line(28 + k * 1.2, 60, 28 + k * 4.2, 13 + abs(k) * 2.4, "kw1")
        g.line(29 + k * 1.2, 60, 29 + k * 4.2, 14 + abs(k) * 2.4, "kw4")
    c.paste(g.outline("kw0"), 0, 0)
    g = Cv(56, 80)
    for t in range(13):  # studs round the edge
        a = math.pi * (1 + t / 12)
        g.blob(28 + math.cos(a) * 18.5, 24 + math.sin(a) * 18, 1.9, 1.9, ramp, bias=0.12)
    g.rect(15, 40, 26, 14, ramp[1])  # cushions
    g.rect(15, 40, 26, 2, ramp[3])
    g.rect(16, 43, 24, 1, ramp[2])
    g.rect(12, 54, 32, 6, ramp[2])
    g.rect(12, 54, 32, 2, ramp[4])
    for sd in (-1, 1):
        x = 28 + sd * 20
        g.limb(x, 46, x, 66, 3.6, 3.6, LINEN)
        g.blob(x, 45, 5, 4, ramp, bias=0.06)
    c.paste(g.outline("ink"), 0, 0)
    for k, (w, y) in enumerate(((44, 62), (50, 68), (56, 74))):  # steps
        c.rect(28 - w / 2, y, w, 6, "kw2" if k % 2 else "kw3")
        c.rect(28 - w / 2, y, w, 1, "kw4")
        c.rect(28 - w / 2, y + 5, w, 1, "kw1")
        c.rect(28 - w / 2, y + 1, w, 1, ramp[3])
    return c


def thrones():
    save("king_throne", [throne(GOLD), throne(AQUA)])


# ------------------------------------------------------------------ card and icon
def likeness(elder):
    """One of the two, head and shoulders. (0, 0) is the spot between the brows."""
    a = Sculpt(112, 96, 1.0, 36 if elder else 79, 46 if elder else 48)
    s1 = (-1, 1)
    # shoulders in linen, and a neck that carries the head
    for s in s1:
        f = a.ell(s * 19, 52, 19, 16, 15, -16)
        for k in range(4):
            f = a.bump(f, [(s * (3 + k * 5), 60), (s * (9 + k * 6), 44 + k), (s * (17 + k * 6), 40 + k * 3)], -2.2, 1.0)
        a.commit(f, LINEN, cut=-30)
    f = a.ell(0, 36, 9.5 if not elder else 10.5, 20, 11, -8)
    for s in s1:
        f = a.bump(f, [(s * 7.5, 26), (s * 4.5, 36), (s * 1.5, 45)], 1.6, 1.3)
    a.commit(f, SKIN, cut=-12)
    a.tube([(-20, 41), (-9, 47.5), (0, 50), (9, 47.5), (20, 41)], lambda u: 2.5, GOLD if elder else AQUA, lambda u: 4 + 6 * math.sin(u * math.pi))
    a.commit(a.ell(0, 50, 4, 4, 5, 10), AQUA if elder else GOLD)
    if not elder:  # long hair, down behind the shoulders
        for s in s1:
            for k in range(5):
                x = 15.5 + k * 1.9
                a.tube([(s * 8, -19), (s * (x + 1), -8), (s * (x + 2.5), 8), (s * (x + 0.5), 22), (s * (x + 4), 36), (s * (x + 2.5), 50)], lambda u: 3.5 - u * 1.1, MANE, lambda u, k=k: 2 - k * 2.2)
    for s in s1:
        if elder:
            a.commit(a.ell(s * 18.2, 5, 3.2, 5.2, 5, 4), SKIN)
    # the face
    f = a.ell(0, -4, 17.5, 20, 22)
    f = smooth_max(f, a.ell(0, 14, 14.5, 16.5, 19, 2), 8)
    f = smooth_max(f, a.ell(0, 25.5, 9.0, 6, 8, 11), 6)
    for s in s1:
        f = smooth_max(f, a.ell(s * 9.6, 10.5, 6.5, 5.5, 7, 12.6), 7)
        f = f - 3.4 * np.exp(-((((a.X - s * 7.8) / 6.2) ** 2 + ((a.Y - 4.2) / 3.8) ** 2) ** 1.5))
        f = a.bump(f, [(s * 3, -0.6), (s * 8, -2.4), (s * 13.5, 0.4)], 0.9, 2.2)
    d, u = a.dist([(0, 0), (0, 7), (0, 13.5)])
    f = smooth_max(f, np.where(d < 3.4, 19.5 + u * 5 + np.sqrt(np.maximum(0, 1 - (d / 3.4) ** 2)) * 3.6, -99), 2.6)
    f = smooth_max(f, a.ell(0, 14, 3.6, 2.6, 5, 22), 1.6)
    for s in s1:
        f = smooth_max(f, a.ell(s * 3.3, 14.8, 2, 1.8, 3, 20.5), 1.2)
        f = a.bump(f, [(s * 1.6, 16.6), (s * 3.2, 16.4)], -2.2, 0.6)
        f = a.bump(f, [(s * 5, 14.5), (s * 7.6, 18), (s * 8.4, 21)], -1.3 if elder else -0.4, 1.1)
    if elder:
        for k in range(2):
            f = a.bump(f, [(-9, -9 - k * 3.4), (0, -8 - k * 3.4), (9, -9 - k * 3.4)], -1.0, 0.8)
        for s in s1:
            f = a.bump(f, [(s * 4, 8.2), (s * 8, 9.2), (s * 12, 7.6)], -1.3, 0.8)
    else:
        f = a.bump(f, [(-3, 25.4), (0, 25.9), (3, 25.4)], -0.9, 1.0)
    a.commit(f, SKIN)
    a.commit(a.ell(0, -12, 17.8, 13, 22, 2.5), BEARD if elder else MANE, cut=3, mask=a.Y < -14)  # hair under the crown
    if elder:
        # a full beard, cut to shape: one mass, with the strands combed into it
        f = a.ell(0, 21, 15.8, 15.5, 11, 12)
        f = smooth_max(f, a.ell(0, 31, 9.5, 12, 8, 13), 5)
        for s in s1:
            f = smooth_max(f, a.ell(s * 15.6, 11, 3.2, 10, 4.5, 9), 3)
        for k in range(-7, 8):
            t = k / 7
            f = a.bump(f, [(t * 15.5, 15 + abs(t) * -3), (t * 13.5 + math.sin(k * 2.1) * 0.8, 25), (t * 7.5, 42 - abs(t) * 7)], -2.4, 0.7)
        open_ = (((a.X) / 11.8) ** 2 + ((a.Y - 9) / 9.6) ** 2 < 1)
        a.commit(f, BEARD, cut=6, mask=~open_)
        X, Y = a.X, a.Y
        a.tube([(-3.6, 21.4), (0, 22.0), (3.6, 21.4)], lambda u: 1.3, ["kb1", "kb1", "kq0", "kq0"], 24)
        for s in s1:
            a.tube([(s * 0.8, 18.0), (s * 5, 18.6), (s * 9.4, 21.8), (s * 11.5, 25.5)], lambda u: 2.5 - 1.5 * u, BEARD, 25)
        for s in s1:  # white hair, swept back under the crown
            for k in range(4):
                a.tube([(s * (12 - k), -15 + k), (s * (17.5 + k * 0.7), -9 + k * 1.5), (s * (18.5 + k * 0.5), -1 + k * 2.4)], lambda u: 2.9 - u * 1.0, BEARD, 11 - k)
    else:
        for s in s1:  # parted in the middle
            for k in range(4):
                a.tube([(s * 1.0, -17.5 - k), (s * (7 + k), -14.5 - k * 0.6), (s * (14 + k * 0.9), -7 + k), (s * (17.2 + k * 0.8), 6)], lambda u: 2.8 - u * 0.7, MANE, lambda u, k=k: 20 - u * 9 - k * 0.6)
    a.spot = (-5, 2, 44, 58, 0.34)
    c = a.render(gain=1.1, base=0.02, amp=0.4, edge=4.5, cavity=0.028, violet=0)
    for s in s1:
        look(c, a, s, elder)
    for s in s1:
        brow(c, a, s, elder)
    nose(c, a)
    if not elder:  # his mouth, firm, one corner a little higher
        x0, y0 = a.at(0, 21)
        for x in range(-5, 6):
            bend = -0.9 if x > 3 else 0.0
            up = 1 if abs(x) in (1, 2, 3) else 0
            c.px(x0 + x, y0 + bend, "kb0" if abs(x) < 5 else "kb1")
            if abs(x) < 5:
                c.px(x0 + x, y0 - 1 + bend, "kq0")
                if up:
                    c.px(x0 + x, y0 - 2 + bend, "kq0")
            if abs(x) < 4:
                c.px(x0 + x, y0 + 1, "kq1")
            if abs(x) < 2:
                c.px(x0 + x, y0 + 2, "kq1")
    tiara(c, a, elder)
    return c


def look(c, a, s, elder):
    """An eye: lids, white, iris and one spark of light."""
    x0, y0 = a.at(s * 7.7, 4.4)
    w = 4.9
    iris = ("kg1", "kg3") if elder else ("kt1", "kt3")
    for y in range(int(y0) - 5, int(y0) + 6):
        for x in range(int(x0 - w) - 1, int(x0 + w) + 2):
            u, v = (x + 0.5 - x0) / w, y + 0.5 - y0
            if abs(u) >= 1:
                continue
            top, low = -2.5 * (1 - u * u) ** 0.7 + 0.3 * u * s * -1, 2.0 * (1 - u * u) ** 0.8
            if top - 1.1 <= v < top:
                c.px(x, y, "kb0")
            elif top <= v <= low:
                q = math.hypot(x + 0.5 - x0 + 0.3, (v + 0.2) * 0.95)
                c.px(x, y, "ink" if q < 0.95 else iris[0] if q < 2.3 and v < 0.1 else iris[1] if q < 2.3 else "kw3" if u * s < 0.55 else "kw2")
            elif low < v <= low + 0.9 and abs(u) < 0.85:
                c.px(x, y, "kb1")
    c.px(int(x0 - 1), int(y0 - 1.4), "white")


def brow(c, a, s, elder):
    """From beside the nose up and out. Lower at the inner end: neither of them is here to be liked."""
    tones = ("kw1", "kw3", "kw4") if elder else ("kh0", "kh1", "kh1")
    for k in range(11):
        t = k / 10
        x, y = a.at(s * (3.4 + t * 10.6), 0.2 - 3.0 * math.sin(min(1.0, t * 1.15) * math.pi * 0.6) + t * t * 1.6)
        fat = (2.9 if elder else 2.4) * math.sin((0.22 + t * 0.72) * math.pi) + 0.6
        n = max(1, int(round(fat)))
        for q in range(n):
            c.px(x, y + q, tones[0] if q == n - 1 else tones[2] if (k + q) % 3 else tones[1])


def nose(c, a):
    """What the sculpting leaves too soft: the shaded side, the tip and two nostrils."""
    for y in range(3, 13):
        X, Y = a.at(3.2 + y * 0.05, y)
        c.px(X, Y, "kb2" if y > 5 else "kb3")
        X, Y = a.at(-1.4, y)
        c.px(X, Y, "kb5")
    for x, y, t in ((-1, 13.4, "kb5"), (0, 13.4, "kb5"), (-1, 12.4, "kb5"), (-4, 14.6, "kb2"), (-4, 15.6, "kb1"), (4, 14.6, "kb1"), (4, 15.6, "kb1"), (-3, 16.4, "kb0"), (-2, 16.4, "kb0"), (2, 16.4, "kb0"), (3, 16.4, "kb0"),
                    (-1, 16.8, "kb2"), (0, 17.0, "kb1"), (1, 16.8, "kb2")):
        X, Y = a.at(x, y)
        c.px(X, Y, t)


def tiara(c, a, elder):
    """A band that goes round the head, and its points."""
    ramp = GOLD if elder else AQUA
    k = Sculpt(112, 96, 1.0, a.ox, a.oy)
    y = -14.5
    n = 5 if elder else 3
    g = Cv(112, 96)
    for i in range(n):
        t = i / (n - 1) * 2 - 1
        bx, by = k.at(t * 16.5, y - 1 + t * t * 2.0)
        tall = (15 - abs(t) * 3) if elder else (10 + (1 - abs(t)) * 7)
        half = 4.6 if elder else 5.6
        tip = (bx + t * 3.5, by - tall)
        g.poly([(bx - half, by), (tip[0], tip[1]), (bx, by)], ramp[4])
        g.poly([(bx, by), (tip[0], tip[1]), (bx + half, by)], ramp[2])
        g.line(bx, by, tip[0], tip[1], ramp[5])
        g.blob(tip[0], tip[1] - 1.2, 2.3, 2.3, ["kw1", "kw2", "white"] if elder else ["kg2", "kg3", "kg5"])
    c2 = Cv(112, 96)
    c2.paste(g.outline("ink"), 0, 0)
    k.tube([(-19, y + 3.4), (-10, y + 0.6), (0, y), (10, y + 0.6), (19, y + 3.4)], lambda u: 3.5, ramp, lambda u: 10 + 14 * math.sin(u * math.pi))
    band = k.render(gain=1.15, base=0.02, edge=4.5, cavity=0.02, violet=0)
    for t, r in ((-0.62, 1.5), (0, 2.1), (0.62, 1.5)):
        bx, by = k.at(t * 16.5, y + 0.2 + t * t * 1.4)
        band.blob(bx, by, r, r, ["kt1", "kt3", "kt5"] if elder else ["kg1", "kg3", "kg5"])
    c2.paste(band.outline("ink"), 0, 0)
    c.paste(c2, 0, 0)


def portrait_kings():
    """The two of them side by side, gold and turquoise, in front of their hall."""
    c = backdrop(["kt0", "kt1", "kt1"], ["kt1", "kt2", "kt3", "kt4"], 58, 22, 74, 0)
    for x in (2, 99):  # columns of the hall, in the shade
        g = Cv(112, 96)
        g.rect(x - 2, 0, 15, 96, "kw1")
        for k in range(4):
            g.rect(x - 1 + k * 4, 0, 1, 96, "kw0")
            g.rect(x + k * 4, 0, 1, 96, "kw2")
        c.paste(g.outline("kt0"), 0, 0)
    for x0, y0, x1, y1 in ((57, 0, 62, 12), (62, 12, 54, 20), (54, 20, 61, 33), (61, 33, 55, 44), (61, 33, 67, 40), (54, 20, 48, 26)):  # the younger's lightning, behind them
        for o, col in ((-1, "kl0"), (2, "kl0"), (0, "kl1"), (1, "kl2")):
            c.line(x0 + o, y0, x1 + o, y1, col)
    g = Cv(112, 96)  # the elder's spear, over his shoulder
    g.limb(4, 99, 15, 22, 1.5, 1.5, ["kg0", "kg2", "kg4"])
    g.poly([(18, 1), (21.5, 13), (16.5, 23), (12, 21), (12.5, 11)], "kg3", "kg5")
    g.line(18, 4, 15, 22, "kg1")
    c.paste(g.outline("ink"), 0, 0)
    c.paste(likeness(False).outline("ink"), 0, 0)
    c.paste(likeness(True).outline("ink"), 0, 0)
    return c


def divided():
    """A coin cut in two."""
    c = Cv(12, 12)
    c.art(1, 1, ["...ll...o.", "..lyy..oo.", ".lyy..yoo.", ".lyy..yoo.", ".yy..yyoo.", ".yy..yoo..", ".yy..yoo..", ".y..yoo...", "....oo...."], {"l": "lemon", "y": "gold", "o": "orange"})
    return c.outline()


def shared():
    """Frame 11 of both sheets. Frame 10 belongs to someone else; if it isn't there yet, something plain keeps its place. Whoever comes after stays."""
    for name, w, frame in (("portraits", 112, portrait_kings()), ("weaknesses", 12, divided())):
        im = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
        have, later = im.width // w, []
        for k in range(12, have):
            c = Cv(w, im.height)
            c.paste(im.crop((k * w, 0, (k + 1) * w, im.height)), 0, 0)
            later.append(c)
        blank = Cv(w, im.height)
        blank.rect(0, 0, w, im.height, "deep")
        keep = min(have, 11)
        extend(name, w, keep, [blank] * (11 - keep) + [frame] + later)


if __name__ == "__main__":
    for f in (kings, spear, crowns, thrones, shared):
        f()
