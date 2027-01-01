"""The merman of Atlantis: round and friendly, the change, and what he turns into. Also his anchor, his sandwich, his card
and his weakness. Runs last: it adds frames to sheets the others write."""
import math
import os
from PIL import Image
from pix import Cv, RGB
from make_world import OUT, TAU, save
from make_extra import dither
from make_sleeper import extend

TONES = {
    "ms0": "57291f", "ms1": "8a4a34", "ms2": "bb7550", "ms3": "dd9c6e", "ms4": "f2c092", "ms5": "fcdcb4",
    "mq1": "9a3d30", "mq2": "cf5f48", "mq3": "ec8560", "mq4": "f9a880", "mq5": "fdcba4",
    "mh0": "0b0910", "mh1": "1c151c", "mh2": "33272b", "mh3": "57443f",
    "mt0": "0a2a36", "mt1": "115060", "mt2": "1b8285", "mt3": "45bd9e", "mt4": "a3ecc6",
    "mw0": "43171a", "mw1": "8c2f2c", "mw2": "bf4a3a", "mw3": "dd6d4e", "mw4": "ef9a70",
    "mg0": "4a2314", "mg1": "8e4f1e", "mg2": "c9852a", "mg3": "f0b842", "mg4": "fbe08a", "mg5": "fffbe0",
    "mm0": "5a1420", "mm1": "e8e4dc",
}
for _k, _v in TONES.items():
    RGB[_k] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
SKIN = ["ms1", "ms2", "ms3", "ms4", "ms4", "ms5"]
WARM = ["mq1", "ms2", "mq3", "ms3", "ms4", "ms5"]  # out of breath
HOT = ["mq1", "mq2", "mq3", "mq4", "mq4", "mq5"]  # and at the end of it
SKINS = [SKIN, WARM, HOT]
HAIR = ["mh0", "mh1", "mh1", "mh2", "mh3"]
TAIL = ["mt0", "mt1", "mt2", "mt2", "mt3", "mt4"]
SHIRT = ["mw1", "mw1", "mw2", "mw2", "mw3", "mw4"]
GOLD = ["mg0", "mg1", "mg2", "mg3", "mg3", "mg4", "mg5"]
INK = "mh0"


class Fig:
    """A figure in its own coordinates: 0, 0 is the ground under him and up is negative. It can be drawn turned."""

    def __init__(self, w, h, x, y, turn=0.0):
        self.c = Cv(w, h)
        self.w, self.h, self.x, self.y, self.turn = w, h, x, y, turn
        self.g = Cv(w, h)

    def at(self, u, v):
        ca, sa = math.cos(self.turn), math.sin(self.turn)
        return self.x + u * ca - v * sa, self.y + u * sa + v * ca

    def blob(self, u, v, rx, ry, ramp, rot=0.0, bias=0.0, clip=None):
        self.g.blob(*self.at(u, v), rx, ry, ramp, rot + self.turn, bias, clip)

    def limb(self, u0, v0, u1, v1, r0, r1, ramp, bias=0.0):
        self.g.limb(*self.at(u0, v0), *self.at(u1, v1), r0, r1, ramp, bias)

    def tube(self, pts, radius, ramp, bias=0.0, paint=None):
        self.g.tube([self.at(*p) for p in pts], radius, ramp, bias, paint)

    def poly(self, pts, c, edge=None):
        self.g.poly([self.at(*p) for p in pts], c, edge)

    def line(self, u0, v0, u1, v1, c):
        self.g.line(*self.at(u0, v0), *self.at(u1, v1), c)

    def px(self, u, v, c):
        self.g.px(*self.at(u, v), c)

    def done(self, edge=INK):
        """Outlines what was drawn since the last time and puts it on top."""
        self.c.paste(self.g.outline(edge) if edge else self.g, 0, 0)
        self.g = Cv(self.w, self.h)

    def stamp(self, src, u, v, turn=0.0):
        """Another canvas with its middle at u, v, turned with the figure."""
        cx, cy = self.at(u, v)
        t = self.turn + turn
        if abs(t) < 0.01:
            self.c.paste(src, round(cx - src.w / 2), round(cy - src.h / 2))
            return
        ca, sa = math.cos(t), math.sin(t)
        r = int(math.hypot(src.w, src.h) / 2) + 1
        for y in range(int(cy) - r, int(cy) + r + 1):
            for x in range(int(cx) - r, int(cx) + r + 1):
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                p = src.get(int(math.floor(dx * ca + dy * sa + src.w / 2)), int(math.floor(-dx * sa + dy * ca + src.h / 2)))
                if p[3] and 0 <= x < self.w and 0 <= y < self.h:
                    self.c.p[x, y] = p


# ------------------------------------------------------------------ the face
def eye(c, x, y, mood, s):
    """x, y is the middle of the eye, s the side it is on."""
    if mood in ("munch", "pant", "bliss"):  # shut, and curved: up when content, down when worn out
        up = mood != "pant"
        c.rect(x - 1, y - (1 if up else 0), 3, 1, INK)
        c.px(x - 2, y + (0 if up else -1), INK)
        c.px(x + 2, y + (0 if up else -1), INK)
        return
    if mood == "dazed":
        for d in (-1, 0, 1):
            c.px(x + d, y + d, INK)
            c.px(x + d, y - d, INK)
        return
    tall = 2 if mood in ("serious", "effort") else 4 if mood in ("ooh", "sad") else 3
    top = y - 1 if tall < 4 else y - 2
    c.rect(x - 2, top, 5, tall, "mm1")
    c.rect(x - 2, top - 1, 5, 1, INK)
    c.rect(x - 1 + (s < 0), top, 2, tall, "mh1")
    c.px(x - 1 + (s < 0), top + tall - 1, "wood")
    c.px(x + (s < 0), top, "white" if mood != "effort" else "mh1")
    c.px(x + 2 * s, top + tall - 1, "ms2")


