"""Atlantis: a city that still stands, in white stone and gold. Runs after make_shipworm.py."""
from pix import Cv
from make_sleeper import extend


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


if __name__ == "__main__":
    for f in (temple_sign,):
        f()
