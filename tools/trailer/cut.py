"""Cuts the recorded takes into media/trailer.mp4, trailer.gif, cover.png and the README screenshots.

    python cut.py            the lot
    python cut.py mp4|gif|stills
"""
import json
import os
import subprocess
import sys
import wave

import numpy as np
from PIL import Image

from record import HERE, WORK

ROOT = os.path.dirname(os.path.dirname(HERE))
MEDIA = os.path.join(ROOT, "media")
W, H, FPS, RATE = 480, 270, 60, 48000
CUT = json.load(open(os.path.join(HERE, "cut.json"), encoding="utf8"))
INK, CREAM = (13, 15, 28), (246, 237, 210)


# ------------------------------------------------------------------ lettering in the game's font
class Font:
    def __init__(self):
        folder = os.path.join(ROOT, "assets", "fonts")
        sheet = np.array(Image.open(os.path.join(folder, "dw.png")).convert("RGBA"))[:, :, 3] > 127
        self.glyphs = {}
        for line in open(os.path.join(folder, "dw.fnt"), encoding="utf8"):
            if line.startswith("char "):
                f = dict(kv.split("=") for kv in line.split()[1:])
                x, y, w, h = (int(f[k]) for k in ("x", "y", "width", "height"))
                self.glyphs[int(f["id"])] = (sheet[y:y + h, x:x + w], int(f["xoffset"]), int(f["yoffset"]), int(f["xadvance"]))

    def mask(self, text, times):
        width = sum(self.glyphs[ord(c)][3] for c in text)
        m = np.zeros((14, width + 4), bool)
        x = 2
        for c in text:
            g, ox, oy, step = self.glyphs[ord(c)]
            m[oy + 1:oy + 1 + g.shape[0], x + ox:x + ox + g.shape[1]] |= g
            x += step
        return m.repeat(times, 0).repeat(times, 1)


FONT = Font()


def write(frame, text, size, y, age, left):
    """Centred words with a dark outline. They drop in over three frames and leave over four."""
    times = size // 10
    m = FONT.mask(text, times)
    edge = np.zeros_like(np.pad(m, times))
    body = np.pad(m, times)
    for dx in (-times, 0, times):
        for dy in (-times, 0, times):
            edge |= np.roll(np.roll(body, dy, 0), dx, 1)
    y -= max(0, 3 - age) * 4
    a = min(1.0, (age + 1) / 3, (left + 1) / 4)
    x = (W - body.shape[1]) // 2
    part = frame[y:y + body.shape[0], x:x + body.shape[1]].astype(float)
    for where, colour in ((edge, INK), (body, CREAM)):
        w = where[:, :, None] * a
        part = part * (1 - w) + np.array(colour) * w
    frame[y:y + body.shape[0], x:x + body.shape[1]] = part.astype(np.uint8)


# ------------------------------------------------------------------------------------- picture
def grab(take, i):
    return np.array(Image.open(os.path.join(WORK, "takes", take, "f%08d.png" % i)).convert("RGB"))


def frames(shots):
    for s in shots:
        for k in range(s["len"]):
            f = grab(s["take"], s["in"] + k)
            for text, a, b, size, y in s.get("text", []):
                if a <= k < b:
                    write(f, text, size, y, k - a, b - 1 - k)
            yield f


# --------------------------------------------------------------------------------------- sound
def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(float)


def soundtrack():
    unit = RATE // FPS
    total = sum(s["len"] for s in CUT["shots"])
    out = np.zeros((total * unit + unit, 2))
    at = 0
    for s in CUT["shots"]:
        x = load(os.path.join(WORK, "takes", s["take"], "f.wav"))[s["in"] * unit:(s["in"] + s["len"]) * unit]
        n = len(x)
        soft = min(240, n // 2)  # 5 ms, so cuts don't click
        x = x * np.minimum(1, np.minimum(np.arange(n), np.arange(n)[::-1]) / soft)[:, None]
        out[at * unit:at * unit + n] += x * s.get("sound", CUT["sound"])
        at += s["len"]
    for m in CUT["music"]:
        x = load(os.path.join(ROOT, "assets", "audio", "music", m["file"] + ".wav"))
        a = int(m["from"] * RATE)
        x = x[a:a + m["len"] * unit] * m["gain"]
        n, tail = len(x), int(m["fade"] * RATE)
        x[-tail:] *= np.linspace(1, 0, tail)[:, None]
        out[m["at"] * unit:m["at"] * unit + n] += x
    path = os.path.join(WORK, "sound.wav")
    with wave.open(path, "wb") as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((out / max(1.0, np.abs(out).max()) * 32000).astype("<i2").tobytes())
    return path


def level(path, goal=-14.5):
    """One fixed gain to reach the loudness people expect online, and a limiter for the few peaks above it."""
    run = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True)
    now = float(run.stderr.split("Integrated loudness:")[1].split("I:")[1].split("LUFS")[0])
    return "volume=%.2fdB,alimiter=limit=0.84:attack=2:release=60:level=false" % (goal - now)


def pipe(args, shots, step=1):
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", str(FPS / step), "-i", "-"] + args, stdin=subprocess.PIPE)
    for k, f in enumerate(frames(shots)):
        if k % step == 0:
            p.stdin.write(f.tobytes())
    p.stdin.close()
    if p.wait():
        sys.exit("ffmpeg failed")


def mp4():
    out = os.path.join(MEDIA, "trailer.mp4")
    sound = soundtrack()
    pipe(["-i", sound, "-map", "0:v", "-map", "1:a", "-vf", "scale=1440:810:flags=neighbor,format=yuv420p",
          "-c:v", "libx264", "-preset", "slow", "-tune", "animation", "-crf", "29", "-maxrate", "1500k", "-bufsize", "4M", "-af", level(sound),
          "-ar", str(RATE), "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", "-shortest", out], CUT["shots"])
    print("trailer.mp4 %.1f MB" % (os.path.getsize(out) / 1e6))


def gif():
    out = os.path.join(MEDIA, "trailer.gif")
    shots = CUT.get("gif") or CUT["shots"]
    pipe(["-vf", "split[a][b];[a]palettegen=max_colors=%d:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" % CUT.get("gif_colors", 96),
          "-loop", "0", out], shots, 4)
    print("trailer.gif %.1f MB, %.1f s" % (os.path.getsize(out) / 1e6, sum(s["len"] for s in shots) / FPS))


def stills():
    for name, take, i in CUT.get("stills", []):
        Image.fromarray(grab(take, i)).resize((W * 3, H * 3), 0).save(os.path.join(MEDIA, name + ".png"), optimize=True)
        print(name + ".png")


if __name__ == "__main__":
    os.makedirs(MEDIA, exist_ok=True)
    for what in sys.argv[1:] or ["mp4", "gif", "stills"]:
        {"mp4": mp4, "gif": gif, "stills": stills}[what]()
