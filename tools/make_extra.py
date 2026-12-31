"""Second art pass: the whale, boss portraits, terrain features, objectives, plants and the Drop."""
import math
import os
import random
from PIL import Image
from pix import Cv, RAMP, RGB, curve, strip
from make_world import OUT, TAU, Tile, alpha, draw_anchor, save

GHOST = ["teal", "sea", "foam", "mint", "white"]
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def dither(x, y):
    return BAYER[int(y) % 4][int(x) % 4] / 16 - 0.47


def fade(c, fn):
    """Sets each drawn pixel's alpha from fn(x, y) -> 0..255."""
    for y in range(c.h):
        for x in range(c.w):
            r, g, b, a = c.p[x, y]
            if a:
                c.p[x, y] = (r, g, b, max(0, min(a, int(fn(x, y)))))
    return c


def depth_inside(c, limit):
    """Distance from every drawn pixel to the nearest empty one, up to limit."""
    d = {(x, y): 0 for y in range(c.h) for x in range(c.w) if not c.p[x, y][3]}
    edge = list(d)
    for k in range(1, limit + 1):
        nxt = []
        for x, y in edge:
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if q not in d and 0 <= q[0] < c.w and 0 <= q[1] < c.h:
                    d[q] = k
                    nxt.append(q)
        edge = nxt
    return lambda x, y: d.get((x, y), limit)


# ------------------------------------------------------------------ the whale
def whale_body(c, spine, scale=1.0, belly=1):
    """A humpback along a curve from tail (first) to nose (last). belly is the side the grooves are on."""
    path = curve(spine)
    n = len(path) - 1

    def at(u):
        i = max(0, min(n, int(u * n)))
        a, b = path[max(0, i - 2)], path[min(n, i + 2)]
        l = math.hypot(b[0] - a[0], b[1] - a[1]) or 1
        return path[i], ((b[0] - a[0]) / l, (b[1] - a[1]) / l)

    def rad(u):
        if u < 0.62:
            r = 2.6 + 14.6 * (u / 0.62) ** 1.25
        else:
            r = 17.2 * math.sqrt(max(0.0, 1 - ((u - 0.62) / 0.40) ** 2.3))
        return max(1.2, r * scale)

    def skin(u, v, x, y):
        w = v * belly  # -1 along the back, 1 along the throat
        light = 0.50 - (y - path[int(u * n)][1]) / (rad(u) * 2.3) + dither(x, y) * 0.16
        if w > 0.30 and u > 0.34:  # pale throat with long grooves
            groove = abs(((w - 0.30) * 9) % 1.5 - 0.75) < 0.2 and 0.40 < u < 0.955
            return "foam" if groove else "white" if light > 0.24 else "mint"
        if 0.22 < w <= 0.30 and u > 0.8:  # mouth line
            return "teal"
        val = light * (1.08 - abs(v) * 0.42)
        return ("teal", "sea", "sea", "foam", "foam", "mint")[max(0, min(5, int(val * 6.4)))]

    # flukes behind
    (tx, ty), (dx, dy) = at(0.0)
    for s in (-1, 1):
        nx, ny = -dy * s, dx * s
        tip = (tx + nx * 17 * scale - dx * 9 * scale, ty + ny * 17 * scale - dy * 9 * scale)
        c.poly([(tx + dx * 6, ty + dy * 6), (tx + nx * 9 * scale + dx * 1, ty + ny * 9 * scale + dy * 1), tip,
                (tx + nx * 7 * scale - dx * 6 * scale, ty + ny * 7 * scale - dy * 6 * scale), (tx - dx * 3, ty - dy * 3)],
               "sea" if s * belly > 0 else "foam", "mint")
    c.tube(spine, rad, GHOST, paint=skin)
    # dorsal bump
    (bx, by), (dx, dy) = at(0.36)
    nx, ny = dy * belly, -dx * belly
    r = rad(0.36)
    c.poly([(bx + nx * (r - 2) - dx * 6, by + ny * (r - 2) - dy * 6), (bx + nx * (r + 5) - dx * 7, by + ny * (r + 5) - dy * 7),
            (bx + nx * (r - 2) + dx * 6, by + ny * (r - 2) + dy * 6)], "foam", "mint")
    # knobbly head, eye
    for u, w in ((0.97, -0.3), (0.92, -0.6), (0.86, -0.78), (0.94, 0.05), (0.88, -0.25)):
        (kx, ky), (dx, dy) = at(u)
        c.blob(kx + dy * belly * rad(u) * -w, ky - dx * belly * rad(u) * -w, 1.5 * scale, 1.3 * scale, ["foam", "mint", "white"])
    (ex, ey), (dx, dy) = at(0.80)
    off = rad(0.80) * 0.12
    ex, ey = ex - dy * belly * off, ey + dx * belly * off
    c.blob(ex, ey, 2.6 * scale, 2.2 * scale, ["teal", "teal"])
    c.rect(ex - 0.5, ey - 1, 2, 2, "white")
    return at, rad


def whale_fin(c, root, tip, w):
    """Long scalloped flipper."""
    (x0, y0), (x1, y1) = root, tip
    l = math.hypot(x1 - x0, y1 - y0)
    nx, ny = -(y1 - y0) / l, (x1 - x0) / l
    mid = ((x0 + x1) / 2 + nx * l * 0.16, (y0 + y1) / 2 + ny * l * 0.16)
    paint = lambda u, v, x, y: "mint" if v < -0.45 else "teal" if v > 0.62 else "sea" if (int(u * 11) % 3 == 0 and v > 0.2) else "foam"
    c.tube([root, mid, tip], lambda u: w * (0.75 + 0.4 * math.sin(u * 2.6)) * (1 - u * 0.62), GHOST, paint=paint)


def spray(c, rng, x, y, w, h, n, base=3, fat=1.0):
    """Crown of water thrown up around a point."""
    for k in range(n):
        t = (k + 0.5) / n * 2 - 1
        hh = h * (1 - abs(t) ** 1.6) * rng.uniform(0.6, 1.1) + 3
        bx, tx = x + t * w * 0.72, x + t * w * rng.uniform(0.95, 1.2)
        paint = lambda u, v, px, py: "mint" if dither(px, py) + 0.5 > u * 3 else "white" if v * (1 if t < 0 else -1) < 0.25 else "mint"
        c.tube([(bx, y + base), (bx + (tx - bx) * 0.2, y - hh * 0.62), (tx, y - hh), (tx + t * 5, y - hh * 0.82)],
               lambda u, q=rng.uniform(2.4, 4.2) * fat: q * (0.55 + 0.5 * u if u < 0.6 else 1.24 - u * 0.65), GHOST, paint=paint)
        c.blob(tx + t * 7, y - hh * 0.8 + 2, 1.6, 1.6, ["mint", "white"])
    for _ in range(n * 2):
        a = rng.uniform(math.pi * 1.05, math.pi * 1.95)
        d = rng.uniform(0.75, 1.3)
        px, py = x + math.cos(a) * w * d, y + math.sin(a) * h * d
        c.rect(px, py, rng.choice((1, 2)), rng.choice((1, 2)), rng.choice(("white", "mint", "foam")))


def pool(c, x, y, rx, ry, back=True):
    """Foam ring on the floor. The far half goes behind the whale, the near half in front."""
    for py in range(int(y - ry) - 1, int(y + ry) + 2):
        for px in range(int(x - rx) - 1, int(x + rx) + 2):
            u, v = (px + 0.5 - x) / rx, (py + 0.5 - y) / ry
            d = math.hypot(u, v) + math.sin(math.atan2(v, u) * 9) * 0.035
            if d > 1 or (v < 0) != back:
                continue
            c.px(px, py, "white" if d > 0.93 else "mint" if d > 0.86 else "foam" if d > 0.76 else "sea" if d > 0.6 or dither(px, py) > 0.1 else "teal")


