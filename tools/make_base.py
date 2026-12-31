"""The diver's base: tiles, the locker, the book on its stand and the rest of the furniture. Runs last."""
import math
import os
import random
from PIL import Image
from pix import Cv, RGB
from make_world import OUT, Tile, decal_wreck, save, specks
from make_sleeper import extend

TONES = {
    "hf0": "3a2620", "hf1": "50352a", "hf2": "5f4032", "hf3": "704d3a", "hf4": "8a6248",
    "hw0": "17161f", "hw1": "23232f", "hw2": "3d3b45", "hw3": "57535a", "hw4": "7a7168",
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def base_floor(v, rng):
    """Waxed boards, laid close and kept clean."""
    t = Tile("hf2")
    for b in range(2):
        y = b * 8
        t.rect(0, y, 16, 1, "hf3")
        t.rect(0, y + 7, 16, 1, "hf0")
        t.rect(rng.randrange(16), y + 2 + rng.randrange(3), rng.randrange(5, 10), 1, "hf1")
        t.rect(rng.randrange(16), y + 5, rng.randrange(3, 6), 1, "hf3")
        j = (3 + v * 5 + b * 8) % 16
        if (v + b) % 2 == 0:
            t.rect(j, y, 1, 7, "hf0")
            for yy in (2, 5):
                t.px(j - 2, y + yy, "hf0")
                t.px(j + 2, y + yy, "hf0")
    if v == 5:  # a mended board
        t.rect(3, 9, 9, 5, "hf3")
        for x, y in ((4, 10), (10, 10), (4, 12), (10, 12)):
            t.px(x, y, "hf0")
    elif v == 6:  # worn bright by boots
        t.rect(3, 11, 8, 1, "hf4")
        t.rect(5, 12, 6, 1, "hf4")
    elif v == 7:
        specks(t, rng, "hf4", 5)
    return t


def base_wall(v, rng):
    """Bolted plate, with a brass rail along the foot of it."""
    if v < 4:
        t = Tile("hw1")
        t.rect(0, 0, 16, 1, "hw0")
        t.rect(v * 4, 0, 1, 16, "hw0")
        for x in (2, 10):
            t.px(v * 4 + x, 3, "hw3")
            t.px(v * 4 + x, 12, "hw3")
        return t
    t = Tile("hw2")
    t.rect(0, 0, 16, 1, "hw4")
    t.rect(0, 1, 16, 1, "hw3")
    t.rect(0, 0, 1, 12, "hw1")
    for x in (3, 8, 13):
        t.px(x, 3, "hw4")
        t.px(x, 4, "hw1")
    t.rect(0, 11, 16, 1, "gold")
    t.rect(0, 12, 16, 1, "orange")
    t.rect(0, 13, 16, 1, "rust")
    t.rect(0, 14, 16, 2, "hw0")
    if v == 5:  # a pipe
        t.rect(0, 6, 16, 3, "rust")
        t.rect(0, 6, 16, 1, "orange")
        t.rect(7, 5, 2, 5, "gold")
    elif v == 6:  # gauge
        t.blob(8, 6.5, 3.6, 3.6, "brass")
        t.blob(8, 6.5, 2.3, 2.3, ["bone", "cream", "cream"])
        t.line(8, 6, 9, 5, "red")
    elif v == 7:
        t.rect(3, 8, 9, 1, "hw1")
    return t


def base_tiles():
    im = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
    for v in range(8):
        im.paste(base_floor(v, random.Random(4100 + v)).im, (v * 16, 0))
        im.paste(base_wall(v, random.Random(4200 + v)).im, (v * 16, 16))
        im.paste(decal_wreck((0, 4, 6, 7)[v % 4]).im, (v * 16, 32))
    im.save(os.path.join(OUT, "tiles_base.png"))


def locker():
    """Shut, and standing open."""
    fr = []
    for op in (0, 1):
        c = Cv(32, 38)
        c.rect(4, 2, 24, 34, "navy")
        c.rect(4, 2, 24, 2, "sky")
        c.rect(4, 2, 1, 34, "blue")
        c.rect(27, 4, 1, 32, "deep")
        c.rect(5, 36, 4, 1, "iron")
        c.rect(23, 36, 4, 1, "iron")
        if op:
            c.rect(6, 5, 20, 29, "ink")
            c.rect(6, 15, 20, 1, "sand")
            c.rect(6, 16, 20, 1, "bark")
            c.blob(12, 11.5, 3.6, 3.6, "brass")  # a spare helmet on the shelf
            c.blob(12, 11.8, 1.8, 1.6, ["ink", "teal", "sea"])
            for x, y in ((18, 13), (21, 13), (19, 11), (22, 11)):
                c.rect(x, y, 3, 2, "gold")
                c.px(x, y, "lemon")
            c.limb(11, 19, 11, 30, 2.2, 2.8, "red")  # and a suit
            c.limb(20, 18, 20, 31, 1.0, 1.0, "iron")
            c.line(17, 29, 23, 29, "silver")
            for x, w in ((1, 4), (27, 4)):  # doors, edge on
                c.rect(x, 4, w, 31, "blue")
                c.rect(x, 4, 1, 31, "sky")
                c.rect(x + w - 1, 4, 1, 31, "navy")
        else:
            for x in (6, 17):
                c.rect(x, 5, 9, 29, "blue")
                c.rect(x, 5, 9, 1, "sky")
                c.rect(x, 5, 1, 29, "sky")
                c.rect(x + 8, 6, 1, 28, "navy")
                for y in (8, 10, 12):
                    c.rect(x + 2, y, 5, 1, "deep")
            c.rect(13, 19, 2, 5, "gold")
            c.rect(17, 19, 2, 5, "gold")
            c.px(13, 19, "lemon")
            c.px(17, 19, "lemon")
        fr.append(c.outline())
    save("locker", fr)


def book_stand():
    """Resting, then a page going over."""
    fr = []
    for i in range(4):
        c = Cv(32, 32)
        c.limb(16, 17, 16, 27, 1.8, 2.2, "wood")
        c.rect(10, 28, 12, 2, "wood")
        c.rect(10, 28, 12, 1, "sand")
        c.poly([(5, 14), (27, 14), (25, 19), (7, 19)], "bark", "wood")
        c.rect(5, 6, 22, 9, "blood")  # cover
        c.rect(5, 14, 22, 1, "dusk")
        for x in (6, 17):
            c.rect(x, 5, 9, 9, "cream")
            c.rect(x, 13, 9, 1, "bone")
            for y in (7, 9, 11):
                c.rect(x + 2, y, 5 - (y == 11) * 2, 1, "sand")
        c.rect(15, 5, 2, 10, "bone")
        c.px(20, 7, "red")
        c.px(21, 8, "red")
        if i:  # the page
            lift = {1: (22, 1), 2: (16, 0), 3: (10, 1)}[i]
            c.poly([(16, 5), (lift[0], lift[1]), (lift[0] + 1, lift[1] + 9), (16, 14)], "cream", "white")
        c.rect(12, 14, 1, 5, "red")  # ribbon
        fr.append(c.outline())
    save("book_stand", fr)


def base_window():
    """The sea outside, with something small going by."""
    fr = []
    for i in range(4):
        c = Cv(36, 28)
        c.blob(18, 14, 16.5, 13, "brass")
        glass = lambda x, y: ((x + 0.5 - 18) / 13.2) ** 2 + ((y + 0.5 - 14) / 9.8) ** 2 <= 1
        for y in range(28):
            for x in range(36):
                if glass(x, y):
                    c.px(x, y, "sea" if y < 7 else "teal" if y < 14 else "navy" if y < 20 else "deep")
                    if (x + y) % 9 < 2 and y < 15:
                        c.px(x, y, "sea")
        for x, h in ((9, 6), (12, 9), (24, 8), (27, 5)):  # kelp
            for k in range(h):
                X, Y = x + round(math.sin(k * 0.8 + i * math.pi / 2) * 0.8), 23 - k
                if glass(X, Y):
                    c.px(X, Y, "leaf" if k % 3 else "moss")
        fx, fy = 11 + i * 4, 11 + (i % 2)
        for x, y, col in ((0, 0, "orange"), (1, 0, "orange"), (2, 0, "gold"), (1, -1, "orange"), (1, 1, "rust"), (-1, -1, "rust"), (-1, 1, "rust")):
            if glass(fx + x, fy + y):
                c.px(fx + x, fy + y, col)
        for x, y in ((21, 18), (22, 13), (20, 8)):
            Y = y - i
            if glass(x, Y):
                c.px(x, Y, "mint")
        c.line(9, 9, 13, 5, "foam")
        for k in range(8):
            a = k / 8 * math.tau + 0.39
            c.px(18 + math.cos(a) * 14.8, 14 + math.sin(a) * 11.4, "rust")
        fr.append(c.outline())
    save("base_window", fr)


def stove():
    fr = []
    for i in range(3):
        c = Cv(24, 36)
        c.rect(11, 0, 4, 14, "iron")
        c.rect(11, 0, 1, 14, "steel")
        c.rect(10, 5, 6, 1, "steel")
        c.blob(12.5, 22, 9, 10, "iron")
        c.rect(5, 30, 3, 5, "iron")
        c.rect(17, 30, 3, 5, "iron")
        c.rect(8, 18, 9, 9, "ink")
        flames = ((3, 6, 4), (5, 4, 6), (4, 7, 3))[i]
        for n, h in enumerate(flames):
            c.rect(8 + n * 3, 27 - h, 3, h, "orange")
            c.rect(9 + n * 3, 28 - h, 1, h - 1, "gold" if h < 6 else "lemon")
        for x in (10, 14):
            c.rect(x, 18, 1, 9, "dusk")
        c.rect(6, 13, 13, 1, "silver")
        fr.append(c.outline())
    save("stove", fr)


def bunk():
    c = Cv(36, 44)
    c.rect(2, 3, 32, 39, "wood")
    c.rect(2, 3, 32, 1, "sand")
    c.rect(2, 38, 32, 5, "bark")
    c.rect(2, 38, 32, 1, "sand")
    c.rect(5, 6, 26, 32, "bone")
    c.rect(8, 7, 20, 8, "cream")  # pillow
    c.rect(8, 14, 20, 1, "sand")
    c.rect(5, 18, 26, 20, "red")
    c.rect(5, 18, 26, 3, "cream")
    c.rect(5, 21, 26, 1, "blood")
    for x in (11, 18, 25):
        c.rect(x, 22, 1, 16, "blood")
    c.rect(5, 28, 26, 2, "coral")
    for x in (2, 31):
        c.rect(x, 1, 3, 5, "wood")
        c.rect(x, 1, 3, 1, "sand")
    save("bunk", [c.outline()])


def dive_sign():
    """Over the hatch in the lobby: an anchor on its way down."""
    c = Cv(16, 16)
    c.ring(8, 3.5, 2.4, "silver", 1)
    c.rect(7, 5, 2, 8, "silver")
    c.rect(5, 6, 6, 1, "steel")
    for x, y in ((3, 9), (3, 10), (4, 11), (5, 12), (6, 13), (12, 9), (12, 10), (11, 11), (10, 12), (9, 13)):
        c.px(x, y, "silver")
    c.rect(7, 13, 2, 1, "white")
    c.px(2, 9, "gold")
    c.px(13, 9, "gold")
    extend("rewards", 16, 11, [c.outline()])


if __name__ == "__main__":
    for f in (base_tiles, locker, book_stand, base_window, stove, bunk, dive_sign):
        f()
