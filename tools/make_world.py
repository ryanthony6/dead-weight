"""Draws tiles, items, icons, interface pieces, the title screen and the app icon."""
import math
import os
import random
from PIL import Image
import pix
from pix import Cv, RAMP, RGB, strip

HERE = os.path.dirname(__file__)
OUT = os.path.join(HERE, "..", "assets", "sprites")
TAU = math.tau

# Muted floor and wall tones. Actors use the bright palette, so these stay dull on purpose.
EXTRA = {
    "wf0": "2a222c", "wf1": "352b35", "wf2": "3e323b", "wf3": "493b42", "wf4": "5c4a4c",
    "ww0": "1a1524", "ww1": "2a1f2d", "ww2": "553640", "ww3": "7d5049", "ww4": "a3705a",
    "rf0": "264753", "rf1": "2f5560", "rf2": "376069", "rf3": "426c72", "rf4": "588084",
    "rw0": "2c1a3a", "rw1": "46244f", "rw2": "80365f", "rw3": "b04f6c", "rw4": "d97a7e",
    "tf0": "0d1020", "tf1": "14182c", "tf2": "1a1f37", "tf3": "222943", "tf4": "2f3957",
    "tv0": "1c3345",
    "tw0": "07080f", "tw1": "10122a", "tw2": "28264e", "tw3": "3b3a6e", "tw4": "565a94",
}
for _k, _v in EXTRA.items():
    pix.PAL[_k] = _v
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def save(name, frames):
    os.makedirs(OUT, exist_ok=True)
    strip(frames).save(os.path.join(OUT, name + ".png"))


def alpha(c, x, y, col, a):
    x, y = int(math.floor(x)), int(math.floor(y))
    if 0 <= x < c.w and 0 <= y < c.h:
        c.p[x, y] = RGB[col][:3] + (int(a),)


# ------------------------------------------------------------------ tiles
class Tile(Cv):
    """A 16x16 canvas that wraps around, so nothing drawn on it can leave a seam."""

    def __init__(self, base=None):
        super().__init__(16, 16)
        if base:
            self.rect(0, 0, 16, 16, base)

    def px(self, x, y, c):
        super().px(int(math.floor(x)) % 16, int(math.floor(y)) % 16, c)


def specks(t, rng, col, n):
    for _ in range(n):
        t.px(rng.randrange(16), rng.randrange(16), col)


