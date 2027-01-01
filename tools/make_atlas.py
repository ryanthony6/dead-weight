"""Atlas, the first king of Atlantis, and the dome he holds up. Runs after make_atlantis.py, whose colours it shares."""
import math
import os
import random
import numpy as np
from PIL import Image
from pix import Cv, RGB, curve
from make_world import OUT, TAU, save
from make_extra import dither
from make_sleeper import Sculpt, extend, finger, smooth_max
import make_atlantis  # its stone and gold

TONES = {
    "tk0": "2b1622", "tk1": "4b2331", "tk2": "76372f", "tk3": "9f5633", "tk4": "c37c44", "tk5": "e0a35e", "tk6": "f3cb8a", "tk7": "fdeabd",  # bronze skin
    "tb0": "2a3656", "tb1": "4c6088", "tb2": "7389ac", "tb3": "9fb4ca", "tb4": "c9d9e2", "tb5": "eaf1ef", "tb6": "ffffff",  # beard
    "tw0": "20405a", "tw1": "3a6a80", "tw2": "6fa0ac", "tw3": "a9cdd0", "tw4": "dcece6", "tw5": "fbfcf2",  # his cloth
    "tg0": "12586a", "tg1": "2a97a0", "tg2": "6fcfc8", "tg3": "b8efe2", "tg4": "f2fffa",  # panes of the dome
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
SKIN = ["tk0", "tk1", "tk2", "tk3", "tk3", "tk4", "tk5", "tk6"]
BEARD = ["tb0", "tb1", "tb2", "tb3", "tb4", "tb5", "tb6"]
HAIR = ["tb0", "tb1", "tb1", "tb2", "tb3", "tb4", "tb5"]
CLOTH = ["tw0", "tw1", "tw2", "tw3", "tw4", "tw5"]
GOLD = ["ag0", "ag1", "ag2", "ag3", "ag4", "white"]
BRONZE = ["ab0", "ab1", "ab2", "ab3", "ab4"]
MARBLE = ["am0", "am1", "am2", "am3", "am4"]
GLASS = ["tg0", "tg1", "tg2", "tg3", "tg4"]


# ------------------------------------------------------------------ his head
FACES = ("weary", "strain", "down", "up", "rest")


def curls(a, spots, r, z, ramp=BEARD):
    """Rolled locks, each a small ball with a hook cut into it."""
    for x, y in spots:
        f = a.ell(x, y, r, r * 0.95, r * 0.9, max(z, a.height(x, y) - r * 0.35))
        f = a.bump(f, [(x - r * 0.4, y + r * 0.35), (x + r * 0.35, y + r * 0.3), (x + r * 0.3, y - r * 0.35), (x - r * 0.2, y - r * 0.2)], -1.5, 0.8)
        a.commit(f, ramp, cut=max(z, 0) - r)


def head(mood, scale=1.0, w=80, h=104, ox=0.0, oy=0.0):
    """Middle of the brow at (40, 36). `down` lies on the floor and is seen from above."""
    a = Sculpt(w, h, scale, ox, oy)
    rng = random.Random(5)
    down = mood == "down"
    fy = 6 if down else (-5 if mood == "up" else 0)  # the face slides on the skull as the head tips
    for s in (-1, 1):  # ears
        a.commit(a.ell(40 + s * 21, 41 + fy * 0.5, 4.2, 6.5, 6, 8), SKIN)
    f = a.ell(40, 33, 21, 23, 26)
    f = smooth_max(f, a.ell(40, 50 + fy * 0.6, 17, 17, 22, 2), 8)
    for s in (-1, 1):
        f = smooth_max(f, a.ell(40 + s * 11, 49 + fy, 7, 5.5, 9, 17), 5)  # cheekbones
    for s in (-1, 1):  # sockets
        d2 = ((a.X - (40 + s * 9)) / 7.5) ** 2 + ((a.Y - (42 + fy)) / 5) ** 2
        f = f - 9 * np.exp(-d2 ** 1.6)
    pinch = {"weary": 0, "strain": 2.4, "down": 0.4, "up": -2.2, "rest": -1.0}[mood]
    if not down:
        for k in range(3):  # a thousand years of frowning
            y = 26 + fy - k * 3.6
            f = a.bump(f, [(29 + k, y - 1), (35, y + 0.4), (40, y + 1.4 + pinch * 0.3), (45, y + 0.4), (51 - k, y - 1)], -2.6, 1.0)
        f = a.bump(f, [(37.6, 36 + fy), (37.2, 31 + fy)], -2.4, 0.8)
        f = a.bump(f, [(42.4, 36 + fy), (42.8, 31 + fy)], -2.4, 0.8)
    d, u = a.dist([(40, 35 + fy), (40, 44 + fy), (40, 51 + fy)])  # nose
    f = smooth_max(f, np.where(d < 4.6, 23 + u * 5 + np.sqrt(np.maximum(0, 1 - (d / 4.6) ** 2)) * 5, -99), 3)
    f = smooth_max(f, a.ell(40, 51.5 + fy, 5.4, 3.4, 6, 25), 2)
    for s in (-1, 1):  # tired: bags under the eyes, and the lines beside the nose
        f = a.bump(f, [(40 + s * 4.6, 45.6 + fy), (40 + s * 9, 47.6 + fy), (40 + s * 14, 45.4 + fy)], -2.4, 0.9)
        f = a.bump(f, [(40 + s * 5.6, 50 + fy), (40 + s * 9.5, 54 + fy), (40 + s * 11.5, 59 + fy)], -2.4, 1.0)
    a.commit(f, SKIN)
    for s in (-1, 1):  # brows, heavy and white
        a.tube([(40 + s * 3.4, 37.5 + fy + pinch), (40 + s * 9, 34.6 + fy + pinch * 0.2), (40 + s * 17, 37 + fy - pinch * 0.5)], lambda u: 3.0 - 1.4 * u, BEARD, 25)

    # hair in big loose curls, then the band that is all the crown he ever wore
    line = 17 + fy * (2.0 if down else 1.0)
    for rx, ry, n, r, z, turn in ((23, 19, 9, 6.6, 6, 0.0), (17, 13, 7, 6.8, 14, 0.5), (8, 7, 4, 6.8, 20, 0.2)):
        for i in range(n):
            t = math.pi * (0.93 + 1.14 * (i + 0.5) / n)
            curls(a, [(40 + math.cos(t) * rx + rng.uniform(-1, 1), line + 6 + math.sin(t) * ry + rng.uniform(-1, 1))], r + rng.uniform(-0.8, 0.8), z, HAIR)
    for s in (-1, 1):  # and down past the temples
        for k in range(3):
            curls(a, [(40 + s * (22.5 + (k % 2) * 1.5), line + 11 + k * 7.0)], 5.4, 8 + k, HAIR)
    pid = a.tube([(18, line + 9), (27, line + 4.6), (40, line + 3), (53, line + 4.6), (62, line + 9)], lambda u: 2.9, GOLD[:-1], lambda u: 15 + 17 * math.sin(u * math.pi))
    for x, dy in ((29, 4.4), (40, 3), (51, 4.4)):
        a.paints.append((pid, x, line + dy, 1.9, ("tg1", "tg2", "tg4")))

    # moustache and beard: locks in rows, longest in the middle
    wide = 1.12 if down else 1.0
    gape = 5 if mood == "strain" else 0
    for row in range(5, -1, -1):
        y = 57 + fy * (1.0 if not down else 0.4) + row * 7.2 + (gape if row else 0)
        n = [6, 7, 6, 5, 4, 2][row]
        span = [18, 20, 18, 14.5, 10, 4][row] * wide
        for i in range(n):
            t = i / (n - 1) * 2 - 1
            if row == 0 and abs(t) < 0.3:
                continue
            curls(a, [(40 + t * span + rng.uniform(-0.5, 0.5), y - abs(t) * (7 - row) * 0.9 + rng.uniform(-0.6, 0.6))], 5.5 - row * 0.18, 14 - row * 1.6)
    for s in (-1, 1):
        for k in range(3):  # side whiskers up to the ears
            curls(a, [(40 + s * (21 - k * 0.6), 45 + k * 5.2 + fy * 0.6)], 4.6, 11)
        a.tube([(40 + s * 1.6, 55.5 + fy), (40 + s * 8, 56.5 + fy), (40 + s * 14.5, 61 + fy + gape * 0.5), (40 + s * 16, 65 + fy + gape * 0.5)], lambda u: 3.8 - 2.4 * u, BEARD, 25)
    a.spot = (34, 34, 46, 62, 0.42)
    c = a.render(gain=1.12, base=0.0, edge=4.5, cavity=0.04)
    eyes(c, a, mood, fy)
    if gape:
        X, Y = a.at(40, 61.5 + fy)
        c.blob(X, Y, 5.6 * scale, 3.2 * scale, ["tk0", "tk1"])
        for k in range(-3, 4):
            x, y = a.at(40 + k * 1.3, 59.6 + fy)
            c.px(x, y, "tb5" if k % 2 else "tb4")
    return c, a


def eyes(c, a, mood, fy):
    s = a.s
    for sd in (-1, 1):
        x0, y0 = a.at(40 + sd * 9, 42.5 + fy)
        w = 4.6 * s
        for y in range(int(y0 - 3 * s) - 1, int(y0 + 3 * s) + 2):
            for x in range(int(x0 - w), int(x0 + w) + 1):
                dx, dy = (x + 0.5 - x0) / w, (y + 0.5 - y0) / s
                lid = -2.2 * (1 - dx * dx)
                low = 1.9 * (1 - dx * dx)
                if abs(dx) > 1 or not lid - 0.8 <= dy <= low + 0.8:
                    continue
                if mood in ("down", "rest"):
                    if abs(dy - low * (0.9 if mood == "down" else 0.5) - (0 if mood == "down" else 0.4)) < 0.75:
                        c.px(x, y, "tk0")
                    continue
                drop = {"weary": -0.5, "strain": -1.3, "up": -2.2}[mood]
                if dy < drop:
                    c.px(x, y, "tk2" if dy < drop - 0.9 else "tk0")
                    continue
                look = {"weary": 0.6, "strain": 0.2, "up": -1.1}[mood]
                q = math.hypot((x + 0.5 - x0) / s, (dy - look) * 1.05)
                c.px(x, y, "tk0" if q < 0.8 else "tg1" if q < 2.0 else "tb5" if dx * sd < 0.7 else "tb3")
        if mood == "up":
            c.px(x0 - 1, y0 - 2 * s, "white")


def heads():
    save("atlas_head", [head(m)[0].outline("ink") for m in FACES])


# ------------------------------------------------------------------ his hands
def big_hand(fingers, thumb, palm, wrist, scale=1.0, w=72, h=68, ox=0.0, oy=0.0, over=False):
    """Like the Sleeper's, with nails for claws and nothing between the fingers. Each finger is (base, knuckle, joint, tip, end)."""
    a = Sculpt(w, h, scale, ox, oy)
    f = a.ell(*palm)
    (wx0, wy0), (wx1, wy1), wr = wrist
    d, u = a.dist([(wx0, wy0), (wx1, wy1)])
    f = smooth_max(f, np.where(d < wr, 8 + np.sqrt(np.maximum(0, 1 - (d / wr) ** 2)) * wr, 8 - 9 * (d / wr - 1) * wr), 7)
    for p in fingers:
        bx, by = p[0]
        f = a.bump(f, [(wx1, wy1 + 4), ((wx1 + bx) / 2, (wy1 + by) / 2), (bx, by)], 1.7, 1.9)
        f = smooth_max(f, a.ell(bx, by, 6.4, 6, 7, 11), 3)
    for n, p in enumerate(fingers + [thumb]):
        base, knuckle, joint, tip, end = p
        r = 7.0 if n < len(fingers) else 7.2
        z = lambda u: 11 + 6 * math.sin(min(1, u * 1.2) * math.pi) - u * 3
        a.tube([base, knuckle, joint, tip, end], lambda u, r=r: r * (1.0 - 0.2 * u + 0.05 * math.cos((u * 3 - 1) * TAU)), SKIN, z)
        for q in (knuckle, joint):
            a.z += np.where(a.part == len(a.ramps) - 1, 1.5 * np.exp(-((a.X - q[0]) ** 2 + (a.Y - q[1]) ** 2) / (r * 0.6) ** 2), 0)
        dx, dy = end[0] - tip[0], end[1] - tip[1]
        l = math.hypot(dx, dy) or 1
        if l > 2:  # a nail
            a.commit(a.ell(end[0] - dx / l * 0.5, end[1] - dy / l * 0.5, 3.3, 3.0, 2.2, a.height(end[0], end[1]) + 0.2), ["tk3", "tk6", "tk6", "tk7"], cut=6)
    a.commit(f, SKIN, cut=2)
    a.tube([(wx1 - wr * 1.05, wy1 - 9), (wx1, wy1 - 6.4), (wx1 + wr * 1.05, wy1 - 9)], lambda u: 4.4, GOLD, lambda u: 9 + 14 * math.sin(u * math.pi))  # a bracer
    return a


HANDS = {
    # up against the beam: the heel of the hand below, fingers over the front
    "hold": dict(fingers=[finger(21, 20, -1.95, 7, 6, 5, 4, 0.3, 0.3, 0.2), finger(32, 16, -1.65, 8, 7, 5, 4, 0.1, 0.1, 0.1),
                          finger(43, 16, -1.45, 8, 7, 5, 4, -0.1, -0.1, -0.1), finger(53, 20, -1.2, 7, 6, 5, 4, -0.3, -0.3, -0.2)],
                 thumb=finger(56, 34, -0.5, 7, 6, 4, 4, -0.5, -0.4, -0.2), palm=(38, 34, 21, 17, 17, 5), wrist=((36, 70), (37, 50), 12.5)),
    # over the floor, fingers wide
    "open": dict(fingers=[finger(23, 33, 2.45, 10, 8, 6, 4, 0.15, 0.1, 0.1), finger(33, 39, 1.9, 11, 9, 6, 4, 0.05, 0.05, 0.05),
                          finger(44, 39, 1.35, 11, 9, 6, 4, -0.05, -0.05, -0.05), finger(54, 33, 0.8, 10, 8, 6, 4, -0.1, -0.1, -0.1)],
                 thumb=finger(20, 22, 3.05, 8, 7, 5, 4, -0.4, -0.3, -0.2), palm=(39, 26, 20, 16, 15, 5), wrist=((42, -14), (41, 10), 12)),
    # a fist, knuckles down
    "fist": dict(fingers=[finger(22, 32, 1.9, 7, 5, 3, 1, 0.1, 0.2, 0.2), finger(33, 36, 1.65, 8, 5, 3, 1, 0.0, 0.0, 0.0),
                          finger(44, 36, 1.45, 8, 5, 3, 1, 0.0, 0.0, 0.0), finger(55, 32, 1.2, 7, 5, 3, 1, -0.1, -0.2, -0.2)],
                 thumb=finger(16, 26, 1.7, 8, 7, 5, 4, -0.7, -0.6, -0.2), palm=(39, 25, 23, 17, 22, 4), wrist=((42, -14), (41, 8), 13)),
    # on its edge, dragged along
    "sweep": dict(fingers=[finger(24, 26, 2.75, 10, 8, 6, 4, -0.2, -0.25, -0.2), finger(29, 34, 2.45, 11, 9, 6, 4, -0.2, -0.25, -0.2),
                           finger(37, 41, 2.15, 11, 9, 6, 4, -0.15, -0.2, -0.2), finger(47, 44, 1.85, 10, 8, 6, 4, -0.1, -0.2, -0.2)],
                  thumb=finger(30, 16, 3.2, 8, 7, 5, 4, -0.3, -0.2, -0.2), palm=(43, 28, 19, 17, 17, 4), wrist=((58, -14), (49, 10), 12)),
    # thumb over the middle finger, ready to let go
    "flick": dict(fingers=[finger(22, 31, 2.2, 10, 8, 6, 4, 0.1, 0.1, 0.1), finger(34, 37, 1.75, 9, 6, 4, 2, -0.6, -1.2, -0.9),
                           finger(45, 37, 1.35, 11, 8, 6, 4, 0.0, 0.0, 0.0), finger(55, 32, 0.9, 10, 8, 5, 4, 0.0, 0.0, 0.0)],
                  thumb=finger(18, 24, 1.9, 9, 9, 7, 4, -0.4, -0.5, -0.4), palm=(39, 25, 21, 16, 16, 5), wrist=((42, -14), (41, 9), 12)),
}


def fit(p, w=72, h=68, scale=0.92):
    pts = [q for f in p["fingers"] + [p["thumb"]] for q in f]
    x0, x1 = min(q[0] for q in pts) - 6, max(q[0] for q in pts) + 6
    y0, y1 = min(0, min(q[1] for q in pts) - 6), max(q[1] for q in pts) + 6
    s = min(scale, (w - 3) / (x1 - x0), (h - 2) / (y1 - y0))
    return s, w / 2 - s * (x0 + x1) / 2, 1 - y0 * s


def hands():
    fr = []
    for pose, p in HANDS.items():
        s, ox, oy = fit(p)
        a = big_hand(**p, scale=s, ox=ox, oy=oy)
        a.spot = (34, 24, 56, 56, 0.35)
        fr.append(a.render(gain=1.06, base=0.0, edge=4.0, cavity=0.045).outline("ink"))
    save("atlas_hand", fr)


# ------------------------------------------------------------------ the rest of him
def folds(a, f, lines, deep=-3.0, wide=1.5):
    for p in lines:
        f = a.bump(f, p, deep, wide)
    return f


def body(pose, scale=1.0, w=208, h=120, ox=0.0, oy=0.0):
    """On one knee, the neck at (104, 44). `hold`: shoulders up under the load. `down`: bent forward, his back to the light."""
    a = Sculpt(w, h, scale, ox, oy)
    low = 16 if pose == "down" else 0
    # the skirt of his robe, spread over both legs
    f = a.ell(104, 98, 62, 24, 26)
    f = smooth_max(f, a.ell(62, 96, 24, 22, 34), 8)  # the knee in front
    f = smooth_max(f, a.ell(148, 101, 28, 17, 26), 8)
    f = folds(a, f, [[(62 + k * 11, 80 - abs(k - 4) * -1.2), (58 + k * 12, 98), (54 + k * 13, 119)] for k in range(9)])
    f = folds(a, f, [[(44, 86), (58, 92), (74, 88)], [(132, 92), (150, 96), (168, 92)]], -2.0, 1.4)
    a.commit(f, CLOTH, cut=0)
    a.tube([(38, 112), (62, 117), (104, 119), (150, 117), (172, 112)], lambda u: 2.6, GOLD[:-1], 30)
    # chest and belly
    f = a.ell(104, 66 + low * 0.6, 47, 34, 34, 6)
    for s in (-1, 1):
        f = smooth_max(f, a.ell(104 + s * 21, 62 + low, 22, 15, 14, 28), 4)
    f = a.bump(f, [(104, 50), (104, 66), (104, 88)], -4, 1.8)
    for k in range(3):
        f = a.bump(f, [(86, 80 + k * 6), (104, 82 + k * 6), (122, 80 + k * 6)], -2.4, 1.3)
    a.commit(f, SKIN, cut=2)
    # a sash from one shoulder to the other hip
    a.tube([(66, 42 + low), (84, 60 + low), (112, 80 + low * 0.5), (140, 94)], lambda u: 11 - 2 * u, CLOTH, lambda u: 34 + 6 * math.sin(u * math.pi))
    for k in (-5, 0, 5):
        pid = len(a.ramps) - 1
        a.z += np.where(a.part == pid, -1.6 * np.exp(-(a.dist([(66 + k, 42 + low - k), (84 + k, 60 + low - k), (112 + k, 80 + low * 0.5 - k), (140 + k, 94 - k)])[0] / 1.2) ** 2), 0)
    a.tube([(120, 82 + low * 0.5), (140, 93), (150, 96)], lambda u: 2.0, GOLD[:-1], 36)
    a.commit(a.ell(64, 41 + low, 7, 6.5, 8, 44), GOLD[:-1], cut=40)  # the brooch that holds it
    # shoulders: round as boulders, and the neck between them
    for s in (-1, 1):
        f = a.ell(104 + s * 53, 48 + low, 24, 22, 28, 12)
        f = smooth_max(f, a.ell(104 + s * 40, 40 + low, 22, 14, 20, 18), 6)
        f = a.bump(f, [(104 + s * 38, 56 + low), (104 + s * 50, 62 + low), (104 + s * 66, 60 + low)], -2.4, 1.6)
        f = a.bump(f, [(104 + s * 46, 34 + low), (104 + s * 56, 44 + low), (104 + s * 58, 58 + low)], -1.6, 2.0)
        a.commit(f, SKIN, cut=2)
    if pose == "down":  # what the dome has pressed into his back
        f = a.ell(104, 40, 50, 25, 34, 14)
        f = a.bump(f, [(104, 18), (104, 40), (104, 64)], -4.5, 2.0)
        for k in range(4):
            f = a.bump(f, [(96, 26 + k * 8), (104, 24 + k * 8), (112, 26 + k * 8)], 2.0, 1.8)
        for s in (-1, 1):
            f = a.bump(f, [(104 + s * 12, 24), (104 + s * 27, 34), (104 + s * 22, 52)], 3.0, 3.0)
            f = a.bump(f, [(104 + s * 14, 16 + 5), (104 + s * 30, 25), (104 + s * 44, 36)], -3.2, 1.5)
        a.commit(f, SKIN, cut=2)
    else:
        f = a.ell(104, 36, 34, 17, 22, 12)
        a.commit(f, SKIN, cut=2)
    a.spot = (84, 40, 130, 100, 0.5)
    a.shades.append((104, 84 if pose == "hold" else 96, 34, 26, 0.45))  # under the beard
    return a.render(gain=1.06, base=0.0, edge=4.5, cavity=0.04).outline("ink")


def bodies():
    save("atlas_body", [body("hold"), body("down")])


def limb():
    """Balls an arm is strung from, thick to thin: shoulder, upper arm, elbow, forearm, wrist, bracer."""
    fr = []
    for k, r in enumerate((14, 13, 12, 12, 11, 12)):
        a = Sculpt(32, 32)
        f = a.ell(16, 16, r, r, r)
        a.commit(f, GOLD[:-1] if k == 5 else SKIN, cut=0)
        fr.append(a.render(gain=1.06, base=0.0, edge=4.0))
    save("atlas_limb", fr)


def sitting():
    """Against the wall at last, arms on his knees."""
    w, h = 112, 116
    a = Sculpt(w, h)
    f = a.ell(56, 62, 34, 32, 26)
    a.commit(f, SKIN)
    a.tube([(30, 44), (46, 62), (70, 82)], lambda u: 9, CLOTH, 20)
    for s in (-1, 1):
        a.commit(a.ell(56 + s * 33, 50, 16, 15, 20, 6), SKIN)
        f = a.ell(56 + s * 26, 88, 21, 17, 26, 8)  # knees drawn up
        f = folds(a, f, [[(56 + s * (14 + k * 8), 78), (56 + s * (15 + k * 9), 92), (56 + s * (16 + k * 9), 106)] for k in range(3)])
        a.commit(f, CLOTH)
        f = a.ell(56 + s * 27, 107, 12, 7, 12, 16)
        a.commit(f, SKIN)
    a.commit(folds(a, a.ell(56, 98, 26, 13, 20, 2), [[(50, 90), (48, 108)], [(62, 90), (64, 108)]]), CLOTH)
    for s in (-1, 1):  # arms over the knees, hands hanging
        a.tube([(56 + s * 37, 52), (56 + s * 44, 70), (56 + s * 30, 84)], lambda u: 9.5 - 2 * u, SKIN, 24)
        a.tube([(56 + s * 36, 77), (56 + s * 31, 82)], lambda u: 8, GOLD[:-1], 28)
        for k in range(4):
            a.tube([(56 + s * (28 - k * 4), 86), (56 + s * (26 - k * 4), 94), (56 + s * (26 - k * 3.6), 100 - k)], lambda u: 3.2 - 0.6 * u, SKIN, 32)
    a.spot = (44, 40, 80, 90, 0.5)
    c = a.render(gain=1.06, base=0.0, edge=4.5, cavity=0.04).outline("ink")
    face, _ = head("rest", 0.86, w, h, 56 - 40 * 0.86, 2)
    c.paste(face.outline("ink"), 0, 0)
    save("atlas_sit", [c])


# ------------------------------------------------------------------ the dome
def beam():
    """The rim of the dome, with the lowest panes standing on it. 0 whole, 1 one end gone, 2 both ends and more panes gone."""
    fr = []
    w, h = 512, 56
    rng = random.Random(9)
    for state in range(3):
        c = Cv(w, h)
        cut = [0, 44, 60][state]
        for k in range(-1, 17):  # ribs lean in toward the crown of the dome
            x0, x1 = k * 32, (k + 1) * 32
            t0, t1 = 256 + (x0 - 256) * 0.86, 256 + (x1 - 256) * 0.86
            mid = (x0 + x1) / 2
            if abs(mid - 256) > 256 - cut:
                continue
            broken = (state == 2 and k in (3, 4, 11)) or (state == 1 and k == 12)
            tall = rng.randrange(12, 26) if broken else 0
            for y in range(tall, 40):
                u = y / 40
                a, b = t0 + (x0 - t0) * u, t1 + (x1 - t1) * u
                for x in range(int(a) + 1, int(b) + 1):
                    v = (x - a) / (b - a)
                    if broken and y < tall + 6 * abs(math.sin(x * 0.9 + k)) + 3:
                        continue
                    n = 1.2 + 1.3 * (1 - v) + 0.6 * math.sin(k * 1.7) - u * 0.5
                    if abs((v * 1.4 + u * 0.7) % 1 - 0.5) < 0.09:
                        n += 1.6
                    c.px(x, y, GLASS[max(0, min(4, int(n + dither(x, y))))])
        for k in range(0, 17):
            x = k * 32
            t = 256 + (x - 256) * 0.86
            if abs(x - 256) <= 256 - cut:
                c.limb(t, -2, x, 42, 2.4, 3.2, BRONZE)
        g = Cv(w, h)
        a, b = cut * 0.8, w - cut * 0.8
        for y in range(16):
            for x in range(int(a), int(b)):
                if min(x - a, b - x) < 5 * abs(math.sin(y * 1.3)) + (0 if state else -9):
                    continue
                n = [4, 3, 3, 0, 2, 3, 3, 3, 2, 2, 2, 1, 0, 2, 1, 0][y]
                g.px(x, 38 + y, BRONZE[n])
        for x in range(8, w, 16):
            if a + 8 < x < b - 8:
                g.blob(x, 46, 3.4, 3.4, GOLD[:-1])
        c.paste(g, 0, 0)
        c.outline("ink")
        fr.append(c)
    out = Image.new("RGBA", (w, h * 3), (0, 0, 0, 0))
    for i, c in enumerate(fr):
        out.paste(c.im, (0, i * h))
    out.save(os.path.join(OUT, "atlas_dome.png"))


def pillar():
    """Whole, cracked, and the capital alight. Bottom edge on the floor."""
    fr = []
    for state in range(3):
        c = Cv(32, 84)
        for y in range(18, 74):  # a fluted shaft
            wide = 9.4 + 1.2 * math.sin((y - 18) / 56 * math.pi)
            for x in range(32):
                u = (x + 0.5 - 16) / wide
                if abs(u) > 1:
                    continue
                n = 2.2 - u * 1.9 + 0.9 * math.cos(u * math.pi * 3.0) - 0.4 * abs(u)
                c.px(x, y, BRONZE[max(0, min(4, int(n + 0.5 + dither(x, y) * 0.5)))])
        for y, wide, tone in ((74, 12, "ag3"), (75, 12, "ag2"), (76, 13, "ag2"), (77, 13, "ag1"), (78, 15, "am4"), (79, 15, "am3"), (80, 15, "am2"), (81, 15, "am1"), (82, 15, "am0")):
            c.rect(16 - wide, y, wide * 2, 1, tone)
        for y, wide, tone in ((44, 11, "ag3"), (45, 11, "ag2"), (46, 11, "ag1")):
            c.rect(16 - wide, y, wide * 2, 1, tone)
        for s in (-1, 1):  # capital: two scrolls under a slab
            c.blob(16 + s * 9, 13, 5.4, 5.0, GOLD[:-1])
            c.ring(16 + s * 9, 13, 3.0, "ag0", 1)
        c.rect(8, 9, 16, 8, "ag2")
        c.rect(8, 9, 16, 2, "ag3")
        c.rect(2, 3, 28, 6, "ag2")
        c.rect(2, 3, 28, 2, "ag4")
        c.rect(2, 8, 28, 1, "ag0")
        if state == 2:
            c.rect(2, 3, 28, 4, "lemon")
            c.rect(2, 3, 28, 2, "white")
            for y in range(20, 74, 1):
                if c.p[12, y][3]:
                    c.px(12, y, "ag4")
                    c.px(13, y, "ag4")
        if state == 1:
            for pts in ([(10, 20), (15, 27), (12, 34), (18, 41)], [(23, 48), (17, 54), (21, 61), (14, 70)], [(20, 24), (22, 31)]):
                for p, q in zip(pts, pts[1:]):
                    c.line(*p, *q, "ab0")
                    c.line(p[0] + 1, p[1], q[0] + 1, q[1], "ab0")
                    c.line(p[0] + 2, p[1] + 1, q[0] + 2, q[1] + 1, "ab4")
            for x, y in ((25, 30), (6, 58), (24, 66)):
                c.rect(x, y, 3, 4, None)
        fr.append(c.outline("ink"))
    save("atlas_pillar", fr)
    c = Cv(36, 28)  # the lid it comes out of
    c.blob(18, 14, 17, 12.5, ["am1", "am3"])
    c.blob(18, 14, 14.5, 10.4, ["ab0", "ab1"])
    c.blob(18, 13.4, 13.2, 9.2, ["ab1", "ab2", "ab3"])
    for k in range(8):
        t = k / 8 * TAU + 0.2
        c.line(18, 13.4, 18 + math.cos(t) * 12, 13.4 + math.sin(t) * 8.4, "ab1")
    c.blob(18, 13.4, 4.2, 3.2, GOLD[:-1])
    save("atlas_socket", [c.outline("al1")])


def shards(c, rng, n, x0, y0, x1, y1, big=9):
    for _ in range(n):
        x, y, r = rng.uniform(x0, x1), rng.uniform(y0, y1), rng.uniform(big * 0.5, big)
        t = rng.uniform(0, TAU)
        pts = [(x + math.cos(t + q) * r * rng.uniform(0.6, 1.2), y + math.sin(t + q) * r * rng.uniform(0.4, 0.9)) for q in (0, 1.9, 3.6, 4.9)]
        tone = rng.randrange(1, 4)
        c.poly([(px + 1, py + 2) for px, py in pts], "al0")
        c.poly(pts, GLASS[tone], GLASS[tone + 1])
        c.line(pts[0][0], pts[0][1], pts[2][0], pts[2][1], GLASS[min(4, tone + 1)])


def rib(c, pts, r):
    p = curve(pts, 6)
    for (x0, y0), (x1, y1) in zip(p, p[1:]):
        c.limb(x0, y0, x1, y1, r, r, BRONZE)


def heap(w, h, inner):
    """A part of the dome lying on the floor. inner(x, y) is how far inside its ragged edge a pixel is."""
    rng = random.Random(w)
    c = Cv(w, h)
    for y in range(h):
        for x in range(w):
            d = inner(x, y)
            if d > 0:
                c.px(x, y, "al0" if d < 2 else ("al1", "al1", "al2", "am0")[min(3, int((math.sin(x * 0.7) * math.cos(y * 0.53) + 1) * 1.3 + dither(x, y) * 0.8 + 0.4))])
    area = w * h
    g = Cv(w, h)
    shards(g, rng, area // 190, 4, 4, w - 4, h - 4, 11)
    if h > w:  # ribs, still in a curve
        for k in range(6):
            y = 14 + k * h / 6
            rib(g, [(-4, y + 10), (w * 0.5, y - 4), (w - 7, y + 12)], 3.4)
        rib(g, [(w - 9, 4), (w - 13, h * 0.3), (w - 8, h * 0.62), (w - 12, h - 5)], 4.6)
        for k in range(10):
            g.blob(w - 11, 14 + k * h / 10, 3, 3, GOLD[:-1])
    else:
        for k in range(9):
            x = 16 + k * w / 9
            rib(g, [(x + 12, h + 4), (x - 4, h * 0.5), (x + 10, 7)], 3.4)
        rib(g, [(4, 10), (w * 0.3, 14), (w * 0.62, 9), (w - 5, 13)], 4.6)
        for k in range(16):
            g.blob(14 + k * w / 16, 12, 3, 3, GOLD[:-1])
    shards(g, rng, area // 480, 6, 6, w - 6, h - 6, 8)
    g.outline("ink")
    for y in range(h):
        for x in range(w):
            if g.p[x, y][3] and inner(x, y) > -1:
                c.p[x, y] = g.p[x, y]
    return c


def rubble():
    rag = lambda t: 2.2 * math.sin(t * 0.31) + 1.8 * math.sin(t * 0.83 + 1)
    save("atlas_heap_side", [heap(52, 232, lambda x, y: 49 + rag(y) - x)])
    save("atlas_heap_low", [heap(356, 40, lambda x, y: y - 3 - rag(x))])


def glass():
    """A pane on its way down: three turns, then lying broken."""
    fr = []
    for k, (rx, ry) in enumerate(((9, 15), (13, 11), (5, 16))):
        c = Cv(32, 36)
        t = 0.5 + k * 0.8
        pts = [(16 + math.cos(t + q) * rx * m, 17 + math.sin(t + q) * ry * m) for q, m in ((0, 1), (1.4, 0.75), (2.6, 1), (4.0, 0.8), (5.1, 0.95))]
        c.poly(pts, "tg2", "tg4")
        c.line(*pts[0], *pts[2], "tg4")
        c.line(*pts[1], *pts[3], "tg3")
        c.line(*pts[3], *pts[4], "tg1")
        fr.append(c.outline("al1"))
    c = Cv(32, 36)
    shards(c, random.Random(4), 7, 6, 14, 26, 28, 6)
    fr.append(c)
    save("atlas_glass", fr)


def boulder():
    """A drum of a broken column, rolling. Eight turns."""
    fr = []
    for k in range(8):
        a = Sculpt(36, 36)
        f = a.ell(18, 18, 14.5, 14.5, 15)
        rng = random.Random(3)
        for i in range(9):
            t, r = rng.uniform(0, TAU) + k / 8 * TAU, rng.uniform(3, 12)
            x, y = 18 + math.cos(t) * r, 18 + math.sin(t) * r
            f = a.bump(f, [(x, y), (x + math.cos(t * 3 + 1) * 6, y + math.sin(t * 3 + 1) * 6)], -4.0, 1.2)
        a.commit(f, ["am0", "am0", "am1", "am2", "am3", "am4"])
        c = a.render(gain=1.0, base=-0.02, edge=5.0, cavity=0.03)
        for i in range(8):  # a band of gold round it
            t = k / 8 * TAU
            u = (i - 3.5) * 3.4
            X, Y = 18 + math.cos(t) * u - math.sin(t) * 5, 18 + math.sin(t) * u + math.cos(t) * 5
            if math.hypot(X - 18, Y - 18) < 13:
                c.rect(X - 1, Y - 1, 3, 2, "ag2" if i % 2 else "ag3")
        fr.append(c.outline("ink"))
    save("atlas_boulder", fr)


# ------------------------------------------------------------------ sheets shared with the others
def portrait_atlas():
    c = Cv(112, 96)
    for y in range(96):  # the city's light through the panes behind him
        for x in range(112):
            n = 1.1 + 1.5 * (1 - y / 96) + 0.7 * math.sin((x - 56) / (18 + y * 0.12)) + dither(x, y) * 1.3
            c.px(x, y, GLASS[max(0, min(4, int(n)))])
    for k in range(-3, 4):
        c.limb(56 + k * 17, -2, 56 + k * 27, 98, 1.6, 2.6, BRONZE)
    for y in range(13):  # the rim of the dome, on his neck
        for x in range(112):
            c.px(x, 9 + y, BRONZE[[4, 3, 3, 0, 2, 3, 3, 2, 2, 1, 0, 1, 0][y]])
    c.rect(0, 8, 112, 1, "ink")
    c.rect(0, 22, 112, 1, "ink")
    for x in range(4, 112, 14):
        c.blob(x, 15.5, 2.8, 2.8, GOLD[:-1])
    p = HANDS["hold"]
    s, ox, oy = fit(p, 44, 60, 0.6)
    a = big_hand(**p, scale=s, w=44, h=60, ox=ox, oy=oy)
    a.spot = (34, 24, 56, 56, 0.35)
    h = a.render(gain=1.06, base=0.0, edge=4.0, cavity=0.045).outline("ink")
    c.paste(h, 77, 1)
    c.paste(h.flip(), -8, 1)
    c.paste(body("hold", 1.0, 112, 96, -48, 18), 0, 0)
    face, _ = head("weary", 1.0, 112, 96, 16, 2)
    c.paste(face.outline("ink"), 0, 0)
    return c


def burdened():
    """A small anchor under a big stone."""
    c = Cv(12, 12)
    c.art(1, 1, ["..ssssss..", ".swwwwwss.", ".sswwssss.", "..ssssss..", "....gg....", "..gggggg..", "....gg....", ".g..gg..g.", ".gg.gg.gg.", "..gggggg.."],
          {"s": "steel", "w": "silver", "g": "gold"})
    return c.outline()


def shared():
    """Frame 12 of both sheets. Frames before it that aren't there yet get something plain to keep their place."""
    for name, w, frame in (("portraits", 112, portrait_atlas()), ("weaknesses", 12, burdened())):
        im = Image.open(os.path.join(OUT, name + ".png"))
        have, later = im.width // w, []
        blank = Cv(w, im.height)
        blank.rect(0, 0, w, im.height, "deep")
        if have > 13:  # whoever comes after him stays too
            for k in range(13, have):
                c = Cv(w, im.height)
                c.paste(im.convert("RGBA").crop((k * w, 0, (k + 1) * w, im.height)), 0, 0)
                later.append(c)
        keep = min(have, 12)
        extend(name, w, keep, [blank] * (12 - keep) + [frame] + later)


if __name__ == "__main__":
    for f in (heads, hands, bodies, limb, sitting, beam, pillar, rubble, glass, boulder, shared):
        f()
