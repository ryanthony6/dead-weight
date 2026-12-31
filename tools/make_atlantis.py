"""Atlantis: a city that still stands, in white stone and gold. Runs after make_shipworm.py."""
import math
import os
import random
from PIL import Image
from pix import Cv, RGB
from make_world import OUT, TAU, Tile, save, specks
from make_extra import dither
from make_sleeper import extend, soften

TONES = {
    "af0": "7592a5", "af1": "8ba7b8", "af2": "98b3c2", "af3": "a5bfcb", "af4": "bbd2da", "af5": "b89c5e",  # paving
    "am0": "5f8196", "am1": "8fb0bf", "am2": "bcd3d8", "am3": "dde9e6", "am4": "f8faf0",  # marble
    "al0": "16293f", "al1": "1d3852", "al2": "264a68", "al3": "336382", "al4": "4b86a0",  # glazed roof tiles
    "ag0": "6b4420", "ag1": "a06a28", "ag2": "d29a3a", "ag3": "f2c75c", "ag4": "fdeea0",  # gold trim
    "ap0": "0b4658", "ap1": "0f586a", "ap2": "17707e", "ap3": "2a929a", "ap4": "6fcfc8",  # clear water
    "ab0": "3a2a20", "ab1": "6a4524", "ab2": "9c6a30", "ab3": "cf9a48", "ab4": "f3d488",  # bronze
    "av0": "2c6a62", "av1": "4b8f86",  # verdigris
    "ah0": "1c4a48", "ah1": "2b7362", "ah2": "4fa07a", "ah3": "93cf96",  # leaves
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
MARBLE = ["am0", "am1", "am2", "am3", "am4"]
BRONZE = ["ab0", "ab1", "ab2", "ab3", "ab4"]
LEAF = ["ah0", "ah1", "ah2", "ah3"]


def temple_sign():
    """Over the third hatch behind the Undertow: a temple front."""
    c = Cv(16, 16)
    for i in range(4):  # the gable
        c.rect(7 - 2 * i, 2 + i, 2 + 4 * i, 1, "lemon" if i == 0 else "gold")
    c.rect(1, 6, 14, 1, "orange")
    for x in (2, 6, 9, 13):
        c.rect(x, 7, 2 if x in (2, 6) else 1, 5, "cream")
        c.rect(x + 1, 7, 1, 5, "bone")
    c.rect(1, 12, 14, 1, "gold")
    c.rect(0, 13, 16, 1, "orange")
    c.px(7, 4, "sky")
    c.px(8, 4, "sky")
    extend("rewards", 16, 12, [c.outline()])


# ------------------------------------------------------------------ the stage
def paving(v, rng):
    """Big pale slabs. Everything stands out against them, so the joints stay faint and the mosaics rare."""
    t = Tile("af2")
    t.rect(0, 15, 16, 1, "af1")
    t.rect(15, 0, 1, 16, "af1")
    t.rect(0, 0, 15, 1, "af3")
    specks(t, rng, "af1", 2)
    specks(t, rng, "af3", 3)
    if v == 1:  # a vein in the stone
        for x in range(3, 13):
            t.px(x, 9 - x * 0.4 + math.sin(x) * 0.7, "af3")
    elif v == 2:  # two narrow slabs
        t.rect(0, 7, 15, 1, "af1")
        t.rect(0, 8, 15, 1, "af3")
    elif v == 3:  # a chipped corner
        t.px(14, 14, "af0")
        t.px(13, 14, "af1")
        t.px(14, 13, "af1")
    elif v >= 4:  # mosaics, a border of little stones round each
        for k in range(1, 14):
            for a, b in ((k, 1), (k, 13), (1, k), (13, k)):
                t.px(a, b, "af4" if (a + b) % 2 else "af1")
        if v == 4:  # a sun
            t.blob(7.5, 7.5, 2.6, 2.6, ["af5", "af5"])
            for k in range(8):
                a = k / 8 * TAU
                t.px(7.5 + math.cos(a) * 4.4, 7.5 + math.sin(a) * 4.4, "af5")
        elif v == 5:  # waves
            for k in range(3):
                for x in range(3, 13):
                    t.px(x, 4.6 + k * 3 + math.sin(x * 1.3) * 1.1, "al4")
        elif v == 6:  # a fish
            t.blob(7, 7.5, 3.4, 2.0, ["al4", "al4"])
            t.poly([(10, 7.5), (13, 5), (13, 10)], "al4")
            t.px(5, 7, "am4")
        else:  # an eight-pointed star
            for k in range(4):
                a = k / 8 * TAU
                t.line(7.5 - math.cos(a) * 4, 7.5 - math.sin(a) * 4, 7.5 + math.cos(a) * 4, 7.5 + math.sin(a) * 4, "al4" if k % 2 else "af5")
    return t


def temple_wall(v, rng):
    if v < 4:  # tops: glazed blue tiles in rows
        t = Tile("al1")
        for y in range(0, 16, 4):
            off = 0 if y % 8 == 0 else 3
            t.rect(0, y + 3, 16, 1, "al0")
            for x in range(off, 16 + off, 5):
                t.rect(x % 16, y, 1, 3, "al0")
                t.px((x + 2) % 16, y, "al2")
        for _ in range(2):
            t.rect(rng.randrange(16), rng.randrange(4) * 4, 3, 2, "al2")
        return t
    t = Tile("am1")
    t.rect(0, 4, 16, 10, "am0")
    t.rect(0, 4, 16, 1, "al1")  # the shade under the beam
    for x0 in ((1, 9) if v == 4 or v == 7 else (0, 12)):  # half columns, lit from the left
        w = 6 if v == 4 or v == 7 else 4
        for k in range(w):
            t.rect(x0 + k, 5, 1, 9, ("am3", "am4", "am2", "am3", "am2", "am1")[k])
        t.rect(x0 - (1 if w == 6 else 0), 4, w + (1 if w == 6 else 0), 1, "am4")
        t.rect(x0 - (1 if w == 6 else 0), 13, w + (1 if w == 6 else 0), 1, "am3")
    t.rect(0, 0, 16, 1, "am4")
    t.rect(0, 1, 16, 2, "am2")
    for x in range(0, 16, 4):  # gold key pattern along the beam
        t.rect(x, 1, 2, 1, "ag3")
        t.px(x + 2, 2, "ag2")
        t.px(x + 3, 2, "ag2")
    t.rect(0, 3, 16, 1, "am1")
    t.rect(0, 14, 16, 1, "ag2")
    t.rect(0, 15, 16, 1, "ag0")
    if v == 5:  # a niche with a shell over it
        t.rect(5, 7, 6, 7, "al1")
        t.blob(8, 7, 3.4, 2.6, ["al2", "al3"])
        for x in (6, 8, 10):
            t.line(8, 9, x, 5, "am3")
        t.rect(7, 10, 2, 3, "ag3")
        t.px(8, 9, "ag4")
    elif v == 6:  # a round window with the sea behind it
        t.blob(8, 9, 4.0, 4.0, ["ag1", "ag2", "ag3"])
        t.blob(8, 9, 2.9, 2.9, ["ap2", "ap3", "ap4"])
        t.px(7, 8, "am4")
    elif v == 7:  # a garland between the columns
        for x in range(16):
            y = 6 + math.sin(x / 16 * math.pi) * 4
            t.px(x, y, "ah1")
            t.px(x, y + 1, "ah2" if x % 3 else "ag3")
    return t


def garden_decal(k):
    c = Cv(16, 16)
    if k == 0:  # shards of an amphora
        for pts in ([(2, 9), (6, 6), (8, 11), (4, 12)], [(9, 8), (13, 7), (12, 11)], [(7, 13), (10, 12), (11, 14)]):
            c.poly(pts, "ab1", "ab2")
    elif k == 1:  # a laurel wreath somebody dropped
        for i in range(14):
            a = 0.5 + i / 14 * (TAU - 1.0) - math.pi / 2
            c.limb(8 + math.cos(a) * 4.4, 8.5 + math.sin(a) * 4, 8 + math.cos(a + 0.24) * 5.6, 8.5 + math.sin(a + 0.24) * 5.2, 0.9, 0.6, ["ah1", "ah2"])
    elif k == 2:  # loose mosaic stones
        for x, y, col in ((4, 6, "al4"), (7, 9, "af4"), (10, 6, "ag1"), (12, 10, "al4"), (5, 12, "af4"), (9, 12, "ag1")):
            c.rect(x, y, 2, 2, col)
        return c
    elif k == 3:  # chips off a column
        c.blob(5, 10, 3.4, 2.4, ["am0", "am1", "am2"])
        c.blob(11, 8, 2.4, 1.8, ["am0", "am1", "am2"])
        c.blob(11, 13, 1.4, 1.1, ["am0", "am1"])
    elif k == 4:  # moss between the slabs
        for x, y, r in ((4, 11, 2.0), (8, 12, 1.6), (11, 9, 1.4)):
            c.blob(x, y, r, r * 0.6, ["ah1", "ah2"])
        return c
    elif k == 5:  # a missing corner of paving, sand in it
        c.poly([(4, 5), (11, 4), (13, 9), (8, 12), (3, 10)], "af0", "am0")
        c.blob(8, 8, 2.6, 1.6, ["af1", "af4"])
        return c
    elif k == 6:  # a scallop
        c.blob(8, 9, 4.0, 3.4, ["am0", "am1", "am2"])
        for x in (5, 8, 11):
            c.line(8, 12, x, 7, "am0")
    else:  # fallen blossoms
        for x, y in ((4, 8), (9, 6), (11, 11), (6, 12)):
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                c.px(x + a, y + b, "al4")
            c.px(x, y, "af4")
        return c
    return c.outline("af0")


def atlantis_tiles():
    im = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
    for v in range(8):
        im.paste(paving(v, random.Random(1100 + v)).im, (v * 16, 0))
        im.paste(temple_wall(v, random.Random(1200 + v)).im, (v * 16, 16))
        im.paste(garden_decal(v).im, (v * 16, 32))
    im.save(os.path.join(OUT, "tiles_atlantis.png"))


def atlantis_pit():
    """Clear water where the paving has gone. The cut edge is bright, the water below it dark and even."""
    def water():
        t = Tile("ap1")
        for x in range(16):  # slow light on the bottom, a long way down
            for y0, ph in ((4, 0.0), (12, 2.2)):
                if (x * 3 + y0) % 16 < 10:
                    t.px(x, y0 + math.sin(x / 16 * TAU + ph) * 1.4, "ap2")
        for x, y in ((3, 8), (11, 15)):
            t.px(x, y, "ap0")
            t.px(x + 1, y, "ap0")
        return t

    def top(t):
        for x in range(16):
            l = 5 + (0, 1, 1, 0, 2, 1, 0, 0)[x // 2]
            t.px(x, 0, "am4")
            for y in range(1, l):
                t.px(x, y, "am0" if x % 8 == 7 else "am3" if y == 1 else "am2" if y < 4 else "am1")
            t.px(x, l, "ap0")
            t.px(x, l + 1, "ap3")
            if dither(x, l) > 0:
                t.px(x, l + 2, "ap3")

    def side(t, left):
        for y in range(16):
            w = 3 if y % 8 < 5 else 2
            for k in range(w + 1):
                t.px(k if left else 15 - k, y, "am4" if k == 0 else "am2" if k < w - 1 else "am0" if k < w else "ap0")

    ts = [water() for _ in range(5)]
    top(ts[1])
    side(ts[2], True)
    side(ts[3], False)
    side(ts[4], True)
    side(ts[4], False)
    weak = paving(0, random.Random(1101))  # a slab with water already showing through
    for run in ([(0, 8), (4, 9), (8, 7), (12, 9), (16, 8)], [(8, 7), (6, 3), (8, 0)], [(8, 7), (10, 12), (8, 16)], [(12, 9), (14, 4)]):
        for off, col in ((1, "af4"), (0, "ap1")):
            for (x0, y0), (x1, y1) in zip(run, run[1:]):
                weak.line(x0, y0 + off, x1, y1 + off, col)
    weak.rect(7, 6, 3, 2, "ap2")
    save("pit_atlantis", ts + [weak])


def atlantis_plants():
    out = []

    def pot(c, x, w, h):
        c.poly([(x - w, 24 - h), (x + w, 24 - h), (x + w * 0.6, 24), (x - w * 0.6, 24)], "ab2", "ab3")
        c.rect(x - w - 0.5, 23 - h, w * 2 + 1, 1, "ab4")

    c = Cv(16, 24)  # a clipped tree in a bronze pot
    c.limb(8, 19, 8, 12, 1.0, 0.9, ["ab0", "ab1", "ab2"])
    c.blob(8, 7.4, 5.2, 5.0, LEAF, bias=0.04)
    for x, y in ((6, 5), (10, 8), (7, 10), (11, 5)):
        c.px(x, y, "ag3")
    pot(c, 8, 3.6, 5)
    out.append(c.outline("al0"))
    c = Cv(16, 24)  # sea grass with blue bells
    for x, h, l in ((4, 12, -2), (7, 18, -1), (9, 15, 2), (12, 11, 3)):
        c.tube([(x, 24), (x + l * 0.3, 24 - h * 0.5), (x + l, 24 - h)], lambda u: 1.2 - u * 0.5, LEAF[:3])
        c.blob(x + l, 23.6 - h, 1.8, 1.9, ["al4", "sky", "mint"])
    out.append(c.outline("al0"))
    c = Cv(16, 24)  # a pale sea fan on a trellis
    for k in range(-3, 4):
        c.tube([(8, 23), (8 + k * 1.1, 14), (8 + k * 2.0, 5 + abs(k) * 1.4)], 0.8, ["plum", "violet", "lilac"])
    for y in (9, 13, 17):
        for x in range(3, 14):
            if c.get(x - 1, y)[3] and not c.get(x, y)[3]:
                c.px(x, y, "violet")
    c.blob(8, 23, 3.4, 1.4, ["am1", "am3"])
    out.append(c.outline("al0"))
    c = Cv(16, 24)  # acanthus: broad leaves curling out from the root
    for sd in (-1, 1):
        for h, l in ((15, 3.4), (10, 6.0), (5, 6.6)):
            c.tube([(8, 23), (8 + sd * l * 0.4, 23 - h * 0.8), (8 + sd * l, 23 - h), (8 + sd * (l + 0.8), 25 - h)], lambda u: 1.9 - u * 1.1, LEAF)
    c.limb(8, 22, 8, 7, 1.0, 1.6, ["am2", "am3", "am4"])  # and its flower spike
    for y in range(6, 14, 2):
        c.px(7 + y // 2 % 2, y, "lilac")
    out.append(c.outline("al0"))
    save("plants_atlantis", out)


def atlantis_foreground():
    """Out of focus like the others, but blue rather than black: there is light behind them."""
    R = ["black", "black"]

    def leaf(c, x0, y0, x1, y1, w):
        c.tube([(x0, y0), ((x0 + x1) / 2 + (y1 - y0) * 0.12, (y0 + y1) / 2 - (x1 - x0) * 0.12), (x1, y1)], lambda u: w * math.sin(math.pi * min(1, 0.18 + u * 0.8)) + 0.6, R)

    def lift(c):
        c = soften(c)
        for y in range(c.h):
            for x in range(c.w):
                if c.p[x, y][3]:
                    c.p[x, y] = (12, 30, 50, c.p[x, y][3])
        return c

    out = []
    c = Cv(96, 96)  # a fallen capital with acanthus growing round it
    c.poly([(-4, 44), (44, 38), (47, 47), (-4, 54)], "black")
    c.poly([(-4, 44), (44, 46), (32, 66), (30, 97), (-4, 97)], "black")
    for x, y in ((38, 54), (6, 58)):
        c.blob(x, y, 9, 9, R)
    for x1, y1, w in ((60, 58, 6), (74, 74, 6), (86, 88, 5), (46, 66, 5), (64, 88, 6)):
        leaf(c, 34, 100, x1, y1, w)
    out.append(lift(c))
    c = Cv(96, 96)  # a beam overhead with a garland slung from it
    c.rect(-2, -2, 100, 12, "black")
    for x in range(4, 96, 14):
        c.rect(x, 10, 7, 5, "black")
    c.tube([(-4, 14), (20, 44), (46, 50), (72, 40), (98, 12)], 4.0, R)
    for k in range(11):
        x = 4 + k * 8.6
        y = 50 - ((x - 46) / 46) ** 2 * 34
        leaf(c, x, y, x + (4 if k % 2 else -5), y + 13, 3.4)
    out.append(lift(c))
    c = Cv(96, 96)  # a column at the edge, bronze leaves reaching in from behind it
    c.rect(-2, 0, 20, 96, "black")
    for y in (20, 72):
        c.rect(-2, y, 25, 6, "black")
    for x1, y1, w in ((58, 26, 6), (70, 46, 7), (54, 66, 6), (40, 12, 5)):
        leaf(c, 12, 48, x1, y1, w)
    out.append(lift(c))
    save("foreground_atlantis", out)


# ------------------------------------------------------------------ what the rooms do
def weight_plate():
    """Raised and gilded, sunk and shining, sunk and dull. Covers two tiles by two."""
    fr = []
    for i in range(3):
        c = Cv(36, 36)
        y0 = 0 if i == 0 else 3
        gold = (["ag1", "ag2", "ag3", "ag4"], ["ag3", "ag4", "ag4", "white"], ["af0", "af1", "af0", "am0"])[i]
        face = ("am3", "am2", "am1")[i]
        c.rect(1, 1, 34, 34, "al0")  # the socket it slides in
        c.rect(2, 2 + y0, 32, 30 if i == 0 else 29, face)
        if i == 0:
            c.rect(2, 32, 32, 2, "am0")
            c.rect(2, 2, 32, 1, "am4")
            c.rect(2, 2, 1, 30, "am4")
        else:
            c.rect(2, 2, 32, 3, "af0")
            c.rect(2, 5, 32, 1, "al1")
        cy = 17 + y0 // 2 + (0 if i == 0 else 1)
        for x, y, w, h in ((5, 5 + y0, 26, 1), (5, 28 + (0 if i == 0 else 3), 26, 1), (5, 5 + y0, 1, 24), (30, 5 + y0, 1, 24)):
            c.rect(x, y, w, h, gold[1])
        for x in (7, 28):
            for y in (7 + y0, 26 + (0 if i == 0 else 3)):
                c.px(x, y, gold[2])
        for k in range(16):  # the sun
            a = k / 16 * TAU
            l = 9.4 if k % 2 == 0 else 7.4
            c.line(18 + math.cos(a) * 5.6 - 0.5, cy + math.sin(a) * 5.6 - 0.5, 18 + math.cos(a) * l - 0.5, cy + math.sin(a) * l - 0.5, gold[1 if k % 2 else 2])
        c.blob(18, cy, 4.8, 4.8, [gold[0], gold[1], gold[2], gold[3]])
        c.ring(18, cy, 3.2, gold[0], 1)
        fr.append(c)
    save("plate", fr)


def lion():
    """Three looks (waiting, breathing, spent) for each way it can face: right, down the screen, up it."""
    fr = []
    for way in range(3):
        for i in range(3):
            c = Cv(28, 30)
            skin = BRONZE if i < 2 else ["ab0", "ab1", "av0", "av1", "am1"]
            mane = ["ab0", "ab0", "ab1", "ab2", "ab3"] if i < 2 else ["ab0", "ab0", "ab1", "av0", "av1"]
            c.rect(5, 22, 18, 6, "am1")  # plinth
            c.rect(4, 21, 20, 2, "am4")
            c.rect(4, 27, 20, 2, "am2")
            c.rect(5, 24, 18, 1, "ag2" if i < 2 else "am0")
            if way == 0:
                c.limb(9, 17, 12, 13, 3.8, 5.0, skin, -0.1)
                c.limb(8, 19, 10, 19, 1.8, 1.8, skin, -0.1)
                c.limb(15, 20, 16, 15, 1.8, 2.2, skin)
                for k in range(9):
                    a = 1.3 + k * 0.5
                    c.blob(12 + math.cos(a) * 5.4, 10 + math.sin(a) * 5.8, 3.2, 3.2, mane)
                c.blob(14, 9.6, 5.0, 5.2, skin)
                c.blob(18.4, 10.0, 3.6, 2.4, skin, 0.0, 0.08)
                c.limb(16.6, 14.6 if i == 1 else 13.4, 20 if i == 1 else 20.4, 15.6 if i == 1 else 13.0, 1.6, 1.2, skin, -0.1)
                c.rect(20, 8, 2, 2, "ab0")
                c.rect(15, 7, 2, 2, "ag4" if i < 2 else "al0")
                if i == 1:
                    c.poly([(16, 11.6), (22, 11.6), (22, 14.4), (17, 13.6)], "white", "ag4")
            else:
                c.limb(11, 20, 11, 15, 2.2, 2.6, skin, -0.05)
                c.limb(17, 20, 17, 15, 2.2, 2.6, skin, -0.1)
                for k in range(12):
                    a = k / 12 * TAU
                    c.blob(14 + math.cos(a) * 6.6, 10.4 + math.sin(a) * 6.2, 3.0, 3.0, mane)
                if way == 1:
                    c.blob(14, 10, 5.4, 5.6, skin)
                    c.blob(14, 13, 3.4, 2.6, skin, 0.0, 0.08)
                    c.rect(13, 10, 3, 2, "ab0")
                    for x in (10, 17):
                        c.rect(x, 8, 2, 2, "ag4" if i < 2 else "al0")
                    c.rect(12, 14, 5, 3 if i == 1 else 1, "ag4" if i == 1 else "ab0")
                    if i == 1:
                        c.rect(13, 14, 3, 2, "white")
                else:  # from behind: all mane, with light round it when it breathes
                    c.blob(14, 10, 6.2, 6.4, mane, bias=0.08)
                    for k in range(7):
                        c.line(14, 7, 14 + (k - 3) * 2.2, 16, mane[1 + k % 2])
                    if i == 1:
                        c.rect(10, 1, 9, 2, "ag4")
            fr.append(c.outline())
    save("lion", fr)


def spear_floor():
    fr = []
    for i in range(2):
        t = Cv(16, 16)
        t.rect(0, 0, 16, 16, "af3" if i == 0 else "af0")
        t.rect(0, 0, 16, 1, "af4")
        t.rect(0, 15, 16, 1, "af0")
        t.rect(15, 0, 1, 16, "af0")
        for y in (4, 11):
            for x in (3, 10) if y == 4 else (6, 13):
                t.blob(x + 0.5, y + 0.5, 2.4, 2.2, ["am0", "am0", "af4"])
                t.blob(x + 0.5, y + 0.5, 1.6, 1.5, ["al2", "al2"] if i == 0 else ["ink", "ink"])
                if i == 1:  # the points are up to the rim
                    t.rect(x, y - 1, 1, 2, "am4")
                    t.px(x, y + 1, "ab4")
        fr.append(t)
    save("spear_floor", fr)
    fr = []
    for h in (11, 24):  # half way, and all the way up; the floor line is at y 30
        c = Cv(18, 36)
        for x, y in ((4, 23), (11, 23), (7, 30), (14, 30)):
            c.rect(x, y - h + 5, 1, h - 5, "ab3")
            c.rect(x + 1, y - h + 5, 1, h - 5, "ab1")
            c.poly([(x + 1, y - h - 1), (x + 3, y - h + 4), (x + 1, y - h + 7), (x - 1, y - h + 4)], "am2", "am4")
        fr.append(c.outline())
    save("spear_rise", fr)


# ------------------------------------------------------------------ the crew
def hoplite(i, pose="walk"):
    """A guard cast in bronze. Shield and spear are sheets of their own, since they turn."""
    c = Cv(30, 34)
    cx = 14
    a = math.sin(i / 4 * TAU)
    bob = -abs(a) * 0.8 + (1.2 if pose == "wind" else 0)
    lean = {"walk": 0.4, "wind": -1.4, "hit": 2.4}[pose]
    for side, s in ((-1, a), (1, -a)):  # greaves
        lift = max(0, s) * 2
        fx = cx + side * 2.6 + (side * 1.6 if pose == "hit" else 0)
        c.limb(cx + side * 2.0, 22, fx, 27 - lift, 1.8, 1.5, BRONZE, -0.06)
        c.rect(fx - 1.5, 27 - lift, 4, 2, "ab1")
    by = 18.4 + bob
    c.limb(cx - 1, by - 5, cx - 6.4 - lean * 0.4, by + 6 + a * 0.6, 2.4, 3.2, ["al0", "al2", "al3", "al4"])  # cloak
    c.blob(cx + lean * 0.3, by - 0.6, 5.2, 5.0, BRONZE, bias=-0.1)
    for x in range(-5, 6):  # leather strips under the breastplate
        c.rect(cx + x + lean * 0.3, by + 3, 1, 4 - abs(x) // 3, "am3" if x % 2 else "am1")
    c.rect(cx - 5 + lean * 0.3, by + 2.4, 10, 1, "ag3")
    c.line(cx - 2 + lean * 0.3, by - 3, cx + 3 + lean * 0.3, by - 3, "ab4")
    hx, hy = cx + 0.6 + lean, 9.8 + bob
    for k in range(9):  # crest, brow to nape
        t = -0.95 - k * 0.32
        c.limb(hx + math.cos(t) * 4.4, hy + math.sin(t) * 4.6, hx + math.cos(t) * (6.6 + k * 0.2), hy + math.sin(t) * (6.6 + k * 0.2), 1.1, 1.3, ["al1", "al3", "al4", "sky"], 0.05)
    c.rect(hx - 4, hy + 5, 8, 2, "ab0")
    c.blob(hx, hy, 5.2, 5.4, BRONZE, bias=0.1)
    c.limb(hx + 0.4, hy + 3, hx + 3.6, hy + 5.4, 1.8, 1.0, BRONZE)  # cheek guards
    c.rect(hx + 1, hy, 5, 2, "ink")  # the slit, and what looks out of it
    c.rect(hx + 3, hy + 2, 1, 4, "ink")
    c.px(hx + 2, hy, "ap4")
    c.px(hx + 4, hy, "ap4")
    c.rect(hx - 3, hy - 1, 3, 1, "ab4")
    return c.outline()


def hoplite_gear():
    c = Cv(14, 26)  # the round shield, edge on, facing right
    c.blob(4, 13, 7.4, 11.8, BRONZE, clip=lambda x, y: x >= 4)
    c.blob(4, 13, 5.0, 8.4, ["al1", "al2", "al3", "al4"], clip=lambda x, y: x >= 4)
    c.blob(5, 13, 3.6, 3.2, ["ag1", "ag3", "ag4"], clip=lambda x, y: x >= 5)
    c.rect(4, 2, 1, 22, "ab4")
    save("hoplite_shield", [c.outline()])
    c = Cv(40, 9)  # held a third of the way along
    c.rect(2, 4, 28, 1, "wood")
    c.rect(2, 5, 28, 1, "bark")
    c.rect(1, 3, 2, 3, "ab3")
    c.poly([(29, 4.5), (32, 1.4), (39, 4.6), (32, 7.6)], "silver", "white")
    c.rect(28, 3, 2, 3, "ag3")
    save("hoplite_spear", [c.outline()])


def ray(i, pose="walk"):
    """From above, nose to the right; the game turns it."""
    c = Cv(48, 40)
    cx, cy = 28, 20
    f = {"walk": math.sin(i / 4 * TAU), "wind": -1.0, "hit": 0.75}[pose]
    span = 14.4 + f * 2.2
    back = 4.5 - f * 3.0
    c.tube([(cx - 7, cy), (cx - 15, cy + f * 1.4), (cx - 21, cy - f * 1.8), (cx - 26, cy + f)], lambda u: 1.7 - u * 1.1, ["bark", "wood", "sand"])
    c.poly([(cx - 17, cy - 1 + f), (cx - 13, cy - 3 + f), (cx - 14, cy + f)], "am3")  # the sting
    skin = ["bark", "wood", "sand", "sand", "bone"]  # sand and electric blue: seen on stone, water and roofs alike
    for sd in (-1, 1):  # wings
        for k in range(10):
            u = k / 9
            x = cx + 3 - back * u * u * 1.6
            c.limb(x + 4 * (1 - u), cy + sd * (2 + u * (span - 2)), x - 6 * (1 - u), cy + sd * (2 + u * (span - 2)), 2.7 * (1 - u) + 1.0, 2.2 * (1 - u) + 0.8, skin, -0.1 * u + (0.06 if sd < 0 else 0))
    c.blob(cx + 1, cy, 9.0, 5.8, skin, bias=0.08)
    c.blob(cx + 8, cy, 3.6, 3.0, skin, bias=0.12)
    lit = pose != "walk"
    for x, y in ((-3, -6), (1, -9), (-1, -4), (-4, 7), (1, 5), (-2, 10), (-6, -2), (-6, 3)):  # spots that light up before it goes
        c.rect(cx + x, cy + y, 2, 2 if lit else 1, "lemon" if lit else "blue")
    if lit:
        c.line(cx - 6, cy, cx + 4, cy, "white")
    for sd in (-1, 1):
        c.rect(cx + 6, cy + sd * 3 - 1, 2, 2, "ag4")
        c.px(cx + 7, cy + sd * 3 - 1, "ink")
    return c.outline()


def crew():
    for name, fn in (("hoplite", hoplite), ("ray", ray)):
        save(name, [fn(i) for i in range(4)] + [fn(0, "wind"), fn(0, "hit")])
    hoplite_gear()


# ------------------------------------------------------------------ on the way down
def far_city():
    """What waits at the end of the drop, from high above and far off: 0 the hill behind, 1 the city in front of it."""
    W, H = 300, 170
    fr = []
    for layer in range(2):
        rng = random.Random(77 + layer)
        c = Cv(W, H)
        far = layer == 0
        hill, wall, lit, roof, gold = ("ap1", "ap2", "ap3", "ap2", "ap4") if far else ("al2", "am0", "am3", "al3", "ag3")
        for x in range(W):  # terraces climbing to the middle
            u = abs(x - W / 2) / (W / 2)
            top = (66 if far else 100) + (u ** 1.5) * (70 if far else 52)
            c.rect(x, int(top / 9) * 9 + (3 if far else 0), 1, H, hill)
            c.rect(x, int(top / 9) * 9 + (3 if far else 0), 1, 2, wall)
        houses = []
        for _ in range(46 if far else 60):
            x = rng.uniform(4, W - 12)
            u = abs(x + 4 - W / 2) / (W / 2)
            houses.append(((66 if far else 100) + (u ** 1.5) * (70 if far else 52) + rng.uniform(-2, 44), x))
        for y, x in sorted(houses):
            w, h, kind = rng.randint(7, 16), rng.randint(7, 15), rng.random()
            c.rect(x, y - h, w, h + 5, wall)
            c.rect(x, y - h, max(2, w // 3), h + 5, lit)
            if kind < 0.45:  # temple
                for k in range(3):
                    c.rect(x - 1 + k * w / 6, y - h - 1 - k, w + 2 - k * w / 3, 1, gold if k == 0 else lit)
                for k in range(2, w - 1, 3):
                    c.rect(x + k, y - h + 1, 1, h, hill)
            elif kind < 0.7:  # dome
                c.blob(x + w / 2, y - h, w * 0.46, w * 0.44, [roof, roof, lit], clip=lambda X, Y, q=y - h: Y < q)
                c.rect(x + w / 2, y - h - w * 0.44 - 2, 1, 3, gold)
            else:
                c.rect(x - 1, y - h - 1, w + 2, 1, roof)
            if not far and rng.random() < 0.7:
                c.rect(x + w / 2, y - 3, 2, 3, "ag4")
        # the great temple on its rock, and towers on either side
        m, base = W // 2, 74 if far else 104
        if far:
            for sd, h in ((-1, 52), (1, 60), (-2, 34), (2, 30)):
                x = m + sd * 38
                c.rect(x - 5, base - h, 11, h + 30, wall)
                c.rect(x - 5, base - h, 4, h + 30, lit)
                c.poly([(x - 7, base - h), (x + 8, base - h), (x + 0.5, base - h - 13)], gold)
        else:
            c.poly([(m - 44, base + 14), (m - 36, base - 4), (m + 36, base - 4), (m + 44, base + 14)], "am1", "am4")
            c.rect(m - 32, base - 34, 64, 30, "al2")
            for k in range(8):
                x = m - 31 + k * 8.6
                c.rect(x, base - 34, 3, 30, "am4")
                c.rect(x + 3, base - 34, 1, 30, "am1")
            c.rect(m - 35, base - 39, 70, 5, "ag3")
            c.rect(m - 35, base - 36, 70, 2, "ag2")
            c.poly([(m - 36, base - 39), (m + 36, base - 39), (m, base - 55)], "am3", "ag4")
            c.blob(m, base - 45, 4, 4, ["ag2", "ag3", "ag4"])
            c.rect(m - 3, base - 20, 6, 16, "ag4")
        for x in range(W):  # sinks into haze at the bottom and the sides
            for y in range(H):
                p = c.p[x, y]
                if p[3]:
                    a = min(1, (H - y) / 46, x / 40, (W - 1 - x) / 40)
                    c.p[x, y] = p[:3] + (int(255 * max(0, math.floor(a * 6 + dither(x, y) + 0.5) / 6)),) if a < 1 else p
        fr.append(c)
    save("far_city", fr)


if __name__ == "__main__":
    for f in (temple_sign, atlantis_tiles, atlantis_pit, atlantis_plants, atlantis_foreground, weight_plate, lion, spear_floor, crew, far_city):
        f()