def brow(c, x, y, mood, s):
    """Thick and dark. s is the side, so they mirror."""
    slope = {"grin": 0.12, "serious": -0.30, "effort": -0.55, "sad": 0.55, "ooh": 0.05, "munch": 0.15, "pant": 0.45, "dazed": 0.4, "bliss": 0.15}[mood]
    lift = {"grin": -1, "ooh": -3, "munch": -1, "bliss": -1, "sad": -1, "pant": -1}.get(mood, 0)
    for k in range(-3, 4):
        yy = y + lift + k * s * slope + (0.5 if abs(k) == 3 else 0)
        c.px(x + k, yy, INK)
        c.px(x + k, yy + 1, "mh1" if abs(k) < 3 else INK)


def mouth(c, x, y, mood, wide=0):
    if mood == "grin":  # one easy row of teeth
        c.art(x - 6, y - 2, ["d..........d", "dddddddddddd", ".wwwwwwwwww.", ".mwwwwwwwwm.", "..dmmmmmmd..", "....llll...."] if not wide else
              ["d........d", "dddddddddd", ".wwwwwwww.", "..mwwwwm..", "...dddd..."], {"d": "mm0", "w": "white", "m": "mq1", "l": "ms2"})
    elif mood == "serious":
        c.rect(x - 3, y, 7, 1, "mm0")
        c.rect(x - 1, y + 2, 3, 1, "ms2")
    elif mood == "effort":
        c.art(x - 4, y - 1, ["ddddddddd", "dwwdwwdwd", "dwwdwwdwd", "ddddddddd"], {"d": "mm0", "w": "white"})
    elif mood in ("sad", "dazed"):
        c.art(x - 3, y, [".ddddd.", "d.....d"], {"d": "mm0"})
    elif mood == "ooh":
        c.art(x - 2, y - 1, [".ddd.", "dmmmd", "dmmmd", ".ddd."], {"d": "mm0", "m": "mq1"})
    elif mood == "pant":
        c.art(x - 4, y - 2, [".ddddddd.", "dwwwwwwwd", "dmmmmmmmd", "dmcccccmd", ".dcccccd.", "..ddddd.."], {"d": "mm0", "w": "white", "m": "mm0", "c": "coral"})
    elif mood == "munch":
        c.art(x - 3, y, ["d.dd.d.", ".d..d.d"], {"d": "mm0"})
        c.px(x + 5, y + 2, "gold")
    elif mood == "bliss":
        c.art(x - 4, y - 1, ["d.......d", ".d.....d.", "..ddddd.."], {"d": "mm0"})


def messy_hair(c, cx, cy, rx, ry, seed=0):
    """Short and dark, and no comb has been near it: a cap, then tufts that all want to go somewhere else."""
    c.blob(cx, cy, rx, ry, HAIR, bias=0.04, clip=lambda x, y: y < cy + 1)
    tufts = [(-1.0, -0.10, -2.6), (-0.86, -0.52, -2.35), (-0.60, -0.82, -2.0), (-0.28, -1.0, -1.75), (0.05, -1.04, -1.2), (0.36, -0.98, -1.0),
             (0.64, -0.78, -0.85), (0.90, -0.46, -0.5), (1.02, -0.06, -0.25)]
    for i, (u, v, a) in enumerate(tufts):
        x, y = cx + u * rx * 0.86, cy + v * ry * 0.86
        l = 3.2 + (i * 7 + seed) % 3 * 0.7
        c.limb(x, y, x + math.cos(a) * l, y + math.sin(a) * l, 2.7, 0.7, HAIR, bias=0.06)
    for k in range(-3, 4):  # a little shine where the light catches it
        c.px(cx - rx * 0.30 + k, cy - ry * 0.62 + abs(k) * 0.3, "mh3")


def head(mood="grin", hot=0, strong=False, look=0):
    """36x38, the middle of the face at 18, 20."""
    skin = SKINS[hot]
    c = Cv(36, 38)
    rx, ry = (11.6, 12.4) if strong else (13.6, 12.8)
    x, y = 18, 20
    for s in (-1, 1):  # ears
        c.blob(x + s * (rx + 0.2), y + 1, 2.6, 3.4, skin, bias=-0.06)
    c.outline(INK)
    f = Cv(36, 38)
    f.blob(x, y, rx, ry, skin, bias=0.10)
    if strong:
        f.blob(x, y + 6.4, 8.4, 6.6, skin, bias=0.08)
    else:
        for s in (-1, 1):  # full cheeks
            f.blob(x + s * 5.6, y + 4.6, 8.0, 7.4, skin, bias=0.10)
    if mood == "munch":
        f.blob(x + 8.0, y + 5.0, 6.2, 5.4, skin, bias=0.14)
    c.paste(f.outline(INK), 0, 0)
    h = Cv(36, 38)
    messy_hair(h, x, y - 7.2, rx + 0.8, 8.0)
    for k, d in ((-10, 3), (-7, 3), (-4, 1), (-2, 3), (1, 1), (4, 2), (7, 3), (10, 3)):  # the fringe, falling where it likes
        if abs(k) < rx:
            h.poly([(x + k - 2.4, y - 9), (x + k + 2.6, y - 9), (x + k + (1.4 if k < 2 else -1.2), y - 8 + d)], "mh1")
    for s in (-1, 1):  # cut short over the ears
        h.rect(x + s * (rx - 0.6) - (1 if s > 0 else 0), y - 6, 2, 5, "mh1")
    c.paste(h.outline(INK), 0, 0)
    gap = 5 if strong else 6
    ex = x + look
    for s in (-1, 1):
        eye(c, ex + s * gap - (s > 0), y + 0, mood, s)
        brow(c, ex + s * (gap + 0.5) - (s > 0), y - 5 + (mood in ("serious", "effort")), mood, s)
    for dx in (-2, -1, 0, 1):  # nose
        c.px(ex + dx, y + 4, skin[1])
    c.px(ex - 1, y + 2, skin[-1])
    c.px(ex - 1, y + 3, skin[-1])
    c.px(ex + 1, y + 3, skin[2])
    mouth(c, ex, y + 7, mood, wide=strong)
    if hot or mood in ("grin", "munch", "bliss"):
        for s in (-1, 1):
            for dx, dy in ((0, 0), (1, 0), (2, 0), (1, 1)):
                c.px(ex + s * (gap + 2.6 + dx) - (s > 0), y + 3 + dy, "coral" if hot == 2 else "mq4")
    drops = [[], [(9, 14), (27, 20)], [(8, 13), (28, 17), (10, 24), (26, 27)]][hot]
    for dx, dy in drops:
        c.art(dx - 1, dy - 2, [".k.", "kwk", "ksk", "ksk", ".k."], {"k": INK, "w": "white", "s": "sky"})
    return c


