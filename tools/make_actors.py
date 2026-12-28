"""Draws every character sheet into assets/sprites. Frames sit side by side in one strip."""
import math
import os
from pix import Cv, strip, RAMP

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
SHEETS = {}


def save(name, frames):
    os.makedirs(OUT, exist_ok=True)
    im = strip(frames)
    im.save(os.path.join(OUT, name + ".png"))
    SHEETS[name] = (im, len(frames))


# --------------------------------------------------------------- the diver
def diver(back=False, bob=0.0, run=None, pose="idle", blink=False):
    """pose: idle, run, throw, land, limp."""
    c = Cv(26, 26)
    cx, ground = 13, 23
    lean = {"idle": 0.0, "run": 1.1, "throw": 2.6, "land": 0.0, "limp": 0.0}[pose]
    ph = run or 0.0

    def leg(hx, fx, lift, far=False):
        c.limb(hx, 16.6 + bob, (hx + fx) / 2 + 0.9, 18.8 + bob * 0.5 - lift * 0.5, 1.8, 1.7, "suit", -0.14 if far else 0)
        c.limb((hx + fx) / 2 + 0.9, 18.8 + bob * 0.5 - lift * 0.5, fx, ground - 2.6 - lift, 1.7, 1.5, "suit", -0.14 if far else 0)
        x, y = round(fx - 2), round(ground - 2 - lift)
        c.rect(x, y, 5 if pose == "run" else 4, 2, "iron")
        c.rect(x, y, 3, 1, "steel")

    if pose == "run":  # a stride: feet swing past each other, lifting on the way forward
        for far, p in ((True, ph + math.pi), (False, ph)):
            leg(cx + (-0.8 if far else 0.8), cx + math.cos(p) * 4.6, max(0.0, math.sin(p)) * 3.4, far)
    elif pose == "throw":
        leg(cx - 1.6, cx - 5.4, 0, True)
        leg(cx + 1.8, cx + 5.0, 0)
    elif pose == "land":
        leg(cx - 2.4, cx - 5.2, 0)
        leg(cx + 2.4, cx + 5.0, 0)
    else:
        leg(cx - 2.0, cx - 2.6, 0)
        leg(cx + 2.0, cx + 2.6, 0)

    by = 15.4 + bob
    glove = lambda x, y, r=1.7: c.blob(x, y, r, r - 0.1, "brass")
    sw = math.cos(ph) if pose == "run" else 0.0
    if pose == "run":  # far arm goes behind the body
        c.limb(cx - 1.5, by - 1.4, cx + 1.5 + sw * 5.4, by + 1.6 - abs(sw) * 1.2, 1.5, 1.4, "suit", -0.14)
        glove(cx + 2.2 + sw * 5.8, by + 1.8 - abs(sw) * 1.6)
    elif pose == "throw":
        c.limb(cx - 3, by - 1.4, cx - 7.4, by + 1.4, 1.6, 1.4, "suit", -0.1)
        glove(cx - 8.4, by + 1.8)
    c.blob(cx + lean * 0.5, by, 5.0, 4.4 if pose != "land" else 3.8, "suit", bias=0.05)
    for x in range(-4, 4):  # belt
        c.px(cx + x + lean * 0.4, by + 2, "bark")
    if not back:
        c.rect(cx - 1 + lean * 0.4, by + 2, 2, 1, "gold")
    if pose in ("idle",):
        for s in (-1, 1):
            c.limb(cx + s * 4.4, by - 1.4, cx + s * 6.0, by + 2.2, 1.6, 1.5, "suit")
            glove(cx + s * 6.0, by + 3.0)
    elif pose == "run":
        c.limb(cx + 0.5, by - 1.2, cx - 0.5 - sw * 5.0, by + 2.0 - abs(sw) * 1.2, 1.7, 1.5, "suit", 0.06)
        glove(cx - 0.8 - sw * 5.8, by + 2.4 - abs(sw) * 1.6)
    elif pose == "throw":  # the whole body goes after the anchor
        c.limb(cx + 3.6, by - 1.4, cx + 9.2, by - 2.6, 1.9, 1.6, "suit", 0.06)
        glove(cx + 10.4, by - 2.8, 2.0)
    elif pose == "land":  # both fists into the deck
        for s in (-1, 1):
            c.limb(cx + s * 4, by - 1.4, cx + s * 8.2, by + 1.6, 1.8, 1.6, "suit")
            glove(cx + s * 8.8, by + 3.4, 2.0)
    elif pose == "limp":
        for s in (-1, 1):
            c.limb(cx + s * 4.0, by - 1.0, cx + s * 7.0, by - 4.0, 1.6, 1.4, "suit")

    hx = cx + lean
    hy = 8.6 + bob + {"land": 1.0, "throw": 0.4}.get(pose, 0) + (math.sin(ph * 2 + 0.7) * 0.4 if pose == "run" else 0)
    # scarf and its loose end
    c.blob(hx, hy + 5.2, 5.2, 1.9, "red")
    fl = math.sin(ph * 2) * 1.0
    tail = {"idle": ((-3, 6), (-4.6, 9 + bob * 0.6)), "limp": ((-3, 6), (-4.6, 9)), "run": ((-3, 5.6), (-8.4, 5.4 + fl), (-10.4, 7.0 - fl)),
            "throw": ((-3, 5.6), (-8, 3.8), (-11, 5.4)), "land": ((-4, 4.6), (-7.4, 0.6), (-9.4, -2.4))}[pose]
    if back and pose in ("idle", "limp"):
        tail = ((2, 6), (4.4, 9.4 + bob * 0.6))
    for (x0, y0), (x1, y1) in zip(tail, tail[1:]):
        c.limb(hx + x0, hy + y0, hx + x1, hy + y1, 1.4, 1.0, "red", 0.1)
    # helmet
    c.blob(hx - 6.0, hy + 0.8, 1.5, 2.0, "brass", bias=-0.15)
    c.blob(hx + 6.0, hy + 0.8, 1.5, 2.0, "brass", bias=-0.25)
    c.blob(hx, hy, 6.4, 6.1, "brass")
    if back:
        c.rect(hx - 1, hy - 4, 2, 7, "rust")
        c.px(hx - 1, hy - 4, "gold")
        c.blob(hx, hy + 2.4, 2.0, 1.4, "iron")
    else:
        fx = hx + {"throw": 1.2, "run": 0.7}.get(pose, 0)  # face turned the way he is going
        c.blob(fx, hy + 0.8, 4.4, 4.1, ["rust", "orange", "gold"])
        c.blob(fx, hy + 0.9, 3.5, 3.2, ["ink", "ink", "deep", "teal"])
        if blink or pose == "limp":
            c.rect(fx - 2, hy + 1, 1, 1, "sea")
            c.rect(fx + 1, hy + 1, 1, 1, "sea")
        elif pose == "land":  # eyes screwed shut: > <
            for x, y in ((-3, -1), (-2, 0), (-3, 1), (2, -1), (1, 0), (2, 1)):
                c.px(fx + x, hy + 1 + y, "mint")
        elif pose == "throw":  # wide and fierce
            for dx in (-2, 1):
                c.rect(fx + dx, hy, 2, 2, "mint")
            c.px(fx - 2, hy, "teal")
            c.px(fx + 2, hy, "teal")
        else:
            for dx in (-2, 1):
                c.rect(fx + dx, hy, 1, 2, "mint")
        c.px(fx - 3, hy - 1, "sky")
        c.px(fx - 2, hy - 2, "sky")
    c.px(hx - 3, hy - 4, "white")
    c.px(hx - 4, hy - 3, "lemon")
    return c.outline()


