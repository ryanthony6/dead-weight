"""Small pixel-art toolkit: shaded shapes drawn onto a tiny canvas with one shared palette."""
import math
from PIL import Image

PAL = {
    "ink": "0d0f1c", "deep": "161d36", "navy": "22365c", "blue": "33598a", "sky": "5b93c4",
    "teal": "1d5563", "sea": "2b8a83", "foam": "79d3b2", "mint": "c8f2d4",
    "cream": "f6edd2", "bone": "d8c6a2", "sand": "ad8c63", "wood": "7b4d3a", "bark": "4e3135", "dusk": "2f2131",
    "rust": "a8432e", "orange": "ea7f38", "gold": "f8c450", "lemon": "fdeea0",
    "blood": "7d1d3a", "red": "c92f45", "coral": "f2686b", "pink": "f9aaa2",
    "plum": "492650", "violet": "80459a", "lilac": "bd86d6",
    "iron": "39445f", "steel": "62738f", "silver": "9db0c4", "white": "ffffff",
    "moss": "2f5a3c", "leaf": "5c9440", "lime": "acd152", "black": "06070f",
}
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in PAL.items()}

# dark -> light
RAMP = {
    "brass": ["bark", "rust", "orange", "gold", "lemon"],
    "suit": ["deep", "navy", "blue", "sky"],
    "iron": ["deep", "iron", "steel", "silver", "white"],
    "bone": ["bark", "sand", "bone", "cream"],
    "rot": ["deep", "teal", "sea", "foam"],
    "red": ["blood", "red", "coral", "pink"],
    "coral": ["plum", "red", "coral", "pink"],
    "violet": ["dusk", "plum", "violet", "lilac"],
    "wood": ["dusk", "bark", "wood", "sand"],
    "leaf": ["moss", "leaf", "lime"],
    "gold": ["rust", "orange", "gold", "lemon"],
    "dark": ["black", "ink", "deep", "navy"],
    "jelly": ["violet", "lilac", "pink", "cream"],
    "abyss": ["ink", "deep", "plum", "violet"],
    "pearl": ["steel", "silver", "cream", "white"],
}

_L = (-0.48, -0.72, 0.5)
_LN = math.sqrt(sum(c * c for c in _L))
LIGHT = tuple(c / _LN for c in _L)