# ------------------------------------------------------------------ parts
def scales(long):
    """Rows of scales down a tail, edged with light."""
    def paint(u, v, x, y):
        row = u * long / 3.4
        off = (int(row) % 2) * 0.5
        k = abs(((v * 2.2 + off) % 1.0) - 0.5) * 2
        if row % 1.0 > 0.55 + 0.35 * k and abs(v) < 0.86:
            return "mt1" if v > 0.25 else "mt2" if v > -0.3 else "mt3"
        return None
    return paint


def flukes(f, u, v, ang, size, gold=False):
    """The fin at the end of the tail, opening away from ang."""
    for s in (-1, 1):
        for k in range(4):
            a = ang + s * (0.22 + k * 0.28)
            l = size * (1.0 - k * 0.09)
            f.limb(u, v, u + math.cos(a) * l, v + math.sin(a) * l, 2.6, 1.3, TAIL, bias=0.10 - k * 0.05)
            f.px(u + math.cos(a) * l, v + math.sin(a) * l, "mg4" if gold else "mt4")
    f.done()


def hand(f, u, v, r, skin, open_=False, up=-1):
    if open_:
        for k in range(4):
            a = -math.pi / 2 * -up + (k - 1.5) * 0.36
            f.limb(u, v, u + math.cos(a) * (r + 3.4), v + math.sin(a) * (r + 3.4), 1.7, 1.4, skin, bias=0.08)
        f.limb(u, v, u + r + 1.6, v - 1.0, 1.7, 1.3, skin, bias=0.06)
    f.blob(u, v, r, r, skin, bias=0.10)


# ------------------------------------------------------------------ the round one
RW, RH, RX, RY = 108, 92, 52, 84  # RX, RY is the ground under him


def round_one(pose, i=0):
    turn = {"flat": 0.0, "air": 0.0}.get(pose, 0.0)
    f = Fig(RW, RH, RX, RY, turn)
    if pose in ("air", "flat"):
        return belly_down(f, pose)
    bob = [0, -1, -1.6, -0.8][i] if pose == "idle" else 0.0
    low = {"crouch": 6, "pant": 2 + i, "sad": 2, "hurt": 1}.get(pose, 0)
    wag = [0, 2, 3, 1][i % 4]
    skin = HOT if pose == "pant" else SKIN
    mood = {"idle": "grin", "wave": "grin", "crouch": "effort", "up": "dazed", "belly": "bliss", "bite": "munch", "lunch": "grin", "sad": "sad", "pant": "pant",
            "look": "ooh", "gone": "sad", "okay": "serious", "shrug": "bliss", "ooh": "ooh"}[pose]
    lean = {"belly": -2, "look": 2, "gone": 2}.get(pose, 0)
    y = bob + low
    # the tail he sits on
    f.tube([(-2, -20 + low), (4, -9), (16, -4), (29, -7 - wag * 0.6), (36, -14 - wag)], lambda u: 13.5 - 10.4 * u, TAIL, paint=scales(52))
    f.done()
    flukes(f, 36, -15 - wag, -1.15 + wag * 0.05, 13)
    # shirt
    wide = 25 + low * 0.5
    tall = 21 - low * 0.55
    f.blob(0 + lean, -32 + y, wide, tall, SHIRT, bias=0.05)
    f.blob(0 + lean * 2, -26 + y, wide - 1.5, tall - 4.4, SHIRT, bias=0.05)
    f.done()
    for k in range(-20, 21):  # the hem, and two folds
        v = -14.6 + y - (abs(k) / 20) ** 2.6 * 8
        f.px(k + lean * 2, v, "mw1")
    for u, v, l in ((-15, -37, 6), (13, -36, 7), (-9, -20, 5)):
        f.line(u + lean, v + y, u + lean + (3 if u < 0 else -3), v + l + y, "mw1")
    for k in range(6):  # a pocket
        f.px(9 + k + lean, -41 + y, "mw1")
    f.done(None)
    # arms: shoulder, elbow, hand
    arms = {
        "idle": [(-31, -30, -29, -19), (31, -30, 29, -19)], "crouch": [(-33, -28, -36, -16), (33, -28, 36, -16)],
        "wave": [(-31, -30, -29, -19), (33, -48, 34, -66)], "belly": [(-35, -34, -26, -24), (35, -34, 26, -24)],
        "lunch": [(-31, -28, -11, -31), (31, -28, 11, -31)], "bite": [(-31, -31, -11, -42), (31, -31, 11, -42)],
        "sad": [(-30, -26, -29, -12), (30, -26, 29, -12)], "pant": [(-31, -26, -28, -13), (31, -26, 28, -13)],
        "up": [(-34, -26, -38, -10), (32, -30, 20, -52)], "look": [(-30, -28, -30, -15), (31, -30, 22, -24)],
        "gone": [(-30, -28, -30, -15), (30, -28, 30, -15)], "okay": [(-30, -28, -29, -16), (30, -28, 29, -16)],
        "shrug": [(-34, -30, -40, -42), (34, -30, 40, -42)], "ooh": [(-34, -32, -34, -46), (34, -32, 34, -46)],
    }[pose]
    if pose == "wave" and i:
        arms[1] = (34, -48, 42, -62)
    for s, (eu, ev, hu, hv) in zip((-1, 1), arms):
        su = s * 21 + lean
        f.limb(su, -41 + y, eu, ev + y, 6.0, 4.6, skin)
        f.limb(eu, ev + y, hu, hv + y, 4.6, 3.8, skin)
        hand(f, hu, hv + y, 4.6, skin, pose in ("wave", "shrug", "ooh") and (s > 0 or pose != "wave"))
        f.done()
        f.limb(su - s * 1, -42 + y, su + (eu - su) * 0.58, -41 + y + (ev + 41) * 0.58, 7.6, 6.8, SHIRT, bias=0.05)  # sleeve
        f.done()
    # collar and head
    f.blob(lean, -51 + y, 9.5, 3.6, ["mw1", "mw1", "mw2"])
    f.done()
    tilt = {"up": 0.22, "sad": 0.12, "shrug": -0.10, "wave": 0.08}.get(pose, 0.0)
    nod = {"sad": 3, "gone": 3, "look": 3, "crouch": 3, "pant": 2, "bite": 1}.get(pose, 0)
    f.stamp(head(mood, 2 if pose == "pant" else 0, look=2 if pose in ("look", "gone") else 1 if pose == "idle" else 0), lean, -63 + y + nod, tilt)
    if pose == "pant":
        for k, (u, v) in enumerate(((-26, -58), (27, -52), (-31, -46), (24, -68))):  # it runs off him
            f.g.art(*f.at(u, v + (i * 3 + k * 2) % 6), [".k.", "kwk", "ksk", ".k."], {"k": INK, "w": "white", "s": "sky"})
        f.done(None)
    return f.c


