"""The Countess, the Lantern, and what the bosses bring with them. Runs last: it adds portraits to a sheet the others write."""
import math
import os
import random
import numpy as np
from PIL import Image
from pix import Cv, RGB, curve
from make_world import OUT, TAU, alpha, save
from make_extra import backdrop, dither
from make_sleeper import Sculpt, extend


# ------------------------------------------------------------------ icons
def weaknesses():
    fr = []
    c = Cv(12, 12)  # leaden: ball and chain
    c.blob(7.2, 7.4, 4.0, 4.0, ["ink", "deep", "iron", "steel", "silver"])
    c.px(5, 5, "white")
    for x, y in ((3, 3), (1, 1), (1, 3), (3, 1)):
        c.px(x, y, "silver")
    c.px(2, 1, "silver")
    c.px(2, 3, "silver")
    c.px(4, 4, "silver")
    fr.append(c.outline())
    c = Cv(12, 12)  # bleeding
    c.poly([(6, 0.6), (9.6, 6.4), (9.4, 9), (6, 11.2), (2.6, 9), (2.4, 6.4)], "red")
    c.rect(4, 6, 1, 3, "pink")
    c.rect(8, 7, 1, 2, "blood")
    fr.append(c.outline())
    c = Cv(12, 12)  # brittle: a cracked pearl
    c.blob(6, 6, 4.9, 4.9, ["silver", "bone", "cream", "white"])
    for x, y in ((6, 1), (5, 2), (6, 3), (7, 4), (6, 5), (5, 6), (4, 7), (5, 8), (6, 9), (6, 10), (8, 5), (9, 6), (3, 6)):
        c.px(x, y, "ink")
    fr.append(c.outline())
    c = Cv(12, 12)  # drawn: arrows into a light
    c.blob(8, 6, 3.3, 3.3, ["orange", "gold", "lemon", "white"])
    for x, h in ((1, 3), (2, 2), (3, 1)):
        c.rect(x, 6 - h, 1, 1, "white")
        c.rect(x, 5 + h, 1, 1, "white")
    c.rect(1, 5, 3, 2, "white")
    fr.append(c.outline())
    c = Cv(12, 12)  # waterlogged: a dripping link
    c.rect(2, 2, 8, 4, "silver")
    c.rect(4, 3, 4, 2, None)
    c.rect(2, 5, 8, 1, "steel")
    c.poly([(6, 5.6), (8.4, 8.4), (7.6, 11), (4.4, 11), (3.6, 8.4)], "sky")
    c.rect(4, 8, 1, 2, "white")
    fr.append(c.outline())
    c = Cv(12, 12)  # dread: it looks at you
    c.poly([(0.6, 6), (4, 2.6), (8, 2.6), (11.4, 6), (8, 9.6), (4, 9.6)], "lime")
    c.blob(6, 6, 2.6, 2.6, ["leaf", "lemon"])
    c.rect(3, 6, 6, 1, "ink")
    c.rect(4, 5, 4, 2, "ink")
    fr.append(c.outline())
    save("weaknesses", fr)