class Cv:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.p = self.im.load()

    def px(self, x, y, c):
        x, y = int(math.floor(x)), int(math.floor(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[x, y] = (0, 0, 0, 0) if c is None else RGB[c]

    def get(self, x, y):
        return self.p[x, y] if 0 <= x < self.w and 0 <= y < self.h else (0, 0, 0, 0)

    def rect(self, x, y, w, h, c):
        for j in range(int(h)):
            for i in range(int(w)):
                self.px(x + i, y + j, c)

    def _shade(self, ramp, n, bias=0.0):
        r = RAMP[ramp] if isinstance(ramp, str) else ramp
        lam = n[0] * LIGHT[0] + n[1] * LIGHT[1] + n[2] * LIGHT[2]
        # wrapped light: the darkest step stays a thin rim on the shadow side
        v = min(0.999, max(0.0, (lam * 0.5 + 0.5) ** 1.45 + bias))
        return r[int(v * len(r))]

    def blob(self, cx, cy, rx, ry, ramp, rot=0.0, bias=0.0, clip=None):
        """Shaded ellipse. clip(x, y) -> bool limits which pixels are drawn."""
        ca, sa = math.cos(rot), math.sin(rot)
        m = max(rx, ry) + 1
        for y in range(int(cy - m), int(cy + m) + 1):
            for x in range(int(cx - m), int(cx + m) + 1):
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                u, v = (dx * ca + dy * sa) / rx, (-dx * sa + dy * ca) / ry
                d = u * u + v * v
                if d > 1.0 or (clip and not clip(x, y)):
                    continue
                nz = math.sqrt(1 - d)
                nx, ny = u * ca - v * sa, u * sa + v * ca
                self.px(x, y, self._shade(ramp, (nx, ny, nz), bias))

    def limb(self, x0, y0, x1, y1, r0, r1, ramp, bias=0.0):
        """Shaded capsule that can taper."""
        dx, dy = x1 - x0, y1 - y0
        l2 = dx * dx + dy * dy or 1e-6
        m = max(r0, r1) + 1
        for y in range(int(min(y0, y1) - m), int(max(y0, y1) + m) + 1):
            for x in range(int(min(x0, x1) - m), int(max(x0, x1) + m) + 1):
                px, py = x + 0.5, y + 0.5
                t = max(0.0, min(1.0, ((px - x0) * dx + (py - y0) * dy) / l2))
                qx, qy = px - (x0 + dx * t), py - (y0 + dy * t)
                r = r0 + (r1 - r0) * t
                d = math.hypot(qx, qy) / max(r, 0.01)
                if d <= 1.0:
                    self.px(x, y, self._shade(ramp, (qx / r, qy / r, math.sqrt(max(0, 1 - d * d))), bias))

    def tube(self, pts, radius, ramp, bias=0.0, paint=None, clip=None):
        """Smooth shaded tube along a curve through pts. radius is a number or f(u).
        paint(u, v, x, y) may return a colour: u runs 0..1 along the tube, v is -1..1 across it."""
        path = curve(pts)
        n = len(path) - 1
        rad = radius if callable(radius) else (lambda u: radius)
        rs = [max(0.01, rad(i / n)) for i in range(n + 1)]
        m = max(rs) + 1
        xs, ys = [p[0] for p in path], [p[1] for p in path]
        for y in range(max(0, int(min(ys) - m)), min(self.h, int(max(ys) + m) + 1)):
            for x in range(max(0, int(min(xs) - m)), min(self.w, int(max(xs) + m) + 1)):
                if clip and not clip(x, y):
                    continue
                best, at = 1.0, -1
                for i, (qx, qy) in enumerate(path):
                    d = math.hypot(x + 0.5 - qx, y + 0.5 - qy) / rs[i]
                    if d <= best:
                        best, at = d, i
                if at < 0:
                    continue
                qx, qy = path[at]
                a, b = path[max(0, at - 1)], path[min(n, at + 1)]
                tx, ty = b[0] - a[0], b[1] - a[1]
                side = 1 if tx * (y + 0.5 - qy) - ty * (x + 0.5 - qx) >= 0 else -1
                col = paint(at / n, best * side, x, y) if paint else None
                if col is None:
                    nx, ny = (x + 0.5 - qx) / rs[at], (y + 0.5 - qy) / rs[at]
                    col = self._shade(ramp, (nx, ny, math.sqrt(max(0, 1 - best * best))), bias)
                self.px(x, y, col)

    def rim(self, dx, dy, c, only=None):
        """Colours pixels whose neighbour at (dx, dy) is empty: a light from that side."""
        src = self.im.copy().load()
        for y in range(self.h):
            for x in range(self.w):
                if not src[x, y][3] or (only and not only(x, y)):
                    continue
                a, b = x + dx, y + dy
                if 0 <= a < self.w and 0 <= b < self.h and not src[a, b][3]:
                    self.px(x, y, c)
        return self

    def poly(self, pts, c, edge=None):
        """Flat polygon; edge colours the upper-left rim."""
        ys = [p[1] for p in pts]
        xs = [p[0] for p in pts]
        inside = set()
        for y in range(int(min(ys)) - 1, int(max(ys)) + 2):
            for x in range(int(min(xs)) - 1, int(max(xs)) + 2):
                px, py, hit = x + 0.5, y + 0.5, False
                j = len(pts) - 1
                for i in range(len(pts)):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
                        hit = not hit
                    j = i
                if hit:
                    inside.add((x, y))
        for (x, y) in inside:
            rim = edge and ((x - 1, y) not in inside or (x, y - 1) not in inside)
            self.px(x, y, edge if rim else c)

    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n + 1):
            t = i / n
            self.px(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c)

    def ring(self, cx, cy, r, c, w=1.0):
        for y in range(self.h):
            for x in range(self.w):
                d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
                if r - w <= d < r:
                    self.px(x, y, c)

    def outline(self, c="ink"):
        src = self.im.copy().load()
        for y in range(self.h):
            for x in range(self.w):
                if src[x, y][3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    a, b = x + dx, y + dy
                    if 0 <= a < self.w and 0 <= b < self.h and src[a, b][3]:
                        self.px(x, y, c)
                        break
        return self

    def art(self, x, y, rows, key):
        """Stamp rows of characters. key maps char -> palette name; other chars are skipped."""
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in key:
                    self.px(x + i, y + j, key[ch])
        return self

    def paste(self, other, x, y):
        self.im.alpha_composite(other.im if isinstance(other, Cv) else other, (int(x), int(y)))
        self.p = self.im.load()
        return self

    def flip(self):
        self.im = self.im.transpose(Image.FLIP_LEFT_RIGHT)
        self.p = self.im.load()
        return self


def curve(pts, per=10):
    """Points along a smooth line through pts."""
    if len(pts) == 2:
        pts = [pts[0], ((pts[0][0] + pts[1][0]) / 2, (pts[0][1] + pts[1][1]) / 2), pts[1]]
    p = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(per):
            t = k / per
            out.append(tuple(0.5 * (2 * p[i][j] + (p[i + 1][j] - p[i - 1][j]) * t
                                    + (2 * p[i - 1][j] - 5 * p[i][j] + 4 * p[i + 1][j] - p[i + 2][j]) * t * t
                                    + (3 * p[i][j] - p[i - 1][j] - 3 * p[i + 1][j] + p[i + 2][j]) * t ** 3) for j in (0, 1)))
    return out + [tuple(pts[-1])]


def strip(frames):
    w, h = frames[0].w, frames[0].h
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f.im, (i * w, 0))
    return out