def belly_down(f, pose):
    """Seen on the way down, or lying where he landed."""
    low = 0 if pose == "flat" else -8
    f.tube([(-8, -14 + low), (-20, -16 + low), (-32, -20 + low), (-40, -29 + low)], lambda u: 12 - 9 * u, TAIL, paint=scales(38))
    f.done()
    flukes(f, -40, -30 + low, -2.0, 12)
    for s, (eu, ev, hu, hv) in ((-1, (-22, -34, -30, -44)), (1, (22, -4, 34, -3))) if pose == "air" else ((-1, (-16, -4, -26, -2)), (1, (28, -4, 40, -2))):
        f.limb(s * 8 + 4, -22 + low, eu, ev + low, 5.4, 4.4, SKIN)
        f.limb(eu, ev + low, hu, hv + low, 4.4, 3.6, SKIN)
        hand(f, hu, hv + low, 4.4, SKIN, True, -1 if s < 0 and pose == "air" else 1)
        f.done()
        f.limb(s * 6 + 4, -22 + low, eu * 0.7 + s * 2, ev * 0.7 - 6 + low, 7.2, 6.4, SHIRT, bias=0.05)
        f.done()
    f.blob(2, -19 + low, 26, 17 if pose == "air" else 15, SHIRT, bias=0.06)
    f.blob(4, -13 + low, 25, 13 if pose == "air" else 11.5, SHIRT, bias=0.02)
    f.done()
    for u, v, l in ((-12, -26, 5), (14, -28, 5), (-2, -10, 4)):
        f.line(u, v + low, u + 3, v + l + low, "mw1")
    f.done(None)
    f.stamp(head("ooh" if pose == "air" else "dazed"), 18, -30 + low if pose == "air" else -20, 0.35 if pose == "air" else 0.5)
    return f.c


ROUND = [("idle", 0), ("idle", 1), ("idle", 2), ("idle", 3), ("wave", 0), ("wave", 1), ("crouch", 0), ("air", 0), ("flat", 0), ("up", 0), ("belly", 0), ("lunch", 0), ("bite", 0),
         ("sad", 0), ("pant", 0), ("pant", 1), ("look", 0), ("gone", 0), ("okay", 0), ("shrug", 0)]


def merman_round():
    save("merman_round", [round_one(p, i) for p, i in ROUND])


# ------------------------------------------------------------------ the strong one
SW, SH, SX, SY = 136, 124, 62, 116


def plate(f, u, v, lit=0.0):
    """The breastplate, muscles and all, beaten out of gold. u, v is the middle of the chest."""
    f.poly([(u - 19, v - 9), (u - 9, v - 13), (u + 9, v - 13), (u + 19, v - 9), (u + 18, v + 6), (u + 13, v + 22), (u + 12, v + 30), (u - 12, v + 30), (u - 13, v + 22), (u - 18, v + 6)], "mg2", "mg4")
    for s in (-1, 1):  # flanks
        f.blob(u + s * 13.4, v + 10, 5.0, 12, GOLD, rot=s * 0.16, bias=-0.08 + lit)
    for s in (-1, 1):
        f.blob(u + s * 8.6, v - 3, 9.4, 7.6, GOLD, rot=s * -0.12, bias=0.05 + lit)
    for k in range(3):  # and the six below
        for s in (-1, 1):
            f.blob(u + s * 4.4, v + 9 + k * 6.2, 4.3, 3.1, GOLD, bias=0.10 + lit)
    f.done("mg0")
    for k in range(22):  # the hollow down the middle
        f.px(u, v - 6 + k * 1.5, "mg1")
    for k in range(4):
        for d in range(-8, 9):
            if abs(d) > 0:
                f.px(u + d, v + 5.7 + k * 6.2 + (abs(d) / 8) ** 2 * -1.2, "mg1")
    f.px(u - 8, v - 7, "mg5")
    f.px(u - 7, v - 7, "mg5")
    f.px(u - 9, v - 6, "mg5")
    for s in (-1, 1):  # a small sun on each strap
        f.px(u + s * 11, v - 10, "white")
    f.done(None)