def skills():
    fr = []
    c = Cv(16, 16)  # roll: the helmet going over
    for k in range(15):  # the way it turns
        a = math.radians(118 + k * 11)
        c.px(8 + math.cos(a) * 7.0, 8.4 + math.sin(a) * 7.0, "white" if k > 9 else "sky")
    c.poly([(8, 0), (13, 2), (8.6, 5)], "white")
    c.blob(8.8, 9, 5.4, 5.2, "brass", bias=0.06)
    c.blob(9.4, 9.8, 3.2, 3.0, ["ink", "ink"])
    c.rect(8, 8, 1, 2, "mint")
    c.rect(10, 10, 1, 2, "mint")
    fr.append(c.outline())
    c = Cv(16, 16)  # zip: along the chain
    for x, y in ((3.0, 12.6), (7.4, 8.4)):
        c.ring(x + .5, y + .2, 2.8, "silver", 1.3)
    c.poly([(8.6, 1), (15, 1), (15, 7.4)], "gold", "lemon")
    c.limb(9, 7, 11.6, 4.4, 1.2, 1.2, "gold", 0.1)
    for x, y, l in ((1, 6, 4), (3, 3, 4), (10, 12, 4)):
        c.line(x, y + l - 1, x + l - 1, y, "sky")
    fr.append(c.outline())
    c = Cv(16, 16)  # whale: the tail going down
    for s in (-1, 1):
        c.poly([(8, 7.6), (8 + s * 3, 3.4), (8 + s * 7.6, 1), (8 + s * 6.6, 5), (8 + s * 3.4, 8), (8, 9.4)], "foam" if s < 0 else "sea", "mint")
    c.poly([(6.6, 6.6), (9.4, 6.6), (11, 14), (5, 14)], "foam", "mint")
    c.rect(9, 8, 1, 6, "sea")
    for x in range(1, 15):
        c.rect(x, 13 + (x // 2) % 2, 1, 2, "white" if (x // 2) % 2 else "sky")
    fr.append(c.outline())
    save("skills", fr)


TONES = {
    "ve0": "10060f", "ve1": "220918", "ve2": "3d0e22", "ve3": "63162d", "ve4": "922539", "ve5": "c4454a", "ve6": "ee8276",
    "li0": "2a1230", "li1": "56234c", "li2": "8c3f64", "li3": "c06f82", "li4": "e6a8a4",
    "hi0": "05060c", "hi1": "0d0e17", "hi2": "191824", "hi3": "25222e", "hi4": "37313c", "hi5": "50464c", "hi6": "74645e", "hi7": "9c8871",
    "gl0": "1f3a4a", "gl1": "44707e", "gl2": "86b4b6", "gl3": "cdeae0",
    "bl0": "15306e", "bl1": "2a63c0", "bl2": "4fa6f0", "bl3": "a6e4ff",
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
VELVET = ["ve0", "ve0", "ve1", "ve1", "ve2", "ve3", "ve4", "ve5"]
SLEEVE = ["ve0", "ve1", "ve2", "ve3", "ve4", "ve5"]
FACE = ["li0", "li1", "li2", "li3", "li4", "cream"]
LINING = ["li0", "li1", "li2", "li3", "li4"]
LACE = ["steel", "silver", "bone", "cream", "white"]
HIDE = ["hi0", "hi1", "hi2", "hi3", "hi4", "hi5", "hi6", "hi7"]
GLASS = ["gl0", "gl1", "gl2", "gl3", "white"]
BLUE = ["bl0", "bl1", "bl2", "bl3", "white"]


# ------------------------------------------------------------------ the Countess
def spine(c, x, y, ang, l):
    """A pale soft spine: root, shaft, bright tip."""
    for k in range(int(l)):
        c.px(x + math.cos(ang) * k, y + math.sin(ang) * k, "li3" if k < l * 0.35 else "bone" if k < l - 1.5 else "white")


def cloak(a, arms, ramp, z, sag=0.1, skip=None, reach=0.94):
    """Skin stretched between neighbouring arms. Returns the hem as points, for the lace."""
    near = np.full(a.X.shape, 99.0)
    for p in arms:
        near = np.minimum(near, a.dist(p)[0])
    rng = random.Random(9)
    hems = []
    for i in range(len(arms) - 1):
        if i == skip:
            continue
        A, B = curve(arms[i], 8), curve(arms[i + 1], 8)
        cx, cy = arms[0][0]
        A, B = A[:int(len(A) * reach)], B[:int(len(B) * reach)]
        (x0, y0), (x1, y1) = A[-1], B[-1]
        rim = []
        for k in range(1, 12):
            t = k / 12
            j = sag * 4 * t * (1 - t) + (0.09 if rng.random() < 0.10 else 0)
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            rim.append((x + (cx - x) * j, y + (cy - y) * j))
        a.commit(z - 8 * (1 - np.exp(-near / 4)), ramp, cut=-900, mask=a.polygon(A + rim + B[::-1]))
        hems.append(rim)
    return hems


def lace(c, hems, a, away=1.0):
    """Two rows of tattered trim along the hem."""
    k = 0
    for rim in hems:
        for (x0, y0), (x1, y1) in zip(rim, rim[1:]):
            for q in range(3):
                x, y = a.at(x0 + (x1 - x0) * q / 3, y0 + (y1 - y0) * q / 3)
                k += 1
                if (k * 7) % 31 < 4:
                    continue  # torn off here
                c.px(x, y, "bone" if k % 3 else "cream")
                if k % 3 == 0:
                    c.px(x, y + away, "silver")


def lady_head(a, x, y, tilt, s=1.0):
    """A dark mantle piled up like hair, two fins behind it like a fan, and the pale face in front."""
    ca, sa = math.cos(tilt), math.sin(tilt)
    P = lambda u, v: (x + (u * ca - v * sa) * s, y + (u * sa + v * ca) * s)
    for sd in (-1, 1):
        fan = [P(sd * 5, -7)]
        for t in range(11):
            q = -math.pi / 2 + sd * (0.30 + t * 0.155)
            r = (16.5 if t % 2 else 13.8) * (1.0 if sd < 0 else 0.9)
            fan.append(P(sd * 5 + math.cos(q) * r, -7 + math.sin(q) * r))
        w = np.arctan2(a.Y - fan[0][1], a.X - fan[0][0]) - tilt
        a.commit(np.sin(w * 20) * 1.1 * s, SLEEVE, cut=-900, mask=a.polygon(fan))
    f = a.ell(*P(-1, -9), 8.6 * s, 9.5 * s, 12 * s, 8 * s, tilt)
    f = smooth(f, a.ell(*P(-3, -16), 6.6 * s, 6.2 * s, 10 * s, 8 * s, tilt - 0.3), 5 * s)
    f = smooth(f, a.ell(*P(-6, -21), 3.6 * s, 3.2 * s, 7 * s, 8 * s, tilt - 0.6), 4 * s)
    for d in (-4.4, 0, 4.4):  # combed back
        f = a.bump(f, [P(d, -4), P(d * 0.8 - 1.4, -12), P(d * 0.4 - 4.4, -20)], -2.0 * s, 0.9 * s)
    a.commit(f, VELVET[1:] + ["ve6"])
    a.commit(smooth(a.ell(*P(1, 0.4), 8.8 * s, 6.8 * s, 9 * s, 15 * s, tilt), a.ell(*P(1.4, 5), 5 * s, 4.6 * s, 7 * s, 14 * s, tilt), 4 * s), FACE)
    return P


def smooth(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return a * (1 - h) + b * h + k * h * (1 - h)


def ruff(c, x, y, rx, ry, rot=0.0, front=False, n=None):
    """A starched ruff in pleats. The front half is drawn over the chin, the back half behind the head."""
    g = Cv(c.w, c.h)
    n = n or max(18, int(rx * 1.7))
    for yy in range(c.h):
        for xx in range(c.w):
            dx, dy = xx + .5 - x, yy + .5 - y
            u, v = (dx * math.cos(rot) + dy * math.sin(rot)) / rx, (-dx * math.sin(rot) + dy * math.cos(rot)) / ry
            if front and v < 0.12:
                continue
            q = math.atan2(v, u) / TAU * n
            d = math.hypot(u, v)
            if d > 0.90 + 0.12 * (int(q + n) % 2):
                continue
            pleat = (q + n) % 1
            col = "white" if pleat < 0.36 else "cream" if pleat < 0.62 else "silver"
            if d < 0.55:
                col = {"white": "bone", "cream": "silver", "silver": "steel"}[col]
            elif d > 0.84:
                col = "white" if col != "silver" else "bone"
            g.px(xx, yy, col)
    c.paste(g.outline("ve0"), 0, 0)


def lady_eyes(c, P, a, mood):
    """Enormous, blue and unimpressed. mood: calm, wide, sharp, shut."""
    for u, v, r in ((-3.4, 0.0, 3.7), (5.4, -0.2, 3.1)):
        X, Y = a.at(*P(u, v))
        q = r * a.s
        ry = q * {"calm": 1.0, "wide": 1.2, "sharp": 0.74, "shut": 0.7}[mood]
        c.blob(X, Y, q + 0.8, ry + 0.8, ["ve0", "ve0"])
        if mood == "shut":
            for k in range(-2, 3):
                c.px(X + k, Y + 1 - abs(k) * 0.5, "bl1")
            continue
        c.blob(X, Y, q, ry, ["bl0", "bl1", "bl2", "bl2", "bl3"])
        c.rect(X, Y - ry * 0.45, 1, max(2, ry * 0.95), "ink")
        c.rect(X - q * 0.55, Y - ry * 0.55, 1, 1, "white")
        for k in range(int(-q - 1), int(q + 2)):  # a heavy lid
            for d in range(1 if mood == "wide" else 2):
                c.px(X + k, Y - ry * 0.72 - 1 + abs(k) * 0.3 + d, "ve0" if d else "li2")
        c.px(X + (q + 1.4) * (1 if u > 0 else -1), Y - ry * 0.9, "ve0")
    if mood != "shut":
        c.rect(*a.at(*P(1.6, 5)), 2, 1, "ve2")  # the smallest mouth


def tips(c, pts, bright=True):
    """Her fingertips, each a little lamp."""
    for x, y in pts:
        if bright:
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    if math.hypot(dx, dy) < 3.3 and not c.get(int(x + dx), int(y + dy))[3]:
                        alpha(c, x + dx, y + dy, "bl2", 70)
        c.blob(x, y, 1.7, 1.7, ["bl1", "bl2", "bl3", "white"] if bright else ["bl0", "bl0", "bl1"])


def sleeve(c, pts, r=1.9):
    """A free arm, slim as a glove."""
    g = Cv(c.w, c.h)
    g.tube(pts, lambda u: r - u * 0.7, SLEEVE, bias=0.06)
    c.paste(g.outline("ve0"), 0, 0)


def countess(pose, i=0):
    a = Sculpt(80, 80)
    ph = i / 4 * TAU
    c = Cv(80, 80)
    if pose in ("hover", "glide", "stun"):
        if pose == "hover":
            b = math.sin(ph) * 1.3
            hip, head, tilt, neck, mood = (40, 41 + b), (41, 28 + b), 0.04, (41, 37 + b, 12.5, 4.4, 0.0), "calm"
            arms = []
            for k in range(8):
                t = k / 7 * 2 - 1
                w = math.sin(ph - 1.0 - abs(t) * 1.4)
                arms.append([hip, (40 + t * 8, 48 + b), (40 + t * 17 + w * 0.6, 60), (40 + t * 27 + w * 1.8, 75 - abs(t) ** 2 * 5 + w)])
            free = [[(36, 41 + b), (26, 46 + b), (17, 40 + b), (12, 32 + math.sin(ph + 1) * 1.6)], [(46, 41 + b), (55, 47 + b), (64, 44 + b), (71, 37 + math.sin(ph) * 1.6)]]
            front = 4
        elif pose == "glide":
            hip, head, tilt, neck, mood = (42, 45), (54, 41), 0.72, (47, 43, 12, 4.2, 1.05), "sharp"
            arms = []
            for k in range(8):
                t = k / 7 * 2 - 1
                arms.append([hip, (32, 44 + t * 7), (19, 44 + t * 17), (5 + abs(t) * 6, 46 + t * 27 + math.sin(k * 1.7) * 1.4)])
            free = [[(45, 48), (53, 58), (63, 60), (72, 56)]]
            front = None
        else:
            hip, head, tilt, neck, mood = (42, 60), (32, 50), -0.55, (37, 57, 12.5, 4.6, -0.35), "shut"
            arms = []
            for k in range(8):
                t = k / 7 * 2 - 1
                arms.append([hip, (42 + t * 13, 61), (41 + t * 25, 67 + (1 - abs(t)) * 3), (40 + t * 35, 73 + (1 - abs(t)) * 4)])
            free = [[(38, 60), (24, 62), (12, 66), (5, 72)]]
            front = None
        if front is not None:  # the gown is open in front: pale lining, soft spines
            cloak(a, arms[front - 1:front + 2], LINING, 0, 0.02)
        hems = cloak(a, arms, VELVET, 14, 0.10 if pose != "glide" else 0.16, front)
        for p in arms:
            a.tube(p, lambda u: 1.9 - u * 0.9, SLEEVE, 14, per=8)
        a.commit(a.ell(hip[0], hip[1] - (1 if pose == "hover" else 0), 6, 6, 9, 14), SLEEVE)
        gown = a.render(gain=1.06, base=0.0, edge=3.0, violet=0)
        if front is not None:
            for x, y in ((45, 55), (48, 59), (46, 63), (50, 66), (48, 70)):
                spine(gown, x, y + b * 0.4, 1.35 + (x - 46) * 0.12, 4)
        lace(gown, hems, a)
        h = Sculpt(80, 80)
        P = lady_head(h, *head, tilt)
        face = h.render(gain=1.06, base=0.02, edge=3.0, violet=0)
        lady_eyes(face, P, h, mood)
        c.paste(gown.outline("ve0"), 0, 0)
        ruff(c, *neck)
        c.paste(face.outline("ve0"), 0, 0)
        ruff(c, *neck, front=True) if pose != "glide" else None
        for p in free:
            sleeve(c, p)
        tips(c, [p[-1] for p in arms] + [p[-1] for p in free], pose != "stun")
        return c
    if pose == "raise":  # drawn up over her head: the lining comes into view
        hip = (40, 52)
        arms = []
        for k in range(8):
            t = k / 7 * 2 - 1
            arms.append([hip, (40 + t * 24, 50 - (1 - abs(t)) * 9), (40 + t * 32, 27 - (1 - abs(t)) * 7), (40 + t * 25, 8 + abs(t) * 5 - (k % 2) * 2)])
        hems = cloak(a, arms, LINING[:4], 2, 0.10)
        for p in arms:
            a.tube(p, lambda u: 2.0 - u * 1.0, SLEEVE, 5, per=8)
        c = a.render(gain=0.92, base=-0.03, edge=3.0, violet=0)
        for p in arms:
            path = curve(p, 8)
            for k in range(8, len(path) - 3, 3):
                x, y = path[k]
                for d in (-1, 1):
                    spine(c, x + d * 1.6, y, -math.pi / 2 + d * 0.8, 4)
        lace(c, hems, a, -1)
        c.outline("ve0")
        g = Sculpt(80, 80)
        gown = [[(40, 50), (40 + t * 7, 60), (40 + t * 16, 76 - abs(t) * 2)] for t in (-1, -0.5, 0, 0.5, 1)]
        gh = cloak(g, gown, VELVET, 14, 0.06, reach=1.0)
        gg = g.render(gain=1.06, edge=3.0, violet=0)
        lace(gg, gh, g)
        c.paste(gg.outline("ve0"), 0, 0)
        ruff(c, 40, 49, 13, 4.6)
        h = Sculpt(80, 80)
        P = lady_head(h, 40, 40, 0.0)
        face = h.render(gain=1.06, base=0.02, edge=3.0, violet=0)
        lady_eyes(face, P, h, "wide")
        c.paste(face.outline("ve0"), 0, 0)
        ruff(c, 40, 49, 13, 4.6, front=True)
        tips(c, [p[-1] for p in arms])
        return c
    # turned inside out: a cage of spines
    cx, cy = 40, 44
    f = a.ell(cx, cy, 24, 29, 26)
    f = smooth(f, a.ell(cx, cy - 25, 8, 11, 18), 6)
    ribs = [[(cx + t * 3, cy - 33), (cx + t * 15, cy - 20), (cx + t * 25, cy + 2), (cx + t * 14, cy + 28)] for t in [(k - 4) / 4 for k in range(9)]]
    for p in ribs:
        f = a.bump(f, p, 4.0, 1.9)
    a.commit(f, LINING)
    for k in range(8):  # arms wound into a topknot
        t = (k - 3.5) / 3.5
        a.tube([(cx + t * 6, cy - 25), (cx - t * 3, cy - 33), (cx + t * 9, cy - 41 + abs(t) * 5)], lambda u: 2.1 - u * 0.9, SLEEVE, 26 + (k % 3), per=8)
    c = a.render(gain=1.02, base=-0.02, edge=4.0, violet=0).outline("ve0")
    out = Cv(80, 80)
    for k in range(34):  # spines all round the rim
        t = k / 34 * TAU
        if abs(t - TAU * 0.75) < 0.5:
            continue
        l = 9 if k % 2 else 5.5
        out.tube([(cx + math.cos(t) * 23, cy + math.sin(t) * 28), (cx + math.cos(t) * (23 + l), cy + math.sin(t) * (28 + l * (0.72 if t > math.pi else 0.55)))], lambda u: 1.5 - u * 1.2, ["li2", "bone", "cream", "white"], bias=0.1)
    out.outline("ve0")
    c = out.paste(c, 0, 0)
    for r, p in enumerate(ribs):  # and standing out along every rib
        path = curve(p, 8)
        for k in range(8 + r % 2 * 2, len(path) - 2, 4):
            x, y = path[k]
            dx, dy = (x - cx) / 25, (y - cy) / 30
            if math.hypot(dx, dy) < 0.34:  # pointing straight at you
                c.rect(x, y, 2, 2, "white")
                c.px(x + 1, y + 1, "bone")
                c.rect(x, y + 2, 2, 1, "li0")
            else:
                c.px(x + 1, y + 1, "li0")
                spine(c, x, y, math.atan2(dy, dx), 5)
    if pose == "shut":
        for k in range(-10, 11):  # one crack, and she is watching through it
            w = 3.2 * (1 - (k / 10.5) ** 2)
            for d in range(int(-w), int(w) + 1):
                c.px(cx + 4 + d + k * 0.12, cy - 4 + k, "ink")
        c.blob(cx + 4, cy - 5, 2.8, 4.4, ["bl0", "bl1", "bl2", "bl3"])
        c.rect(cx + 4, cy - 7, 1, 5, "ink")
        c.px(cx + 2, cy - 7, "white")
    else:  # from behind it hangs open
        g = Sculpt(80, 80)
        hole = g.polygon([(cx, 17), (cx - 9, 31), (cx - 13, 50), (cx - 9, 67), (cx, 73), (cx + 9, 67), (cx + 13, 50), (cx + 9, 31)])
        b = smooth(g.ell(cx, 42, 8.5, 13, 13), g.ell(cx, 59, 11, 13, 12), 5)
        g.commit(np.full(g.X.shape, -12.0), ["ve0", "ve0"], cut=-900, mask=hole)
        g.commit(b, SLEEVE, cut=-4, mask=hole)
        c.paste(g.render(gain=1.0, edge=4.0, violet=0), 0, 0)
        for y in range(36, 68):  # the lacing has come loose and the soft flesh shows through
            w = 1.4 + 3.4 * math.sin((y - 36) / 32 * math.pi)
            for x in range(int(cx - w), int(cx + w) + 1):
                e = abs(x + .5 - cx) / w
                c.px(x, y, "red" if e > 0.8 else "coral" if e > 0.45 else "pink")
        for k in range(6):
            y = 38 + k * 5
            for q in range(-4, 5):
                c.px(cx + q, y + q * (0.5 if k % 2 else -0.5), "cream")
            for sd in (-1, 1):
                c.px(cx + sd * 5, y + sd * (2 if k % 2 else -2), "gold")
        ruff(c, cx, 32, 9, 3.2)
        for sd in (-1, 1):
            for x, y in curve([(cx, 17), (cx + sd * 9, 31), (cx + sd * 13, 50), (cx + sd * 9, 67), (cx, 73)], 10):
                c.px(x, y, "li4")
                c.px(x - sd, y, "ve0")
    tips(c, [(cx + (k - 3.5) / 3.5 * 9, cy - 41 + abs((k - 3.5) / 3.5) * 5) for k in range(8)])
    return c


def countess_sheet():
    save("countess", [countess("hover", i) for i in range(4)] + [countess(p) for p in ("raise", "glide", "shut", "back", "stun")])
    fr = []
    for k in (0, 1):
        c = Cv(10, 10)
        for y in range(10):
            for x in range(10):
                d = math.hypot(x + .5 - 5, y + .5 - 5)
                if d < 5 - k:
                    alpha(c, x, y, "bl2", 80 if d > 3.6 - k else 150)
        c.blob(5, 5, 3.0 - k * 0.7, 3.0 - k * 0.7, ["bl1", "bl2", "bl3", "white"] if not k else ["bl0", "bl1", "bl2"])
        fr.append(c)
    save("countess_light", fr)


# ------------------------------------------------------------------ the Lantern
JAWS = {  # how far the upper and lower jaw have turned about the hinge, and how the tail lies
    "swim": (0, 0, 0), "clench": (7, -13, -3), "bite": (-36, 10, 6), "trawl": (-24, 12, 0), "blind": (-14, 9, -11),
}
HINGE = (54, 62)
UPPER = [(54, 62), (62, 48), (78, 39), (94, 37), (106, 42)]
LOWER = [(54, 62), (68, 74), (88, 76), (106, 68), (117, 51)]
RODS = {"swim": [(66, 22), (70, 7), (94, 3), (118, 13)], "clench": [(68, 25), (66, 6), (90, 1), (116, 9)], "bite": [(46, 17), (50, 5), (74, 1), (102, 6)],
        "trawl": [(54, 19), (62, 5), (92, 3), (118, 16)], "blind": [(58, 20), (46, 8), (28, 8), (18, 24)]}


def turned(p, deg):
    t = math.radians(deg)
    x, y = p[0] - HINGE[0], p[1] - HINGE[1]
    return HINGE[0] + x * math.cos(t) - y * math.sin(t), HINGE[1] + x * math.sin(t) + y * math.cos(t)


def gape(pose, i=0):
    """Upper and lower lip as smooth curves from the hinge out."""
    up, dn, _ = JAWS[pose]
    if pose == "swim":
        dn += math.sin(i / 4 * TAU) * 3
    return curve([turned(p, up) for p in UPPER], 10), curve([turned(p, dn) for p in LOWER], 10), up


def needles(pose, i=0):
    """Every tooth as (root, tip, width, far side?). Like old fence posts: no two alike, none quite upright."""
    top, low, _ = gape(pose, i)
    out = []
    for far in (True, False):
        rng = random.Random(5 if far else 12)
        for lip, sd, n in ((low, -1, 13), (top, 1, 11)):
            for k in range(n):
                t = 0.24 + 0.76 * (k + rng.uniform(-0.3, 0.3)) / (n - 1)
                j = max(1, min(len(lip) - 2, int(t * (len(lip) - 1))))
                (x0, y0), (x1, y1) = lip[j - 1], lip[j + 1]
                l = math.hypot(x1 - x0, y1 - y0) or 1
                nx, ny = -(y1 - y0) / l * -sd, (x1 - x0) / l * -sd
                if ny * sd < 0:
                    nx, ny = -nx, -ny
                if far and sd > 0 and t < 0.4:
                    continue
                h = rng.uniform(0.55, 1.0) * (27 if sd < 0 else 19) * (0.45 + 0.75 * math.sin(min(1, t) * 2.3))
                if k % 4 == 1:
                    h *= 0.45
                if far:
                    h *= 0.55
                lean = rng.uniform(-0.30, 0.12)
                tx, ty = nx * math.cos(lean) - ny * math.sin(lean), nx * math.sin(lean) + ny * math.cos(lean)
                rx, ry = lip[j][0] + (4 if far else 0), lip[j][1] + (sd * -1 if far else sd * -0.5)
                bow = rng.uniform(-1.5, 1.5)
                out.append(((rx, ry), (rx + tx * h * 0.55 + bow, ry + ty * h * 0.55), (rx + tx * h - 1.5, ry + ty * h), rng.uniform(1.1, 1.9) * (0.7 if far else 1), far))
    return out


def tooth(c, a, q, ramp, bias=0.0):
    (r, m, t, w, _) = q
    s = a.s
    c.tube([a.at(*r), a.at(*m), a.at(*t)], lambda u: max(0.45, w * s * (1 - u * 0.8)), ramp, bias=bias)


FIT = dict(scale=0.89, ox=6.0, oy=3.0)  # keeps every pose inside the frame


def lantern_body(pose, i=0, scale=FIT["scale"], w=128, h=96, ox=FIT["ox"], oy=FIT["oy"]):
    a = Sculpt(w, h, scale, ox, oy)
    top, low, up = gape(pose, i)
    ph = i / 4 * TAU
    sw = JAWS[pose][2] if pose != "swim" else math.sin(ph) * 5
    T = lambda x, y, k=0.75: turned((x, y), up * k)
    rng = random.Random(21)
    root = (15, 52 + sw * 0.4)
    fan = [root] + [(1 + abs(k - 2) * 1.2 + (k % 2) * 4, 52 + sw + (k - 2.5) * 9) for k in range(6)]
    ang = np.arctan2(a.Y - root[1], a.X - root[0])
    a.commit(np.sin(ang * 26) * 1.3 - 6, HIDE[1:6], cut=-900, mask=a.polygon(fan))
    for k in range(5):  # broken back spines
        x = 20 + k * 7
        a.tube([(x, 30 - k), (x - 5, 19 - (k % 3) * 4), (x - 10, 14 - (k % 2) * 5)], lambda u: 1.7 - u * 1.3, HIDE[2:], -2, per=8)
    # the slab: belly, shoulder, then a skull that lifts with the upper jaw
    f = a.ell(38, 53, 31, 26, 28)
    f = smooth(f, a.ell(20, 52 + sw * 0.3, 15, 13, 16), 9)
    f = smooth(f, a.ell(*T(62, 42, 0.5), 26, 25, 32), 12)
    f = smooth(f, a.ell(*T(76, 33), 25, 15, 32, 2, math.radians(up * 0.75)), 9)
    f = smooth(f, a.ell(*T(92, 34, 1.0), 15, 8, 24, 10, math.radians(up)), 7)
    f = smooth(f, a.ell(54, 72, 25, 15, 26), 9)
    for k in range(5):  # creases behind the jaw
        f = a.bump(f, [(44 - k * 6, 34 + k * 2), (47 - k * 7, 54), (42 - k * 6, 74 - k * 2)], -3.0 + k * 0.3, 1.5)
    f = a.bump(f, [T(56, 33), T(74, 22), T(98, 26)], 4.2, 2.8)  # brow
    f = a.bump(f, [T(60, 40), T(74, 31), T(90, 30)], -4.4, 1.9)
    for _ in range(80):  # warts
        x, y, r = rng.uniform(8, 104), rng.uniform(16, 88), rng.uniform(1.0, 3.0)
        d2 = ((a.X - x) ** 2 + (a.Y - y) ** 2) / r ** 2
        f = f + np.where(d2 < 1, 1.9 * np.sqrt(np.maximum(0, 1 - d2)), 0)
    for d in (0, 5):  # an old wound
        f = a.bump(f, [(24 + d, 36 + d), (34 + d, 44 + d), (45 + d, 42 + d)], -3.4, 0.9)
    a.commit(f, HIDE)
    # the hole
    (tx, ty), (lx, ly) = top[-1], low[-1]
    pull = min(0.5, math.hypot(tx - lx, ty - ly) / 90)
    cheek = []  # skin stretched from jaw to jaw, drawn back toward the hinge
    for k in range(1, 12):
        t = k / 12
        j = pull * 4 * t * (1 - t)
        x, y = tx + (lx - tx) * t, ty + (ly - ty) * t
        cheek.append((x + (HINGE[0] - x) * j, y + (HINGE[1] - y) * j))
    inside = a.polygon(top + cheek + low[::-1])
    d = np.hypot(a.X - HINGE[0], a.Y - HINGE[1])
    a.commit(48 - np.clip(d, 0, 60) * 0.02, ["black", "hi0", "ve0", "ve1", "ve2"], cut=-900, mask=inside)
    far = [(x + 5, y - 1) for x, y in top[12:]]
    a.tube(far[::4] + [far[-1]], lambda t: 2.4, HIDE[:5], 47, per=6)
    a.tube(top[2::6] + [top[-1]], lambda t: 3.0 + 2.4 * t, HIDE, 50, per=8)
    # the jaw is bigger than the head it belongs to
    keel = [(x + (1 if k > 20 else 0), y + 7 + 3 * math.sin(k / len(low) * math.pi)) for k, (x, y) in enumerate(low)]
    a.tube(keel[2::6] + [keel[-1]], lambda t: 7.0 + 4.2 * math.sin(t * 2.7), HIDE, 47, per=8)
    a.tube(low[2::6] + [low[-1]], lambda t: 3.6 + 1.2 * t, HIDE, 56, per=8)
    for k in range(9):
        x, y = keel[8 + k * 3]
        a.commit(a.ell(x + rng.uniform(-2, 2), y + rng.uniform(-1, 5), 2.2, 1.9, 5, a.height(x, y) - 2), HIDE)
    for k in range(4):  # a fin like a drowned hand
        a.tube([(42, 72), (35 - k * 3, 80 + k), (29 - k * 5 + (sw * 0.4 if pose == "swim" else 0), 88 - k * 3)], lambda u: 3.2 - u * 2.1, HIDE[1:], 40, per=8)
    rod = [list(p) for p in RODS[pose]]
    if pose == "swim":
        rod[1][0] += math.sin(ph) * 1.5
        rod[2][1] += math.sin(ph)
        rod[3][1] += math.sin(ph + 0.6) * 1.6
    a.tube(rod, lambda u: 2.5 - u * 1.5, HIDE[1:], 44)
    a.commit(a.ell(rod[0][0], rod[0][1] + 1, 5, 4, 8, 36), HIDE)
    eyes = [(*T(73, 27), 2.9), (*T(95, 25, 0.95), 2.3)]
    return a, rod, eyes


def wreckage(c, a, pose, i=0):
    """What it failed to swallow: a plank, a scrap of chain, somebody's helmet."""
    top, low, _ = gape(pose, i)
    s = a.s
    g = Cv(c.w, c.h)
    x, y = a.at(*low[13])
    g.poly([(x - 10 * s, y - 2 * s), (x + 8 * s, y - 10 * s), (x + 10 * s, y - 7 * s), (x - 8 * s, y + 2 * s)], "wood", "sand")
    g.rect(x - 5 * s, y - 2 * s, s, s, "silver")
    x, y = a.at(*low[27])
    for k in range(6):
        g.rect(x + math.sin(k * 0.9) * 1.4 * s, y + (k * 3.2 - 3) * s, 2 * s, 3 * s, "steel" if k % 2 else "silver")
    x, y = a.at(low[-9][0], low[-9][1] - 5)
    g.blob(x, y, 5.0 * s, 4.9 * s, ["bark", "rust", "rust", "orange", "gold"], bias=-0.08)
    g.blob(x - 0.8 * s, y + 0.8 * s, 3.0 * s, 2.7 * s, ["black", "black"])
    g.line(x - 2.4 * s, y, x + 0.4 * s, y + 2 * s, "gl1")
    g.rect(x + 2 * s, y - 4 * s, 2 * s, s, "moss")
    c.paste(g.outline("hi0"), 0, 0)


def milky(c, X, Y, r, shut=False):
    c.blob(X, Y, r + 1.8, r + 1.5, ["hi0", "hi0"])
    if shut:
        for k in range(int(-r) - 1, int(r) + 2):
            c.px(X + k, Y + abs(k) * 0.5 - 1, "hi6")
        return
    c.blob(X, Y, r, r * 0.86, ["gl1", "gl2", "gl2", "gl3", "white"])
    c.blob(X + r * 0.15, Y + r * 0.1, r * 0.42, r * 0.38, ["gl1", "gl2"])
    for k in range(int(-r) - 1, int(r) + 2):  # skin has grown over the top of it
        c.px(X + k, Y - r * 0.7, "hi1")


def lantern(pose, i=0, **kw):
    a, rod, eyes = lantern_body(pose, i, **kw)
    s = a.s
    a.shades += [(x, y, 9, 7, 0.5) for x, y, _ in eyes]
    a.spot = (rod[-1][0] - 8, rod[-1][1] + 10, 112, 96, 0.80) if pose != "blind" else (72, 40, 100, 80, 0.5)
    c = a.render(gain=1.20, base=0.0, amp=0.7, edge=4.0, violet=0)
    if pose != "blind":  # warm light from the lure, strongest where it hangs
        lx, ly = a.at(*rod[-1])
        warm = {RGB["hi7"]: "sand", RGB["hi6"]: "wood", RGB["hi5"]: "wood", RGB["hi4"]: "bark"}
        for y in range(c.h):
            for x in range(c.w):
                if c.p[x, y] in warm and dither(x, y) + 0.5 < 1.15 * (1 - math.hypot(x - lx, y - ly) / (62 * s)):
                    c.px(x, y, warm[c.p[x, y]])
    for x, y, r in eyes:
        milky(c, *a.at(x, y), r * s, pose == "blind")
    ts = needles(pose, i)
    for q in ts:
        if q[4]:
            tooth(c, a, q, ["hi1", "gl0", "gl1"], 0.05)
    if pose != "blind":
        wreckage(c, a, pose, i)
    g = Cv(c.w, c.h)
    for q in sorted((q for q in ts if not q[4]), key=lambda q: q[0][1]):
        t = Cv(c.w, c.h)
        tooth(t, a, q, GLASS, 0.02)
        g.paste(t.outline("hi1") if s > 1 else t, 0, 0)
    c.paste(g, 0, 0)
    c.outline("hi0")
    return c


def lantern_dark():
    """All you get to see: what catches your own lamp."""
    c = Cv(128, 96)
    a, _, eyes = lantern_body("bite")
    k = a.s
    for r, m, t, w, far in sorted(needles("bite"), key=lambda q: not q[4]):
        path = curve([a.at(*r), a.at(*m), a.at(*t)], 14)
        for j, (x, y) in enumerate(path):
            q = j / (len(path) - 1)
            rad = max(0.55, w * k * (1.1 - q * 0.8))
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    if math.hypot(dx, dy) <= rad:
                        v = 0.12 + q * (0.5 if far else 1.05) + dither(x + dx, y + dy) * 0.34
                        if v > 0.2:  # the roots are lost in the black
                            c.px(x + dx, y + dy, "gl0" if v < 0.36 else "gl1" if v < 0.52 else "gl2" if v < 0.68 else "gl3" if v < 0.86 else "white")
    _, low, _ = gape("bite")
    for x, y in low[12:]:  # spit along the lip
        X, Y = a.at(x, y)
        if dither(X, Y) > 0.0:
            c.px(X, Y + 2, "gl1")
    for j, l in ((18, 8), (31, 12)):  # and hanging from it
        X, Y = a.at(*low[j])
        for q in range(l):
            if q % 4 != 3:
                c.px(X + 1, Y + 3 + q, "gl1" if q < l - 2 else "gl3")
    for x, y, r in eyes:
        X, Y = a.at(x, y)
        for dy in range(-10, 11):
            for dx in range(-10, 11):
                d = math.hypot(dx, dy)
                if d < 9.5 and dither(X + dx, Y + dy) + 0.5 < (9.5 - d) / 12:
                    c.px(X + dx, Y + dy, "gl0")
        c.blob(X, Y, r + 0.9, r + 0.5, ["gl2", "gl3", "white", "white"], bias=0.12)
        c.rect(X + 0.4, Y - 0.2, 1, 1, "black")
    return c


def lantern_sheet():
    save("lantern", [lantern("swim", i) for i in range(4)] + [lantern(p) for p in ("clench", "bite", "trawl", "blind")] + [lantern_dark()])
    fr = []
    for ramp, rim in ((["rust", "orange", "gold", "lemon", "white"], "orange"), (["sand", "gold", "lemon", "cream", "white"], "sand"), (["hi1", "hi2", "hi3", "hi4"], None)):
        c = Cv(20, 20)
        c.tube([(10, 0), (9, 3), (10, 5)], 1.0, HIDE[2:7])
        for k in range(5):  # filaments
            t = (k - 2) / 2
            c.line(10 + t * 3, 14, 10 + t * 6.4, 18.4 - abs(t) * 1.6, rim or "hi4")
        c.blob(10, 10.4, 5.4, 5.4, ramp, bias=0.1)
        c.outline("hi0")
        if not rim:
            for x, y in ((9, 7), (10, 8), (9, 9), (10, 10), (11, 11), (10, 12)):
                c.px(x, y, "hi0")
        fr.append(c)
    save("lantern_lure", fr)


def suitor():
    fr = []
    for i in range(4):
        c = Cv(16, 12)
        w = -1 if i % 2 else 1
        r = ["hi3", "hi5", "hi7", "cream"]
        latched = i > 1
        bx = 9 if not latched else 10
        c.tube([(bx - 3, 6), (bx - 6, 6 + w * 1.4), (1.6, 6 - w * (1.6 if not latched else 2.6))], lambda u: 1.8 - u * 0.9, r)
        c.poly([(3, 6 - w * 1.4), (0, 3 - w), (0.6, 9 - w * 2)], "hi5", "hi7")
        c.blob(bx, 6, 3.8, 3.2, r, bias=0.06)
        c.blob(bx + 3, 6, 1.9 if latched else 1.5, 2.6 if latched else 1.8, ["red", "coral"])
        c.px(bx + 3, 6, "ink")
        c.px(bx + (0 if latched else 1), 4, "white")
        c.px(bx + (1 if latched else 2), 4, "ink")
        fr.append(c.outline("hi0"))
    save("suitor", fr)


# ------------------------------------------------------------------ what the others bring
def great_pearl():
    marks = [(0.2, 0.5, 0.34), (-0.6, 1.9, 0.26), (0.55, 3.0, 0.30), (-0.2, 4.3, 0.36), (0.3, 5.4, 0.2)]
    fr = []
    for i in range(8):
        c = Cv(30, 30)
        turn = (i if i < 6 else 0) / 6 * TAU
        for y in range(30):
            for x in range(30):
                u, v = (x + .5 - 15) / 13.6, (y + .5 - 15) / 13.6
                q = u * u + v * v
                if q >= 1:
                    continue
                z = math.sqrt(1 - q)
                light = (-0.46 * u - 0.70 * v + 0.54 * z) * 0.5 + 0.5 + dither(x, y) * 0.10
                k = 0 if light < 0.24 else 1 if light < 0.40 else 2 if light < 0.58 else 3 if light < 0.80 else 4
                col = ("violet", "lilac", "pink", "cream", "white")[k]
                for lat, lon, r in marks:  # clouds in the nacre that turn as it rolls
                    b = lon + turn
                    px, py, pz = math.sin(b) * math.cos(lat), math.sin(lat), math.cos(b) * math.cos(lat)
                    d = math.acos(max(-1, min(1, u * px + v * py + z * pz)))
                    if abs(d - r) < 0.11 or d < r * 0.4:
                        col = ("plum", "violet", "lilac", "pink", "foam")[k]
                c.px(x, y, col)
        c.blob(10, 9, 2.6, 1.9, ["white", "white"])
        if i >= 6:
            rng = random.Random(3)
            for b in range(4 if i == 6 else 7):
                x, y, t = 17, 14, b * (TAU / (4 if i == 6 else 7)) + 0.5
                for k in range(8 if i == 6 else 13):
                    if math.hypot(x - 15, y - 15) < 13:
                        c.px(x, y, "ink")
                        c.px(x + 1, y, "ink" if i == 7 and k < 6 else "violet")
                    t += rng.uniform(-0.5, 0.5)
                    x, y = x + math.cos(t), y + math.sin(t)
            if i == 7:
                c.poly([(14, 12), (19, 10), (21, 15), (17, 18)], "plum")
                for x, y in ((22, 3), (23, 4), (24, 4), (23, 3), (24, 5), (25, 6)):
                    c.px(x, y, None)
        fr.append(c.outline("plum"))
    save("great_pearl", fr)


def hull_gun():
    fr = []
    for i in range(3):
        c = Cv(28, 24)
        back = -5 if i == 2 else 0
        c.rect(0, 3, 6, 19, "bark")  # the port, lid swung up
        c.rect(0, 3, 6, 1, "sand")
        c.rect(1, 6, 5, 13, "ink")
        c.poly([(3, 0), (10, 0), (8, 4), (3, 4)], "wood", "sand")
        c.limb(4 + back, 13, 19 + back, 12.6, 4.8, 3.8, ["ink", "deep", "iron", "steel", "silver"], 0.0)
        c.limb(19 + back, 12.6, 22 + back, 12.6, 4.8, 4.8, ["ink", "deep", "iron", "steel", "silver"], 0.0)
        for x in (9, 15):
            c.rect(x + back, 8.6, 2, 8.6, "gold")
            c.rect(x + back, 14.4, 2, 2.6, "rust")
        c.rect(24 + back, 10, 1, 6, "black")
        c.outline()
        if i == 1:
            for x, y, q in ((7, 6, "lemon"), (6, 5, "gold"), (8, 5, "gold"), (7, 4, "white"), (9, 3, "orange"), (6, 3, "orange")):
                c.px(x + 2, y + 1, q)
            c.blob(25, 13, 1.4, 2.6, ["red", "orange"])
        elif i == 2:
            c.poly([(18, 12.6), (21, 4), (22.4, 8.6), (26, 6), (24.6, 11), (27, 12.6), (24.6, 14.2), (26, 19), (22.4, 16.6), (21, 21)], "orange", "gold")
            c.blob(21, 12.6, 3.4, 3.8, ["gold", "lemon", "white", "white"])
        fr.append(c)
    save("hull_gun", fr)


def whirlpool():
    fr = []
    for i in range(5):
        c = Cv(56, 40)
        corked = i == 4
        for y in range(40):
            for x in range(56):
                u, v = (x + .5 - 28) / 27, (y + .5 - 20) / 18.6
                d = math.hypot(u, v)
                if d > 1:
                    continue
                t = math.atan2(v, u)
                arm = math.sin(t * 3 + math.log(d + 0.08) * 5.2 - (i if not corked else 0) * TAU / 4)
                e = dither(x, y) * 0.5
                if corked:
                    col = "sea" if arm + e > 0.72 else "teal"
                    if d < 0.36:
                        col = "white" if d > 0.28 or arm > 0.4 else "foam"
                    a_ = 210 if d < 0.8 else 130
                else:
                    if d < 0.17:
                        col = "black"
                    elif arm + e > 0.62:
                        col = "white" if d < 0.42 else "mint" if d < 0.7 else "foam"
                    elif arm + e > 0.1:
                        col = "sea" if d > 0.4 else "foam"
                    else:
                        col = "navy" if d > 0.45 else "deep"
                    a_ = 240 if d < 0.72 else 190 if d < 0.88 else 110
                alpha(c, x, y, col, a_)
        if corked:
            for x, y, r in ((16, 14, 2.4), (39, 13, 2.0), (42, 25, 2.8), (13, 25, 1.8), (30, 33, 2.2)):
                c.ring(x, y, r, "mint", 1)
        fr.append(c)
    save("whirlpool", fr)


# ------------------------------------------------------------------ portraits
def portrait_countess():
    c = backdrop(["ve0", "li0", "ve0"], ["li0", "li1", "li2"], 26, 26, 66)
    fans = Sculpt(112, 96)
    for sd in (-1, 1):  # fins opened behind her like a fan
        fan = [(52 + sd * 12, 44)]
        for t in range(13):
            q = -math.pi / 2 + sd * (0.25 + t * 0.15)
            r = 52 if t % 2 else 45
            fan.append((52 + sd * 12 + math.cos(q) * r, 44 + math.sin(q) * r))
        w = np.arctan2(fans.Y - 44, fans.X - fan[0][0])
        fans.commit(np.sin(w * 20) * 3.4, SLEEVE, cut=-900, mask=fans.polygon(fan))
    c.paste(fans.render(gain=0.9, edge=8.0, violet=0).outline("ve0"), 0, 0)
    # ruff: big soft pleats, each a loop of starched lace
    for back in (True, False):
        for k in sorted(range(17), key=lambda k: -abs(k - 8)):  # from the sides to the middle
            t = math.pi * (k / 16) if not back else math.pi * (1 + k / 16)
            x, y = 52 + math.cos(t) * 50, 82 + math.sin(t) * (15 if not back else 13)
            g = Cv(112, 96)
            g.tube([(52 + math.cos(t) * 20, 78 + math.sin(t) * 5), (x, y)], lambda u: 2.0 + u * 4.0, ["iron", "steel", "silver", "bone", "cream", "white"], bias=0.03 if k % 2 else -0.06)
            g.blob(x, y, 2.0, 1.8, ["steel", "steel"])
            for q in range(5):  # picot edge
                a_ = t - 0.6 + q * 0.3
                g.px(x + math.cos(a_) * 6.0, y + math.sin(a_) * 5.4, "white")
            c.paste(g.outline("ve0"), 0, 0)
    # neck and face
    f = Sculpt(112, 96)
    h = f.ell(53, 72, 9, 14, 12, 0)
    h = smooth(h, f.ell(53, 50, 23, 19, 22, 14), 4)
    h = smooth(h, f.ell(54, 63, 14, 12, 17, 15), 8)
    for sd in (-1, 1):
        h = smooth(h, f.ell(53 + sd * 13, 59, 7, 5, 8, 28, sd * -0.4), 6)  # cheekbones
    h = smooth(h, f.ell(54.5, 58, 2.6, 5.5, 6, 34), 3)  # a very small nose
    f.commit(h, ["li1", "li2", "li3", "li4", "cream", "cream"])
    f.spot = (42, 46, 60, 52, 0.45)
    f.shades.append((53, 33, 26, 9, 0.5))
    c.paste(f.render(gain=1.12, base=0.02, edge=6.0, violet=0).outline("ve0"), 0, 0)
    for x0, y0 in ((36, 61), (71, 60)):  # rouge
        for y in range(y0 - 4, y0 + 5):
            for x in range(x0 - 7, x0 + 8):
                d = math.hypot((x - x0) / 7, (y - y0) / 4)
                if d < 1 and dither(x, y) + 0.5 < (1 - d) * 0.8:
                    c.px(x, y, "ve6")
    # the mantle, dressed as hair, with a point on the forehead
    m = Sculpt(112, 96)
    g = m.ell(50, 14, 31, 25, 30, 14)
    g = smooth(g, m.ell(44, -4, 26, 22, 28, 14), 10)
    g = smooth(g, m.ell(29, 32, 9, 13, 14, 18, 0.35), 6)
    g = smooth(g, m.ell(75, 31, 9, 13, 14, 18, -0.35), 6)
    g = smooth(g, m.ell(53, 33, 7, 9, 14, 22), 6)
    for x0, x1 in ((28, 30), (36, 40), (45, 47), (53, 52), (62, 58), (71, 64), (79, 70)):
        g = m.bump(g, [(x0, 42), ((x0 + x1) / 2 + (x0 - 53) * 0.12, 18), (x1 - 6, -6)], -4.2, 1.8)
    m.commit(g, VELVET[1:] + ["ve6"])
    c.paste(m.render(gain=0.98, base=0.0, edge=7.0, violet=0).outline("ve0"), 0, 0)
    for sd, x0 in ((-1, 27), (1, 78)):  # a ringlet at each temple
        pts = [(x0, 38), (x0 + sd * 4, 48), (x0 + sd * 1, 58), (x0 + sd * 5, 66), (x0 + sd * 1, 73), (x0 - sd * 3, 69)]
        q = Cv(112, 96)
        q.tube(pts, lambda u: 3.6 - u * 2.0, SLEEVE, bias=0.04)
        c.paste(q.outline("ve0"), 0, 0)
    for sd, X, Y, rx, ry in ((-1, 42, 52, 9.6, 7.0), (1, 65, 51.4, 8.6, 6.6)):
        c.blob(X, Y - 1, rx + 2.6, ry + 2.6, ["li0", "li1", "li2"], rot=sd * -0.12)  # painted lids
        c.blob(X, Y, rx + 0.8, ry + 0.8, ["ve0", "ve0"], rot=sd * -0.12)
        for y in range(int(Y - ry) - 1, int(Y + ry) + 2):
            for x in range(int(X - rx) - 1, int(X + rx) + 2):
                dx, dy = (x + .5 - X) / rx, (y + .5 - Y) / ry
                d = math.hypot(dx, dy)
                if d < 1:
                    k = d + math.sin(math.atan2(dy, dx) * 17 + d * 5) * 0.12 + dither(x, y) * 0.16 - dy * 0.24
                    c.px(x, y, "bl0" if k > 0.90 else "bl1" if k > 0.58 else "bl2" if k > 0.28 else "bl3")
        c.blob(X + 0.4, Y + 1, 2.4, ry * 0.80, ["ink", "ink"])
        for k in range(int(-rx - 1), int(rx + 2)):  # lids at half mast: she has seen better company
            top = Y - ry * 1.04 + (k / rx) ** 2 * ry * 0.62
            cut = Y - ry * 0.18 + sd * k * -0.10
            for y in range(int(top), int(cut)):
                c.px(X + k, y, "li4" if y == int(top) + 1 and abs(k) < rx * 0.6 else "li2" if y < cut - 2 else "li1")
            if top < cut:
                c.rect(X + k, cut, 1, 2, "ve0")
        c.rect(X - rx * 0.46, Y + 1.4, 2, 2, "white")
        c.px(X + rx * 0.40, Y + ry * 0.6, "bl3")
        for j in range(3):  # lashes
            ex = X + sd * (rx + 1.2 - j * 2.2)
            c.line(ex, Y - 1 - j * 0.6, ex + sd * 4, Y - 4.4 - j * 1.6, "ve0")
        for k in range(12):  # one eyebrow is higher than the other
            c.px(X - sd * 7 + sd * k * 1.35, Y - ry - 4.4 - math.sin(k / 11 * 2.4) * (3.4 if sd > 0 else 1.6), "ve1")
    for k, (up, low) in enumerate(((0, 0), (1, 1), (2, 1), (1, 2), (2, 1), (1, 1), (0, 0))):  # lips
        x = 51 + k
        c.rect(x, 69 - up, 1, up, "ve4")
        c.px(x, 69, "ve0")
        c.rect(x, 70, 1, low, "ve5")
    c.px(63, 66, "ve0")
    for x, y in ((34, 84), (43, 88), (53, 90), (63, 88), (72, 84)):  # her pearls
        c.blob(x, y, 3.4, 3.4, ["ve0", "ve0"])
        c.blob(x, y, 2.5, 2.5, ["lilac", "pink", "cream", "white"])
    # one lit finger, raised for silence
    g = Cv(112, 96)
    g.tube([(118, 94), (104, 86), (94, 68), (97, 48), (93, 30)], lambda u: 6.2 - u * 3.2, SLEEVE, bias=0.05,
           paint=lambda u, v, x, y: "bone" if 0.30 < v < 0.55 and int(u * 22) % 2 and u < 0.82 else None)
    c.paste(g.outline("ve0"), 0, 0)
    for y in range(96):
        for x in range(112):
            d = math.hypot(x - 93, y - 26)
            if 5 < d < 17 and dither(x, y) + 0.5 < (17 - d) / 14:
                c.px(x, y, "bl1" if d > 9 else "bl2")
    c.blob(93, 26, 5.6, 5.6, ["bl1", "bl2", "bl3", "white"], bias=0.14)
    return c


def portrait_lantern():
    k = 1.2
    f = lantern("bite", scale=k, w=112, h=96, ox=-38, oy=-3)
    c = Cv(112, 96)
    lx, ly = 94, 27
    for y in range(96):
        for x in range(112):
            v = 1 - math.hypot(x - lx, y - ly) / 58 + dither(x, y) * 0.34
            c.px(x, y, "rust" if v > 0.80 else "bark" if v > 0.56 else "ve1" if v > 0.34 else "hi1" if v > 0.12 else "black")
    c.paste(f, 0, 0)
    down = {RGB["hi%d" % i]: "hi%d" % max(0, i - 1) for i in range(8)}
    up = {RGB["gl3"]: "lemon", RGB["white"]: "white", RGB["gl2"]: "gold", RGB["gl1"]: "sand", RGB["hi7"]: "bone", RGB["hi6"]: "sand", RGB["hi5"]: "wood", RGB["hi4"]: "bark", RGB["ve1"]: "ve2", RGB["ve2"]: "ve3"}
    for y in range(96):
        for x in range(112):
            d = math.hypot(x - lx, y - ly)
            if d + dither(x, y) * 16 > 74 and c.p[x, y] in down:
                c.px(x, y, down[c.p[x, y]])
            if d < 54 and dither(x, y) + 0.5 < (54 - d) / 48 and c.p[x, y] in up:
                c.px(x, y, up[c.p[x, y]])
    g = Cv(112, 96)  # the only kind thing about it
    g.tube([(58, -6), (82, 0), (94, 19)], 1.7, HIDE[2:])
    for q in range(6):
        t = (q - 2.5) / 2.5
        g.tube([(lx + t * 5, ly + 7), (lx + t * 9, ly + 12), (lx + t * 12, ly + 13 - abs(t) * 3)], lambda u: 1.1 - u * 0.6, ["rust", "orange", "gold"])
    g.blob(lx, ly, 9, 9, ["rust", "orange", "gold", "lemon", "white"], bias=0.12)
    c.paste(g.outline("hi0"), 0, 0)
    return c


def portraits():
    extend("portraits", 112, 4, [portrait_countess(), portrait_lantern()])


SHEETS = [weaknesses, skills, countess_sheet, lantern_sheet, suitor, great_pearl, hull_gun, whirlpool, portraits]

if __name__ == "__main__":
    import sys
    for f in SHEETS:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