def make_diver():
    tau = math.tau
    fr = []
    for back in (False, True):
        fr += [diver(back, bob=[0, 0.5, 1, 0.5][i], blink=(i == 3 and not back)) for i in range(4)]
        fr += [diver(back, bob=0.8 - abs(math.sin(i / 6 * tau)) * 2.0, run=i / 6 * tau, pose="run") for i in range(6)]
        fr += [diver(back, bob=0.6, pose="throw"), diver(back, bob=3.0, pose="land")]
    save("diver", fr)  # per facing: 0-3 idle, 4-9 run, 10 throw, 11 land/hurt
    # sinking: the diver keels over
    fall = []
    base = diver(pose="limp")
    for ang in (0, 28, 62, 90):
        big = Cv(60, 60).paste(base, 17, 17)
        cut = big.im.rotate(ang, resample=0)
        cut = cut.crop(cut.getbbox())
        c = Cv(26, 26)
        c.paste(cut, (26 - cut.width) // 2, 25 - cut.height)
        fall.append(c)
    save("diver_down", fall)


# --------------------------------------------------------------- the wreck
def deckhand(i, pose="walk"):
    c = Cv(26, 26)
    cx = 12
    ph = i / 4 * math.tau
    a = math.sin(ph)
    bob = -abs(math.sin(ph)) * 1.0
    lean = {"walk": 1.0, "wind": -1.6, "hit": 2.6}[pose]
    for side, s in ((-1, a), (1, -a)):
        lift = max(0, s) * 2
        c.limb(cx + side * 1.9, 17, cx + side * 2.6, 21 - lift, 1.6, 1.4, "wood")
        c.rect(cx + side * 2.6 - 1.5, 21 - lift, 4, 2, "teal")
    by = 14.8 + bob
    # far arm, behind the body
    if pose == "wind":
        c.limb(cx - 2, by - 2, cx - 6, by - 7, 1.6, 1.8, "rot", -0.1)
    elif pose == "walk":
        c.limb(cx + 1, by - 2.6, cx + 8.4, by - 3.4 + a, 1.5, 1.5, "rot", -0.14)
    c.blob(cx + lean * 0.3, by, 4.3, 4.6, ["sand", "bone", "cream", "white"])
    for dy in (-1, 1, 3):  # striped jersey
        for x in range(-6, 6):
            q = c.get(int(cx + x + lean * 0.3), int(by + dy))
            if q[3] and q[:3] != (0x1d, 0x55, 0x63):
                c.px(cx + x + lean * 0.3, by + dy, "blue")
    if pose == "walk":
        c.limb(cx + 1, by - 0.8, cx + 9, by - 0.6 - a, 1.5, 1.7, "rot", 0.06)
    elif pose == "wind":
        c.limb(cx + 2, by - 2, cx + 3, by - 9, 1.6, 2.0, "rot", 0.06)
    else:
        c.limb(cx, by - 2.6, cx + 11, by - 2.8, 1.6, 2.0, "rot", -0.08)
        c.limb(cx, by - 0.4, cx + 10.4, by + 1.6, 1.6, 2.0, "rot", 0.06)
    hx, hy = cx + lean, 7.8 + bob
    c.blob(hx, hy, 4.9, 4.6, "rot", bias=0.12)
    c.rect(hx - 2, hy - 0.5, 2, 3, "ink")
    c.rect(hx + 2, hy - 0.5, 2, 3, "ink")
    c.px(hx - 1, hy + 0.5, "lemon")
    c.px(hx + 3, hy + 0.5, "lemon")
    c.rect(hx - 1, hy + 3, 4, 1, "deep")
    # bandana with a knot
    c.blob(hx, hy - 1.4, 5.3, 3.9, "red", clip=lambda x, y: y < hy - 1)
    c.limb(hx - 5, hy - 1.4, hx - 7.2, hy + 1 + a, 1.2, 0.8, "red")
    c.px(hx + 1, hy - 4, "cream")
    c.px(hx - 2, hy - 3, "cream")
    return c.outline()


def make_deckhand():
    save("deckhand", [deckhand(i) for i in range(4)] + [deckhand(0, "wind"), deckhand(0, "hit")])


def puffer(i, r):
    c = Cv(30, 30)
    cx, cy = 15, 15
    wob = math.sin(i / 4 * math.tau)
    n = 12
    if r > 6:
        for k in range(n):
            ang = k / n * math.tau + 0.2
            c.line(cx + math.cos(ang) * r * 0.8, cy + math.sin(ang) * r * 0.8,
                   cx + math.cos(ang) * (r + 3), cy + math.sin(ang) * (r + 3), "cream")
    if r < 10:
        c.limb(cx - r * 0.7, cy, cx - r - 2.4, cy + wob * 2, 1.6, 2.6, "brass", -0.1)
    else:
        c.limb(cx - r * 0.8, cy, cx - r - 0.6, cy, 2.0, 2.4, "brass", -0.1)
    c.blob(cx, cy, r, r * 0.92, "gold")
    c.blob(cx + 0.5, cy + r * 0.45, r * 0.7, r * 0.42, ["bone", "cream", "cream"])
    for dx, dy in ((-0.5, -0.5), (0.05, -0.7), (-0.75, -0.05)):
        c.px(cx + dx * r, cy + dy * r, "rust")
        c.px(cx + dx * r + 1, cy + dy * r, "rust")
    e = r * 0.42
    c.blob(cx + e, cy - r * 0.18, 2.0, 2.2, ["cream", "white"])
    c.rect(cx + e, cy - r * 0.18 - 0.5, 1 if r < 8 else 2, 2, "ink")
    c.rect(cx + r * 0.72, cy + r * 0.28, 2, 1, "blood")
    c.limb(cx - 1, cy + r * 0.1, cx - 3, cy + r * 0.3 + wob, 1.3, 0.9, ["rust", "orange"])
    return c.outline()


def make_puffer():
    save("puffer", [puffer(i, 6) for i in range(4)] + [puffer(0, 8.5), puffer(0, 11)])


def crab(i, pose="walk"):
    c = Cv(34, 26)
    cx, cy = 17, 14
    a = math.sin(i / 4 * math.tau)
    bob = -abs(a) * 0.8 + (1.5 if pose == "wind" else 0)
    for side in (-1, 1):
        for k in range(3):
            s = math.sin(i / 4 * math.tau + k * 2.1) * 1.4
            x0, x1 = cx + side * (5 + k), cx + side * (9 + k * 1.2)
            c.limb(x0, cy + 3 + k, x1, cy + 3 + k * 1.6, 1.2, 1.0, "red", -0.15)
            c.limb(x1, cy + 3 + k * 1.6, x1 + side * 0.8, cy + 7.5 + k * 0.5 - max(0, s), 1.0, 0.7, "red", -0.25)
    up = -5 if pose == "hit" else (-1 if pose == "wind" else 0)
    for side in (-1, 1):
        px, py = cx + side * 11, cy + bob + up - (a * side)
        c.limb(cx + side * 7, cy + bob + 1, px, py + 1, 1.4, 1.5, "red")
        c.blob(px + side * 0.5, py - 1.6, 3.0, 3.4, "red", bias=0.05)
        c.line(px + side * 0.5, py - 5, px + side * 0.5, py - 2, "ink")
    c.blob(cx, cy + bob, 9.0, 6.2, "red")
    c.blob(cx, cy + bob + 3.2, 6.8, 2.6, ["sand", "bone", "cream"])
    for dx, dy in ((-4, -3), (3, -4), (-1, -2), (5, -1)):
        c.px(cx + dx, cy + bob + dy, "blood")
    for side in (-1, 1):
        c.line(cx + side * 2.5, cy + bob - 5, cx + side * 3, cy + bob - 8, "red")
        c.blob(cx + side * 3 + 0.5, cy + bob - 8.5, 1.8, 1.8, ["cream", "white"])
        c.px(cx + side * 3 + 0.6, cy + bob - 8.5, "ink")
    c.rect(cx - 2, cy + bob + 2, 4, 1, "ink")
    return c.outline()


def shield():
    """Ship's hatch the crab hides behind; drawn facing right, rotated in game."""
    c = Cv(12, 24)
    c.blob(3, 12, 6.2, 10.5, "wood", clip=lambda x, y: x >= 3)
    for y in (6, 11, 16):
        for x in range(3, 10):
            if c.get(x, y)[3]:
                c.px(x, y, "dusk")
    c.rect(3, 3, 2, 18, "steel")
    c.rect(3, 3, 1, 18, "silver")
    for y in (5, 12, 19):
        c.px(6, y, "gold")
    return c.outline()


def gunner(i, pose="walk"):
    c = Cv(28, 28)
    cx = 14
    a = math.sin(i / 4 * math.tau)
    bob = -abs(a) * 0.9 + (0.8 if pose == "wind" else 0)
    for side, s in ((-1, a), (1, -a)):
        lift = max(0, s) * 2
        c.limb(cx + side * 1.8, 19, cx + side * 2.4, 23 - lift, 1.6, 1.3, "bone")
        c.rect(cx + side * 2.4 - 1.5, 23 - lift, 3, 2, "bark")
    by = 16.6 + bob
    coat = ["plum", "violet", "lilac", "lilac", "pink"]
    c.blob(cx, by, 5.2, 5.0, coat)
    c.rect(cx - 1, by - 4, 2, 8, "cream")
    c.rect(cx - 5, by + 4, 10, 1, "gold")
    for y in (-2, 1):
        c.px(cx - 2, by + y, "gold")
        c.px(cx + 1, by + y, "gold")
    for s in (-1, 1):
        c.limb(cx + s * 4, by - 2, cx + s * 5.4, by + 1.6, 1.6, 1.5, coat)
        c.rect(cx + s * 5.4 - 1, by + 2, 3, 1, "gold")
        c.rect(cx + s * 5.4 - 1, by + 3, 2, 2, "bone")
    hx, hy = cx, 9.8 + bob
    c.blob(hx, hy + 0.4, 4.7, 4.6, "bone", bias=0.12)
    for ex in (-2, 2):  # empty sockets with a spark in them
        c.rect(hx + ex - 1, hy, 2, 3, "ink")
        c.px(hx + ex, hy + 1, "red")
    c.rect(hx - 2, hy + 4, 5, 1, "bark")
    c.px(hx - 1, hy + 4, "cream")
    c.px(hx + 1, hy + 4, "cream")
    # tricorne
    c.limb(hx + 4, hy - 6, hx + 8.4, hy - 7.4 + a * 0.5, 1.5, 1.0, "red", 0.1)
    c.limb(hx - 7, hy - 3.4, hx + 7, hy - 3.4, 1.5, 1.5, ["deep", "navy", "blue"])
    c.blob(hx, hy - 4.8, 5.2, 3.2, ["deep", "navy", "blue", "sky"])
    c.line(hx - 8, hy - 4, hx - 4, hy - 5.4, "gold")
    c.line(hx - 4, hy - 5.4, hx - 2, hy - 5.8, "gold")
    c.line(hx + 1, hy - 5.8, hx + 3, hy - 5.4, "gold")
    c.line(hx + 3, hy - 5.4, hx + 7, hy - 4, "gold")
    c.rect(hx - 1, hy - 5, 2, 2, "cream")
    return c.outline()


def gun():
    c = Cv(20, 9)
    c.limb(2, 5.5, 6, 4.5, 1.6, 1.2, "wood")
    c.limb(6, 4, 14, 4, 1.2, 1.3, "iron", 0.15)
    c.limb(14, 4, 17, 4, 1.4, 2.8, "brass")
    c.px(8, 5, "gold")
    return c.outline()


# --------------------------------------------------------------- the reef
def jelly(i, pose="walk"):
    c = Cv(30, 34)
    cx = 15
    a = math.sin(i / 4 * math.tau)
    rx, ry = 8.4 + a * 0.9, 7.6 - a * 0.9
    if pose == "wind":
        rx, ry = 7.0, 9.0
    if pose == "hit":
        rx, ry = 10.5, 6.6
    cy = 11
    for k in range(5):
        x = cx - 6 + k * 3
        px, py = x, cy + 3
        for s in range(1, 8):
            nx = x + math.sin(s * 0.9 + i / 4 * math.tau + k) * (0.6 + s * 0.22)
            ny = cy + 3 + s * (1.9 if k % 2 else 2.2)
            c.line(px, py, nx, ny, ["lilac", "pink", "violet"][(k + s) % 3])
            px, py = nx, ny
    c.blob(cx, cy, rx, ry, "jelly", clip=lambda x, y: y < cy + 4)
    c.blob(cx, cy - 0.5, rx * 0.5, ry * 0.42, ["violet", "coral", "gold"] if pose != "hit" else ["gold", "lemon", "white"])
    for x in range(int(cx - rx) + 1, int(cx + rx)):
        if x % 3 == 0:
            c.px(x, cy + 4, "cream")
    c.rect(cx - 4, cy + 1, 1, 2, "ink")
    c.rect(cx + 3, cy + 1, 1, 2, "ink")
    c.px(cx - 4, cy - 5, "white")
    c.px(cx - 5, cy - 4, "white")
    return c.outline("dusk")


def eel_parts():
    out = []
    for mouth in (0, 1):  # head closed, open
        c = Cv(22, 18)
        # crest
        c.poly([(1, 7), (4, 1.4), (6, 4), (9, 1), (10, 5)], "sea", "foam")
        c.blob(7, 9, 6, 5.4, "leaf")
        if mouth:
            c.poly([(8, 7), (18, 5), (18, 13), (8, 11)], "blood")
            c.limb(8, 6.6, 18.4, 3.8, 3.0, 1.4, "leaf")
            c.limb(8, 11.8, 17.4, 14.6, 2.6, 1.2, "leaf", -0.1)
            for x, y0, y1 in ((11, 8, 11), (14, 7, 12), (17, 6, 12)):
                c.rect(x, y0, 1, 2, "white")
                c.rect(x, y1, 1, 2, "white")
        else:
            c.limb(8, 9, 18.4, 9.8, 4.4, 2.0, "leaf")
            c.line(11, 11, 19, 11, "moss")
            c.px(13, 12, "white")
            c.px(16, 12, "white")
        c.rect(9, 5, 3, 3, "ink")
        c.rect(10, 6, 2, 1, "gold")
        c.px(9, 4, "moss")
        c.px(10, 4, "moss")
        c.outline()
        out.append(c)
    save("eel_head", out)
    segs = []
    for r in (5.2, 4.7, 4.0, 3.0):
        c = Cv(14, 14)
        c.blob(7, 7.4, r, r, "leaf")
        c.rect(6, 7 - r, 2, 3, "sea")
        c.rect(6, 7 - r, 1, 2, "foam")
        c.outline()
        segs.append(c)
    save("eel_seg", segs)


def urchin(i, pose="walk"):
    c = Cv(34, 34)
    cx, cy = 17, 17
    r = 7.5 + (1.2 if pose == "hit" else 0) + (-0.9 if pose == "wind" else 0)
    L = {"walk": 4.6 + math.sin(i / 4 * math.tau) * 0.8, "wind": 2.4, "hit": 7.2}[pose]
    for k in range(16):
        ang = k / 16 * math.tau
        x0, y0 = cx + math.cos(ang) * r * 0.8, cy + math.sin(ang) * r * 0.8
        x1, y1 = cx + math.cos(ang) * (r + L), cy + math.sin(ang) * (r + L)
        c.line(x0, y0, x1, y1, "violet" if k % 2 else "plum")
        c.px(x1, y1, "pink")
    c.blob(cx, cy, r, r * 0.95, "violet")
    c.blob(cx, cy + 0.5, 4.0, 3.6, ["cream", "white", "white"])
    c.blob(cx, cy + 0.8, 2.0, 2.2, ["red", "coral"])
    c.rect(cx - 0.5, cy, 1, 2, "ink")
    if pose == "wind":
        c.rect(cx - 4, cy - 3, 8, 2, "plum")
    return c.outline("dusk")


# --------------------------------------------------------------- the trench
def lurker(i, pose="walk"):
    c = Cv(42, 34)
    cx, cy = 22, 19
    a = math.sin(i / 4 * math.tau)
    c.limb(cx - 9, cy, cx - 16, cy + a * 2.5, 2.2, 0.8, "suit", -0.15)
    c.poly([(cx - 14, cy + a * 2), (cx - 20, cy - 6 + a * 3), (cx - 18, cy + a * 2), (cx - 20, cy + 7 + a * 3)], "navy", "blue")
    c.poly([(cx - 6, cy - 7), (cx - 2, cy - 12), (cx + 4, cy - 8)], "navy", "blue")
    c.blob(cx, cy, 11.5, 9.0, "suit", bias=-0.06)
    gap = {"walk": 3.0, "wind": 1.2, "hit": 6.5}[pose]
    c.poly([(cx + 1, cy + 1), (cx + 12, cy - gap), (cx + 13, cy + gap + 2), (cx + 2, cy + 4)], "blood")
    for k in range(4):
        x = cx + 4 + k * 2.4
        c.rect(x, cy + 1 - (k + 1) * gap / 4.4, 1, 2, "white")
        c.rect(x, cy + 2 + (k + 1) * gap / 5.5, 1, 2, "white")
    c.blob(cx + 3, cy - 4, 2.3, 2.3, ["cream", "white"])
    c.rect(cx + 3, cy - 5, 2, 2, "red")
    # lure
    lx, ly = cx + 12, cy - 13 + a
    c.line(cx + 1, cy - 9, cx + 5, cy - 14 + a, "steel")
    c.line(cx + 5, cy - 14 + a, lx, ly, "steel")
    c.outline()
    c.blob(lx + 1, ly + 1, 2.6, 2.6, ["orange", "gold", "lemon", "white"])
    return c


def siren(i, pose="walk"):
    c = Cv(30, 34)
    cx = 15
    a = math.sin(i / 4 * math.tau)
    # tail
    px, py = cx, 17
    for s in range(1, 10):
        nx, ny = cx + math.sin(s * 0.55 + i / 4 * math.tau) * s * 0.45, 17 + s * 1.35
        c.limb(px, py, nx, ny, 3.8 - s * 0.3, 3.6 - s * 0.3, "rot", -0.05)
        px, py = nx, ny
    c.poly([(px, py - 1), (px - 5, py + 3), (px, py + 1.5), (px + 5, py + 3)], "sea", "foam")
    # hair behind
    for k in range(5):
        c.limb(cx - 4 + k * 2, 7, cx - 8 + k * 4 + a, 17 + (k % 2) * 2, 2.4, 1.0, "coral", -0.1)
    c.blob(cx, 15, 3.6, 4.4, ["steel", "silver", "cream", "white"])
    c.blob(cx, 14, 3.6, 1.8, "coral")
    if pose == "walk":
        c.limb(cx - 3, 13, cx - 6, 17 + a, 1.2, 1.0, "pearl")
        c.limb(cx + 3, 13, cx + 6, 17 - a, 1.2, 1.0, "pearl")
    else:
        c.limb(cx - 3, 13, cx - 8, 8, 1.2, 1.1, "pearl")
        c.limb(cx + 3, 13, cx + 8, 8, 1.2, 1.1, "pearl")
    c.blob(cx, 7.6, 4.4, 4.6, "pearl")
    c.blob(cx, 5.2, 5.4, 3.6, "coral", clip=lambda x, y: y < 6 or abs(x + 0.5 - cx) > 4)
    c.rect(cx - 3, 7, 2, 2, "teal")
    c.rect(cx + 1, 7, 2, 2, "teal")
    c.px(cx - 3, 7, "foam")
    c.px(cx + 1, 7, "foam")
    if pose == "hit":
        c.rect(cx - 1, 10, 2, 2, "blood")
    else:
        c.rect(cx - 1, 10, 2, 1, "blood")
    c.px(cx + 4, 3, "gold")
    c.px(cx + 5, 4, "gold")
    return c.outline()


# --------------------------------------------------------------- bosses
def bosun(i, pose="walk"):
    c = Cv(76, 72)
    cx, ground = 37, 67
    a = math.sin(i / 4 * math.tau)
    bob = 1 - abs(a) * 1.4
    lean = 0
    if pose == "wind":
        bob, lean = 1, -3
    elif pose == "slam":
        bob, lean = 5, 3
    elif pose == "stun":
        bob, lean = 4, 0
    for side, s in ((-1, a), (1, -a)):
        lift = max(0, s) * 4
        c.limb(cx + side * 7, 51 + bob * 0.4, cx + side * 9, ground - 6 - lift, 6, 5, "wood")
        c.blob(cx + side * 9 + 1, ground - 3.5 - lift, 7, 3.8, "dark", bias=0.2)
    by = 41 + bob
    fist = lambda x, y: c.blob(x, y, 5.6, 5.4, "rot", bias=0.05)
    # far arm
    if pose == "wind":
        c.limb(cx - 14, by - 8, cx - 24, by - 20, 5.4, 5, "suit", -0.08)
        fist(cx - 25, by - 24)
    elif pose == "slam":
        c.limb(cx - 14, by - 6, cx - 21, by + 10, 5.4, 5, "suit", -0.08)
        fist(cx - 21, by + 14)
    else:
        c.limb(cx - 15, by - 7, cx - 23, by + 5 + a * 2, 5.4, 5, "suit", -0.08)
        fist(cx - 24, by + 9 + a * 2)
    # coat, open over a shirt
    c.blob(cx + lean * 0.4, by, 18.5, 17.5, "suit")
    c.poly([(cx - 6 + lean, by - 14), (cx + 7 + lean, by - 14), (cx + 9, by + 14), (cx - 8, by + 14)], "bone", "cream")
    for y in range(4):
        c.rect(cx - 9 + y * 0.2, by - 7 + y * 4, 2, 2, "gold")
        c.rect(cx + 8, by - 7 + y * 4, 2, 2, "gold")
    c.rect(cx - 17, by + 9, 35, 4, "bark")
    c.rect(cx - 17, by + 9, 35, 1, "wood")
    c.rect(cx - 3, by + 8, 7, 6, "gold")
    c.rect(cx - 1, by + 10, 3, 2, "bark")
    # epaulettes
    for side in (-1, 1):
        for k in range(4):
            c.rect(cx + side * 15 + lean - 5 + k * 3, by - 9, 2, 4, "orange")
        c.blob(cx + side * 15 + lean, by - 11, 6.6, 3.8, "gold")
    # near arm + hook
    if pose == "wind":
        ax, ay = cx + 24, by - 17
    elif pose == "slam":
        ax, ay = cx + 22, by + 8
    else:
        ax, ay = cx + 23, by + 5 - a * 2
    c.limb(cx + 15 + lean, by - 7, ax, ay, 5.4, 4.6, "suit")
    up = -1 if pose == "wind" else 1
    c.blob(ax, ay + up * 2, 4.6, 3.4, "brass")
    hook = [(0, 5), (0.4, 8), (3, 10.6), (6.4, 10.4), (8.2, 7.6), (7.6, 4.6)]
    for (x0, y0), (x1, y1) in zip(hook, hook[1:]):
        c.limb(ax + x0, ay + up * y0, ax + x1, ay + up * y1, 1.7, 1.5, "iron", 0.08)
    # head
    hx, hy = cx + lean * 1.4, 22 + bob
    order = [0, 5, 1, 4, 2, 3]
    for k in order:  # beard of tentacles
        x = hx - 8.5 + k * 3.4
        px, py = x, hy + 5
        for s in range(1, 7):
            nx = x + math.sin(s * 0.8 + k * 1.3 + i / 4 * math.tau) * s * 0.3 + (k - 2.5) * s * 0.22
            ny = hy + 5 + s * (2.0 if k in (0, 5) else 2.5)
            c.limb(px, py, nx, ny, 3.0 - s * 0.3, 2.8 - s * 0.3, "rot", 0.02 if k % 2 else -0.14)
            px, py = nx, ny
    c.blob(hx, hy, 11.5, 9.6, "rot", bias=0.06)
    for side in (-1, 1):
        ex = hx + side * 4.8
        c.blob(ex, hy + 0.4, 3.4, 3.0, ["ink", "ink"])
        if pose == "stun":
            c.line(ex - 2, hy - 1, ex + 1, hy + 2, "cream")
            c.line(ex + 1, hy - 1, ex - 2, hy + 2, "cream")
        else:
            c.rect(ex - 1, hy, 2, 2, "lemon" if pose == "walk" else "red")
        for t in range(6):  # heavy brow
            c.rect(ex + side * (t - 3), hy - 2.4 - t * 0.35, 1, 2, "teal")
    c.blob(hx, hy + 3.6, 2.8, 2.4, "rot", bias=0.16)
    # hat
    c.limb(hx - 17, hy - 7, hx + 17, hy - 7, 2.6, 2.6, ["ink", "deep", "navy"])
    c.poly([(hx - 17, hy - 8), (hx - 10, hy - 16), (hx, hy - 19), (hx + 10, hy - 16), (hx + 17, hy - 8)], "deep", "navy")
    c.line(hx - 17, hy - 8, hx - 10, hy - 16, "gold")
    c.line(hx - 10, hy - 16, hx, hy - 19, "gold")
    c.line(hx, hy - 19, hx + 10, hy - 16, "gold")
    c.line(hx + 10, hy - 16, hx + 17, hy - 8, "gold")
    c.blob(hx, hy - 12, 3.6, 3.4, "bone", bias=0.15)
    c.rect(hx - 2, hy - 12, 1, 2, "ink")
    c.rect(hx + 1, hy - 12, 1, 2, "ink")
    c.rect(hx - 1, hy - 9, 3, 1, "sand")
    return c.outline()


def clam(open_):
    """open_ 0..1. The hinge is at the back, the mouth faces down the screen."""
    c = Cv(96, 84)
    cx, cy = 48, 54
    lift = open_ * 24

    def shell(y0, ry, ramp, up):
        """Half of a scallop. Ribs fan out from the hinge, growth bands run across them."""
        r = RAMP[ramp]
        fx, fy = cx, y0 - ry - 10 if up else y0 + ry + 26
        for x in range(cx - 40, cx + 40):
            u = (x + 0.5 - cx) / 40
            h = math.sqrt(max(0, 1 - u * u)) * ry + 1.6 * math.cos(u * 22) * (1 - abs(u))
            for k in range(int(h) + 1):
                y = y0 - k if up else y0 + k
                ang = math.atan2(x + 0.5 - fx, abs(y - fy))
                rib = math.cos(ang * (17 if up else 30))
                v = k / max(1, h)
                val = (0.52 + 0.3 * v if up else 0.50 - 0.34 * v) - u * 0.16
                val += 0.13 if rib > 0.25 else (-0.2 if rib < -0.72 else 0)
                band = math.hypot(x + 0.5 - fx, y - fy)
                if up and int(band) % 9 == 0:
                    val -= 0.13
                c.px(x, y, r[max(0, min(len(r) - 1, int(val * len(r))))])

    if open_ > 0:
        c.blob(cx, cy - lift * 0.4, 37, 9 + lift * 0.55, ["blood", "blood", "red", "coral"])
        c.blob(cx, cy + 1, 30, 9, "coral", bias=0.05)
        if open_ > 0.6:
            for k in range(8):
                x = cx - 28 + k * 8
                c.poly([(x, cy - lift + 4), (x + 5, cy - lift + 4), (x + 2.5, cy - lift + 10)], "cream")
    shell(cy - lift, 24, "coral", True)
    if open_ > 0:
        pr = 4 + open_ * 7
        c.blob(cx, cy - 1 - open_ * 5, pr, pr, "pearl")
        c.blob(cx, cy - 1 - open_ * 5 + 1, pr * 0.42, pr * 0.52, ["plum", "violet", "lilac"])
        c.rect(cx - 1, cy - 2 - open_ * 5, 2, 4, "ink")
        c.px(cx - pr * 0.4, cy - 2 - open_ * 5 - pr * 0.4, "white")
    shell(cy + 3, 17, "coral", False)
    for x in range(-39, 39):  # wavy lip
        y = cy + 3 + round(1.4 * math.cos(x * 0.55))
        c.rect(cx + x, y, 1, 3, "cream")
        c.px(cx + x, y + 2, "bone")
        if open_ == 0:
            c.px(cx + x, y - 1, "blood")
    c.outline()
    return c


def undertow(i, pose="walk"):
    """Breathes over the four walk frames: swells, holds, sinks, and the frill rolls outward."""
    c = Cv(116, 92)
    ph = i / 4 * math.tau
    a, b = math.sin(ph), math.cos(ph)
    cx, cy = 58, 41
    sx, sy = 38 + a * 2.4, 33 - a * 2.2
    top = cy - 3 - a * 1.0
    skin = ["deep", "plum", "violet", "violet", "lilac"]
    for k in (0, 5, 1, 4, 2, 3):  # frill of arms under the head
        side = -1 if k < 3 else 1
        j = k if k < 3 else 5 - k
        reach, drop = (46, 33, 15)[j], (15, 25, 30)[j]
        lag = ph - j * 0.9 + (0.5 if side > 0 else 0)
        pts = []
        for s in range(6):
            t = s / 5
            sway = math.sin(lag - t * 2.6) * 5.0 * t
            curl = math.sin(t * 2.4) if j == 0 else t
            pts.append((cx + side * (12 + (reach - 8) * (curl if j == 0 else t ** 0.8)) + sway,
                        cy + 17 + drop * t ** (1.6 if j == 0 else 1.0) + math.cos(lag - t * 2) * 1.6 * t))
        paint = lambda u, v, x, y, sd=side: "pink" if 0.35 < -v * sd < 0.8 and int(u * 15) % 2 and u > 0.25 else None
        arm = Cv(116, 92)
        arm.tube(pts, lambda u: 8.0 - u * 5.4, skin, bias=-0.06, paint=paint)
        c.paste(arm.outline(), 0, 0)
    head = Cv(116, 92)
    head.blob(cx, top, sx, sy, skin, bias=-0.08)
    for dx, dy, r in ((-22, -18, 4), (-14, -27, 3), (18, -24, 4.4), (27, -11, 3), (-30, -3, 2.6), (6, -30, 2.4), (-26, 14, 3), (28, 12, 3.4)):
        x, y = cx + dx * sx / 38, top + dy * sy / 34
        head.blob(x, y, r, r * 0.8, ["plum", "lilac", "pink"])
    for k in range(3):  # folds that open as it breathes in
        yy = top - sy + 7 + k * 4 + a
        for x in range(-9 + k * 2, 10 - k * 2):
            head.px(cx + 2 + x, yy + x * x * 0.03, "plum")
    ey = cy + 3 + a * 0.6
    lid = {"walk": 0.0, "wind": 0.45, "hit": 0.0, "shut": 1.0}[pose]
    head.blob(cx, ey, 23, 17, ["dusk", "plum"])
    head.blob(cx, ey, 21, 15.5, ["ink", "ink"])
    if lid < 1:
        hurt = pose == "hit"
        head.blob(cx, ey, 19, 13.5 * (1 - lid * 0.7), ["red", "coral", "pink", "cream"] if hurt else ["orange", "gold", "lemon", "cream"])
        head.blob(cx, ey, 10, 11.5 * (1 - lid * 0.7), ["blood", "red", "red"] if hurt else ["rust", "orange", "gold"])
        head.blob(cx + b * 0.8, ey, 5.5 if hurt else 3.4 + a * 0.7, 11 * (1 - lid * 0.7), ["ink", "ink"])
        head.blob(cx - 7, ey - 5 * (1 - lid * 0.5), 2.6, 2.2 * (1 - lid * 0.4), ["white", "white"])
    else:
        head.blob(cx, ey, 20, 14, "violet")
        head.limb(cx - 17, ey + 3, cx, ey + 7, 1.0, 1.4, ["ink", "ink"])
        head.limb(cx, ey + 7, cx + 17, ey + 3, 1.4, 1.0, ["ink", "ink"])
    return c.paste(head.outline(), 0, 0)


def tentacle_parts():
    segs = []
    for r in (9, 8, 7, 6, 5, 4, 3):
        c = Cv(22, 22)
        c.blob(11, 11, r, r, "violet", bias=0.04)
        if r > 3:
            c.blob(11, 11 + r * 0.45, r * 0.42, r * 0.36, ["pink", "cream"])
        c.outline()
        segs.append(c)
    save("tentacle", segs)


# --------------------------------------------------------------- the shopkeeper
def merchant(i):
    c = Cv(44, 42)
    cx = 22
    a = math.sin(i / 4 * math.tau)
    for k in range(6):
        ang = math.pi * (0.05 + k / 5 * 0.9)
        px, py = cx, 28
        for s in range(1, 7):
            nx = cx + math.cos(ang) * s * 3.2
            ny = 28 + math.sin(ang) * s * 1.3 + s * 0.6 + math.sin(s + i / 4 * math.tau + k) * 0.8
            c.limb(px, py, nx, ny, 3.6 - s * 0.38, 3.3 - s * 0.38, "coral", -0.04)
            px, py = nx, ny
    c.blob(cx, 21 + a * 0.6, 10.5, 10.5, "coral")
    for dx in (-4, 4):
        c.blob(cx + dx, 22 + a * 0.6, 3.0, 3.2, ["cream", "white"])
        c.rect(cx + dx - 1, 22 + a * 0.6, 2, 2, "ink")
    c.ring(cx + 4.5, 22.5 + round(a * 0.6), 4.6, "gold", 1.2)
    c.line(cx + 9, 23, cx + 11, 30, "gold")
    c.rect(cx - 3, 28 + a * 0.6, 6, 1, "blood")
    c.limb(cx - 8, 11 + a * 0.6, cx + 8, 11 + a * 0.6, 1.5, 1.5, ["ink", "deep", "navy"])
    c.rect(cx - 5, 2 + a * 0.6, 11, 9, "deep")
    c.rect(cx - 5, 2 + a * 0.6, 2, 9, "navy")
    c.rect(cx - 5, 8 + a * 0.6, 11, 2, "red")
    return c.outline()


def six(name, fn):
    save(name, [fn(i) for i in range(4)] + [fn(0, "wind"), fn(0, "hit")])


def main():
    make_diver()
    make_deckhand()
    make_puffer()
    six("crab", crab)
    save("shield", [shield()])
    six("gunner", gunner)
    save("gun", [gun()])
    six("jelly", jelly)
    eel_parts()
    six("urchin", urchin)
    six("lurker", lurker)
    six("siren", siren)
    save("bosun", [bosun(i) for i in range(4)] + [bosun(0, "wind"), bosun(0, "slam"), bosun(0, "stun")])
    save("clam", [clam(o) for o in (0, 0.25, 0.6, 1.0)])
    save("undertow", [undertow(i) for i in range(4)] + [undertow(0, "wind"), undertow(0, "hit"), undertow(0, "shut")])
    tentacle_parts()
    save("merchant", [merchant(i) for i in range(4)])


if __name__ == "__main__":
    main()