def belt(f, u, v):
    for k in range(7):  # strips of leather over the tail
        x = u - 12 + k * 4
        f.poly([(x - 2, v), (x + 2, v), (x + 2.2, v + 9 + (k % 2) * 2), (x, v + 11 + (k % 2) * 2), (x - 2.2, v + 9 + (k % 2) * 2)], "mw2", "mw3")
        f.px(x, v + 8 + (k % 2) * 2, "mg4")
        f.px(x + 1.6, v + 3, "mw1")
        f.px(x + 1.6, v + 6, "mw1")
    f.done()
    f.limb(u - 13, v, u + 13, v, 2.4, 2.4, GOLD, bias=0.04)
    f.done("mg0")
    f.blob(u, v, 4, 4, ["mt1", "mt2", "mt3", "mt4"], bias=0.1)
    f.done("mg1")


def arm(f, s, su, sv, eu, ev, hu, hv, skin, open_=False, up=-1):
    f.limb(su, sv, eu, ev, 6.6, 5.4, skin, bias=0.04)
    f.blob((su + eu) / 2, (sv + ev) / 2, 6.8, 5.8, skin, rot=math.atan2(ev - sv, eu - su), bias=0.10)
    f.limb(eu, ev, hu, hv, 5.6, 3.8, skin, bias=0.04)
    f.done()
    mu, mv = eu + (hu - eu) * 0.36, ev + (hv - ev) * 0.36  # bracer
    nu, nv = eu + (hu - eu) * 0.66, ev + (hv - ev) * 0.66
    f.limb(mu, mv, nu, nv, 5.6, 5.0, GOLD, bias=0.02)
    f.done("mg0")
    hand(f, hu, hv, 5.2, skin, open_, up)
    f.done()


def pauldron(f, s, su, sv):
    f.blob(su, sv - 1, 8.6, 7.4, GOLD, bias=0.04)
    f.done("mg0")
    for a in (0.5, 1.1, 1.7, 2.3):
        f.px(su + math.cos(a) * 6.0, sv - 1 + math.sin(a) * 5.0, "mg1")
    f.done(None)


def strong_one(pose, i=0, tired=0, flat=None):
    """tired 0 to 2 is how much air he has left. flat paints all of it in one colour, for the change."""
    turn = {"down": 1.45}.get(pose, 0.0)
    f = Fig(SW, SH, SX, SY, turn)
    if pose == "down":
        f.x, f.y = 14, 88
    if pose == "punch":  # low over the floor
        f.y += 27
    skin = SKINS[tired]
    bob = [0, -0.6, -1.2, -0.6][i] * (1 + tired * 0.8) if pose == "idle" else 0.0
    wag = [0, 2, 3, 1][i % 4]
    lean = {"wind": -7, "punch": 12, "aim": -5, "threw": 7, "pull": -6}.get(pose, 0)
    if pose in ("punch", "leap"):  # he flies, and the tail streams out behind
        f.tube([(-4, -46), (-16, -38), (-30, -36), (-42, -40)], lambda u: 11.5 - 8.4 * u, TAIL, paint=scales(44))
        f.done()
        flukes(f, -43, -40, 3.0, 15, True)
    elif pose == "down":
        f.tube([(0, -46), (5, -32), (4, -18), (9, -7)], lambda u: 12.0 - 8.4 * u, TAIL, paint=scales(44))
        f.done()
        flukes(f, 10, -6, 1.2, 13, True)
    else:
        f.tube([(lean * 0.6, -46), (4, -32), (1, -16), (8, -6), (22, -4), (32, -9 - wag * 0.5)], lambda u: 12.0 - 8.4 * u ** 1.3, TAIL, paint=scales(66))
        f.done()
        flukes(f, 33, -10 - wag * 0.6, -0.75, 14, True)
    y = -72 + bob + (3 if pose in ("wind", "flex0") else 0)
    u = lean
    # shoulder, elbow, hand for each arm; the far one is drawn first
    sh = [(-20, y - 5), (20, y - 5)]
    arms = {
        "idle": [(-29, y + 9, -25, y + 24), (29, y + 9, 25, y + 24)], "cross": [(-27, y + 9, -4, y + 11), (27, y + 9, 4, y + 6)],
        "wind": [(-36, y + 1, -24, y + 12), (26, y + 10, 34, y - 1)], "punch": [(-28, y + 8, -20, y + 18), (31, y - 2, 48, y - 2)],
        "flex0": [(-28, y + 10, -8, y + 22), (28, y + 10, 8, y + 22)], "flex": [(-35, y - 7, -29, y - 24), (35, y - 7, 29, y - 24)],
        "aim": [(-34, y - 14, -26, y - 32), (28, y + 2, 40, y - 4)], "threw": [(-28, y + 8, -24, y + 22), (32, y - 2, 46, y + 4)],
        "pull": [(-22, y + 10, 4, y + 8), (28, y + 6, 40, y + 4)], "down": [(-32, y - 14, -28, y - 30), (24, y + 6, 22, y + 20)],
        "leap": [(-30, y - 16, -28, y - 32), (30, y - 16, 30, y - 32)], "tired": [(-28, y + 10, -20, y + 25), (28, y + 10, 20, y + 25)],
    }[pose]
    front = pose in ("cross", "flex0", "pull", "tired")  # these pass in front of the chest
    def both(which):
        for s, k in ((-1, 0), (1, 1)):
            if k in which:
                su, sv = sh[k][0] + u, sh[k][1]
                eu, ev, hu, hv = arms[k]
                arm(f, s, su, sv, eu + u, ev, hu + u, hv, skin, pose == "down")
                pauldron(f, s, su, sv - 1)
    if not front:
        both((0, 1) if pose != "punch" else (0,))
    f.limb(u, y - 10, u, y - 18, 6.4, 5.6, skin, bias=-0.10)
    f.done()
    belt(f, u * 0.8, y + 30)
    plate(f, u, y)
    if front:
        both((0, 1))
    elif pose == "punch":
        both((1,))
    mood = {"idle": "serious", "cross": "serious", "wind": "effort", "punch": "effort", "flex0": "effort", "flex": "effort", "aim": "effort", "threw": "effort",
            "pull": "effort", "down": "dazed", "leap": "effort", "tired": "pant"}[pose]
    nod = {"punch": 3, "wind": 2, "flex0": 3, "tired": 3}.get(pose, 0)
    f.stamp(head(mood, tired, True, look=1 if pose != "down" else 0), u * 1.15, y - 23 + nod)
    if flat:
        for yy in range(SH):
            for x in range(SW):
                if f.c.p[x, yy][3]:
                    f.c.p[x, yy] = RGB[flat]
    return f.c