def wreck_floor(v, rng):
    t = Tile("wf2")
    joints = {0: (3, None), 1: (None, 11), 2: (12, 5), 3: (None, None)}[v % 4]
    for b in range(2):
        y = b * 8
        t.rect(0, y, 16, 1, "wf3")
        t.rect(0, y + 7, 16, 1, "wf0")
        # grain: long wandering lines that close up on themselves across the tile
        ph, gy = rng.random() * TAU, y + 3 + rng.randrange(2)
        for x in range(16):
            if (x + v * 5 + b * 3) % 16 < 11:
                t.px(x, gy + math.sin(x / 16 * TAU + ph) * 0.9, "wf1")
        x, l = rng.randrange(16), rng.randrange(3, 6)
        t.rect(x, y + 5, l, 1, "wf1")
        t.rect(x + 7, y + 2, 3, 1, "wf3")
        j = joints[b]
        if j is not None:
            t.rect(j, y, 1, 7, "wf0")
            t.rect(j + 1, y + 1, 1, 6, "wf3")
            for yy in (2, 5):
                t.px(j - 2, y + yy, "wf0")
                t.px(j + 3, y + yy, "wf0")
    if v == 1:  # an eye in the grain
        t.blob(5, 3.6, 2.4, 1.5, ["wf1", "wf1"])
        t.rect(4, 3, 2, 1, "wf0")
    elif v == 3:  # worn smooth by boots
        t.rect(2, 11, 9, 1, "wf3")
        t.rect(5, 12, 7, 1, "wf3")
    elif v == 4:  # split board
        for i, x in enumerate(range(3, 12)):
            y = 3 + (i % 3 == 1)
            t.px(x, y, "ww0")
            t.px(x, y + 1, "wf0")
            t.px(x, y - 1, "wf4")
    elif v == 5:  # somebody counting days
        for x in (4, 6, 8, 10):
            t.rect(x, 10, 1, 4, "wf0")
            t.px(x + 1, 11, "wf4")
        for i in range(8):
            t.px(3 + i, 13 - i // 3, "wf0")
    elif v == 6:  # weed growing through the seam
        for x in range(2, 13):
            if rng.random() < 0.75:
                t.px(x, 7, "moss")
            if rng.random() < 0.35:
                t.px(x, 6, "moss")
            if rng.random() < 0.3:
                t.px(x, 8, "moss")
    elif v == 7:  # iron strap
        t.rect(6, 0, 4, 16, "wf1")
        t.rect(6, 0, 1, 16, "wf4")
        t.rect(9, 0, 1, 16, "wf0")
        for y in (3, 11):
            t.px(7, y, "steel")
            t.px(8, y + 1, "wf0")
    return t


def reef_floor(v, rng):
    t = Tile("rf2")
    ph = v * 1.3
    for k in range(2):  # long ripples that run on into the next tile
        y0 = 3 + k * 8
        for x in range(16):
            y = y0 + math.sin(x / 16 * TAU + ph + k * 2.1) * 1.5
            gap = (x * 3 + v * 5 + k * 7) % 16
            if gap < 11:
                t.px(x, y, "rf1")
                t.px(x, y - 1, "rf3")
    specks(t, rng, "rf3", 3)
    specks(t, rng, "rf1", 3)
    if v == 1:
        t.px(11, 6, "rf4")
        t.px(12, 7, "rf4")
        t.px(11, 7, "rf1")
    elif v == 3:  # broken shell bits
        for x, y in ((4, 7), (9, 14)):
            t.rect(x, y, 2, 1, "rf4")
            t.px(x + 1, y + 1, "rf0")
    elif v == 4:  # half-buried scallop
        t.blob(8, 8, 3.4, 2.8, ["rf1", "rf4", "rf4"])
        for x in (6, 8, 10):
            t.rect(x, 7, 1, 2, "rf1")
        t.rect(5, 10, 7, 1, "rf1")
    elif v == 5:  # pebbles
        for x, y in ((4, 5), (10, 9), (7, 12)):
            t.blob(x, y, 1.9, 1.5, ["rf0", "rf1", "rf4"])
    elif v == 6:  # a crab's trail
        for i in range(7):
            x, y = 2 + i * 2, 5 + math.sin(i * 0.8) * 2
            t.px(x, y, "rf0")
            t.px(x, y + 4, "rf0")
    elif v == 7:  # an arm of a starfish print
        for k in range(5):
            a = k / 5 * TAU - math.pi / 2
            for r in range(5):
                t.px(8 + math.cos(a) * r, 8 + math.sin(a) * r, "rf1")
                t.px(8 + math.cos(a) * r, 9 + math.sin(a) * r, "rf3")
    return t


def trench_floor(v, rng):
    t = Tile("tf2")
    for _ in range(3):
        t.blob(rng.randrange(16), rng.randrange(16), rng.uniform(1.5, 3), rng.uniform(1, 2), ["tf1", "tf1"])
    specks(t, rng, "tf3", 6)
    specks(t, rng, "tf1", 4)
    if v == 2:
        t.blob(9, 6, 4.0, 2.6, ["tf1", "tf1"])
    elif v == 3:  # a vein so faint you only half see it
        for x in range(4, 9):
            t.px(x, 10 - x * 0.5, "tv0")
    if v in (4, 5):  # glowing vein with a side branch
        a, b, hi = ("teal", "sea", "foam") if v == 4 else ("plum", "violet", "lilac")
        flip = 1 if v == 4 else -1
        run = [(x, 8 + flip * ((x - 8) * 0.5 + math.sin(x * 0.5) * 1.4)) for x in range(1, 15)]
        for x, y in run:
            t.px(x, y - 1, "tf1")
            t.px(x, y + 1, "tf1")
        for x, y in run:
            t.px(x, y, hi if x in (7, 8) else b if 4 < x < 12 else a)
        for i in range(1, 5):  # a side branch
            t.px(run[8][0] + i, run[8][1] - flip * i, a)
    elif v == 6:  # vents
        for x, y in ((5, 5), (10, 10), (11, 4)):
            t.blob(x, y, 1.9, 1.4, ["tf0", "tf0"])
            t.rect(x - 1, y - 2, 3, 1, "tf4")
    elif v == 7:  # something's rib, mostly buried
        for x, h in ((4, 3), (7, 4), (10, 3)):
            t.rect(x, 9 - h, 1, h, "tw4")
            t.px(x + 1, 9 - h, "tw4")
            t.rect(x - 1, 9, 3, 1, "tf0")
    return t


def wreck_wall(v, rng):
    if v < 4:  # tops: deck beams seen from above
        t = Tile("ww1")
        for x in (0, 8):
            t.rect(x, 0, 1, 16, "ww0")
        for _ in range(3):
            t.rect(rng.randrange(16), rng.randrange(16), 1, rng.randrange(3, 7), "ww0")
        if v == 2:
            t.px(4, 4, "steel")
            t.px(12, 11, "steel")
        return t
    t = Tile("ww2")
    t.rect(0, 0, 16, 2, "ww4")
    t.rect(0, 2, 16, 1, "ww1")
    for x in (0, 5, 11):  # upright planks
        t.rect(x, 3, 1, 13, "ww1")
        t.rect(x + 1, 3, 1, 10, "ww3")
    for y in range(3, 16):
        if rng.random() < 0.4:
            t.px(rng.randrange(16), y, "ww1")
    t.rect(0, 13, 16, 3, "ww1")
    t.rect(0, 13, 16, 1, "ww2")
    if v == 5:
        t.rect(0, 7, 16, 2, "iron")
        t.rect(0, 7, 16, 1, "steel")
        for x in (3, 8, 13):
            t.px(x, 7, "silver")
    elif v == 6:  # porthole
        t.blob(8, 8, 5, 4.8, "brass")
        t.blob(8, 8, 3.3, 3.2, ["ink", "deep", "teal", "sea"])
        t.px(6, 6, "foam")
    elif v == 7:  # weed hanging down
        for x in range(1, 15, 2):
            t.rect(x, 2, 1, rng.randrange(2, 9), "moss")
            t.px(x, 3, "leaf")
    return t


def reef_wall(v, rng):
    if v < 4:
        t = Tile("rw1")
        for _ in range(4):
            x, y = rng.randrange(16), rng.randrange(16)
            t.blob(x, y, 2.4, 2.0, ["rw0", "rw0"])
            t.blob(x - 0.5, y - 0.5, 1.7, 1.3, ["rw1", "rw1"])
        specks(t, rng, "rw2", 2)
        return t
    t = Tile("rw1")
    t.rect(0, 0, 16, 9, "rw2")
    for x, y, rx, ry in ((2, 10, 3.6, 3.4), (9, 11, 4.2, 3.0), (14, 9, 2.6, 3.6), (5, 4, 4.6, 4.2), (13, 3, 3.4, 3.6)):
        t.blob(x, y, rx + 0.8, ry + 0.8, ["rw1", "rw1"])
        t.blob(x, y, rx, ry, ["rw2", "rw2", "rw3", "rw3", "rw4"], bias=-0.04)
    for x, y in ((5, 5), (8, 3), (13, 5), (9, 12), (2, 11), (14, 9)):
        t.px(x, y, "rw1")
    t.rect(0, 0, 16, 1, "rw4")
    t.rect(0, 13, 16, 3, "rw1")
    t.rect(0, 15, 16, 1, "rw0")
    for x in range(16):
        if (x * 7 + v) % 5 < 2:
            t.px(x, 13, "rw2")
    if v == 5:  # tube sponges
        for x, h in ((4, 8), (8, 11), (11, 6)):
            t.limb(x + 0.5, 13, x + 0.5, 14 - h, 1.5, 1.7, "leaf")
            t.px(x, 13 - h, "moss")
    elif v == 6:  # anemone
        for k in range(7):
            t.limb(8, 11, 8 + (k - 3) * 1.8, 5 + abs(k - 3) * 0.8, 1.0, 0.8, ["orange", "gold", "lemon"])
        t.blob(8, 12, 3.4, 2, "coral")
    elif v == 7:  # shells set in the rock
        t.blob(5, 7, 2.6, 2.4, "pearl")
        t.rect(5, 6, 1, 3, "steel")
        t.blob(12, 10, 2.0, 1.8, "bone")
    return t


def trench_wall(v, rng):
    if v < 4:
        t = Tile("tw1")
        for _ in range(3):
            x, y = rng.randrange(16), rng.randrange(16)
            for i in range(5):
                t.px(x + i, y + i // 2, "tw0")
        specks(t, rng, "tw2", 2)
        return t
    t = Tile("tw2")
    xs = (0, 4, 9, 13)  # basalt columns
    for i, x in enumerate(xs):
        w = (xs[(i + 1) % 4] - x) % 16
        top = (1, 0, 2, 1)[(i + v) % 4]
        t.rect(x, top, w, 16 - top, "tw2")
        t.rect(x, top, w, 2, "tw4")
        t.rect(x, top + 2, 1, 12 - top, "tw3")
        t.rect(x + w - 1, top + 1, 1, 15 - top, "tw0")
        for yy in range(top):
            t.rect(x, yy, w, 1, "tw1")
    t.rect(0, 13, 16, 3, "tw1")
    t.rect(0, 15, 16, 1, "tw0")
    if v == 5:  # glowing crack
        x = 7
        for y in range(3, 14):
            t.px(x, y, "sea" if 5 < y < 11 else "teal")
            t.px(x + 1, y, "teal")
            if 6 < y < 10:
                t.px(x, y, "foam")
            x += rng.choice((-1, 0, 1, 0))
    elif v == 6:  # eyes in the dark
        t.blob(8, 8, 5, 3.6, ["tw0", "tw0"])
        for x in (6, 10):
            t.px(x, 8, "gold")
            t.px(x, 7, "gold")
    elif v == 7:  # glow buds
        for x, y in ((3, 6), (7, 10), (11, 5), (13, 9)):
            t.rect(x, y, 2, 2, "violet")
            t.px(x, y, "pink")
    return t


def decal_wreck(k):
    c = Cv(16, 16)
    if k == 0:  # rope coil
        for r in (6, 4, 2):
            c.ring(8, 8, r, "sand", 1)
        c.line(13, 9, 15, 13, "sand")
        return c.outline("wf0")
    if k == 1:  # bottle
        c.limb(4, 11, 9, 7, 2.2, 2.0, ["moss", "leaf", "lime"])
        c.limb(10, 6, 12, 4.4, 0.9, 0.9, ["moss", "leaf"])
        return c.outline("wf0")
    if k == 2:  # fish bones
        c.line(3, 8, 11, 8, "bone")
        for x in (5, 7, 9):
            c.line(x, 6, x, 10, "bone")
        c.blob(12.5, 8.5, 2, 2, "bone")
        c.px(13, 8, "ink")
        c.line(3, 6, 3, 10, "bone")
        return c.outline("wf0")
    if k == 3:  # broken plank
        c.poly([(1, 10), (12, 5), (14, 7), (3, 13)], "ww3", "ww4")
        c.px(5, 10, "silver")
        return c.outline("wf0")
    if k == 4:  # playing cards
        c.poly([(3, 5), (8, 4), (9, 10), (4, 11)], "cream")
        c.poly([(8, 7), (12, 8), (11, 14), (7, 13)], "bone")
        c.rect(5, 7, 2, 2, "red")
        c.rect(9, 10, 1, 2, "ink")
        return c.outline("wf0")
    if k == 5:  # weed tuft
        for x, h, l in ((5, 7, -1), (8, 10, 0), (11, 6, 1)):
            c.limb(x, 13, x + l, 13 - h, 1.1, 0.6, "leaf")
        return c.outline("wf0")
    if k == 6:  # tin mug
        c.rect(5, 6, 6, 6, "steel")
        c.rect(5, 6, 1, 6, "silver")
        c.rect(5, 5, 6, 1, "ink")
        c.line(11, 7, 12, 7, "steel")
        c.line(12, 7, 12, 10, "steel")
        return c.outline("wf0")
    for x, y in ((4, 6), (9, 5), (7, 10), (12, 11), (3, 12)):  # nails
        c.line(x, y, x + 2, y + 1, "steel")
        c.px(x, y, "silver")
    return c


def decal_reef(k):
    c = Cv(16, 16)
    if k == 0:  # scallop shell
        c.blob(8, 9, 5, 4.4, ["sand", "bone", "cream"])
        for x in (5, 8, 11):
            c.line(8, 13, x, 5, "sand")
        return c.outline("rf0")
    if k == 1:  # starfish
        for i in range(5):
            a = i / 5 * TAU - math.pi / 2
            c.limb(8, 8.5, 8 + math.cos(a) * 5.4, 8.5 + math.sin(a) * 5.4, 2.0, 0.9, ["rust", "orange", "gold"])
        return c.outline("rf0")
    if k == 2:  # sea grass
        for x, h, l in ((3, 8, -1), (6, 11, 1), (9, 9, -1), (12, 7, 1)):
            c.limb(x, 14, x + l, 14 - h, 1.0, 0.6, ["teal", "sea", "foam"])
        return c.outline("rf0")
    if k == 3:  # branching coral
        for x1, y1 in ((3, 5), (8, 2), (13, 5)):
            c.limb(8, 13, x1, y1, 1.5, 1.0, "coral")
        c.limb(5, 9, 2, 9, 1.0, 0.8, "coral")
        c.limb(11, 9, 14, 9.6, 1.0, 0.8, "coral")
        return c.outline("rf0")
    if k == 4:  # stones
        c.blob(6, 9, 3.6, 2.8, ["rf0", "rf1", "rf4", "silver"])
        c.blob(11, 11, 2.4, 1.9, ["rf0", "rf1", "rf4"])
        return c.outline("rf0")
    if k == 5:  # brain coral
        c.blob(8, 9, 5.4, 4.6, ["rw1", "rw2", "rw3", "rw4"])
        for y in (6, 9, 12):
            for x in range(3, 13):
                if c.get(x, y)[3] and (x + y) % 4:
                    c.px(x, y, "rw1")
        return c.outline("rf0")
    if k == 6:  # spiral shell
        c.limb(4, 10, 12, 7, 2.8, 0.7, "bone")
        for x in (5, 7, 9):
            c.line(x, 7, x + 1, 11, "sand")
        return c.outline("rf0")
    for x, y, r in ((5, 11, 1.6), (9, 9, 1.2), (12, 12, 1.4)):  # clutch of eggs
        c.blob(x, y, r, r, "jelly")
    return c.outline("rf0")


def decal_trench(k):
    c = Cv(16, 16)
    if k == 0:  # tube worms
        for x, h in ((4, 6), (7, 9), (10, 7), (12, 5)):
            c.limb(x, 13, x, 14 - h, 1.0, 1.0, ["iron", "steel", "silver"])
            c.rect(x - 1, 12 - h, 3, 2, "red")
            c.px(x - 1, 12 - h, "coral")
        return c.outline("tf0")
    if k == 1:  # glowing mushrooms
        for x, y, r in ((5, 9, 3.0), (11, 11, 2.2)):
            c.limb(x, y, x, 14, 0.9, 0.9, "pearl")
            c.blob(x, y, r, r * 0.75, ["teal", "sea", "foam", "mint"])
        return c.outline("tf0")
    if k == 2:  # skull
        c.blob(8, 8, 4.2, 3.8, "bone")
        c.rect(6, 11, 4, 2, "bone")
        c.rect(5, 8, 2, 2, "ink")
        c.rect(9, 8, 2, 2, "ink")
        c.px(7, 12, "ink")
        return c.outline("tf0")
    if k == 3:  # ribs
        for i in range(4):
            x = 3 + i * 3
            c.line(x, 4 + i % 2, x + 1, 11, "bone")
        c.line(2, 12, 13, 12, "sand")
        return c.outline("tf0")
    if k == 4:  # rocks
        c.blob(6, 9, 3.8, 3.0, ["tw1", "tw2", "tw3", "tw4"])
        c.blob(12, 11, 2.2, 1.8, ["tw1", "tw2", "tw3"])
        return c.outline("tf0")
    if k == 5:  # spores
        for x, y in ((3, 4), (8, 7), (12, 3), (5, 11), (11, 12)):
            c.px(x, y, "foam")
            c.px(x + 1, y, "teal")
            c.px(x, y + 1, "teal")
        return c
    if k == 6:  # crystal
        c.poly([(5, 13), (4, 7), (7, 2), (9, 7), (8, 13)], "violet", "lilac")
        c.poly([(9, 13), (10, 9), (12, 6), (13, 10), (12, 13)], "plum", "violet")
        return c.outline("tf0")
    for i, l in ((5, 6), (8, 9), (11, 5)):  # lantern weed
        c.line(i, 14, i, 14 - l, "moss")
        c.rect(i - 1, 13 - l, 2, 2, "gold")
        c.px(i - 1, 13 - l, "lemon")
    return c.outline("tf0")


def tiles():
    kits = {"wreck": (wreck_floor, wreck_wall, decal_wreck, 7), "reef": (reef_floor, reef_wall, decal_reef, 21),
            "trench": (trench_floor, trench_wall, decal_trench, 34)}
    for name, (floor, wall, decal, seed) in kits.items():
        im = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
        for v in range(8):
            im.paste(floor(v, random.Random(seed * 100 + v)).im, (v * 16, 0))
            im.paste(wall(v, random.Random(seed * 200 + v)).im, (v * 16, 16))
            im.paste(decal(v).im, (v * 16, 32))
        im.save(os.path.join(OUT, f"tiles_{name}.png"))


# ------------------------------------------------------------------ the anchor and pickups
def draw_anchor(kind, ang=0.0):
    """Drawn fresh at every angle, so the outline and the light stay right."""
    c = Cv(24, 24)
    ca, sa = math.cos(ang), math.sin(ang)

    def P(x, y):
        return 12 + (x - 12) * ca - (y - 12) * sa, 12 + (x - 12) * sa + (y - 12) * ca

    def limb(x0, y0, x1, y1, r0, r1, ramp, bias=0.0):
        c.limb(*P(x0, y0), *P(x1, y1), r0, r1, ramp, bias)

    def path(pts, r0, r1, ramp, bias):
        for p, q in zip(pts, pts[1:]):
            limb(*p, *q, r0, r1, ramp, bias)

    ring = (4.4, 12)
    if kind == 0:
        limb(6.6, 12, 19, 12, 1.5, 1.7, "iron", 0.12)
        limb(7.9, 7.8, 7.9, 16.2, 1.2, 1.2, "wood", 0.15)
        for s in (-1, 1):
            path([(20.2, 12), (19.0, 12 + s * 4.6), (16.2, 12 + s * 7.4), (12.6, 12 + s * 8.6)], 1.6, 1.3, "iron", 0.1)
            c.poly([P(9.4, 12 + s * 9.0), P(13.4, 12 + s * 5.4), P(15.2, 12 + s * 9.2)], "silver", "white")
        c.blob(*P(20.4, 12), 1.9, 1.9, "iron", bias=0.12)
        c.ring(*P(*ring), 3.2, "silver", 1.5)
    elif kind == 1:
        limb(6.4, 12, 18, 12, 1.2, 1.4, "brass", 0.1)
        for s in (-1, 1):
            path([(18, 12), (20.8, 12 + s * 3), (19.8, 12 + s * 6.8), (15.6, 12 + s * 8.2)], 1.2, 0.9, "iron", 0.18)
        limb(18, 12, 21.6, 12, 1.4, 1.0, "iron", 0.2)
        c.ring(*P(*ring), 3.0, "gold", 1.4)
    else:
        limb(5.6, 12, 9, 12, 1.4, 1.4, "iron", 0.1)
        c.blob(*P(14.4, 12), 7.6, 8.0, ["iron", "steel", "silver", "bone"], rot=ang)
        for x, y in ((18, 8.5), (18.6, 15), (17, 12), (10, 8.6)):
            px, py = P(x, y)
            c.rect(px, py, 2, 1, "steel")
        for y in range(24):  # rope around it
            for x in range(24):
                dx, dy = x + 0.5 - 12, y + 0.5 - 12
                u, v = dx * ca + dy * sa + 12, -dx * sa + dy * ca
                if 11.6 <= u < 14.6 and c.get(x, y)[3]:
                    c.px(x, y, "sand" if int(v + 20) % 2 else "wood")
        c.ring(*P(*ring), 3.0, "silver", 1.4)
    return c.outline()


def anchors():
    save("anchor", [draw_anchor(k) for k in range(3)])
    im = Image.new("RGBA", (24 * 16, 24 * 3), (0, 0, 0, 0))
    for k in range(3):
        for a in range(16):
            im.paste(draw_anchor(k, a * TAU / 16).im, (a * 24, k * 24))
    im.save(os.path.join(OUT, "anchor_rot.png"))

    flat, side = Cv(6, 6), Cv(6, 6)
    flat.art(0, 1, [".kkkk.", "kssssk", "kskksk", "kddddk"], {"k": "ink", "s": "silver", "d": "steel"})
    side.art(0, 2, ["kkkkkk", "kssddk", "kkkkkk"], {"k": "ink", "s": "silver", "d": "steel"})
    save("chain", [flat, side])


def pickups():
    fr = []
    for i in range(4):  # the light rolls across it, then it winks
        c = Cv(10, 10)
        a = -2.5 + i * 0.95
        for y in range(10):
            for x in range(10):
                dx, dy = x + 0.5 - 5, y + 0.5 - 5
                if dx * dx + dy * dy <= 3.7 ** 2:
                    lit = (dx * math.cos(a) + dy * math.sin(a)) / 3.7
                    c.px(x, y, "white" if lit > 0.5 else "cream" if lit > 0.0 else "pink" if lit > -0.55 else "lilac")
        c.outline("plum")
        if i == 3:
            for d in range(-3, 4):
                c.px(6 + d, 3, "white")
                c.px(6, 3 + d, "white")
            c.px(6, 3, "lemon")
        fr.append(c)
    save("pearl", fr)
    fr = []
    fr = []
    for w in (3.8, 2.6, 1.0, 2.6):
        c = Cv(10, 10)
        c.blob(5, 5, w, 3.9, ["rust", "orange", "gold", "lemon"])
        if w > 2:
            c.rect(5 - w * 0.3, 3.4, max(1, w * 0.6), 3, "rust")
        fr.append(c.outline("bark"))
    save("brass", fr)
    fr = []
    for i in range(4):
        c = Cv(14, 14)
        sx = (0, 0.4, 0, -0.4)[i]
        c.blob(7, 7, 5.4 + sx, 5.4 - sx, ["teal", "blue", "sky", "sky"])
        c.blob(7.6, 7.8, 3.8 + sx, 3.6 - sx, ["blue", "blue"])
        c.rect(4, 4, 2, 2, "white")
        c.px(9, 10, "foam")
        c.rect(6, 7, 3, 1, "white")  # a small plus: this one heals
        c.rect(7, 6, 1, 3, "white")
        fr.append(c.outline())
    save("air", fr)


def props():
    c = Cv(18, 22)
    c.rect(1, 1, 16, 6, "sand")
    c.rect(1, 1, 16, 1, "bone")
    for x in (5, 9, 13):
        c.rect(x, 2, 1, 5, "wood")
    c.rect(1, 7, 16, 14, "wood")
    for y in (11, 16):
        c.rect(1, y, 16, 1, "bark")
    c.rect(1, 7, 2, 14, "sand")
    c.rect(15, 7, 2, 14, "bark")
    c.rect(1, 7, 16, 1, "bark")
    for i in range(12):
        c.rect(3 + i, 19 - i, 2, 2, "sand" if i < 9 else "wood")
    for x, y in ((2, 9), (2, 18), (15, 9), (15, 18)):
        c.px(x, y, "silver")
    save("crate", [c.outline()])

    fr = []
    for lit in (0, 1):
        c = Cv(16, 22)
        ramp = ["blood", "red", "coral", "pink"] if not lit else ["red", "coral", "gold", "white"]
        for y in range(6, 21):  # staves, widest in the middle
            hw = 5.2 + 1.7 * math.cos((y - 13) / 8 * math.pi / 2)
            for x in range(16):
                u = (x + 0.5 - 8) / hw
                if abs(u) > 1:
                    continue
                hoop = y in (8, 9, 17, 18)
                r = ["deep", "iron", "steel", "silver"] if hoop else ramp
                k = 3 if -0.75 < u < -0.4 else 2 if u < 0.1 else 1 if u < 0.65 else 0
                c.px(x, y, r[k])
        c.blob(8, 6, 5.6, 1.9, ["bark", "wood", "sand"])
        c.line(8, 6, 9, 3, "bone")
        if lit:
            c.blob(9.5, 2.5, 2.4, 2.4, ["orange", "gold", "white"])
        else:
            c.px(10, 2, "bone")
        c.rect(6, 11, 4, 3, "cream")  # a skull stencil
        c.px(6, 12, "ink")
        c.px(9, 12, "ink")
        c.rect(7, 14, 2, 2, "cream")
        fr.append(c.outline())
    save("keg", fr)

    fr = []
    for op in (0, 1):
        c = Cv(28, 24)
        c.rect(3, 12, 22, 10, "wood")
        c.rect(3, 12, 22, 1, "sand")
        c.rect(3, 17, 22, 1, "bark")
        if op:
            c.rect(3, 2, 22, 6, "bark")
            c.rect(3, 2, 22, 2, "wood")
            c.rect(4, 8, 20, 5, "ink")
            c.blob(14, 12, 9.4, 4, "gold", clip=lambda x, y: y < 13)
            for x, y in ((8, 9), (14, 8), (19, 10)):
                c.px(x, y, "white")
            for x in (5, 21):
                c.rect(x, 2, 2, 6, "gold")
        else:
            c.blob(14, 12, 11.4, 8, ["bark", "wood", "wood", "sand"], clip=lambda x, y: y < 12 and 3 <= x < 25)
            for x in (5, 21):
                c.rect(x, 5, 2, 8, "gold")
            c.rect(3, 11, 22, 1, "bark")
        for x in (5, 21):
            c.rect(x, 13, 2, 9, "gold")
            c.px(x, 13, "lemon")
        c.rect(12, 12 if not op else 13, 4, 5, "gold")
        c.rect(12, 12 if not op else 13, 4, 1, "lemon")
        c.rect(13, 14 if not op else 15, 2, 2, "ink")
        fr.append(c.outline())
    save("chest", fr)

    fr = []
    for st in (0, 1, 2):  # a round bulkhead door
        c = Cv(32, 32)
        c.blob(16, 17, 15, 14.6, ["deep", "iron", "steel", "steel", "silver"])
        c.rect(1, 17, 30, 14, "iron")
        c.rect(1, 17, 1, 14, "steel")
        c.rect(30, 17, 1, 14, "deep")
        c.blob(16, 17, 11.6, 11.4, ["ink", "ink"])
        c.rect(5, 17, 22, 14, "ink")
        if st == 2:
            for y in range(7, 31):
                for x in range(5, 27):
                    if c.get(x, y)[:3] == RGB["ink"][:3]:
                        d = math.hypot((x - 15.5) / 11, (y - 31) / 22)
                        c.px(x, y, "foam" if d < 0.3 else "sea" if d < 0.55 else "teal" if d < 0.85 else "deep")
        else:
            gap = 5 if st else 0
            for side in (-1, 1):
                for y in range(6, 31):
                    for x in range(5, 27):
                        inside = (x < 16) == (side < 0)
                        sx = x - side * gap
                        if inside and c.get(x, y)[:3] == RGB["ink"][:3] and ((sx < 16) == (side < 0)):
                            c.px(x, y, "sand" if sx % 5 == 0 else "wood" if y % 9 else "bark")
            if st == 0:
                c.rect(15, 6, 2, 25, "ink")
                c.ring(16, 19, 5, "gold", 1.6)
                c.line(12, 19, 20, 19, "orange")
                c.line(16, 15, 16, 23, "orange")
        for k in range(9):
            a = math.pi + k / 8 * math.pi
            c.px(16 + math.cos(a) * 13, 17 + math.sin(a) * 13, "white")
        for y in (21, 27):
            c.px(3, y, "silver")
            c.px(28, y, "silver")
        fr.append(c.outline())
    save("hatch", fr)

    fr = []
    for i in (0, 1):
        c = Cv(16, 24)
        c.line(8, 1, 8, 5, "iron")
        c.rect(5, 1, 7, 1, "steel")
        c.rect(5, 6, 7, 2, "gold")
        c.rect(4, 8, 9, 9, "orange")
        c.blob(8.5, 12.5, 3.8, 4.4, ["orange", "gold", "lemon", "white"] if i == 0 else ["gold", "lemon", "white", "white"])
        c.rect(4, 8, 1, 9, "rust")
        c.rect(12, 8, 1, 9, "rust")
        c.rect(8, 8, 1, 2, "rust")
        c.rect(4, 17, 9, 2, "gold")
        c.rect(6, 19, 5, 1, "rust")
        fr.append(c.outline())
    save("lamp", fr)

    fr = []
    for i in (0, 1):
        c = Cv(14, 14)
        c.blob(7, 8, 5, 5, ["ink", "deep", "iron", "steel"] if i == 0 else ["blood", "red", "coral", "white"])
        c.line(9, 3, 11, 1, "bone")
        c.px(11, 1, "gold" if i == 0 else "white")
        c.px(12, 0, "gold")
        fr.append(c.outline())
    save("bomb", fr)


# ------------------------------------------------------------------ bullets and effects
def bullets():
    fr = []
    hot = "ink"
    c = Cv(12, 12)
    c.blob(6, 6, 3.8, 3.8, ["red", "orange", "gold", "lemon"])
    fr.append(c.outline(hot))
    c = Cv(12, 12)
    c.poly([(1, 6), (5, 3.4), (11.4, 6), (5, 8.8)], "pink", "white")
    c.line(2, 6, 9, 6, "coral")
    fr.append(c.outline(hot))
    c = Cv(12, 12)
    c.blob(6, 6, 4.2, 4.2, ["violet", "lilac", "cream", "white"])
    fr.append(c.outline(hot))
    c = Cv(12, 12)
    c.limb(5, 6, 1.4, 6, 2.6, 0.9, ["lilac", "lilac"])
    c.blob(6.8, 6, 4.3, 3.9, ["lilac", "lilac", "pink"])
    c.blob(7, 6.2, 2.6, 2.3, ["dusk", "plum"])
    c.px(6, 5, "white")
    fr.append(c.outline(hot))
    c = Cv(12, 12)
    c.art(0, 0, ["............", ".....y......", ".....y......", "..y.ywy..y..", "...ywwwy....", ".yywwwwwyy..",
                 "...ywwwy....", "..y.ywy..y..", ".....y......", ".....y......"], {"y": "lemon", "w": "white"})
    fr.append(c.outline("blue"))
    c = Cv(12, 12)
    for y in range(1, 11):
        x = 9 - abs(y - 5.5) ** 1.7 * 0.35
        c.rect(x - 4, y, 4, 1, "sea")
        c.rect(x - 2, y, 3, 1, "foam")
        c.px(x, y, "white")
    fr.append(c.outline(hot))
    save("bullets", fr)

    fr = []
    for i in (0, 1):
        c = Cv(40, 40)
        r = 18.4 + i * 0.8
        for y in range(40):
            for x in range(40):
                d = math.hypot(x + 0.5 - 20, y + 0.5 - 20)
                if d < r:
                    alpha(c, x, y, "sky", 36 if d < r - 4 else 78)
                if r - 1.2 <= d < r:
                    alpha(c, x, y, "mint", 235)
        for a in range(200, 250, 3):
            alpha(c, 20 + math.cos(math.radians(a)) * (r - 4), 20 + math.sin(math.radians(a)) * (r - 4), "white", 255)
        c.px(28 + i, 30, "white")
        fr.append(c)
    save("ward", fr)

    fr = []
    rng = random.Random(4)
    for i in range(6):
        c = Cv(24, 24)
        k = (i + 1) / 6
        for y in range(24):
            for x in range(24):
                d = math.hypot((x + 0.5 - 12) / (4 + 6.5 * k), (y + 0.5 - 16) / (2 + 3.4 * k))
                if d < 1:
                    alpha(c, x, y, "ink", 150)
                    if d > 0.72:
                        alpha(c, x, y, "foam", 220)
        for n in range(2 + i * 2):
            x = 12 + rng.uniform(-6, 6) * k
            y = 16 - rng.uniform(0, 3 + 9 * k)
            r = rng.uniform(1.1, 1.6 + 1.2 * k)
            c.blob(x, y, r, r, ["sea", "foam", "mint", "white"])
        fr.append(c)
    save("spawn", fr)

    fr = []
    rng = random.Random(11)
    for i in range(4):
        c = Cv(24, 24)
        for n in range(7):
            a = rng.uniform(0, TAU)
            d = rng.uniform(0, 6)
            r = rng.uniform(2, 4.6)
            c.blob(12 + math.cos(a) * d, 12 + math.sin(a) * d * 0.8, r, r * 0.8, ["white", "white"])
        for n in range(6):
            a = rng.uniform(0, TAU)
            d = rng.uniform(8, 11)
            c.rect(12 + math.cos(a) * d, 12 + math.sin(a) * d * 0.8, rng.choice((1, 2)), 1, "white")
        fr.append(c)
    save("splat", fr)

    for name, size, steps in (("glow", 64, 8), ("light", 256, 14)):
        c = Cv(size, size)
        for y in range(size):
            for x in range(size):
                d = math.hypot(x + 0.5 - size / 2, y + 0.5 - size / 2) / (size / 2)
                if d < 1:
                    f = (1 - d) ** 1.4
                    f = math.ceil(f * steps) / steps
                    c.p[x, y] = (255, 255, 255, int(255 * f))
        save(name, [c])


# ------------------------------------------------------------------ interface
def hud():
    c = Cv(17, 17)
    for d in range(4, 8):
        for sx, sy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            c.px(8 + sx * d, 8 + sy * d, "cream")
    c.px(8, 8, "gold")
    a = c.outline()
    c = Cv(17, 17)
    c.ring(8.5, 8.5, 6.5, "orange", 1.4)
    for x, y in ((8, 1), (8, 15), (1, 8), (15, 8)):
        c.rect(x, y, 1, 1, None)
    for x, y in ((8, 2), (8, 14), (2, 8), (14, 8)):
        c.px(x, y, None)
    c.px(8, 8, "lemon")
    save("crosshair", [a, c.outline()])

    fr = []
    c = Cv(12, 12)
    c.blob(6, 6, 4.9, 4.9, ["blue", "sky", "sky", "foam"])
    c.rect(3, 3, 2, 2, "white")
    c.px(8, 9, "mint")
    fr.append(c.outline())
    c = Cv(12, 12)
    c.blob(6, 6, 4.9, 4.9, ["ink", "ink"])
    c.ring(6, 6, 4.9, "iron", 1.1)
    fr.append(c.outline())
    c = Cv(12, 12)
    c.blob(6, 6, 4.9, 4.9, "brass")
    c.rect(3, 3, 2, 2, "white")
    c.rect(4, 6, 4, 1, "rust")
    fr.append(c.outline())
    save("hud_air", fr)

    def panel(fill, edge, light, rivet):
        c = Cv(24, 24)
        c.rect(1, 1, 22, 22, edge)
        c.rect(3, 3, 18, 18, fill)
        c.rect(1, 1, 22, 1, light)
        c.rect(1, 1, 1, 22, light)
        c.rect(3, 3, 18, 1, "ink")
        c.rect(3, 3, 1, 18, "ink")
        for x in (0, 23):
            for y in (0, 23):
                c.px(x, y, None)
        c.outline()
        for x in (2, 20):
            for y in (2, 20):
                c.rect(x, y, 2, 2, rivet)
                c.px(x, y, "white" if rivet == "gold" else "silver")
        return c

    def button(fill, light, edge):
        c = Cv(24, 24)
        c.rect(1, 1, 22, 22, fill)
        c.rect(1, 1, 22, 1, light)
        c.rect(1, 20, 22, 3, edge)
        for x in (1, 22):
            for y in (1, 22):
                c.px(x, y, None)
        return c.outline()

    save("panel", [panel("deep", "iron", "steel", "steel")])
    save("panel_hot", [panel("navy", "orange", "lemon", "gold")])
    save("button", [button("navy", "blue", "deep")])
    save("button_hot", [button("orange", "lemon", "rust")])


# ------------------------------------------------------------------ icons
def rewards():
    fr = []
    c = Cv(16, 16)  # charm: a gem on a cord
    c.line(4, 1, 7, 6, "bone")
    c.line(11, 1, 8, 6, "bone")
    c.poly([(8, 5), (13, 9), (8, 15), (3, 9)], "violet", "pink")
    c.rect(6, 8, 2, 2, "white")
    fr.append(c.outline())
    c = Cv(16, 16)
    c.blob(8, 8, 6.4, 6.4, ["blue", "sky", "sky", "foam"])
    c.rect(4, 4, 2, 2, "white")
    c.rect(7, 6, 2, 6, "white")
    c.rect(5, 8, 6, 2, "white")
    fr.append(c.outline())
    c = Cv(16, 16)
    for x, y in ((4.6, 11), (11.4, 11), (8, 5.4)):
        c.blob(x, y, 3.4, 3.4, ["lilac", "pink", "cream", "white"])
    fr.append(c.outline())
    c = Cv(16, 16)  # elite: horned skull
    c.limb(4, 6, 1.6, 2, 1.5, 0.7, "red")
    c.limb(12, 6, 14.4, 2, 1.5, 0.7, "red")
    c.blob(8, 8, 5.2, 4.8, "bone", bias=0.1)
    c.rect(5, 11, 6, 3, "bone")
    c.rect(5, 7, 2, 3, "blood")
    c.rect(9, 7, 2, 3, "blood")
    c.rect(7, 12, 1, 2, "ink")
    c.rect(9, 12, 1, 2, "ink")
    fr.append(c.outline())
    c = Cv(16, 16)  # shop: coin bag
    c.blob(8, 10, 5.8, 5.0, "wood", bias=0.1)
    c.poly([(5, 2), (11, 2), (9.6, 6), (6.4, 6)], "sand", "bone")
    c.rect(5, 5, 6, 1, "red")
    c.blob(8, 10.4, 2.6, 2.6, "gold")
    c.rect(8, 9, 1, 3, "rust")
    fr.append(c.outline())
    c = Cv(16, 16)  # boss: crowned skull
    c.poly([(3, 6), (3, 1), (5.5, 3.6), (8, 0.8), (10.5, 3.6), (13, 1), (13, 6)], "gold", "lemon")
    c.blob(8, 9, 5.0, 4.4, "bone", bias=0.1)
    c.rect(5, 12, 6, 2, "bone")
    c.rect(5, 8, 2, 3, "ink")
    c.rect(9, 8, 2, 3, "ink")
    c.px(6, 9, "red")
    c.px(9, 9, "red")
    c.rect(7, 13, 1, 1, "ink")
    c.rect(9, 13, 1, 1, "ink")
    fr.append(c.outline())
    c = Cv(16, 16)  # bells
    c.rect(6, 1, 4, 1, "silver")
    c.poly([(5, 3), (11, 3), (12, 9), (14, 12), (2, 12), (4, 9)], "gold", "lemon")
    c.rect(10, 4, 1, 7, "orange")
    c.rect(2, 11, 12, 1, "orange")
    c.rect(7, 12, 2, 2, "rust")
    c.outline()
    c.px(1, 5, "cream")
    c.px(0, 7, "cream")
    c.px(14, 5, "cream")
    c.px(15, 7, "cream")
    fr.append(c)
    c = Cv(16, 16)  # salvage: a chained strongbox
    c.rect(2, 4, 12, 9, "iron")
    c.rect(2, 4, 12, 2, "steel")
    c.rect(2, 4, 1, 9, "steel")
    for i in range(5):
        c.rect(3 + i * 2, 5 + i * 1.6, 2, 1, "silver")
        c.rect(12 - i * 2, 5 + i * 1.6, 2, 1, "silver")
    c.rect(6, 7, 4, 4, "gold")
    c.rect(7, 8, 2, 2, "ink")
    fr.append(c.outline())
    c = Cv(16, 16)  # crossing: planks with nothing in between
    c.rect(1, 10, 5, 3, "wood")
    c.rect(1, 10, 5, 1, "sand")
    c.rect(10, 10, 5, 3, "wood")
    c.rect(10, 10, 5, 1, "sand")
    for x, y in ((3, 7), (5, 4), (8, 3), (10, 4)):
        c.rect(x, y, 2, 1, "cream")
    c.poly([(9.6, 4.6), (14.4, 4.6), (12, 8.6)], "cream")
    fr.append(c.outline())
    save("rewards", fr)


def mini_anchor(c, cx, cy, s, ramp):
    c.limb(cx, cy - 5 * s, cx, cy + 5 * s, 1.1, 1.1, ramp)
    c.limb(cx - 3 * s, cy - 2.6 * s, cx + 3 * s, cy - 2.6 * s, 0.9, 0.9, ramp)
    for k in (-1, 1):
        c.limb(cx, cy + 5 * s, cx + k * 4 * s, cy + 3.4 * s, 1.1, 1.0, ramp)
        c.limb(cx + k * 4 * s, cy + 3.4 * s, cx + k * 5 * s, cy + 0.6 * s, 1.1, 0.7, ramp)
    c.ring(cx, cy - 6 * s, 2.2, RAMP[ramp][-2] if isinstance(ramp, str) else ramp[-1], 1.2)


def note(c, x, y, col):
    c.blob(x, y, 2.4, 1.9, col)
    c.limb(x + 1.8, y, x + 1.8, y - 8, 0.8, 0.8, col)


def charm_icons():
    out = []

    def new():
        c = Cv(20, 20)
        out.append(c)
        return c

    c = new()  # fluke: one huge anchor arm
    for a, b in (((3, 15), (9, 16.4)), ((9, 16.4), (14, 12.6)), ((14, 12.6), (15.6, 7))):
        c.limb(*a, *b, 2.6, 2.2, "iron", 0.12)
    c.poly([(15.8, 1), (19, 9), (11.4, 9)], "silver", "white")
    c = new()  # long chain
    for i, (x, y) in enumerate(((4.4, 15.4), (8.2, 11.8), (12, 8.2), (15.6, 4.6))):
        c.ring(x, y, 3.3, "silver" if i % 2 else "gold", 1.5)
    c = new()  # whale grease: a jar
    c.rect(5, 6, 10, 11, "gold")
    c.rect(5, 6, 2, 11, "lemon")
    c.rect(13, 6, 2, 11, "orange")
    c.rect(4, 3, 12, 3, "wood")
    c.rect(4, 3, 12, 1, "sand")
    c.rect(7, 10, 6, 4, "cream")
    c.poly([(8, 13), (9, 11), (12, 11.6), (12, 13)], "blue")
    c.limb(15, 15, 16, 18, 1.2, 1.5, ["orange", "gold", "lemon"])
    c = new()  # cork boots
    for x in (2, 10):
        c.rect(x + 1, 3, 5, 10, "wood")
        c.rect(x + 1, 3, 1, 10, "sand")
        c.rect(x + 1, 3, 5, 2, "red")
        c.rect(x + 1, 11, 7, 4, "wood")
        c.rect(x + 1, 15, 8, 3, "bone")
        c.px(x + 3, 16, "sand")
        c.px(x + 6, 16, "sand")
    c = new()  # spare lung: air tank
    c.limb(10, 8, 10, 15, 4.8, 4.8, "suit", 0.12)
    c.rect(8, 1, 4, 3, "gold")
    c.rect(6, 2, 2, 1, "gold")
    c.rect(5, 12, 10, 2, "gold")
    c.rect(9, 7, 2, 4, "white")
    c.rect(8, 8, 4, 2, "white")
    c = new()  # barbed chain
    for x, y in ((4.4, 10), (10, 10), (15.6, 10)):
        c.ring(x, y, 3.4, "silver", 1.4)
    for x in (4, 10, 15):
        c.poly([(x - 1.5, 6.6), (x + 0.5, 1), (x + 2, 6.6)], "red", "coral")
        c.poly([(x - 1.5, 13.4), (x + 0.5, 19), (x + 2, 13.4)], "red", "coral")
    c = new()  # skipping stone
    c.blob(13.6, 6.4, 5, 3.0, ["iron", "steel", "silver", "white"], rot=-0.3)
    for x, y in ((9, 10), (7, 13), (6, 16), (4, 13), (2, 11)):
        c.rect(x, y, 2, 2, "foam")
    c.rect(1, 17, 10, 1, "sky")
    c = new()  # twin flukes
    mini_anchor(c, 6.4, 11, 0.95, ["teal", "sea", "foam", "mint"])
    mini_anchor(c, 13.8, 11, 0.95, ["iron", "steel", "silver", "white"])
    c = new()  # St. Elmo's fire
    c.poly([(11, 1), (4, 11), (9, 11), (7, 19), (16, 8), (10.6, 8), (14, 1)], "lemon", "white")
    for x, y in ((3, 4), (16, 14), (2, 15), (17, 3)):
        c.rect(x, y, 1, 2, "sky")
    c = new()  # riptide: a wave dragging left
    for i in range(24):
        t = i / 23 * 5.2
        r = 7.4 - t * 0.9
        c.blob(10 + math.cos(t - 0.4) * r, 9 + math.sin(-t + 0.4) * r, 2.0, 2.0, ["blue", "sky", "foam", "white"])
    c.rect(1, 16, 18, 2, "sky")
    c.rect(1, 16, 18, 1, "foam")
    c = new()  # black ice
    for i in range(3):
        a = i / 3 * math.pi + math.pi / 2
        dx, dy = math.cos(a) * 8, math.sin(a) * 8
        c.line(10 - dx, 10 - dy, 10 + dx, 10 + dy, "white")
        for s in (-1, 1):
            bx, by = 10 + s * dx * 0.62, 10 + s * dy * 0.62
            for t in (0.8, -0.8):
                c.line(bx, by, bx + math.cos(a + t) * 3 * s, by + math.sin(a + t) * 3 * s, "sky")
    c.rect(9, 9, 3, 3, "sky")
    c = new()  # powder slam: a ragged blast
    for ramp, k in (("red", 1.0), ("orange", 0.74), ("lemon", 0.44)):
        pts = []
        for i, r in enumerate((9.6, 4.6, 8.2, 5, 9.8, 4.4, 7.6, 5.2, 9.4, 4.6, 8.8, 4.8, 9.8, 5)):
            t = i / 14 * TAU - 0.3
            pts.append((10 + math.cos(t) * r * k, 10 + math.sin(t) * r * k))
        c.poly(pts, ramp)
    c.rect(9, 9, 2, 2, "white")
    c = new()  # depth charge: spiked mine
    for i in range(8):
        a = i / 8 * TAU
        c.limb(10, 10, 10 + math.cos(a) * 8.4, 10 + math.sin(a) * 8.4, 1.1, 1.1, ["steel", "silver"])
    c.blob(10, 10, 6.2, 6.2, ["ink", "deep", "iron", "steel", "silver"])
    c.rect(9, 9, 3, 3, "red")
    c.px(9, 9, "pink")
    c = new()  # whirlpool
    for i in range(70):
        t = i / 69 * TAU * 2.1
        r = 0.8 + t * 0.62
        c.blob(10 + math.cos(t) * r, 10 + math.sin(t) * r, 1.0, 1.0, ["foam", "foam"] if i % 23 > 6 else ["white", "white"])
    c = new()  # diving bell
    c.blob(10, 9.6, 7, 7.6, "brass", clip=lambda x, y: y < 11)
    c.rect(3, 11, 14, 5, "orange")
    c.rect(3, 11, 3, 5, "gold")
    c.rect(2, 16, 16, 2, "rust")
    c.blob(10, 10, 3.2, 3.2, ["teal", "sea", "foam", "white"])
    c.ring(10, 1.8, 2.0, "silver", 1.1)
    c = new()  # leech tooth
    c.poly([(4, 2), (15, 2), (13.6, 9), (9.4, 18), (6, 9)], "cream", "white")
    c.rect(4, 2, 11, 2, "coral")
    c.limb(14.6, 12, 14.6, 16, 0.8, 2.2, "red")
    c = new()  # shanty rhythm: one note and a clock tick
    note(c, 6, 15, ["orange", "gold", "lemon"])
    note(c, 14, 13, ["orange", "gold", "lemon"])
    c.limb(8, 7, 16, 5, 1.2, 1.2, ["gold", "gold"])
    c = new()  # chorus: concertina
    for i in range(5):
        c.rect(6 + i * 2, 5 + i % 2, 1, 11 - 2 * (i % 2), "cream")
        c.rect(7 + i * 2, 6, 1, 9, "red")
    c.rect(2, 4, 4, 13, "red")
    c.rect(2, 4, 1, 13, "coral")
    c.rect(15, 4, 4, 13, "red")
    c.rect(15, 4, 1, 13, "coral")
    for y in (7, 10, 13):
        c.px(4, y, "gold")
        c.px(17, y, "gold")
    c = new()  # hull breaker: hammer
    c.limb(4, 17, 12, 8, 1.3, 1.3, "wood", 0.15)
    c.poly([(7, 5), (11, 1), (18, 8), (14, 12)], "steel", "white")
    c.poly([(11, 5), (13, 3), (16, 6), (14, 8)], "silver")
    c = new()  # last breath: one bubble, cracked
    c.blob(10, 10, 8, 8, ["blood", "red", "red", "coral"])
    c.blob(10, 10, 6, 6, ["ink", "ink", "deep"])
    c.blob(10, 11, 2.8, 2.8, ["blue", "sky", "foam", "white"])
    c = new()  # magpie
    c.blob(9, 11, 5.6, 4.6, ["ink", "ink", "deep", "navy"])
    c.blob(9, 13, 3.6, 2.4, ["cream", "white"])
    c.blob(13.4, 6.6, 3.6, 3.4, ["ink", "ink", "deep", "navy"])
    c.limb(4, 10, 0.8, 5, 1.6, 1.0, ["navy", "blue"])
    c.poly([(16, 5.6), (19.4, 7.4), (16, 8.4)], "gold")
    c.px(14, 6, "white")
    c.blob(17.4, 11, 2.0, 2.0, "pearl")
    c.line(8, 15, 8, 18, "orange")
    c.line(11, 15, 11, 18, "orange")
    for x, y in ((9, 6), (7, 6), (12, 3)):
        c.px(x, y, "blue")
    c = new()  # cheap shot: dagger
    c.poly([(16.8, 1.4), (18, 5), (9, 13), (6.6, 10.6)], "silver", "white")
    c.limb(4.4, 9, 10.6, 15, 1.1, 1.1, "gold")
    c.limb(6.6, 13.2, 3, 16.8, 1.4, 1.4, "red")
    c.blob(2.6, 17.2, 1.4, 1.4, "gold")
    c = new()  # echo
    for r, col in ((9.4, "blue"), (6.4, "sky"), (3.4, "white")):
        c.ring(10, 10, r, col, 1.5)
    c.rect(9, 9, 2, 2, "gold")
    c = new()  # ballast: iron weight
    c.poly([(5, 7), (15, 7), (18, 18), (2, 18)], "iron", "silver")
    c.ring(10, 4.6, 3.8, "silver", 1.6)
    c.rect(6, 11, 2, 4, "gold")
    c.rect(9, 11, 1, 4, "gold")
    c.rect(11, 11, 2, 1, "gold")
    c.rect(11, 13, 2, 1, "gold")
    c.rect(11, 14, 2, 1, "gold")
    c = new()  # whaler's horn
    c.tube([(3, 5), (5.4, 11.4), (11, 13.6), (16.4, 9)], lambda u: 1.0 + u * 2.9, "bone", 0.08,
           lambda u, v, x, y: "gold" if u < 0.12 or 0.42 < u < 0.5 else None)
    c.blob(16.8, 8.4, 2.4, 3.6, ["bark", "bark"], rot=-0.8)
    c.ring(16.8, 8.4, 3.0, "gold", 1.1)
    for x, y in ((14, 2), (18, 2), (11, 4)):
        c.rect(x, y, 1, 2, "sky")
    c = new()  # tripwire: two pegs and a taut chain
    for x in (3, 16):
        c.limb(x + 0.5, 7, x + 0.5, 17, 1.4, 1.1, "wood", 0.12)
        c.rect(x - 1, 5, 4, 2, "sand")
    for i in range(6):
        c.rect(5 + i * 2, 11 + (i in (2, 3)), 2, 2, "silver" if i % 2 else "steel")
    c.poly([(8, 3), (12, 3), (10, 8)], "red", "coral")
    c = new()  # gaff hook
    c.limb(3, 17, 11, 9, 1.2, 1.2, "wood", 0.18)
    c.limb(10, 10, 12, 8, 1.6, 1.6, "brass")
    c.tube([(12, 8), (15.6, 4.6), (18, 7), (16.4, 11), (13.4, 11.4)], lambda u: 1.5 - u * 0.8, "iron", 0.14)
    c = new()  # walk the plank
    c.poly([(1, 10), (15, 10), (15, 13), (1, 13)], "wood", "sand")
    c.rect(4, 11, 4, 1, "bark")
    c.rect(1, 13, 4, 6, "bark")
    c.rect(1, 13, 1, 6, "wood")
    c.blob(13, 5, 2.8, 2.7, "bone", bias=0.12)
    c.rect(12, 5, 1, 1, "ink")
    c.rect(14, 5, 1, 1, "ink")
    c.rect(12, 7, 3, 1, "bone")
    for x in range(8, 20):
        c.px(x, 17 + (x // 2) % 2, "sky")
        c.px(x, 18 + (x // 2) % 2, "blue")
    c = new()  # splinters: shards flying off a wall
    c.rect(1, 2, 3, 16, "wood")
    c.rect(3, 2, 1, 16, "sand")
    for y in (6, 11, 15):
        c.rect(1, y, 2, 1, "bark")
    for a, b, d in (((5, 7), (17, 1), (9, 10)), ((7, 9), (19.6, 11), (7, 13)), ((5, 12), (15, 19.6), (10, 12))):
        c.poly([a, b, d], "silver", "white")
    c.px(11, 7, "gold")
    c.px(14, 14, "gold")
    c = new()  # running start: a boot with the wind behind it
    c.rect(9, 3, 5, 9, "blue")
    c.rect(9, 3, 1, 9, "sky")
    c.rect(9, 3, 5, 2, "gold")
    c.poly([(9, 11), (14, 11), (19, 14), (19, 17), (9, 17)], "blue", "sky")
    c.rect(9, 16, 10, 2, "bone")
    for x, y, w in ((2, 6, 5), (0, 10, 7), (3, 14, 4)):
        c.rect(x, y, w, 1, "white")
    c = new()  # spiked suit: a helmet full of spines
    for i in range(9):
        a = i / 9 * TAU - math.pi / 2
        x, y = math.cos(a), math.sin(a)
        c.poly([(10 + x * 9.8, 10 + y * 9.8), (10 + x * 5 - y * 2.2, 10 + y * 5 + x * 2.2), (10 + x * 5 + y * 2.2, 10 + y * 5 - x * 2.2)], "bone", "cream")
    c.blob(10, 10, 6.0, 6.0, "brass")
    c.blob(10, 10, 3.2, 3.2, ["ink", "deep", "teal", "foam"])
    c.px(9, 8, "white")
    c = new()  # haggler: a price tag, cut
    c.poly([(2, 8), (8, 2), (18, 2), (18, 12), (12, 18)], "bone", "cream")
    c.ring(15, 5.4, 2.0, "wood", 1.1)
    c.line(5, 9, 11, 15, "red")
    c.line(6, 9, 12, 15, "red")
    c.blob(11.4, 8.8, 2.6, 2.6, "pearl")
    c = new()  # polished iron: a mirror with a shot coming back
    c.blob(7, 8, 6.2, 6.6, ["orange", "gold", "lemon"])
    c.blob(7, 8, 4.7, 5.1, ["sky", "foam", "mint", "white"])
    c.line(4, 9, 8, 5, "white")
    c.limb(7, 14.6, 7, 18, 1.4, 1.4, "gold")
    c.blob(17, 4.4, 2.2, 2.2, ["orange", "gold", "lemon"])
    c.line(12, 9, 15, 6, "coral")
    c.line(12, 10, 17, 15, "coral")
    c.rect(16, 15, 3, 1, "coral")
    c = new()  # taut line: a chain pulled between two hooks
    for x, s in ((1, 1), (18, -1)):
        c.line(x, 4, x, 16, "gold")
        c.line(x + s, 4, x + s, 16, "orange")
    for i in range(5):
        x = 4.6 + i * 2.7
        c.blob(x, 10, 1.7, 2.2 if i % 2 else 1.2, ["steel", "silver", "white"])
    for x, y in ((6, 4), (10, 3), (13, 4), (6, 15), (10, 16), (13, 15)):
        c.rect(x, y, 1, 2, "lemon")
    c = new()  # remora
    c.limb(6, 11, 14, 9.6, 1.6, 3.4, ["navy", "blue", "steel", "silver"])
    c.poly([(1, 7), (7, 11), (1, 15.6)], "steel", "silver")
    c.poly([(9, 13), (13, 13), (9, 17)], "steel")
    c.rect(10, 5, 7, 2, "bone")
    for x in (11, 13, 15):
        c.rect(x, 5, 1, 2, "sand")
    c.rect(15, 9, 1, 2, "ink")
    c.px(15, 9, "white")
    c.rect(16, 12, 2, 1, "red")
    c = new()  # boiling wake: steam off a line of hot water
    c.poly([(1, 15), (19, 11), (19, 15), (1, 19)], "sea", "foam")
    for x, y, r in ((4, 14.6, 1.7), (9, 13.6, 2.2), (14.6, 12.4, 1.8)):
        c.blob(x, y, r, r, ["foam", "mint", "white"])
    for x in (4, 9, 14):
        for i, dx in enumerate((0, 1, 1, 0, -1, -1, 0)):
            c.rect(x + dx, 9 - i - (x == 9), 2, 1, "coral" if i < 3 else "pink")
    c = new()  # miser's purse
    c.blob(10, 12.6, 7.2, 6.0, ["plum", "violet", "lilac"])
    c.poly([(6, 7), (4, 2), (8, 4), (10, 1.6), (12, 4), (16, 2), (14, 7)], "violet", "lilac")
    c.rect(6, 7, 8, 2, "gold")
    c.blob(10, 13, 2.8, 2.8, "pearl")
    c = new()  # kraken's arm
    c.tube([(6, 19), (5, 13), (9, 9), (15, 9.6), (16, 5), (12.4, 3.4)], lambda u: 3.2 - u * 1.9, "rot", 0.08)
    for x, y in ((8, 16), (8, 13), (11, 11), (14, 11)):
        c.px(x, y, "cream")
    c.rect(1, 18, 11, 1, "sky")
    c = new()  # storm glass: weather in a bottle
    c.blob(10, 11.6, 7.2, 6.8, ["navy", "blue", "sky"])
    c.rect(8, 2, 4, 4, "sky")
    c.rect(7, 1, 6, 2, "wood")
    c.poly([(11, 6), (6.6, 12), (9.6, 12), (8, 17), (14, 10.6), (10.8, 10.6), (12.6, 6)], "lemon", "white")
    c.px(5, 9, "white")
    c.px(5, 10, "white")
    c = new()  # glass helmet, cracked
    c.blob(10, 9, 7.6, 7.4, ["sea", "foam", "mint", "white"])
    c.blob(10, 9.6, 5.8, 5.4, ["blue", "sky", "sky"])
    c.rect(4, 15, 12, 3, "gold")
    c.rect(4, 17, 12, 1, "orange")
    for a, b in (((12, 3), (9, 7)), ((9, 7), (12, 9)), ((12, 9), (9, 13)), ((12, 9), (15, 10))):
        c.line(*a, *b, "white")
    c.px(6, 6, "white")
    c.px(6, 7, "white")
    for c in out:
        c.outline()
    assert len(out) == 40
    save("charms", out)


# ------------------------------------------------------------------ title
STROKES = {  # letters as pen strokes in a 10 x 14 box
    "D": [((1, 0), (1, 14)), ((1, 0), (5, 0)), ((5, 0), (9, 4)), ((9, 4), (9, 10)), ((9, 10), (5, 14)), ((5, 14), (1, 14))],
    "E": [((1, 0), (1, 14)), ((1, 0), (8, 0)), ((1, 7), (7, 7)), ((1, 14), (8, 14))],
    "A": [((0.6, 14), (4.6, 0)), ((4.6, 0), (5.4, 0)), ((5.4, 0), (9.4, 14)), ((2.4, 9.6), (7.6, 9.6))],
    "W": [((0, 0), (2.4, 14)), ((2.4, 14), (5.5, 5)), ((5.5, 5), (8.6, 14)), ((8.6, 14), (11, 0))],
    "G": [((9, 2.6), (6.4, 0)), ((6.4, 0), (3.6, 0)), ((3.6, 0), (1, 3)), ((1, 3), (1, 11)), ((1, 11), (3.6, 14)),
          ((3.6, 14), (9, 14)), ((9, 14), (9, 8)), ((9, 8), (6, 8))],
    "H": [((1, 0), (1, 14)), ((9, 0), (9, 14)), ((1, 7), (9, 7))],
    "T": [((0, 0), (10, 0)), ((5, 0), (5, 14))],
}


def logo():
    W, H = 300, 100
    mask = Image.new("L", (W, H), 0)
    mp = mask.load()

    def stroke(x0, y0, x1, y1, r):
        dx, dy = x1 - x0, y1 - y0
        l2 = dx * dx + dy * dy or 1e-6
        for y in range(int(min(y0, y1) - r) - 1, int(max(y0, y1) + r) + 2):
            for x in range(int(min(x0, x1) - r) - 1, int(max(x0, x1) + r) + 2):
                t = max(0, min(1, ((x + .5 - x0) * dx + (y + .5 - y0) * dy) / l2))
                qx, qy = abs(x + .5 - x0 - dx * t), abs(y + .5 - y0 - dy * t)
                if max(qx, qy, (qx + qy) * 0.76) <= r and 0 <= x < W and 0 <= y < H:  # chamfered pen
                    mp[x, y] = 255

    def word(text, x, y, sx, sy, r, gap):
        for ch in text:
            if ch == "I":  # an anchor stands in for the I
                anchor_at.append((x + 12, y))
                x += 24 + gap
                continue
            for (a, b), (c, d) in STROKES[ch]:
                stroke(x + a * sx, y + b * sy, x + c * sx, y + d * sy, r)
            x += (11 if ch == "W" else 10) * sx + gap
        return x

    anchor_at = []
    word("DEAD", 82, 12, 2.7, 2.0, 4.2, 10)
    word("WEIGHT", 26, 56, 3.1, 2.3, 4.8, 13)
    c = Cv(W, H)
    bands = ["white", "cream", "cream", "bone", "gold", "orange", "rust"]
    for y in range(H):
        top, h = (6, 38) if y < 47 else (50, 44)
        v = (y - top) / h
        for x in range(W):
            if mp[x, y]:
                b = v * 6 + ((x + y) % 2) * 0.45
                c.px(x, y, bands[max(0, min(6, int(b)))])
    # bevel
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if mp[x, y]:
                if not mp[x - 1, y] or not mp[x, y - 1]:
                    c.px(x, y, "white" if (y % 44) < 34 else "lemon")
                elif not mp[x + 1, y] or not mp[x, y + 1]:
                    c.px(x, y, "rust" if (y < 47 and y > 34) or y > 82 else "sand")
    for ax, ay in anchor_at:
        y0, y1 = ay - 4, ay + 34
        c.limb(ax, y0 + 6, ax, y1, 3.2, 3.6, "iron", 0.1)
        c.limb(ax - 9, y0 + 11, ax + 9, y0 + 11, 2.0, 2.0, "brass", 0.05)
        for k in (-1, 1):
            pts = [(ax, y1), (ax + k * 8, y1 - 3), (ax + k * 12.6, y1 - 10)]
            for p, q in zip(pts, pts[1:]):
                c.limb(*p, *q, 3.3, 2.8, "iron", 0.1 if k < 0 else 0)
            tx, ty = ax + k * 13, y1 - 10
            c.poly([(tx + k * 1.6, ty - 8), (tx + k * 4, ty + 2), (tx - k * 5, ty)], "silver", "white")
        c.ring(ax, y0 + 1.5, 5.6, "silver", 2.4)
        links = []
        x, y = ax + 1, y0 - 6  # chain up and over the top word
        for i in range(7):
            links.append((x, y, i % 2))
            x += 0.6 + i * 0.22
            y -= 7.2
        for x, y, flat in links:
            if flat:
                c.limb(x, y - 2.6, x, y + 2.6, 1.3, 1.3, "iron", 0.12)
            else:
                for yy in range(-4, 5):
                    for xx in range(-3, 4):
                        d = math.hypot(xx / 3.1, yy / 4.4)
                        if 0.55 < d <= 1.05:
                            c.px(x + xx, y + yy, "silver" if xx + yy < 0 else "steel")
    # outline and a hard drop shadow
    c.outline("ink")
    c.outline("ink")
    big = Cv(W, H)
    sp = c.im.load()
    for y in range(H - 1, -1, -1):
        for x in range(W):
            if sp[x, y][3] and y + 3 < H:
                for d in (1, 2, 3):
                    big.px(x, y + d, "ink")
    big.paste(c, 0, 0)
    save("logo", [big])


def title_bg(diver, anchor):
    W, H = 640, 400
    c = Cv(W, H)
    rng = random.Random(8)
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    sea = ["2b8a83", "237580", "1d5f74", "1a4a63", "183a55", "162d47", "131f38", "0f172b"]
    cols = [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for h in sea]
    p = c.p
    for y in range(H):
        for x in range(W):
            v = (y / 330) ** 0.9 * 7.0 + abs(x - 250) / 640 * 2.0
            # light shafts lean to the right as they fall
            s = (x - y * 0.55)
            for x0, w, k in ((60, 34, 1.2), (150, 58, 1.7), (262, 26, 1.1), (330, 70, 1.5), (470, 30, 0.9)):
                spread = w * (0.5 + y / 300)
                if abs(s - x0) < spread / 2:
                    v -= k * max(0.0, 1 - y / 330)
            i = int(v + (bayer[y % 4][x % 4] / 16 - 0.5) * 0.7 + 0.5)
            p[x, y] = cols[max(0, min(7, i))]

    def tone(hexv):
        k = "_" + hexv
        RGB[k] = tuple(int(hexv[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
        return k

    far, mid, dark, edge = tone("183450"), tone("142640"), tone("0e1830"), tone("2a5a72")
    # far ridges
    for x in range(W):
        h = 262 + 12 * math.sin(x / 61) + 7 * math.sin(x / 23 + 1)
        c.rect(x, h, 1, H - h, far)
    # the wreck, heeled over on the seabed: local coords, x along the keel, y up
    ang = -0.17
    ox, oy = 408, 296
    ca, sa = math.cos(ang), math.sin(ang)

    def at(x, y):
        return ox + x * ca + y * sa, oy + x * sa - y * ca

    def quad(pts, col, e=None):
        c.poly([at(*q) for q in pts], col, e)

    hull, plank, rim, lit = tone("1b2a42"), tone("131f35"), tone("3a6478"), "gold"
    # masts and rigging sit behind the hull
    for mx, mh, lean in ((-78, 176, -10), (4, 206, 0), (84, 128, 14)):
        quad([(mx - 3, 40), (mx + 3, 40), (mx + 2 + lean, mh), (mx - 2 + lean, mh)], plank, rim)
        for f, w in ((0.62, 46), (0.88, 32)):
            yy = 40 + (mh - 40) * f
            if mx == 84 and f > 0.7:
                continue
            quad([(mx + lean * f - w, yy - 1.5), (mx + lean * f + w, yy - 1.5), (mx + lean * f + w, yy + 1.5), (mx + lean * f - w, yy + 1.5)], plank, rim)
            # torn sail
            sail = tone("254a60")
            x0 = mx + lean * f - w + 5
            for i in range(int(w * 2 - 10)):
                l = (24 + 10 * math.sin(i * 0.21 + mx) + 5 * math.sin(i * 0.9 + mx)) * (0.55 if f > 0.7 else 0.9)
                if (i // 13 + int(mx)) % 5 == 2:
                    l *= 0.35
                for k in range(int(l)):
                    X, Y = at(x0 + i, yy - 2 - k)
                    if (int(X) + int(Y)) % 2 or k < l * 0.6:
                        c.px(X, Y, sail)
        X0, Y0 = at(mx + lean, mh)
        for bx in (-150, 150):
            X1, Y1 = at(bx * 0.6 + mx * 0.5, 44)
            n = 90
            for i in range(n):
                t = i / n
                if i % 5 != 4:
                    c.px(X0 + (X1 - X0) * t, Y0 + (Y1 - Y0) * t + math.sin(t * math.pi) * 5, plank)
    deck = lambda x: 40 + (x / 150) ** 2 * 20 + (24 if x > 96 else 0) + (10 if x < -112 else 0)
    keel = lambda x: -26 + (abs(x) / 150) ** 3 * 46
    for xi in range(-150 * 2, 146 * 2):
        x = xi / 2
        d, k = deck(x), keel(x)
        hole = -44 < x < 4
        for yi in range(int(k * 2), int(d * 2)):
            y = yi / 2
            if hole and abs(y - 4 + math.sin(x * 0.7) * 3) < 15 - abs(x + 20) * 0.42 + math.sin(x * 1.9) * 2:
                X, Y = at(x, y)
                c.px(X, Y, dark if int(x) % 11 else plank)
                continue
            X, Y = at(x, y)
            col = hull
            if int(d - y) % 7 == 0:
                col = plank
            if d - y < 2:
                col = rim
            elif d - y < 5:
                col = plank
            if y - k < 10 and (int(X) + int(Y)) % 2:
                col = plank
            c.px(X, Y, col)
    quad([(144, 80), (212, 112), (212, 115), (140, 72)], plank, rim)  # bowsprit
    for x in (-128, -104, 40, 62, 84, 112, 130):  # portholes
        X, Y = at(x, deck(x) - 16)
        glow = x in (-104, 62, 112)
        c.blob(X, Y, 4.4, 4.4, ["ink", "ink"])
        if glow:
            c.blob(X, Y, 3.4, 3.4, ["rust", "orange", "gold", "lemon"])
            for yy in range(-13, 14):
                for xx in range(-13, 14):
                    dd = math.hypot(xx, yy)
                    if 4.6 < dd < 13 and rng.random() < 0.5 * (1 - dd / 13):
                        c.px(X + xx, Y + yy, "rust")
        else:
            c.blob(X, Y, 3.2, 3.2, [dark, dark])
    for x in range(-146, 144, 9):  # railing
        X, Y = at(x, deck(x))
        if rng.random() < 0.8:
            c.rect(X, Y - 5, 1, 5, rim)
    # seabed
    for x in range(W):
        h = 304 + 9 * math.sin(x / 47 + 2) + 4 * math.sin(x / 17)
        c.rect(x, h, 1, H - h, mid)
        c.px(x, h, edge)
        if x % 3 == 0:
            c.px(x, h + 2 + (x * 7 % 5), tone("1d3a55"))
    for k in range(60):
        x, y = rng.randrange(W), rng.randrange(318, 356)
        c.rect(x, y, rng.randrange(4, 14), 1, tone("1a3049"))
    # foreground rock shelf on the left, where the diver stands
    shelf = lambda x: 330 - 24 * math.exp(-((x - 150) / 60) ** 2) + 5 * math.sin(x / 13) * (abs(x - 160) > 46) + max(0, (x - 250) * 0.08)
    for x in range(W):
        h = shelf(x)
        c.rect(x, h, 1, H - h, "ink")
        c.rect(x, h, 1, 2, tone("35687a"))
        c.rect(x, h + 2, 1, 1, tone("1d3a55"))
        if x % 2 == 0:
            c.px(x, h + 4, tone("142640"))
    # weed and coral on the shelf
    def weed(x, h, col, hi):
        y0 = shelf(x) + 2
        for s in range(h):
            w = math.sin(s * 0.16 + x) * (1 + s * 0.07)
            c.rect(x + w, y0 - s, 3 if s < h * 0.5 else 2, 1, col)
            if s % 6 == 3:
                c.rect(x + w + (3 if (s // 6) % 2 else -3), y0 - s, 3, 1, hi)
    for x, h in ((34, 66), (46, 44), (58, 84), (90, 30), (228, 34), (242, 58), (486, 40), (500, 72), (516, 52), (590, 80), (606, 50)):
        weed(x, h, tone("1c5a55"), "sea")
    for x, s in ((74, 1.0), (262, 0.9), (548, 1.3)):
        y0 = shelf(x) + 3
        for a in (-0.9, -0.35, 0.25, 0.8):
            tx, ty = x + math.sin(a) * 22 * s, y0 - math.cos(a) * 24 * s
            c.limb(x, y0, tx, ty, 2.8 * s, 1.5, ["plum", "blood", "red", "coral"])
            c.limb((x + tx) / 2, (y0 + ty) / 2, (x + tx) / 2 + 7 * s, (y0 + ty) / 2 - 9 * s, 1.8 * s, 1.1, ["plum", "blood", "red", "coral"])
    # the diver, doubled in size, with his anchor on its chain
    dx, dy = 128, int(shelf(154)) - 47
    d2 = diver.resize((diver.width * 2, diver.height * 2), 0)
    an = anchor.rotate(-90, expand=True).resize((48, 48), 0)
    ax, ay = 186, int(shelf(210)) - 40
    c.im.alpha_composite(an, (ax, ay))
    c.p = c.im.load()
    x0, y0, x1, y1 = dx + 45, dy + 38, ax + 24, ay + 5
    for i in range(11):
        t = i / 10
        X, Y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + math.sin(t * math.pi) * 13
        c.blob(X, Y, 3.0, 3.0, ["ink", "ink"])
        c.blob(X, Y, 2.0, 2.0, ["steel", "silver"] if i % 2 else ["silver", "white"])
    c.im.alpha_composite(d2, (dx, dy))
    c.p = c.im.load()
    # bubbles and fish
    for x, y, r in ((152, 258, 3), (158, 240, 2), (150, 222, 4), (161, 200, 2.4), (155, 176, 3), (166, 150, 2), (388, 190, 2.4), (396, 170, 3), (390, 146, 2), (560, 210, 3), (566, 186, 2)):
        c.ring(x, y, r, "foam", 1.1)
        c.px(x - 1, y - 1, "white")
    for i in range(15):
        x, y = 470 + rng.randrange(120), 120 + rng.randrange(46)
        c.rect(x, y, 5, 2, tone("2f6b80"))
        c.px(x - 1, y - 1, tone("2f6b80"))
        c.px(x - 1, y + 2, tone("2f6b80"))
    c.im.save(os.path.join(OUT, "title_bg.png"))


def icon():
    """32 px drawing: the diver's helmet on a blue badge."""
    c = Cv(32, 32)
    for y in range(32):
        for x in range(32):
            d = max(abs(x - 15.5), abs(y - 15.5))
            if d < 16 and not (d > 14.6 and abs(abs(x - 15.5) - abs(y - 15.5)) < 1.2):
                c.px(x, y, "teal" if y < 10 else "navy" if y < 22 else "deep")
    for x in range(2, 30):
        c.px(x, 9 + x % 2, "navy")
        c.px(x, 21 + x % 2, "deep")
    c2 = Cv(32, 32)
    c2.blob(16, 27, 11, 3.6, "red")
    c2.blob(4.6, 16.6, 2.6, 3.6, "brass", bias=-0.1)
    c2.blob(27.4, 16.6, 2.6, 3.6, "brass", bias=-0.2)
    c2.blob(16, 15, 11.6, 11.4, "brass")
    c2.blob(16, 16.4, 8.2, 7.6, ["rust", "orange", "gold"])
    c2.blob(16, 16.6, 6.6, 6.1, ["ink", "ink", "deep", "teal"])
    c2.rect(12, 14, 2, 5, "mint")
    c2.rect(18, 14, 2, 5, "mint")
    c2.rect(10, 13, 1, 2, "sky")
    c2.rect(11, 12, 2, 1, "sky")
    c2.rect(9, 7, 3, 2, "white")
    c2.rect(8, 9, 2, 1, "lemon")
    for k in range(8):
        a = k / 8 * TAU + 0.4
        c2.px(16 + math.cos(a) * 7.6, 16.4 + math.sin(a) * 7.0, "lemon" if math.sin(a) < 0 else "bark")
    c2.outline()
    c.paste(c2, 0, 0)
    base = c.im
    big = base.resize((128, 128), 0)
    big.save(os.path.join(HERE, "..", "assets", "icon.png"))
    sizes = [16, 24, 32, 48, 64, 128, 256]
    ims = [base.resize((s, s), 0 if s % 32 == 0 else Image.LANCZOS) for s in sizes]
    ims[-1].save(os.path.join(HERE, "..", "assets", "icon.ico"), sizes=[(s, s) for s in sizes], append_images=ims[:-1])


def main():
    tiles()
    anchors()
    pickups()
    props()
    bullets()
    hud()
    rewards()
    charm_icons()
    logo()
    d = Image.open(os.path.join(OUT, "diver.png")).crop((0, 0, 26, 26))
    a = Image.open(os.path.join(OUT, "anchor.png")).crop((0, 0, 24, 24))
    title_bg(d, a)
    icon()


if __name__ == "__main__":
    main()