def whale():
    frames = []
    # 0: a shape under the floor
    c = Cv(160, 96)
    whale_body(c, [(22, 64), (58, 50), (104, 50), (142, 66)], 0.98)
    for y in range(96):
        for x in range(160):
            if c.p[x, y][3]:
                c.p[x, y] = RGB["teal" if dither(x, y) > -0.1 else "deep"]
    inside = depth_inside(c, 6)
    fade(c, lambda x, y: 40 + inside(x, y) * 19)
    ring = Cv(160, 96)
    for r in (0.72, 1.0):
        for a in range(0, 360, 2):
            if (a // 14) % 4:
                t = math.radians(a)
                ring.px(80 + math.cos(t) * 68 * r, 58 + math.sin(t) * 30 * r, "foam")
    fade(ring, lambda x, y: 170)
    c.paste(ring, 0, 0)
    rng = random.Random(1)
    for _ in range(16):
        x, y = rng.uniform(30, 130), rng.uniform(40, 76)
        r = rng.uniform(1, 2.6)
        c.ring(x, y, r + 0.6, "mint", 1)
    frames.append(c)

    # 1: nose, 2: breach, 3: over the top, 4: coming down
    poses = [
        dict(spine=[(58, 170), (66, 120), (76, 84), (86, 48)], clip=80, at=(80, 80), ring=(34, 11), spray=(30, 20, 7), belly=1, fin=None),
        dict(spine=[(40, 158), (50, 108), (74, 62), (112, 24)], clip=82, at=(66, 82), ring=(42, 12), spray=(36, 24, 8), belly=1, fin=((82, 60), (118, 74), 6.6)),
        dict(spine=[(27, 56), (50, 33), (90, 24), (136, 46)], clip=200, at=(74, 86), ring=None, spray=None, belly=1, fin=((94, 46), (78, 80), 6.8)),
        dict(spine=[(34, 14), (62, 20), (98, 42), (126, 84)], clip=84, at=(116, 84), ring=(40, 11), spray=(34, 20, 7), belly=1, fin=((82, 46), (52, 66), 6.6)),
    ]
    for i, p in enumerate(poses):
        rng = random.Random(20 + i)
        c = Cv(160, 96)
        x, y = p["at"]
        if p["ring"]:
            pool(c, x, y, *p["ring"], back=True)
            spray(c, rng, x, y - 2, *p["spray"])
            fade(c, lambda px, py: 215)
        b = Cv(160, 96)
        whale_body(b, p["spine"], 0.96, p["belly"])
        if p["fin"]:
            whale_fin(b, *p["fin"])
        for yy in range(min(96, p["clip"]), 96):
            for xx in range(160):
                b.px(xx, yy, None)
        inside = depth_inside(b, 5)
        b.rim(0, -1, "white")
        b.rim(-1, 0, "mint")
        b.rim(1, 0, "foam")
        b.rim(0, 1, "foam")
        fade(b, lambda px, py: 150 + inside(px, py) * 19)  # thin at the edges, like something half there
        c.paste(b, 0, 0)
        f = Cv(160, 96)
        if p["ring"]:
            pool(f, x, y, *p["ring"], back=False)
            spray(f, rng, x, y + 6, p["spray"][0], p["spray"][1] * 0.5, 5, 0, 0.62)
            fade(f, lambda px, py: 225)
        else:  # water streaming off it in the air
            for _ in range(46):
                u = rng.random()
                q = curve(p["spine"])[int(u * 29)]
                l = rng.randrange(2, 8)
                xx, yy = q[0] + rng.uniform(-12, 12), q[1] + 14 * min(1, u + 0.35) + rng.uniform(0, 26)
                for k in range(l):
                    alpha(f, xx, yy + k, "mint" if k else "white", 200 - k * 18)
            pool(f, 74, 86, 46, 8, back=True)
            pool(f, 74, 86, 46, 8, back=False)
            fade(f, lambda px, py: 120 if py > 76 else 220)
            c.paste(f, 0, 0)
            f = None
        if f:
            c.paste(f, 0, 0)
        frames.append(c)

    # 5: it is gone, the room is water
    rng = random.Random(9)
    c = Cv(160, 96)
    pool(c, 80, 72, 74, 19, back=True)
    spray(c, rng, 80, 66, 60, 50, 11)
    fl = Cv(160, 96)
    fl.tube([(82, 80), (86, 60), (84, 38)], lambda u: 9 - u * 5, ["teal", "sea", "sea", "foam"], bias=0.0)
    for s in (-1, 1):
        fl.poly([(84, 44), (84 + s * 10, 38), (84 + s * 24, 32), (84 + s * 38, 16), (84 + s * 26, 18), (84 + s * 12, 22), (84 + s * 2, 32), (84, 34)],
                "teal" if s > 0 else "sea", "foam")
    fl.outline("teal")
    fl.rim(0, -1, "white")
    c.paste(fl, 0, 0)
    pool(c, 80, 72, 74, 19, back=False)
    spray(c, rng, 80, 84, 64, 22, 7, 0, 0.7)
    fade(c, lambda x, y: 228 if y > 30 else 190)
    frames.append(c)
    save("whale", frames)

    fr = []
    for full in (0, 1):
        c = Cv(20, 14)
        c.tube([(3.4, 5), (7, 7.6), (12.6, 7.6), (17, 6.4)], lambda u: 0.9 + 3.6 * min(1, u * 1.7) - max(0, u - 0.7) * 3.6, GHOST, bias=0.1,
               paint=lambda u, v, x, y: ("white" if y % 2 else "mint") if v > 0.32 and u > 0.45 else None)
        c.poly([(4.6, 5.6), (0.8, 1.6), (4, 2.4), (6.4, 1), (6, 5)], "foam", "mint")
        c.rect(14, 6, 1, 1, "ink")
        if not full:
            src = c.im.copy().load()
            for y in range(14):
                for x in range(20):
                    if src[x, y][3]:
                        edge = any(not (0 <= x + a < 20 and 0 <= y + b < 14 and src[x + a, y + b][3]) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                        c.px(x, y, "steel" if edge else "deep")
        fr.append(c.outline())
    save("whale_icon", fr)


# ------------------------------------------------------------------ boss portraits
def backdrop(stops, glow, gx, gy, gr, rays=0):
    """Dark gradient with one light behind the subject, dithered between palette colours."""
    c = Cv(112, 96)
    for y in range(96):
        for x in range(112):
            d = math.hypot(x - gx, (y - gy) * 1.15) / gr
            if rays:
                d += 0.16 * math.sin(math.atan2(y - gy, x - gx) * rays)
            v = (1 - d) * len(glow) + dither(x, y) * 1.0
            if v > 0:
                c.px(x, y, glow[min(len(glow) - 1, int(v))])
            else:
                v = y / 96 * len(stops) + dither(x, y) * 1.1
                c.px(x, y, stops[max(0, min(len(stops) - 1, int(v)))])
    return c


def portrait_bosun():
    c = backdrop(["ink", "deep", "ink"], ["dusk", "bark", "rust", "orange"], 86, 26, 62, 9)
    face = ["ink", "deep", "teal", "teal", "sea", "sea", "foam", "mint"]
    # coat and epaulettes
    b = Cv(112, 96)
    b.blob(24, 100, 40, 26, "suit", bias=-0.08)
    b.blob(92, 100, 38, 26, "suit", bias=-0.16)
    for x0, y0, s in ((12, 80, 1), (100, 82, -1)):
        for k in range(9):
            x = x0 - 17 + k * 4
            b.rect(x, y0 + 4, 3, 11 + (k * 5) % 4, "orange")
            b.rect(x, y0 + 4, 1, 11 + (k * 5) % 4, "gold")
        b.blob(x0, y0, 20, 8, "gold", bias=-0.02)
        for k in range(7):
            b.px(x0 - 15 + k * 5, y0 + 1, "rust")
    b.rim(0, -1, "sky")
    c.paste(b.outline(), 0, 0)
    # head
    h = Cv(112, 96)
    h.blob(56, 50, 27, 27, face, bias=-0.04)
    h.blob(56, 64, 22, 16, face, bias=-0.02)
    for s in (-1, 1):  # cheekbones
        h.blob(56 + s * 16, 58, 8, 5, face, rot=s * -0.35, bias=0.08)
    for s, r in ((-1, 9.5), (1, 9.0)):  # deep sockets
        h.blob(56 + s * 12.4, 48, r, 6.6, ["ink", "ink"], rot=s * 0.18)
    h.blob(56, 57, 5.6, 6.4, face, bias=0.14)
    h.blob(53.4, 60.4, 1.4, 1.2, ["ink", "ink"])
    h.blob(59, 60.4, 1.4, 1.2, ["ink", "ink"])
    # the brow, one thick angry fold each side
    for s in (-1, 1):
        h.tube([(56 + s * 26, 37), (56 + s * 14, 40), (56 + s * 3.4, 47.4)], lambda u: 4.8 - u * 1.0, face, bias=0.12)
    # brim shadow
    for y in range(18, 40):
        for x in range(112):
            if h.get(x, y)[3] and dither(x, y) < (33 - y) / 7:
                k = h.get(x, y)
                h.px(x, y, "deep" if k in (RGB["sea"], RGB["foam"], RGB["mint"]) else "ink")
    for s in (-1, 1):  # crease under each brow
        for i in range(20):
            h.px(56 + s * (5 + i), 47.4 + 2.2 - i * 0.42, "ink")
    # scar
    for i in range(14):
        h.px(36 + i * 0.7, 53 + i * 0.9, "mint")
        h.px(37 + i * 0.7, 53 + i * 0.9, "deep")
    h.rim(1, 0, "orange", lambda x, y: x > 60)
    c.paste(h.outline(), 0, 0)
    # eyes burn through the shadow
    for s, sq in ((-1, 1.0), (1, 0.72)):
        ex, ey = 56 + s * 12, 49.6
        for y in range(38, 62):
            for x in range(30, 84):
                d = math.hypot(x + .5 - ex, (y + .5 - ey) * 1.25)
                if 3.4 < d < 8 and dither(x, y) + 0.5 < (8 - d) / 7:
                    c.px(x, y, "rust")
        c.blob(ex, ey, 4.4, 3.4 * sq, ["orange", "gold", "lemon"])
        c.blob(ex + 0.6, ey, 1.4, 2.4 * sq, ["blood", "blood"])
        c.px(ex - 2, ey - 1, "white")
    # hat over everything
    t = Cv(112, 96)
    t.poly([(22, 32), (28, 18), (42, 9), (57, 6), (73, 9), (86, 18), (92, 32)], "deep", "navy")
    for y in range(0, 31):
        for x in range(112):
            if t.get(x, y)[3] and x < 52 and dither(x, y) > 0.05 + (x - 24) / 60:
                t.px(x, y, "navy")
    t.tube([(-4, 24), (20, 34), (56, 37), (92, 34), (116, 22)], lambda u: 4.8 + math.sin(u * math.pi) * 0.8, ["ink", "deep", "deep", "navy", "blue"], bias=-0.03)
    t.tube([(-4, 19), (20, 29), (56, 31.6), (92, 29), (116, 17)], 1.3, "gold", bias=0.05)
    t.outline()
    t.blob(57, 19, 8.4, 7.6, "bone", bias=0.12)  # skull badge
    t.rect(53, 24, 9, 3, "bone")
    for x in (52, 59):
        t.blob(x + 1.5, 19.6, 2.4, 2.4, ["ink", "ink"])
    t.poly([(57, 21), (59, 24), (55, 24)], "ink")
    for x in (55, 57, 59):
        t.rect(x, 25, 1, 2, "bark")
    t.rim(0, -1, "sky", lambda x, y: x < 56 and y < 14)
    t.rim(1, 0, "orange", lambda x, y: x > 66)
    up = Cv(112, 96)
    for y in range(88):
        for x in range(112):
            up.p[x, y] = t.p[x, y + 6]
    c.paste(up, 0, 0)
    # beard: tentacles, back row then front row
    rng = random.Random(5)
    order = [(0, 34), (8, 78), (1, 39), (7, 73), (2, 44), (6, 68), (3, 50), (5, 62), (4, 56)]
    for k, x in order:
        side = (x - 56) / 22
        ln = 30 - abs(side) * 9 + rng.uniform(-2, 3)
        curl = 7 * (1 if side >= 0 else -1)
        y0 = 66 - abs(side) * 5
        pts = [(x, y0), (x + side * 5, y0 + ln * 0.4), (x + side * 13, y0 + ln * 0.8), (x + side * 10 + curl, y0 + ln), (x + side * 7 + curl * 1.7, y0 + ln * 0.88)]
        g = Cv(112, 96)
        sd = 1 if side >= 0 else -1
        paint = lambda u, v, px, py, q=sd: "mint" if 0.2 < v * q < 0.78 and int(u * 17) % 2 and u > 0.12 else None
        g.tube(pts, lambda u: 5.6 - u * 3.7, face, bias=0.02 if k % 2 else -0.08, paint=paint)
        c.paste(g.outline(), 0, 0)
    # the hook, close to the glass
    k = Cv(112, 96)
    k.blob(98, 86, 10, 7, "brass", bias=-0.02)
    k.rect(89, 88, 19, 8, "orange")
    k.rect(89, 88, 19, 1, "lemon")
    k.rect(89, 93, 19, 3, "rust")
    k.tube([(98, 82), (99, 70), (104, 60), (101, 48), (90, 46), (84, 54), (86, 61)], lambda u: 4.0 - max(0, u - 0.45) * 5.4,
           ["ink", "iron", "steel", "silver", "white"], bias=0.08)
    k.rim(-1, 0, "white", lambda x, y: y < 80)
    c.paste(k.outline(), 0, 0)
    c.px(95, 49, "white")
    for d in range(-3, 4):  # glint
        c.px(101 + d, 50, "white")
        c.px(101, 50 + d, "white")
    return c


def portrait_pearl():
    c = backdrop(["ink", "dusk", "plum", "dusk"], ["dusk", "plum", "blood"], 56, 50, 58)
    flesh = ["blood", "blood", "red", "coral", "coral", "pink"]
    # folds of flesh receding into the dark
    for k, (rx, ry, y) in enumerate(((54, 34, 50), (46, 30, 52), (38, 27, 53))):
        for a in range(0, 360, 2):
            t = math.radians(a)
            r = 1 + 0.045 * math.sin(a * 0.21 + k * 2)
            c.blob(56 + math.cos(t) * rx * r, y + math.sin(t) * ry * r, 4.6, 3.8, flesh, bias=-0.34 + k * 0.1)
        c.blob(56, y + 1, rx - 4, ry - 3.4, ["ink", "ink"] if k < 2 else ["dusk", "ink"])
    # light thrown by the pearl
    for y in range(20, 84):
        for x in range(8, 104):
            d = math.hypot(x - 56, (y - 53) * 1.1)
            if 24 < d < 36 and dither(x, y) + 0.5 < (36 - d) / 16:
                c.px(x, y, "violet")
    e = Cv(112, 96)
    e.blob(56, 53, 25, 24.4, ["steel", "silver", "bone", "cream", "white", "white"], bias=0.02)
    for a in range(0, 360, 9):  # mother-of-pearl sheen near the rim
        t = math.radians(a)
        for r in (19.5, 21.5, 23):
            x, y = 56 + math.cos(t) * r, 53 + math.sin(t) * r
            if dither(x, y) > 0.05:
                e.px(x, y, ("pink", "foam", "lilac")[(a // 9 + int(r)) % 3])
    for i in range(7):  # veins
        t = -0.5 + i * 0.95
        x, y = 56 + math.cos(t) * 23, 53 + math.sin(t) * 22
        for s in range(8):
            e.px(x, y, "coral")
            x -= math.cos(t) * 1.0 + math.sin(s * 1.7 + i) * 0.7
            y -= math.sin(t) * 1.0 + math.cos(s * 1.3 + i) * 0.7
    # iris with spokes, slit pupil
    for y in range(36, 72):
        for x in range(38, 76):
            dx, dy = x + .5 - 56, y + .5 - 54
            d = math.hypot(dx, dy)
            if d < 13.4:
                spoke = math.sin(math.atan2(dy, dx) * 15) * 0.16
                v = d / 13.4 + spoke
                e.px(x, y, "ink" if d > 12.2 else "plum" if v > 0.86 else "violet" if v > 0.6 else "lilac" if v > 0.36 else "pink")
    e.blob(56, 54, 3.6, 10.6, ["ink", "ink"])
    e.blob(49.4, 46, 3.8, 3.0, ["white", "white"])
    e.rect(61, 61, 2, 2, "white")
    # heavy lids
    e.tube([(29, 53), (38, 36.6), (56, 31.6), (74, 35), (83, 50)], lambda u: 5.2, flesh, bias=-0.02)
    e.tube([(33, 63), (44, 75), (58, 77.6), (72, 73), (80, 62)], lambda u: 3.8, flesh, bias=-0.12)
    c.paste(e.outline(), 0, 0)

    def shell(up):
        g = Cv(112, 96)
        r = ["blood", "red", "red", "coral", "coral", "pink", "cream"]
        fx, fy = 56, -46 if up else 150
        for y in range(96):
            for x in range(112):
                dx, dy = x + .5 - 56, y + .5 - fy
                ang = math.atan2(dx, abs(dy))
                lip = (28 if up else 78) + (math.cos(ang * 30) * 2.4 + (dx / 56) ** 2 * (17 if up else -15)) * 1
                if (up and y < lip) or (not up and y > lip):
                    rib = math.cos(ang * 30)
                    band = math.hypot(dx, dy) % 11 < 1.6
                    near = (lip - y if up else y - lip)
                    v = 0.55 + rib * 0.24 - (0.16 if band else 0) - near * (0.012 if up else 0.02) - dx / 300 + dither(x, y) * 0.1
                    g.px(x, y, r[max(0, min(6, int(v * 7)))])
        # pearl lip and teeth
        for x in range(-2, 114):
            dx = x + .5 - 56
            ang = math.atan2(dx, abs((28 if up else 78) - fy))
            lip = (28 if up else 78) + math.cos(ang * 30) * 2.4 + (dx / 56) ** 2 * (17 if up else -15)
            g.rect(x, lip - (1 if up else 1), 1, 3, "cream")
            g.px(x, lip + (2 if up else -2), "bone" if up else "white")
        for k in range(9):
            x = 8 + k * 12
            dx = x - 56
            lip = (30 if up else 77) + (dx / 56) ** 2 * (17 if up else -15)
            ln = (10 if k % 2 else 14) if up else (7 if k % 2 else 10)
            sg = 1 if up else -1
            for i in range(ln):
                w = 3.4 * (1 - i / ln)
                for q in range(int(-w), int(w) + 1):
                    g.px(x + q, lip + sg * i, "white" if q < -w * 0.2 else "cream" if q < w * 0.5 else "bone")
        return g.outline()

    c.paste(shell(False), 0, 0)
    c.paste(shell(True), 0, 0)
    for x, y, r in ((14, 66, 3), (99, 60, 2.4), (92, 71, 3.4), (22, 74, 2)):  # loose pearls, drool
        c.blob(x, y, r + 1, r + 1, ["ink", "ink"])
        c.blob(x, y, r, r, ["lilac", "pink", "cream", "white"])
    for y0, x in ((44, 30), (42, 81)):
        for i in range(9):
            c.px(x, y0 + i, "mint" if i < 7 else "white")
        c.blob(x + .5, y0 + 9, 1.4, 1.8, ["foam", "mint", "white"])
    return c


def portrait_undertow(diver):
    skin = ["ink", "deep", "plum", "plum", "violet", "violet", "lilac"]
    c = Cv(112, 96)
    c.rect(0, 0, 112, 96, "deep")
    c.blob(50, 40, 96, 76, skin, bias=-0.10)
    rng = random.Random(12)
    for y in range(96):  # leathery grain
        for x in range(112):
            n = math.sin(x * 0.42 + math.sin(y * 0.3) * 2) * math.sin(y * 0.5 + math.sin(x * 0.21) * 2)
            if n > 0.78 and dither(x, y) > -0.2:
                k = c.get(x, y)
                c.px(x, y, {RGB["lilac"]: "violet", RGB["violet"]: "plum", RGB["plum"]: "deep"}.get(k, "ink"))
    for x, y, r in ((12, 14, 5), (27, 6, 3.4), (90, 10, 5.4), (103, 24, 3.6), (7, 40, 3), (104, 62, 4.4), (72, 5, 2.6)):
        c.blob(x, y + 1, r + 1, r * 0.8 + 1, ["deep", "deep"])
        c.blob(x, y, r, r * 0.8, ["plum", "violet", "lilac", "pink"])
    # wrinkles ringing the eye
    for k, (rx, ry) in enumerate(((56, 43), (52, 39), (48, 35.4))):
        for a in range(0, 720):
            t = math.radians(a / 2)
            r = 1 + 0.02 * math.sin(a * 0.05 + k * 2)
            x, y = 56 + math.cos(t) * rx * r, 46 + math.sin(t) * ry * r
            c.px(x, y, "ink")
            c.px(x, y + 1, "lilac" if math.sin(t) > 0.2 else "plum")
    # the eye
    for y in range(8, 86):
        for x in range(6, 108):
            u, v = (x + .5 - 56) / 44, (y + .5 - 46) / 31
            d = u * u + v * v
            if d > 1:
                continue
            if d > 0.93:
                c.px(x, y, "ink")
                continue
            shade = 0.9 - d * 0.62 - v * 0.32 - u * 0.16 + dither(x, y) * 0.13
            c.px(x, y, ("rust", "orange", "gold", "lemon", "cream", "cream")[max(0, min(5, int(shade * 6)))])
            iu, iv = (x + .5 - 56) / 25, (y + .5 - 46) / 27
            q = math.hypot(iu, iv)
            if q < 1:
                a = math.atan2(iv, iu)
                s = q + math.sin(a * 21 + math.sin(q * 9) * 1.4) * 0.12 + dither(x, y) * 0.1
                c.px(x, y, "bark" if q > 0.93 else "rust" if s > 0.8 else "orange" if s > 0.52 else "gold" if s > 0.34 else "lemon")
    for i in range(9):  # blood vessels
        t = math.radians((-28, -12, 6, 24, 152, 168, 184, 200, 212)[i])
        x, y = 56 + math.cos(t) * 41, 46 + math.sin(t) * 29
        for s in range(13):
            c.px(x, y, "red")
            x -= math.cos(t) * 1.1 + math.sin(s * 1.1 + i) * 0.6
            y -= math.sin(t) * 0.8 + math.cos(s * 0.9 + i) * 0.8
    # slit pupil, with the last diver aboard reflected in it
    for y in range(16, 77):
        w = 8.6 * math.sqrt(max(0, 1 - ((y + .5 - 46) / 29.5) ** 2)) ** 1.25
        for x in range(112):
            if abs(x + .5 - 56) <= w:
                c.px(x, y, "ink")
    glow = Cv(112, 96)
    for y in range(36, 68):
        for x in range(46, 66):
            d = math.hypot((x + .5 - 56) / 6.4, (y + .5 - 54) / 13)
            if d < 1 and dither(x, y) + 0.5 < (1 - d) * 1.5:
                glow.px(x, y, "teal" if d > 0.45 else "sea")
    c.paste(glow, 0, 0)
    small = diver.resize((13, 13), Image.LANCZOS)
    sp = small.load()
    for y in range(13):
        for x in range(13):
            if sp[x, y][3] < 150:
                sp[x, y] = (0, 0, 0, 0)
            else:
                sp[x, y] = min(RGB.values(), key=lambda q: sum((q[i] - sp[x, y][i]) ** 2 for i in range(3)))
    c.paste(small, 50, 50)
    # shine and the heavy lid
    c.blob(38, 30, 7.4, 4.8, ["white", "white"], rot=-0.5)
    c.blob(47, 24.6, 2.4, 1.6, ["white", "white"])
    c.blob(76, 64, 4, 1.8, ["lemon", "cream"], rot=-0.5)
    lid = Cv(112, 96)
    lid.tube([(6, 48), (18, 26), (40, 12.6), (64, 11.4), (90, 21), (106, 44)], lambda u: 6.4 - abs(u - 0.5) * 2, skin, bias=0.05)
    lid.rim(0, 1, "ink")
    c.paste(lid.outline(), 0, 0)
    for y in range(18, 34):  # lid shadow on the eyeball
        for x in range(12, 102):
            u, v = (x + .5 - 56) / 44, (y + .5 - 46) / 31
            if u * u + v * v < 0.93 and dither(x, y) + 0.5 > (y - 17 - u * u * 16) / 8 and c.get(x, y) not in (RGB["ink"], RGB["white"]):
                c.px(x, y, "rust" if c.get(x, y) in (RGB["cream"], RGB["lemon"], RGB["gold"]) else "bark")
    # arms in front, suckers to the glass
    for pts, r0, sd in (([(-6, 74), (10, 90), (30, 92), (42, 82), (38, 71), (29, 73), (30, 79)], 10.5, 1),
                        ([(118, 58), (107, 76), (92, 88), (77, 87), (72, 78), (78, 73)], 11.5, 1)):
        g = Cv(112, 96)
        g.tube(pts, lambda u: r0 * (1 - u * 0.74), skin, bias=0.0)
        path = curve(pts)
        for i in range(4, len(path) - 3, 5):
            (x0, y0), (x1, y1) = path[i - 1], path[i + 1]
            l = math.hypot(x1 - x0, y1 - y0) or 1
            r = r0 * (1 - i / len(path) * 0.74)
            q = -1 if pts[0][0] < 0 else 1
            sx, sy = path[i][0] - (y1 - y0) / l * r * 0.4 * -q, path[i][1] + (x1 - x0) / l * r * 0.4 * -q
            g.blob(sx, sy, r * 0.42, r * 0.38, ["coral", "pink", "cream"])
            g.blob(sx, sy, r * 0.17, r * 0.16, ["blood", "blood"])
        g.rim(0, -1, "pink")
        c.paste(g.outline(), 0, 0)
    return c


def portraits():
    d = Image.open(os.path.join(OUT, "diver.png")).convert("RGBA").crop((0, 0, 26, 26))
    save("portraits", [portrait_bosun(), portrait_pearl(), portrait_undertow(d)])


# ------------------------------------------------------------------ the wreck's guns
def cannon():
    fr = []
    for i in range(3):
        c = Cv(24, 20)
        dx = (0, -3, 0)[i]
        # carriage and wheels
        c.poly([(2 + dx, 11), (15 + dx, 11), (17 + dx, 17), (1 + dx, 17)], "wood", "sand")
        c.rect(3 + dx, 14, 12, 1, "bark")
        barrel = "iron" if i < 2 else ["deep", "iron", "rust", "orange"]
        c.limb(5 + dx, 8.5, 17 + dx, 8, 4.3, 3.2, "iron", -0.06)
        c.limb(16 + dx, 8, 21 + dx, 8, 3.2, 3.7, barrel, 0.06)
        for x in (8, 14):
            c.rect(x + dx, 4.6, 2, 7.4, "gold")
            c.rect(x + dx, 9.6, 2, 2.4, "rust")
        c.blob(1.8 + dx + (1 if i == 1 else 0), 8.5, 1.7, 1.7, "iron", bias=0.1)
        for x in (5, 13):
            c.blob(x + dx, 16.6, 2.6, 2.6, "wood", bias=0.1)
            c.px(x + dx, 16.6, "gold")
        c.rect(22 + dx, 6, 1, 4, "ink")
        c.outline()
        if i == 0:
            c.rect(6, 2, 1, 3, "bone")  # fuse, ready to go
            c.px(6, 1, "gold")
            c.px(7, 1, "lemon")
        elif i == 1:
            c.blob(21.5, 8, 3.4, 4.6, ["orange", "gold", "lemon", "white"])
            for x, y in ((23, 2), (23, 14), (20, 1), (20, 15)):
                c.rect(x, y, 1, 2, "orange")
        else:
            for x, y, r in ((21, 3, 1.8), (18, 1.6, 1.3)):
                c.blob(x, y, r, r, ["steel", "silver"])
        fr.append(c)
    save("cannon", fr)
    c = Cv(10, 10)
    c.blob(5, 5, 3.9, 3.9, ["ink", "deep", "iron", "steel", "silver"])
    c.px(3, 3, "white")
    save("cannonball", [c.outline("black")])


def pits():
    looks = {  # dark, deeper hint, face colours light to dark, lip
        "wreck": ("0b0a14", "15111d", ("ww3", "ww2", "ww1"), "ww4"),
        "reef": ("0a1a26", "0f2835", ("rf3", "rf1", "rf0"), "rf4"),
        "trench": ("05060d", "0a0c1a", ("tw3", "tw2", "tw1"), "tw4"),
    }
    for theme, (dark, hint, face, lip) in looks.items():
        for k, v in (("pit", dark), ("pith", hint)):
            RGB[k] = tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

        def base(seed):
            t = Tile("pit")
            r = random.Random(seed)
            if theme == "wreck":  # beams of the deck below
                t.rect(0, 11, 16, 2, "pith")
                t.rect(10, 0, 2, 16, "pith")
            elif theme == "reef":
                for x in range(16):
                    if x % 5 < 2:
                        t.px(x, 6 + math.sin(x / 16 * TAU) * 1.6, "pith")
                        t.px(x + 3, 13 + math.sin(x / 16 * TAU + 2) * 1.6, "pith")
            else:
                t.blob(5, 5, 3, 2, ["pith", "pith"])
                t.blob(12, 12, 2.4, 1.6, ["pith", "pith"])
                t.px(11, 4, "plum")
                t.px(3, 12, "teal")
            return t

        def top(t):
            c1, c2, c3 = face
            t.rect(0, 0, 16, 1, lip)
            for x in range(16):
                if theme == "wreck":  # snapped board ends hanging over
                    l = 6 + (3, 1, 4, 0, 2)[(x // 3) % 5]
                    for y in range(1, l):
                        t.px(x, y, c3 if x % 3 == 0 else c1 if y < 3 else c2)
                elif theme == "reef":
                    l = 6 + round(math.sin(x / 16 * TAU) * 1.4 + math.sin(x / 8 * TAU + 1))
                    for y in range(1, l):
                        t.px(x, y, c1 if y < 3 else c2 if y < 5 else c3)
                else:
                    l = 7 + (2, 0, 3, 1)[(x // 4) % 4]
                    for y in range(1, l):
                        t.px(x, y, c3 if x % 4 == 3 else c1 if y < 3 else c2 if y < 6 else c3)
            for x in range(16):
                for y in range(5, 11):
                    if t.get(x, y) not in (RGB["pit"], RGB["pith"]) and dither(x, y) + 0.5 < (y - 4) / 7:
                        t.px(x, y, "pit")

        def side(t, left):
            for y in range(16):
                w = {"wreck": 3, "reef": 3 + round(math.sin(y / 16 * TAU) * 0.8), "trench": 3 + (y // 4) % 2}[theme]
                for k in range(w):
                    t.px(k if left else 15 - k, y, lip if k == 0 else face[1] if k < w - 1 else face[2])
                if theme == "wreck" and y % 8 == 7:
                    for k in range(w):
                        t.px(k if left else 15 - k, y, face[2])

        t0, t1, t2, t3, t4 = (base(1) for _ in range(5))
        top(t1)
        side(t2, True)
        side(t3, False)
        side(t4, True)
        side(t4, False)
        # still solid, but not for long
        sheet = Image.open(os.path.join(OUT, f"tiles_{theme}.png")).convert("RGBA")
        t5 = Tile()
        t5.im.paste(sheet.crop((0, 0, 16, 16)), (0, 0))
        t5.p = t5.im.load()
        if theme == "wreck":
            for y0 in (0, 8):  # paler, splitting boards
                t5.rect(0, y0, 16, 7, "ww2")
                t5.rect(0, y0, 16, 1, "ww3")
                t5.rect(0, y0 + 7, 16, 1, "pit")
                for x in range(16):
                    if (x * 5 + y0) % 7 < 3:
                        t5.px(x, y0 + 5, "ww1")
            splits = ([(0, 3), (3, 4), (6, 3), (8, 5), (11, 4), (16, 3)], [(0, 12), (4, 11), (7, 13), (12, 12), (16, 12)], [(8, 5), (7, 8), (8, 10), (7, 13)])
            for r in splits:
                for (x0, y0), (x1, y1) in zip(r, r[1:]):
                    for i in range(9):
                        x, y = x0 + (x1 - x0) * i / 8, y0 + (y1 - y0) * i / 8
                        t5.px(x, y, "pit")
                        t5.px(x, y - 1, "ww3")
            t5.rect(6, 4, 3, 2, "pit")
            t5.rect(3, 11, 2, 1, "pit")
            for x, y in ((13, 1), (14, 1), (1, 9), (12, 10)):
                t5.px(x, y, "moss")
        else:
            glow = {"reef": "rf4", "trench": "tw4"}[theme]
            runs = [[(0, 8), (3, 7), (5, 9), (8, 8), (11, 6), (13, 8), (16, 8)], [(8, 8), (7, 4), (9, 0)], [(8, 8), (9, 12), (7, 16)],
                    [(5, 9), (2, 13)], [(11, 6), (13, 2)]]
            for r in runs:
                for (x0, y0), (x1, y1) in zip(r, r[1:]):
                    for i in range(9):
                        x, y = x0 + (x1 - x0) * i / 8, y0 + (y1 - y0) * i / 8
                        t5.px(x, y + 1, glow)
                for (x0, y0), (x1, y1) in zip(r, r[1:]):
                    for i in range(9):
                        t5.px(x0 + (x1 - x0) * i / 8, y0 + (y1 - y0) * i / 8, "pit")
            t5.rect(7, 7, 3, 2, "pit")
        save(f"pit_{theme}", [t0, t1, t2, t3, t4, t5])


# ------------------------------------------------------------------ the reef's water
def bounce_coral():
    fr = []
    for sx, sy in ((1, 1), (1.14, 0.74), (0.84, 1.2)):
        c = Cv(20, 20)
        g = 18
        h = 13.6 * sy
        c.limb(10, g - 2, 10, g - h * 0.5, 4.0 * sx, 3.4 * sx, ["rust", "orange", "gold", "lemon"])
        cy = g - h * 0.62
        c.blob(10, cy, 8.3 * sx if sx < 1.1 else 8.9, h * 0.44, ["red", "coral", "coral", "pink", "cream"], bias=0.03)
        for x, y, r in ((6, -2, 1.7), (11.4, -3.2, 1.9), (14.6, 0.4, 1.4), (9, 1.4, 1.5)):
            c.blob(10 + (x - 10) * sx, cy + y * sy, r * sx, r * sy * 0.8, ["gold", "lemon", "white"])
        for x in range(20):  # frilled skirt
            if c.get(x, int(cy + h * 0.34))[3] and x % 2:
                c.px(x, cy + h * 0.36, "red")
        fr.append(c.outline())
    save("bounce_coral", fr)


def geyser():
    fr = []
    for i in range(6):
        c = Cv(24, 40)
        rng = random.Random(40 + i)
        if i >= 4:  # water, narrow at the vent and breaking up at the top
            for y in range(4, 34):
                t = (33 - y) / 29
                lean = math.sin(y * 0.22 + i * 2.1) * 1.2 * t
                w = 3.4 + 3.6 * t ** 1.5 + math.sin(y * 0.7 + i * 2.4) * 0.7
                for x in range(24):
                    u = (x + .5 - 12 - lean) / w
                    if abs(u) > 1 or (y < 9 and dither(x, y) + 0.5 > (y - 2) / 7 + 0.35):
                        continue
                    vein = math.sin(x * 1.4 + math.sin(y * 0.55 + i * 2.6) * 2.2 + y * 0.5)
                    col = "foam" if abs(u) > 0.78 else "white" if abs(u) < 0.34 or vein > 0.5 else "mint" if vein > -0.6 else "foam"
                    c.px(x, y, col)
            for k in range(11):  # it opens like a crown and falls back
                a = math.pi * (1.02 + 0.96 * k / 10)
                r = rng.uniform(1.4, 2.7)
                c.blob(12 + math.cos(a) * rng.uniform(5.4, 8.6), 9 + math.sin(a) * rng.uniform(3, 6.4), r, r, ["foam", "mint", "white", "white"])
            for _ in range(8):
                x, y = rng.choice((rng.uniform(1, 5), rng.uniform(19, 23))), rng.uniform(9, 27)
                c.rect(x, y, 1, 2, "mint")
        v = Cv(24, 40)  # the vent itself
        v.blob(12, 34, 9.4, 4.8, ["rf0", "rf1", "rf3", "rf4", "silver"])
        v.blob(12, 32.6, 5.6, 2.3, ["ink", "ink"])
        for x, y in ((5, 35), (17, 36), (9, 37)):
            v.px(x, y, "rf0")
        c.paste(v.outline("rf0"), 0, 0)
        if i < 2:
            c.blob(11 + i * 2, 32 - i * 3, 1.2, 1.2, ["foam", "mint"])
        elif i < 4:
            for _ in range(9):
                r = rng.uniform(1.2, 2.6)
                c.blob(12 + rng.uniform(-5, 5), 32 - rng.uniform(0, 9 + (i - 2) * 4), r, r, ["sea", "foam", "mint", "white"])
        else:
            for x in range(6, 19):
                c.rect(x, 32 + (x % 3 == 0), 1, 2, "white" if x % 2 else "mint")
            fade(c, lambda x, y: 235 if y < 31 else 255)
        fr.append(c)
    save("geyser", fr)


def current():
    fr = []
    rows = ((2, 7, 0, 90), (5, 4, 9, 60), (8, 9, 4, 120), (11, 3, 13, 60), (14, 6, 8, 85))
    for i in range(4):
        c = Cv(16, 16)
        for y, l, x0, a in rows:
            for k in range(l):
                x = (x0 + k + i * 4) % 16
                c.p[x, y] = RGB["mint" if k > l * 0.6 else "foam"][:3] + (int(a * (0.45 + 0.75 * k / l)) + 30,)
            c.p[(x0 + l - 1 + i * 4) % 16, y] = RGB["white"][:3] + (a + 60,)
        fr.append(c)
    save("current", fr)


# ------------------------------------------------------------------ the trench
def crystal():
    fr = []
    for lit in (0, 1):
        c = Cv(18, 26)
        r = ("deep", "teal", "sea", "foam") if not lit else ("sea", "foam", "mint", "white")
        for (bx, by, tx, ty, w) in ((4.6, 22, 3.6, 11, 2.2), (13.4, 22, 14.6, 8, 2.2), (9, 23, 9, 1.6, 4.0), (6.6, 23, 5.6, 8, 2.4), (11.6, 23, 12.4, 12, 2.4)):
            dx, dy = tx - bx, ty - by
            sh = (bx + dx * 0.74, by + dy * 0.74)
            c.poly([(bx - w, by), (sh[0] - w, sh[1]), (tx, ty), (sh[0] + w * 0.1, sh[1]), (bx + w * 0.1, by)], r[2], r[3])
            c.poly([(bx + w * 0.1, by), (sh[0] + w * 0.1, sh[1]), (tx, ty), (sh[0] + w, sh[1]), (bx + w, by)], r[1])
        c.blob(9, 23, 7.6, 2.4, ["tw1", "tw2", "tw3", "tw4"])
        c.outline("ink" if not lit else "teal")
        if lit:
            for x, y in ((9, 5), (4, 13), (15, 11)):
                for d in (-1, 0, 1):
                    c.px(x + d, y, "white")
                    c.px(x, y + d, "white")
        fr.append(c)
    save("crystal", fr)


def mine():
    fr = []
    for i in range(3):
        c = Cv(22, 22)
        for k in range(8):
            a = k / 8 * TAU + 0.39
            c.limb(11, 11, 11 + math.cos(a) * 9, 11 + math.sin(a) * 9, 1.3, 1.3, ["iron", "steel", "silver"])
            c.px(11 + math.cos(a) * 9, 11 + math.sin(a) * 9, "red")
        body = ["deep", "iron", "iron", "steel", "silver"] if i != 1 else ["blood", "blood", "red", "coral", "pink"]
        c.blob(11, 11, 7.2, 7.2, body)
        for x in range(4, 18):
            if c.get(x, 12)[3]:
                c.px(x, 12, "ink" if i != 1 else "blood")
        c.blob(11, 9.4, 2.3, 2.0, ["blood", "red", "red"] if i != 1 else ["gold", "lemon", "white"])
        c.px(10, 8.4, "pink" if i != 1 else "white")
        c.outline()
        if i == 2:  # on the hook: a gold line round it
            c = Cv(22, 22).paste(c, 0, 0)
            src = c.im.copy().load()
            for y in range(22):
                for x in range(22):
                    if src[x, y][:3] == RGB["ink"][:3] and src[x, y][3] and any(
                            not (0 <= x + a < 22 and 0 <= y + b < 22) or not src[x + a, y + b][3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        c.px(x, y, "gold")
        fr.append(c)
    save("mine", fr)


# ------------------------------------------------------------------ objectives
def bell():
    fr = []
    for ang in (0, 0.5, -0.5):
        c = Cv(26, 28)
        c.rect(3, 1, 20, 3, "wood")  # gallows it hangs from
        c.rect(3, 1, 20, 1, "sand")
        for x in (3, 21):
            c.rect(x, 4, 2, 22, "wood")
            c.rect(x, 4, 1, 22, "sand")
            c.rect(x - 1, 25, 4, 2, "bark")
        ca, sa = math.cos(ang), math.sin(ang)
        P = lambda x, y: (13 - (y - 4) * sa + (x - 13) * ca, 4 + (y - 4) * ca + (x - 13) * sa)
        clap = P(13 + ang * 5, 21.6)
        c.blob(clap[0], clap[1], 2.0, 2.0, "iron", bias=0.1)
        for y in range(4, 26):
            for x in range(26):
                dx, dy = x + .5 - 13, y + .5 - 4
                u, v = dx * ca + dy * sa, -dx * sa + dy * ca
                if not 1.5 <= v <= 16.6:
                    continue
                w = 3.0 + 2.6 * math.sqrt(max(0, (v - 1.5) / 6)) if v < 9 else 6.2 + (v - 9) ** 1.7 * 0.09
                w = min(w, 8.6)
                if abs(u) > w:
                    continue
                s = u / w
                k = 4 if -0.62 < s < -0.3 else 3 if s < 0.06 else 2 if s < 0.6 else 1
                if 10.5 < v < 11.6 or v > 15.4:
                    k = max(0, k - 1)
                c.px(x, y, RAMP["brass"][k])
        c.blob(*P(13, 5), 1.8, 1.8, "iron", bias=0.15)
        fr.append(c.outline())
    save("bell", fr)


def strongbox():
    fr = []
    for op in (0, 1):
        c = Cv(26, 22)
        c.rect(2, 9, 22, 11, "iron")
        c.rect(2, 9, 22, 1, "silver")
        c.rect(2, 9, 1, 11, "steel")
        c.rect(23, 9, 1, 11, "deep")
        c.rect(2, 18, 22, 2, "deep")
        for x in (4, 12, 20):
            for y in (11, 16):
                c.px(x, y, "silver")
        if op:
            c.rect(2, 1, 22, 5, "iron")
            c.rect(2, 1, 22, 1, "silver")
            c.rect(3, 3, 20, 3, "deep")
            c.rect(3, 6, 20, 4, "ink")
            for x, y in ((6, 9), (10, 8), (14, 8.4), (18, 8), (21, 9), (8, 10), (16, 10), (12, 10)):
                c.blob(x, y, 2.2, 2.1, ["lilac", "pink", "cream", "white"])
            c.blob(4, 9.6, 1.5, 1.5, "gold")
            c.blob(19, 10, 1.5, 1.5, "gold")
            c.rect(2, 11, 22, 1, "steel")
        else:
            c.poly([(4, 4), (22, 4), (24, 9), (2, 9)], "steel", "silver")
            c.rect(4, 4, 18, 1, "silver")
            for i in range(9):  # chains across it
                for x in (3 + i * 2.4, 22 - i * 2.4):
                    c.rect(x, 6 + i * 1.5, 2, 2, "white" if i % 2 else "iron")
            c.rect(10, 10, 6, 6, "gold")
            c.rect(10, 10, 6, 1, "lemon")
            c.rect(12, 12, 2, 3, "ink")
            c.ring(13, 9.6, 2.8, "silver", 1.2)
            c.rect(10, 10, 6, 1, "lemon")
        c.rect(3, 20, 3, 1, "deep")
        c.rect(20, 20, 3, 1, "deep")
        fr.append(c.outline())
    save("strongbox", fr)


def target_hatch():
    fr = []
    for lit in (0, 1):
        c = Cv(32, 32)
        edge, hi, lo = ("gold", "lemon", "orange") if lit else ("steel", "silver", "iron")
        c.rect(1, 1, 30, 30, edge)
        c.rect(1, 1, 30, 1, hi)
        c.rect(1, 1, 1, 30, hi)
        c.rect(1, 30, 30, 1, lo)
        c.rect(30, 1, 1, 30, lo)
        c.rect(4, 4, 24, 24, "ink")
        for y in range(4, 28):
            for x in range(4, 28):
                gx, gy = (x - 4) % 6, (y - 4) % 6
                if gx < 2 or gy < 2:
                    c.px(x, y, ("sand" if gx == 0 or gy == 0 else "wood") if lit else ("wood" if gx == 0 or gy == 0 else "bark"))
                elif lit:
                    d = math.hypot(x - 15.5, y - 15.5) / 15
                    c.px(x, y, "lemon" if d < 0.35 + dither(x, y) * 0.3 else "gold" if d < 0.75 + dither(x, y) * 0.4 else "orange")
        for x, y in ((2, 2), (29, 2), (2, 29), (29, 29)):
            c.px(x, y, "white")
        if lit:  # arrows pointing in
            for k in range(4):
                a = k * math.pi / 2
                ca, sa = round(math.cos(a)), round(math.sin(a))
                for i in range(3):
                    for q in range(-2 + i, 3 - i):
                        c.px(15.5 + ca * (8 - i) - sa * q, 15.5 + sa * (8 - i) + ca * q, "cream")
        fr.append(c.outline())
    save("target_hatch", fr)


def idol():
    fr = []
    for spent in (0, 1):
        c = Cv(24, 30)
        stone = ["deep", "iron", "steel", "silver"] if spent else ["dusk", "moss", "sea", "foam"]
        c.rect(3, 25, 18, 4, "iron")
        c.rect(3, 25, 18, 1, "silver")
        c.blob(12, 20, 7.2, 6.4, stone)  # squatting body
        for s in (-1, 1):
            c.blob(12 + s * 6.4, 23, 3, 2.8, stone)
            c.limb(12 + s * 6.6, 16, 12 + s * 3.4, 21, 1.7, 1.4, stone, 0.06)
        c.blob(12, 9, 7.6, 7.8, stone, bias=0.04)  # squid skull
        c.blob(12, 4, 5, 3.6, stone, bias=0.08)
        for k in range(5):
            x = 7 + k * 2.5
            c.limb(x, 13, x + (k - 2) * 0.5, 17.4 + (k % 2), 1.3, 0.8, stone, 0.06 if k % 2 else -0.06)
        for s in (-1, 1):
            c.blob(12 + s * 3.2, 9.6, 2.4, 2.0, ["ink", "ink"], rot=s * 0.4)
            if not spent:
                c.rect(12 + s * 3.2 - 1, 9, 2, 1, "lemon")
                c.px(12 + s * 3.2 - (s < 0), 10, "gold")
        if spent:
            for x, y in ((12, 2), (13, 3), (12, 4), (13, 5), (14, 6), (13, 7), (12, 8), (9, 18), (10, 19), (10, 20), (11, 21), (12, 22)):
                c.px(x, y, "ink")
        else:
            c.poly([(12, 18), (15, 21), (12, 24.4), (9, 21)], "red", "pink")  # the stone it guards
            c.px(11, 20, "white")
        for x in (6, 12, 17):
            c.rect(x, 26, 1, 2, "gold" if not spent else "steel")
        fr.append(c.outline())
    save("idol", fr)


def curses():
    fr = []
    c = Cv(12, 12)  # murk: an eye going out
    c.blob(6, 6, 5.0, 3.4, ["steel", "silver", "cream"])
    c.blob(6, 6, 2.2, 2.6, ["plum", "violet"])
    c.px(6, 6, "ink")
    for y in range(6, 12):
        for x in range(12):
            if c.get(x, y)[3] and dither(x, y) + 0.5 < (y - 5) / 4:
                c.px(x, y, "plum")
    fr.append(c.outline())
    c = Cv(12, 12)  # full crew: three heads
    for x, y in ((3.2, 7.6), (8.8, 7.6), (6, 4)):
        c.blob(x, y, 2.6, 2.6, ["ink", "ink"])
        c.blob(x, y, 2.1, 2.1, ["sand", "bone", "cream"])
        c.px(x - 1, y, "ink")
        c.px(x + 0.6, y, "ink")
        c.rect(x - 1, y + 2, 2, 1, "bone")
    fr.append(c.outline())
    c = Cv(12, 12)  # thin air: a struck-out bubble
    c.blob(6, 6, 4.4, 4.4, ["blue", "sky", "foam"])
    c.px(4, 4, "white")
    for i in range(10):
        c.rect(1 + i, 10 - i, 2, 1, "red")
    fr.append(c.outline())
    c = Cv(12, 12)  # frenzy: teeth coming fast
    c.poly([(3, 1), (11, 6), (3, 11), (5, 6)], "red", "coral")
    for y in (3, 6, 9):
        c.rect(0, y, 3, 1, "gold")
    c.px(7, 5, "white")
    c.px(8, 6, "white")
    fr.append(c.outline())
    c = Cv(12, 12)  # restless dead: a skull going off
    for a, b in (((0, 2), (3, 4)), ((11, 2), (8, 4)), ((0, 10), (3, 8)), ((11, 10), (8, 8)), ((6, 0), (6, 2))):
        c.line(*a, *b, "lilac")
    c.blob(6, 6, 3.4, 3.2, ["sand", "bone", "cream"])
    c.rect(4, 5, 1, 2, "ink")
    c.rect(7, 5, 1, 2, "ink")
    c.rect(5, 9, 3, 1, "bone")
    fr.append(c.outline())
    c = Cv(12, 12)  # the eye, wide open, with lashes
    for x, y in ((2, 1), (6, 0), (9, 1), (2, 10), (6, 11), (9, 10)):
        c.px(x, y, "lime")
    c.blob(6, 6, 5.2, 3.8, ["leaf", "lime", "lemon"])
    c.rect(5, 3, 2, 6, "ink")
    c.px(4, 4, "white")
    fr.append(c.outline())
    c = Cv(12, 12)  # tithe: a pearl in an open hand
    c.blob(6, 3.6, 2.7, 2.7, "pearl")
    c.rect(1, 8, 10, 2, "coral")
    c.rect(3, 10, 6, 1, "red")
    for x in (1, 10):
        c.rect(x, 6, 1, 2, "coral")
    fr.append(c.outline())
    c = Cv(12, 12)  # famine: a fish picked clean
    c.rect(3, 5, 6, 1, "bone")
    for x in (4, 6):
        c.rect(x, 3, 1, 5, "cream")
    c.poly([(8, 3), (12, 5.6), (8, 9)], "cream")
    c.px(9, 5, "ink")
    c.poly([(3, 5.5), (0, 2.6), (0, 8.4)], "bone")
    fr.append(c.outline())
    c = Cv(12, 12)  # becalmed: a tail over flat water
    c.poly([(1, 1), (5, 3), (6, 5), (7, 3), (11, 1), (9, 6), (3, 6)], "steel", "silver")
    c.rect(5, 5, 2, 3, "steel")
    c.rect(0, 8, 12, 1, "sky")
    c.rect(2, 10, 8, 1, "blue")
    fr.append(c.outline())
    save("curses", fr)


def remora():
    fr = []
    for i in range(2):  # the tail beats
        c = Cv(16, 10)
        c.limb(5, 5.4, 11.6, 4.8, 1.2, 2.6, ["teal", "sea", "foam", "mint"])
        c.poly([(1, 1.6 + i * 2), (5.6, 5.2), (1, 7 + i * 2)], "foam", "mint")
        c.rect(8, 1, 5, 1, "bone")
        c.rect(12, 4, 1, 2, "ink")
        c.rect(13, 6, 1, 1, "red")
        fr.append(c.outline())
    save("remora", fr)


# ------------------------------------------------------------------ living rooms
def plants():
    def blade(c, x, h, lean, ramp, w=1.6, wave=1.6, ph=0.0):
        pts = [(x + lean * t + math.sin(t * 5 + ph) * wave * t, 23 - h * t) for t in (0, 0.25, 0.5, 0.75, 1)]
        c.tube(pts, lambda u: w * (1.05 - u * 0.75), ramp, bias=0.05)

    weed, kelp, sea = ["moss", "moss", "leaf", "lime"], ["moss", "leaf", "leaf", "lime"], ["teal", "sea", "foam"]
    out = []
    c = Cv(16, 24)  # wreck: eelgrass
    for x, h, l, p in ((4, 14, -2, 0), (7, 20, 1, 1), (10, 17, 0, 2.4), (13, 11, 2, 3)):
        blade(c, x, h, l, weed, 1.3, 1.4, p)
    out.append(c.outline("wf0"))
    c = Cv(16, 24)  # rope end growing fur
    c.tube([(8, 23), (6, 18), (9, 12), (7, 6)], 1.7, ["bark", "wood", "sand", "bone"], paint=lambda u, v, x, y: "wood" if (x + y) % 3 == 0 else None)
    for y in range(6, 22, 2):
        c.px(4 + (y % 4), y, "leaf")
        c.px(11 - (y % 3), y + 1, "moss")
    c.limb(7, 6, 5, 3, 1.2, 0.6, "bone")
    c.limb(7, 6, 10, 3, 1.2, 0.6, "bone")
    out.append(c.outline("wf0"))
    c = Cv(16, 24)  # barnacled post
    c.rect(5, 8, 6, 15, "ww2")
    c.rect(5, 8, 1, 15, "ww4")
    c.rect(10, 8, 1, 15, "ww1")
    c.poly([(5, 8), (7, 5), (8, 7), (10, 4), (11, 8)], "ww2", "ww4")
    for x, y in ((5, 19), (9, 17), (7, 21), (10, 21)):
        c.blob(x, y, 1.8, 1.6, ["iron", "steel", "silver"])
        c.px(x, y, "ink")
    out.append(c.outline("wf0"))
    c = Cv(16, 24)  # pale fungus
    for x, y, r in ((5, 13, 3.6), (11, 9, 3.2), (9, 18, 2.8)):
        c.limb(x, y, 8, 23, 1.0, 1.2, "bone", -0.1)
        c.blob(x, y, r, r * 0.7, ["rust", "sand", "bone", "cream"])
    out.append(c.outline("wf0"))
    save("plants_wreck", out)

    out = []
    c = Cv(16, 24)  # reef: broad kelp
    for x, h, l, p in ((5, 21, -1, 0.4), (10, 18, 2, 2)):
        blade(c, x, h, l, kelp, 2.2, 1.8, p)
        for t in (0.3, 0.55, 0.8):
            c.limb(x + l * t, 23 - h * t, x + l * t + (3.4 if int(t * 20) % 2 else -3.4), 21 - h * t, 1.2, 0.7, kelp)
    out.append(c.outline("rf0"))
    c = Cv(16, 24)  # anemone: low and wide, feelers spread like a crown
    for k in (0, 6, 1, 5, 2, 4, 3):
        t = (k - 3) / 3
        h = 13 - abs(t) * 5 - (k % 2) * 2
        g = Cv(16, 24)
        g.tube([(8 + t * 3, 21), (8 + t * 5, 21 - h * 0.6), (8 + t * 6.4 + (0.8 if k % 2 else -0.6), 21 - h)], 1.0, ["rust", "orange", "gold"])
        g.rect(8 + t * 6.4 + (0.8 if k % 2 else -0.6) - 1, 20 - h, 2, 2, "lemon")
        c.paste(g.outline("rf0"), 0, 0)
    c.blob(8, 21.6, 6.0, 2.6, ["plum", "violet", "lilac", "pink"])
    out.append(c.outline("rf0"))
    c = Cv(16, 24)  # antler coral
    r = ["blood", "red", "coral", "pink"]
    for pts, w in (([(8, 23), (7, 17), (3, 12), (2.4, 5)], 1.6), ([(8, 23), (9, 16), (12.6, 11), (13.4, 3)], 1.6), ([(7.6, 18), (8.4, 11), (7.6, 6)], 1.3),
                   ([(3.4, 12.6), (5.6, 9)], 0.9), ([(12.4, 11), (10.4, 7)], 0.9), ([(12.8, 8), (15, 6.4)], 0.8), ([(2.8, 9), (0.8, 7.4)], 0.8)):
        c.tube(pts, lambda u, w=w: w * (1.1 - u * 0.4), r, bias=0.04)
        c.px(pts[-1][0], pts[-1][1], "cream")
    out.append(c.outline("rf0"))
    c = Cv(16, 24)  # tube sponges
    for x, h, r in ((4.4, 9, 2.2), (8.4, 16, 2.6), (12.2, 11, 2.2)):
        c.limb(x, 22, x, 23 - h, r * 0.8, r, ["orange", "gold", "lemon"], -0.05)
        c.blob(x, 23 - h, r * 0.66, r * 0.42, ["rust", "rust"])
    out.append(c.outline("rf0"))
    save("plants_reef", out)

    out = []
    c = Cv(16, 24)  # trench: lantern stalks
    for x, h, l, p in ((5, 15, -1.5, 0), (9, 20, 1, 1.4), (12, 11, 1.4, 2.6)):
        blade(c, x, h, l, ["deep", "teal", "sea"], 1.1, 1.4, p)
        tx = x + l + math.sin(5 + p) * 1.4
        c.blob(tx, 23 - h, 2.0, 2.0, ["orange", "gold", "lemon", "white"])
    out.append(c.outline("tf0"))
    c = Cv(16, 24)  # tube worms
    for x, h in ((4, 12), (7.4, 18), (10.6, 14), (13, 8)):
        c.limb(x, 23, x, 23 - h, 1.4, 1.4, ["iron", "steel", "silver", "cream"])
        c.blob(x, 22 - h, 1.9, 2.2, "red", bias=0.06)
    out.append(c.outline("tf0"))
    c = Cv(16, 24)  # glow fern
    for s in (-1, 1):
        for k in range(3):
            t = 0.35 + k * 0.32
            c.tube([(8, 23), (8 + s * 3 * t, 23 - 13 * t), (8 + s * 6.6 * t, 20 - 14 * t)], lambda u: 1.2 - u * 0.5, ["plum", "violet", "lilac"])
            c.px(8 + s * 6.6 * t, 20 - 14 * t, "pink")
    blade(c, 8, 19, 0, ["plum", "violet", "lilac", "pink"], 1.3, 0.8, 1)
    out.append(c.outline("tf0"))
    c = Cv(16, 24)  # a hand of bone coral
    for x1, y1 in ((2.4, 11), (5.6, 5), (9.2, 3), (13, 7)):
        c.tube([(8, 22), ((8 + x1) / 2 + (x1 - 8) * 0.24, (24 + y1) / 2), (x1, y1)], lambda u: 1.7 - u * 0.7, ["iron", "steel", "bone", "cream"], bias=-0.03)
    out.append(c.outline("tf0"))
    save("plants_trench", out)


def fish():
    fr = []
    for kind, (ramp, h) in enumerate(((["orange", "gold", "lemon"], 2.6), (["blue", "sky", "mint"], 2.0), (["violet", "lilac", "pink"], 3.2))):
        for i in (0, 1):
            c = Cv(10, 8)
            c.blob(5.6, 4, 3.4, h - 0.4, ramp)
            d = 1 if i else 0
            c.poly([(3, 4), (0.4, 1.6 + d), (0.4, 6.4 - d)], ramp[0], ramp[1])
            if kind == 0:
                c.rect(5, 2, 1, 4, "white")
            elif kind == 1:
                c.rect(3, 4, 4, 1, "white")
            c.px(7, 3, "ink")
            fr.append(c)
    save("fish", fr)


def foregrounds():
    def finish(c):
        inside = depth_inside(c, 4)
        for y in range(96):
            for x in range(96):
                if c.p[x, y][3]:
                    c.p[x, y] = RGB["black"]
        # the outline melts away in steps, as if out of focus
        soft = Cv(96, 96)
        for y in range(96):
            for x in range(96):
                if c.p[x, y][3]:
                    soft.p[x, y] = RGB["black"][:3] + ((90, 150, 196, 222)[min(3, inside(x, y) - 1)],)
                else:
                    n = sum(1 for a in (-2, -1, 0, 1, 2) for b in (-2, -1, 0, 1, 2)
                            if 0 <= x + a < 96 and 0 <= y + b < 96 and c.p[x + a, y + b][3])
                    if n > 4:
                        soft.p[x, y] = RGB["black"][:3] + (46,)
        return soft

    R = ["black", "black"]
    out = []
    c = Cv(96, 96)  # wreck, from below: snapped ribs of the hull
    for x, h, l in ((10, 78, 26), (34, 56, 22), (58, 36, 16)):
        c.tube([(x - 6, 100), (x, 96 - h * 0.5), (x + l, 96 - h)], lambda u: 7.5 - u * 3.5, R)
    c.rect(0, 84, 80, 12, "black")
    c.poly([(80, 84), (92, 90), (96, 96), (70, 96)], "black")
    out.append(finish(c))
    c = Cv(96, 96)  # from above: rope, block and torn sail
    c.poly([(0, 0), (96, 0), (96, 8), (0, 20)], "black")
    c.poly([(0, 10), (44, 8), (38, 34), (30, 26), (24, 50), (14, 36), (6, 62), (0, 58)], "black")
    c.tube([(62, 6), (64, 34), (60, 58)], 1.8, R)
    c.blob(60, 64, 8, 10, R)
    c.tube([(60, 72), (64, 82), (58, 88)], lambda u: 3 - u, R)
    c.tube([(84, 4), (80, 26), (88, 44)], 1.6, R)
    out.append(finish(c))
    c = Cv(96, 96)  # from the side: a yard with chain
    c.tube([(-4, 34), (40, 40), (78, 52)], lambda u: 8 - u * 3.4, R)
    c.poly([(74, 46), (88, 54), (78, 60)], "black")
    for i in range(9):
        c.ring(26 + math.sin(i * 0.5) * 2, 48 + i * 5, 4.2, "black", 2)
    c.rect(0, 0, 8, 96, "black")
    out.append(finish(c))
    save("foreground_wreck", out)

    out = []
    c = Cv(96, 96)  # reef: kelp from below
    for x, h, p in ((8, 86, 0), (22, 64, 1.2), (36, 74, 2.2), (52, 44, 3.1), (66, 30, 0.6)):
        pts = [(x + math.sin(t * 6 + p) * 6 * t, 98 - h * t) for t in (0, .2, .4, .6, .8, 1)]
        c.tube(pts, lambda u: 3.6 - u * 2.2, R)
        for i, (px, py) in enumerate(pts[1:5]):
            s = 1 if i % 2 else -1
            c.blob(px + s * 7, py, 7, 2.8, R, rot=-s * 0.5)
    c.blob(30, 98, 52, 10, R)
    out.append(finish(c))
    c = Cv(96, 96)  # hanging soft coral
    c.blob(40, -4, 62, 14, R)
    for x, l, p in ((6, 52, 0), (20, 34, 1), (34, 58, 2), (50, 28, 3), (64, 40, 4), (82, 18, 5)):
        c.tube([(x, 0), (x + math.sin(p) * 5, l * 0.5), (x + math.cos(p) * 6, l)], lambda u: 4.4 - u * 1.4, R)
        c.blob(x + math.cos(p) * 6, l, 4.6, 5, R)
    out.append(finish(c))
    c = Cv(96, 96)  # sea fan from the side
    for k in range(11):
        a = (k - 5) * 0.21
        c.tube([(-4, 50), (32 * math.cos(a), 50 + 40 * math.sin(a)), (74 * math.cos(a) - abs(k - 5) * 2, 50 + 72 * math.sin(a))], lambda u: 2.8 - u * 1.4, R)
    for r in (26, 42, 58, 70):
        for k in range(70):
            a = (k / 69 - 0.5) * 2.0
            c.rect(r * math.cos(a), 50 + r * 0.98 * math.sin(a), 2, 2, "black")
    c.blob(0, 50, 10, 22, R)
    out.append(finish(c))
    save("foreground_reef", out)

    out = []
    c = Cv(96, 96)  # trench: basalt teeth
    for x, h, w in ((4, 88, 11), (20, 60, 9), (34, 72, 8), (50, 38, 9), (66, 48, 6), (80, 20, 8)):
        c.poly([(x - w, 97), (x - w * 0.5, 97 - h * 0.7), (x + 1, 97 - h), (x + w * 0.6, 97 - h * 0.62), (x + w, 97)], "black")
    out.append(finish(c))
    c = Cv(96, 96)  # hanging spines
    for x, h, w in ((6, 72, 10), (22, 40, 9), (36, 58, 8), (54, 26, 9), (70, 38, 7), (88, 16, 9)):
        c.poly([(x - w, -1), (x - w * 0.4, h * 0.6), (x + 1, h), (x + w * 0.6, h * 0.55), (x + w, -1)], "black")
    out.append(finish(c))
    c = Cv(96, 96)  # ribs of something enormous
    for k, y in enumerate((8, 30, 52, 74)):
        c.tube([(-6, y + 6), (26, y - 4), (58 - k * 5, y + 4), (70 - k * 6, y + 18)], lambda u: 6 - u * 4.4, R)
    c.tube([(2, -4), (5, 48), (1, 100)], 8, R)
    out.append(finish(c))
    save("foreground_trench", out)


def cracks():
    fr = []
    for i in range(3):
        rng = random.Random(70 + i)
        c = Cv(40, 28)

        def walk(x, y, a, n):
            for _ in range(n):
                for _ in range(2):
                    alpha(c, x, y, "black", 205)
                    if c.p[int(max(0, min(39, x))), int(max(0, min(27, y + 1)))][3] == 0:
                        alpha(c, x, y + 1, "silver", 60)
                    x += math.cos(a)
                    y += math.sin(a) * 0.68
                a += rng.uniform(-0.6, 0.6)
                if rng.random() < 0.22 and n > 3:
                    walk(x, y, a + rng.choice((-1, 1)) * 0.9, n // 2)

        arms = 6 + i
        for k in range(arms):
            walk(20, 14, k / arms * TAU + rng.uniform(-0.25, 0.25), rng.randrange(5, 8))
        for _ in range(12):
            x, y = 20 + rng.uniform(-3, 3), 14 + rng.uniform(-2, 2)
            alpha(c, x, y, "black", 215)
        fr.append(c)
    save("cracks", fr)


def barnacles():
    c = Cv(14, 8)
    c.art(0, 0, ["......kk......",
                 ".kk..kLLk..kk.",
                 "kLgk.kLgk.kLgk",
                 "kLggkLggokgLok",
                 "kLgokLgggokgok",
                 "kggooLgggoogok",
                 "kooooooooooook",
                 ".kkkkkkkkkkkk."], {"k": "ink", "L": "lemon", "g": "gold", "o": "orange"})
    save("barnacles", [c])


# ------------------------------------------------------------------ the Drop
def drop_bg():
    W, H = 480, 270
    c = Cv(W, H)
    p = c.p
    w = lambda y, s: 74 + 11 * math.sin(y / H * TAU * 2 + s) + 6 * math.sin(y / H * TAU * 5 + s * 2.3) + 3 * math.sin(y / H * TAU * 11 + s)
    left = [w(y, 0.4) for y in range(H)]
    right = [w(y, 3.1) for y in range(H)]
    mid = ["0a1220", "0c1627", "0e1b2f", "102138", "122841"]
    cols = [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for h in mid]
    for y in range(H):
        for x in range(W):
            d = abs(x - 240) / 170
            v = 3.9 - d * 3.4 + 0.5 * math.sin(x * 0.07 + math.sin(y / H * TAU) * 1.2) + dither(x, y) * 0.9
            p[x, y] = cols[max(0, min(4, int(v)))]
    rng = random.Random(3)
    RGB["_w0"], RGB["_w1"], RGB["_w2"], RGB["_w3"], RGB["_w4"] = (tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for h in ("0a0c18", "12172b", "1c2542", "2a3a5e", "456087"))
    rock = ["_w0", "_w1", "_w2", "_w2", "_w3", "_w4"]
    wall = Cv(W, H)
    # a second, further layer of wall behind the first
    for y in range(H):
        for s, prof in ((0, left), (1, right)):
            q = prof[(y + 70) % H] + 26
            for x in range(int(q)):
                X = x if s == 0 else W - 1 - x
                p[X, y] = RGB["_w1"] if dither(X, y) < 0.36 else RGB["_w0"]
            X = int(q) if s == 0 else W - 1 - int(q)
            p[X, y] = RGB["_w2"]
    far = Cv(W, H)
    for s, prof in ((0, left), (1, right)):
        for _ in range(130):
            y = rng.uniform(0, H)
            rx, ry = rng.uniform(5, 11), rng.uniform(4, 8)
            x = min(prof[(int(y) + 70) % H], prof[(int(y + ry) + 70) % H], prof[(int(y - ry) + 70) % H]) + 25 - rx - rng.uniform(0, 34)
            for off in (-H, 0, H):
                far.blob(x if s == 0 else W - x, y + off, rx + 1, ry + 1, ["_w0", "_w0"])
                far.blob(x if s == 0 else W - x, y + off, rx, ry, ["_w0", "_w1", "_w1", "_w1", "_w2"], bias=-0.05)
    c.paste(far, 0, 0)

    def boulder(x, y, rx, ry, bias):
        for off in (-H, 0, H):
            if -ry - 2 < y + off < H + ry + 2:
                wall.blob(x, y + off, rx + 1.4, ry + 1.4, ["_w0", "_w0"])
                wall.blob(x, y + off, rx, ry, rock, bias=bias)

    for y in range(H):
        wall.rect(0, y, left[y], 1, "_w1")
        wall.rect(W - right[y], y, right[y] + 1, 1, "_w1")
    stones = []
    for s in (0, 1):
        for _ in range(200):
            y = rng.uniform(0, H)
            q = (left if s == 0 else right)[int(y)]
            t = rng.random() ** 0.8
            stones.append((s, t * q, y, rng.uniform(8, 17), rng.uniform(6, 12), t))
    for s, x, y, rx, ry, t in sorted(stones, key=lambda k: k[5]):
        x = min(x, (left if s == 0 else right)[int(y)] - rx * 0.7)
        boulder(x if s == 0 else W - x, y, rx, ry, -0.34 + t * 0.3)
    c.paste(wall, 0, 0)
    # ledges with growth, and the ship's timbers driven into the rock
    for s, y, kind in ((0, 42, 0), (0, 128, 1), (0, 206, 2), (1, 20, 1), (1, 96, 2), (1, 168, 0), (1, 236, 1)):
        q = (left if s == 0 else right)[y]
        f = lambda x: x if s == 0 else W - x
        d = 1 if s == 0 else -1
        g = Cv(W, H)
        if kind == 0:
            g.limb(f(q - 34), y - 9, f(q + 20), y + 5, 3.8, 3.2, ["dusk", "bark", "ww2", "ww3"])
            g.poly([(f(q + 18), y + 1), (f(q + 27), y + 8), (f(q + 18), y + 9)], "ww2", "ww3")
            for k in range(5):
                g.rect(f(q + 4) + d * k * 0.4, y + 8 + k * 3, 1, 2, "steel")
        elif kind == 1:
            for k, h in enumerate((9, 14, 7)):
                x = f(q - 6 + k * 5)
                g.limb(x, y, x, y - h, 1.0, 0.9, ["deep", "teal", "sea"])
                g.blob(x, y - h, 2.6, 1.9, ["teal", "sea", "foam", "mint"])
            g.blob(f(q - 2), y + 2, 13, 4, rock, bias=0.02)
        else:
            for k in range(4):
                g.tube([(f(q - 18), y + k * 7 - 8), (f(q + 2), y + k * 7 - 13), (f(q + 15 - k * 2), y + k * 7 - 4)], lambda u: 2.4 - u * 1.4, ["iron", "steel", "steel", "bone"], bias=-0.14)
        c.paste(g.outline("_w0"), 0, 0)
    # faint lines of falling silt, lined up so they cross the seam
    for k in range(26):
        x, y, l = rng.randrange(110, 370), rng.randrange(H), rng.randrange(6, 20)
        for i in range(l):
            p = c.p
            yy = (y + i) % H
            if p[x, yy] in cols:
                p[x, yy] = tuple(int(h) for h in (26, 52, 78)) + (255,)
    c.im.save(os.path.join(OUT, "drop_bg.png"))


def drop_junk():
    fr = []
    c = Cv(48, 24)  # a beam snapped in the middle
    c.poly([(1, 8), (44, 6), (47, 10), (43, 12), (47, 16), (2, 17)], "wood", "sand")
    c.poly([(1, 8), (44, 6), (45, 9), (1, 11)], "sand", "bone")
    for x, l in ((6, 12), (16, 18), (24, 10)):
        c.rect(x, 13, l, 1, "bark")
    c.rect(8, 7, 4, 10, "iron")
    c.rect(8, 7, 1, 10, "silver")
    c.px(10, 10, "white")
    c.px(10, 14, "white")
    c.rect(30, 9, 4, 3, "bark")
    fr.append(c.outline())
    c = Cv(48, 24)  # mast with a rag of sail
    c.limb(4, 6, 44, 6, 3.4, 2.8, "wood", 0.08)
    for x in (12, 13, 30, 31):
        c.rect(x, 2, 1, 8, "bone" if x % 2 == 0 else "sand")
    for x in range(14, 40):
        l = 8 + math.sin(x * 0.5) * 3 + math.sin(x * 1.7) * 2 - abs(x - 25) * 0.15
        for y in range(int(l)):
            c.px(x, 9 + y, "silver" if (x + y // 3) % 7 < 2 else "bone" if y < l - 2 else "sand")
    fr.append(c.outline())
    c = Cv(48, 24)  # rock shelf
    for x, y, rx, ry in ((10, 13, 9, 7), (38, 13, 9, 6.4), (24, 13, 13, 8.6)):
        c.blob(x, y, rx, ry, ["tw1", "tw2", "tw3", "steel", "silver"])
    for x, h in ((14, 6), (18, 9), (33, 6)):
        c.limb(x, 7, x, 9 - h * 0.7, 0.9, 0.8, ["teal", "sea"])
        c.blob(x, 8 - h * 0.7, 1.9, 1.4, ["sea", "foam", "mint"])
    fr.append(c.outline())
    c = Cv(48, 24)  # net full of bottles
    for x, y, a in ((14, 13, 0.5), (24, 11, -0.4), (33, 14, 0.9), (20, 17, 1.4)):
        c.limb(x - math.cos(a) * 4, y - math.sin(a) * 4, x + math.cos(a) * 2, y + math.sin(a) * 2, 2.6, 2.4, ["moss", "leaf", "lime"])
        c.limb(x + math.cos(a) * 3, y + math.sin(a) * 3, x + math.cos(a) * 6, y + math.sin(a) * 6, 1.1, 1.1, ["leaf", "lime"])
    for k in range(-10, 60, 6):
        for y in range(2, 22):
            for x in (k + y, k + 24 - y):
                u = ((x - 24) / 21) ** 2 + ((y - 12) / 9.6) ** 2
                if u < 1:
                    c.px(x, y, "sand")
    for a in range(0, 360, 4):
        t = math.radians(a)
        c.px(24 + math.cos(t) * 21, 12 + math.sin(t) * 9.6, "bone")
    for k in range(5):
        c.blob(6 + k * 9, 21 - abs(k - 2) * 1.6, 2.0, 2.0, ["rust", "orange", "gold"])
    fr.append(c.outline())
    save("drop_junk", fr)


def diver_sink():
    """Hanging on to the chain while the anchor pulls him down. The chain leaves at the bottom centre."""
    fr = []
    for i in range(4):
        a = math.sin(i / 4 * TAU)
        b = math.cos(i / 4 * TAU)
        c = Cv(26, 26)
        cx = 13
        # scarf streams upward
        c.tube([(cx - 5, 13), (cx - 8.4 + a * 0.6, 8.4), (cx - 9.4 - a * 1.4, 2.4)], lambda u: 1.7 - u * 0.7, "red", bias=0.1)
        # legs dangle, crossed a little, kicking slowly
        for s in (-1, 1):
            kick = a * s
            c.limb(cx + s * 2, 17.6, cx + s * 3.4 + kick * 0.8, 20.6, 1.9, 1.7, "suit", 0 if s > 0 else -0.1)
            c.limb(cx + s * 3.4 + kick * 0.8, 20.6, cx + s * 3.8 - kick * 0.8, 23, 1.7, 1.4, "suit", 0 if s > 0 else -0.1)
            c.rect(round(cx + s * 3.8 - kick * 0.8) - 2, 23, 4, 2, "iron")
            c.rect(round(cx + s * 3.8 - kick * 0.8) - 2, 23, 3, 1, "steel")
        c.blob(cx, 16.4, 4.6, 4.0, "suit", bias=0.05)
        hy = 8.8 + b * 0.4
        c.blob(cx, hy + 5, 5.2, 1.9, "red")
        for s in (-1, 1):
            c.blob(cx + s * 6, hy + 0.8, 1.5, 2.0, "brass", bias=-0.18)
        c.blob(cx, hy, 6.4, 6.1, "brass")
        c.blob(cx, hy + 1.2, 4.4, 4.0, ["rust", "orange", "gold"])
        c.blob(cx, hy + 1.4, 3.5, 3.1, ["ink", "ink", "deep", "teal"])
        for dx in (-2, 1):  # looking down
            c.rect(cx + dx, hy + 1 + (i == 3), 1, 1 if i == 3 else 2, "mint")
        c.px(cx - 3, hy - 0.6, "sky")
        c.px(cx - 3, hy - 4, "white")
        c.px(cx - 4, hy - 3, "lemon")
        # chain and both hands on it, in front of everything
        c.outline()
        g = Cv(26, 26)
        for k, y in enumerate(range(15, 26, 2)):
            g.rect(cx - 1 + (k + i) % 2, y, 2 - (k + i) % 2, 2, "silver" if k % 2 else "steel")
        for s in (-1, 1):
            g.tube([(cx + s * 4.6, 14.6), (cx + s * 5.6, 17.4), (cx + s * 1.4, 17.6 + (s > 0) * 1.8)], 1.5, "suit", bias=0.06)
            g.blob(cx + s * 0.6, 17.6 + (s > 0) * 2.0, 1.9, 1.6, "brass")
        c.paste(g.outline(), 0, 0)
        fr.append(c)
    save("diver_sink", fr)


SHEETS = [whale, portraits, cannon, pits, bounce_coral, geyser, current, crystal, mine, bell, strongbox, target_hatch, idol, curses, remora,
          plants, fish, foregrounds, cracks, barnacles, drop_bg, drop_junk, diver_sink]

if __name__ == "__main__":
    import sys
    for f in SHEETS:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