STRONG = [("idle", 0), ("idle", 1), ("idle", 2), ("idle", 3), ("cross", 0), ("wind", 0), ("punch", 0), ("flex0", 0), ("flex", 0), ("aim", 0), ("threw", 0), ("pull", 0),
          ("down", 0), ("leap", 0)]


def merman_strong():
    """Three rows: fresh, sweating, nearly done."""
    im = Image.new("RGBA", (SW * len(STRONG), SH * 3), (0, 0, 0, 0))
    for row in range(3):
        for k, (p, i) in enumerate(STRONG):
            im.paste(strong_one(p, i, row).im, (k * SW, row * SH))
    im.save(os.path.join(OUT, "merman_strong.png"))


# ------------------------------------------------------------------ the change
def lit(c, share, core="mg5", rim="mg3"):
    """Light coming out of him from the feet up. share 0..1 is how much of him it has reached."""
    out = Cv(c.w, c.h)
    for y in range(c.h):
        for x in range(c.w):
            p = c.p[x, y]
            if not p[3]:
                continue
            k = share * 1.3 - (1 - y / c.h) + dither(x, y) * 0.25
            out.p[x, y] = p if k < 0 else RGB[rim if k < 0.10 else core]
    return out


def on_wide(c):
    """A round frame on a sheet as big as the strong ones, feet in the same place."""
    out = Cv(SW, SH)
    out.paste(c, SX - RX, SY - RY)
    return out


def between(k):
    """Neither the one nor the other: a figure of light that grows."""
    mix = lambda a, b: a + (b - a) * k
    f = Fig(SW, SH, SX, SY)
    L = ["mg3", "mg4", "mg5", "mg5"]
    f.tube([(0, mix(-20, -46)), (4, mix(-9, -32)), (mix(16, 1), mix(-4, -16)), (mix(29, 14), -5), (34, -13)], lambda u: mix(13, 12) - 9 * u, L)
    flukes_at = (35, -14)
    for s in (-1, 1):
        for j in range(4):
            a = -1.0 + s * (0.22 + j * 0.28)
            f.limb(*flukes_at, flukes_at[0] + math.cos(a) * 14, flukes_at[1] + math.sin(a) * 14, 2.6, 1.3, L)
    f.blob(0, mix(-32, -66), mix(25, 20), mix(21, 18), L, bias=0.15)
    f.blob(0, mix(-26, -52), mix(24, 13), mix(17, 14), L, bias=0.15)
    for s in (-1, 1):
        f.limb(s * 20, mix(-41, -76), s * mix(31, 34), mix(-28, -78), 6.6, 5.4, L)
        f.limb(s * mix(31, 34), mix(-28, -78), s * mix(29, 30), mix(-15, -95), 5.4, 4.6, L)
    f.blob(0, mix(-63, -95), mix(14, 12), 13, L, bias=0.2)
    f.done("mg2")
    return f.c


def merman_change():
    okay = on_wide(round_one("okay"))
    save("merman_change", [on_wide(round_one("look")), on_wide(round_one("gone")), okay, lit(okay, 0.35), lit(okay, 0.75), between(0.0), between(0.45), between(1.0),
                           strong_one("flex", flat="mg5").outline("mg3"), strong_one("flex", 0, 0), strong_one("cross", 0, 0)])


# ------------------------------------------------------------------ what he carries
def gold_anchor(ang):
    """An anchor fit for a king, with a trident's points."""
    c = Cv(36, 36)
    ca, sa = math.cos(ang), math.sin(ang)
    P = lambda x, y: (18 + x * ca - y * sa, 18 + x * sa + y * ca)
    limb = lambda x0, y0, x1, y1, r0, r1, b=0.05: c.limb(*P(x0, y0), *P(x1, y1), r0, r1, GOLD, b)
    limb(-9, 0, 9, 0, 1.9, 2.1)
    limb(-6, -5.6, -6, 5.6, 1.5, 1.5)
    for s in (-1, 1):
        pts = [(10, 0), (8.6, s * 6), (4.4, s * 9.6), (-1, s * 11)]
        for p, q in zip(pts, pts[1:]):
            limb(*p, *q, 2.0, 1.7)
        c.poly([P(-5.4, s * 11.6), P(-0.4, s * 7), P(2.4, s * 12.4)], "mg3", "mg5")
    c.poly([P(9, -3), P(16, 0), P(9, 3)], "mg3", "mg5")
    c.blob(*P(8.6, 0), 2.8, 2.8, ["mt1", "mt2", "mt3", "mt4"], bias=0.1)
    c.ring(*P(-11, 0), 3.8, "mg4", 1.6)
    return c.outline(INK)


