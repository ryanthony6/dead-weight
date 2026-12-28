"""Records takes: real play from a throwaway copy of the game, frame by frame, with sound.

    python record.py [--game PATH] take[:seed][,flag=value...] ...

--game makes a fresh copy first. Each take ends up in TRAILER_WORK/takes/<take>_<seed>/ as f00000000.png, f.wav and log.json (which frame saw what).
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GODOT = os.environ.get("GODOT", "godot")
WORK = os.environ.get("TRAILER_WORK", os.path.join(tempfile.gettempdir(), "dead-weight-trailer"))

# How each take is set up: the game's own dev flags (see scripts/dev.gd), and how many frames to roll.
TAKES = json.load(open(os.path.join(HERE, "takes.json"), encoding="utf8"))


def copy_game(source):
    """A copy with the director switched on and its own save folder."""
    to = os.path.join(WORK, "game")
    os.makedirs(to, exist_ok=True)
    for part in ("assets", "scenes", "scripts"):
        shutil.copytree(os.path.join(source, part), os.path.join(to, part), dirs_exist_ok=True)
    text = open(os.path.join(source, "project.godot"), encoding="utf8").read()
    text = text.replace('config/name="Dead Weight"', 'config/name="Dead Weight Trailer"')
    if "Director=" not in text:
        text = text.replace("[autoload]\n", '[autoload]\n\nDirector="*res://director.gd"', 1)
    open(os.path.join(to, "project.godot"), "w", encoding="utf8", newline="\n").write(text)
    shutil.copy(os.path.join(HERE, "director.gd"), to)
    for _ in range(2):  # the first pass learns the class names, the second is clean
        run = subprocess.run([GODOT, "--headless", "--path", to, "--import"], capture_output=True, text=True, errors="replace")
    bad = [l for l in (run.stdout + run.stderr).splitlines() if "SCRIPT ERROR" in l]
    if bad:
        sys.exit("\n".join(bad))


def record(take, seed, extra=()):
    spec = TAKES[take]
    out = os.path.join(WORK, "takes", "%s_%s" % (take, seed))
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    flags = ["--take=" + take, "--seed=%s" % seed, "--notutorial", "--nohints", "--frames=%d" % spec["frames"],
             "--log=" + os.path.join(out, "log.json").replace("\\", "/")] + ["--" + f for f in spec.get("flags", [])] + ["--" + f for f in extra]
    if spec.get("title"):
        flags = [f for f in flags if f.startswith(("--take", "--seed", "--frames", "--log"))]
    cmd = [GODOT, "--path", os.path.join(WORK, "game"), "--position", "-3000,-3000", "--resolution", "960x540",
           "--fixed-fps", "60", "--disable-vsync", "--write-movie", os.path.join(out, "f.png"), "--"] + flags
    run = subprocess.run(cmd, capture_output=True, text=True, errors="replace")
    for line in sorted(set((run.stdout + run.stderr).splitlines())):
        if "SCRIPT ERROR" in line or "ERROR: Condition" in line or line.lstrip().startswith("at: res"):
            print("   ", line)
    log = os.path.join(out, "log.json")
    seen = json.load(open(log)) if os.path.exists(log) else []
    print("%s_%s: %d frames | %s" % (take, seed, len([f for f in os.listdir(out) if f.endswith(".png")]),
                                    " ".join("%d:%s" % (a, b) for a, b in seen)[:1500]), flush=True)
    return out


def main():
    argv = sys.argv[1:]
    if argv and argv[0] == "--game":
        copy_game(argv[1])
        argv = argv[2:]
    for a in argv:
        head, *extra = a.split(",")
        take, _, seed = head.partition(":")
        record(take, seed or TAKES[take].get("seed", 1), extra)


if __name__ == "__main__":
    main()
