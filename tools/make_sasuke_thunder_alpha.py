#!/usr/bin/env python3
"""Jadikan latar hitam frame petir skill 2 Sasuke (YingZuo_Skill1 018-020 dan 043-048) transparan:
alpha = kecerahan piksel, warnanya dikembalikan. Aman dijalankan berulang (frame yang sudah transparan dilewati)."""
import plistlib
import re
from pathlib import Path

from PIL import Image

DIR = Path(__file__).resolve().parent.parent / "characters" / "_sasuke_akatsuki"
FRAMES = [18, 19, 20, 43, 44, 45, 46, 47, 48]

data = plistlib.load(open(DIR / "YingZuo_Skill1.plist", "rb"))["frames"]
atlas = Image.open(DIR / "YingZuo_Skill1.png").convert("RGBA")
for i in FRAMES:
    f = data["YingZuo_Skill1_%03d.png" % i]
    x, y, w, h = [int(float(v)) for v in re.findall(r"-?[\d.]+", f["frame"])]
    box = (x, y, x + h, y + w) if f["rotated"] else (x, y, x + w, y + h)
    px = atlas.crop(box).load()
    part = atlas.crop(box)
    out = []
    # piksel hitam pekat yang masih solid = belum diproses
    if not any(a > 200 and max(r, g, b) < 12 for r, g, b, a in part.getdata()):
        continue
    for r, g, b, a in part.getdata():
        light = max(r, g, b)
        if light == 0:
            out.append((0, 0, 0, 0))
        else:
            out.append((r * 255 // light, g * 255 // light, b * 255 // light, a * light // 255))
    part.putdata(out)
    atlas.paste(part, box[:2])
atlas.save(DIR / "YingZuo_Skill1.png", optimize=True)