def merman_anchor():
    save("merman_anchor", [gold_anchor(a * TAU / 16) for a in range(16)])


def sandwich(i):
    """0 to 3: less and less of it. 4 has landed on the floor, and come apart."""
    c = Cv(20, 16)
    if i < 4:
        c.rect(2, 3, 16, 4, "cream")
        c.rect(3, 2, 14, 1, "sand")
        c.rect(2, 3, 1, 4, "sand")
        c.rect(17, 3, 1, 4, "sand")
        c.rect(5, 5, 9, 1, "bone")
        for x in range(1, 19):
            c.px(x, 7 + (x % 4 in (1, 2)), "lime")
            c.px(x, 8 - (x % 4 in (1, 2)), "leaf")
            c.px(x, 9, "coral" if x % 5 else "pink")
        c.poly([(4, 10), (9, 10), (7, 12)], "gold")
        c.poly([(11, 10), (16, 10), (14, 12)], "gold")
        c.rect(2, 11, 16, 2, "bone")
        c.rect(3, 13, 14, 1, "wood")
        for x in range(3, 17):
            if c.get(x, 10) == (0, 0, 0, 0):
                c.px(x, 10, "mg4")
        for y in range(16):  # bites, from the right
            for x in range(20):
                if i and (x > 21 - i * 5 or math.hypot(x + 0.5 - 21 + i * 5, y + 0.5 - 5) < 3.2 or math.hypot(x + 0.5 - 21 + i * 5, y + 0.5 - 11) < 2.8):
                    c.px(x, y, None)
        return c.outline(INK)
    c.poly([(1, 13), (2, 9), (6, 7), (11, 8), (11, 13)], "cream", "sand")
    c.poly([(9, 8), (18, 9), (18, 12), (10, 13)], "bone", "sand")
    for x, y, t in ((6, 14, "leaf"), (7, 13, "lime"), (8, 14, "leaf"), (11, 6, "coral"), (12, 6, "coral"), (12, 5, "coral"), (9, 12, "gold"), (10, 11, "gold"), (17, 12, "lime")):
        c.rect(x, y, 2, 1, t)
    return c.outline(INK)


def merman_sandwich():
    save("merman_sandwich", [sandwich(i) for i in range(5)])


