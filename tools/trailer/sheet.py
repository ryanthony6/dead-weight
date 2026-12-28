"""Contact sheet of a take: python sheet.py <take_seed> first last step [columns] -> WORK/sheet.png"""
import os
import sys
from PIL import Image, ImageDraw
from record import WORK

name, a, b, step = sys.argv[1], *map(int, sys.argv[2:5])
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 4
frames = list(range(a, b, step))
rows = -(-len(frames) // cols)
s = Image.new("RGB", (484 * cols, 274 * rows))
d = ImageDraw.Draw(s)
for k, f in enumerate(frames):
    at = (k % cols * 484, k // cols * 274)
    s.paste(Image.open(os.path.join(WORK, "takes", name, "f%08d.png" % f)).convert("RGB"), at)
    d.text((at[0] + 220, at[1] + 2), str(f), fill=(255, 255, 0))
s.save(os.path.join(WORK, "sheet.png"))
