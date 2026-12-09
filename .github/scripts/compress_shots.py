#!/usr/bin/env python3
"""Shrinks screenshots: PNG -> small JPEG (max 640 px wide). usage: compress_shots.py <dir>"""
import glob
import os
import sys
from PIL import Image

d = sys.argv[1]
before = after = 0
for f in sorted(glob.glob(os.path.join(d, "*.png"))):
    before += os.path.getsize(f)
    im = Image.open(f).convert("RGB")
    if im.width > 640:
        im = im.resize((640, int(im.height * 640 / im.width)), Image.LANCZOS)
    out = f[:-4] + ".jpg"
    im.save(out, "JPEG", quality=55, optimize=True)
    after += os.path.getsize(out)
    os.remove(f)
rep = os.path.join(d, "report.md")
if os.path.exists(rep):
    t = open(rep, encoding="utf-8").read().replace(".png", ".jpg")
    open(rep, "w", encoding="utf-8").write(t)
print("screenshots: %.1f MB -> %.2f MB" % (before / 1e6, after / 1e6))