# ------------------------------------------------------------------ card and icon
def portrait_merman():
    """Some guy, in front of the proudest city there is."""
    c = Cv(112, 96)
    for y in range(96):  # morning light over white stone
        for x in range(112):
            d = math.hypot(x - 82, (y - 20) * 1.1) / 78
            v = (1 - d) * 5 + dither(x, y) * 1.1
            c.px(x, y, ["mt1", "mt2", "mt3", "mt4", "lemon", "white"][max(0, min(5, int(v + 1)))])
    for x, w in ((2, 13), (96, 14)):  # columns
        for y in range(10, 96):
            for k in range(w):
                t = 0.95 - abs(k - w * 0.32) / w * 1.1 - (k % 4 == 3) * 0.22 + dither(x + k, y) * 0.2
                c.px(x + k, y, ["steel", "silver", "bone", "cream", "white"][max(0, min(4, int(t * 5)))])
        c.rect(x - 2, 4, w + 4, 3, "mg4")
        c.rect(x - 2, 7, w + 4, 3, "mg2")
    c.rect(0, 0, 112, 4, "cream")
    c.rect(0, 3, 112, 1, "mg2")
    b = Cv(112, 96)  # an ordinary T-shirt
    b.blob(56, 108, 46, 30, SHIRT, bias=0.06)
    b.blob(16, 104, 17, 22, SHIRT, bias=0.02)
    b.blob(96, 104, 17, 22, SHIRT, bias=-0.02)
    c.paste(b.outline(INK), 0, 0)
    n = Cv(112, 96)
    n.blob(56, 78, 15, 11, SKIN, bias=-0.16)
    c.paste(n.outline(INK), 0, 0)
    for k in range(-15, 16):  # collar
        y = 85 - (abs(k) / 15) ** 2 * 7
        c.rect(56 + k, y, 1, 3, "mw1")
        c.px(56 + k, y, "mw3")
    e = Cv(112, 96)
    for s in (-1, 1):
        e.blob(56 + s * 31, 48, 5.6, 8.4, SKIN, bias=-0.02)
        e.blob(56 + s * 31.6, 48.6, 2.6, 5, ["ms1", "ms2"])
    c.paste(e.outline(INK), 0, 0)
    f = Cv(112, 96)
    f.blob(56, 44, 30, 32, SKIN, bias=0.05)
    for s in (-1, 1):  # round cheeks, and a soft chin between them
        f.blob(56 + s * 14, 57, 17.4, 17, SKIN, bias=0.05)
    f.blob(56, 66, 17, 12.6, SKIN, bias=0.05)
    c.paste(f.outline(INK), 0, 0)
    for y in range(30, 82):  # one skin over all of it, lit from the upper left
        for x in range(22, 90):
            if f.get(x, y)[3] and f.get(x, y) != RGB[INK]:
                d = math.hypot((x - 47) / 35, (y - 40) / 40)
                t = 5.6 - d * 3.6 + dither(x, y) * 0.9
                c.px(x, y, ["ms1", "ms2", "ms3", "ms4", "ms4", "ms5"][max(0, min(5, int(t)))])
    for s in (-1, 1):  # cheeks pushed up by the grin
        for y in range(48, 64):
            for x in range(24, 88):
                d = math.hypot((x + 0.5 - 56 - s * 19) / 8, (y + 0.5 - 55) / 5)
                if d + dither(x, y) * 0.7 < 0.86:
                    c.px(x, y, "mq4")
                elif d + dither(x, y) * 0.5 < 0.35:
                    c.px(x, y, "ms5")
    for s in (-1, 1):  # eyes
        ex, ey = 56 + s * 13, 43
        for y in range(36, 52):
            for x in range(ex - 9, ex + 10):
                u, v = (x + 0.5 - ex) / 7.6, (y + 0.5 - ey)
                top, bot = -3.6 * (1 - u * u), 2.9 * (1 - u * u) ** 0.8 if abs(u) < 1 else 0
                if abs(u) < 1 and top <= v <= bot:
                    c.px(x, y, "white" if v > top + 1.2 else "silver")
                    r = math.hypot(x + 0.5 - ex - 0.6, v + 0.3)
                    if r < 3.5:
                        c.px(x, y, INK if r < 1.7 or r > 2.9 else "wood" if v < 0.4 else "sand")
        for k in range(-8, 9):  # upper lid, thick; lower one only a crease
            u = k / 8
            y = ey - 3.6 * (1 - u * u)
            c.rect(ex + k, y - 1, 1, 2, INK)
            if abs(k) < 6:
                c.px(ex + k, ey + 4.4 * (1 - u * u) ** 0.8, "ms2")
        c.rect(ex - 1, ey - 2, 2, 2, "white")
        for k in range(-10, 10):  # eyebrows
            t = (k * s + 10) / 20  # 0 by the nose
            y = 34 - 3.2 * math.sin(min(1, t * 1.25) * math.pi * 0.62) + t * 2.2
            fat = 3.4 * math.sin((0.16 + t * 0.80) * math.pi) + 0.8
            for j in range(int(round(fat))):
                c.px(ex + k, y + j, "mh1" if (k + j) % 3 else "mh0")
    # nose
    for x, y in ((51, 56), (52, 57), (53, 57), (54, 58), (55, 58), (56, 58), (57, 58), (58, 57), (59, 57), (60, 56), (60, 55), (50, 55)):
        c.px(x, y, "ms1" if y == 57 else "ms2")
    for y in range(46, 56):
        c.px(58 + (y > 52), y, "ms3")
        c.px(54, y, "ms5")
        c.px(55, y, "ms5")
    # the grin
    for x in range(38, 75):
        u = (x + 0.5 - 56.5) / 18
        if abs(u) >= 1:
            continue
        top = 63.5 + 2.4 * (1 - u * u) * 0.9 - 2.4 * abs(u) ** 3
        bot = 63.5 + 9.6 * (1 - u * u) ** 0.72 - 2.4 * abs(u) ** 3
        for y in range(int(top), int(bot) + 1):
            k = (y - top) / max(1, bot - top)
            tone = "white" if k < 0.62 else "mq1"
            if k < 0.62 and (x - 56) % 4 == 0 and abs(u) < 0.8:
                tone = "mm1"
            if k > 0.86 or abs(u) > 0.94:
                tone = "mm0"
            c.px(x, y, tone)
        c.px(x, top - 1, "mm0")
        if abs(u) < 0.7:
            c.px(x, bot + 1, "mq2")
            c.px(x, bot + 2, "ms3")
    for s in (-1, 1):  # the lines it makes
        for k in range(7):
            c.px(56.5 + s * (19 + k * 0.35 * (1 if k < 4 else 0.3)), 58 + k, "ms2")
    # hair
    h = Cv(112, 96)
    h.blob(56, 31, 32, 25, HAIR, bias=0.02, clip=lambda x, y: y < 22)
    for s in (-1, 1):  # short at the sides
        h.poly([(56 + s * 33, 20), (56 + s * 24, 18), (56 + s * 26.5, 28), (56 + s * 29, 38), (56 + s * 32, 41)], "mh1")
        h.poly([(56 + s * 33, 22), (56 + s * 30, 20), (56 + s * 31, 30), (56 + s * 33, 32)], "mh2")
    tufts = [(-32, 26, -2.5, 7), (-30, 19, -2.7, 10), (-24, 13, -2.3, 12), (-15, 9, -2.05, 12), (-5, 7, -1.85, 11), (5, 6, -1.2, 12), (15, 8, -1.0, 12), (24, 13, -0.75, 12),
             (30, 20, -0.45, 10), (32, 27, -0.6, 7)]
    for u, v, a, l in tufts:
        h.tube([(56 + u * 0.8, v + 6), (56 + u, v), (56 + u + math.cos(a) * l * 0.8, v + math.sin(a) * l * 0.55)], lambda t: 6.0 - 5.2 * t, HAIR, bias=0.03)
    for x, y, tx, ty in ((31, 18, 27, 31), (38, 17, 33, 28), (45, 16, 40, 27), (50, 16, 49, 24), (57, 16, 54, 28), (63, 16, 63, 23), (69, 16, 72, 27), (76, 17, 78, 26), (82, 18, 85, 31)):
        h.limb(x, y, tx, ty, 4.6, 0.8, HAIR, bias=0.0)  # what falls over the forehead
    c.paste(h.outline(INK), 0, 0)
    for u, v in ((-18, 12), (-12, 9), (-22, 18), (3, 8), (10, 10), (-6, 8)):  # shine
        for k in range(5):
            c.px(56 + u + k, v + 3 + abs(k - 2) * 0.5, "mh3")
    return c


def random_weakness():
    """Nobody knows."""
    c = Cv(12, 12)
    c.blob(6, 6, 5.4, 5.4, "violet", bias=0.06)
    c.outline()
    c.art(4, 2, [".www.", "w...w", "...ww", "..ww.", "..w..", ".....", "..w.."], {"w": "white"})
    c.px(8, 3, "white")
    return c


def shared():
    extend("portraits", 112, 10, [portrait_merman()])
    extend("weaknesses", 12, 10, [random_weakness()])


if __name__ == "__main__":
    for part in (merman_round, merman_strong, merman_change, merman_anchor, merman_sandwich, shared):
        part()
