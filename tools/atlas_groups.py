#!/usr/bin/env python3
"""Satu baris per kelompok animasi (nama tanpa nomor akhir) dari atlas TexturePacker, frame sejajar di dasar kanvas.

Pemakaian: python3 tools/atlas_groups.py Atlas.plist keluar.png [skala=2] [tinggi_maks=120]
Berguna untuk melihat urutan frame tiap animasi dan ukuran kanvasnya.
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from atlas_sheet import load_frames  # noqa: E402

plist, outp = sys.argv[1], sys.argv[2]
scale = float(sys.argv[3]) if len(sys.argv) > 3 else 2.0
maxh = int(sys.argv[4]) if len(sys.argv) > 4 else 120
fr = load_frames(plist)
groups = defaultdict(list)
for n in sorted(fr):
    g = re.sub(r"_?\d+\.png$", "", n)
    groups[g].append(n)
rows = []
for g, names in groups.items():
    ims = []
    for n in names:
        im = fr[n]
        k = min(scale, maxh / im.height)
        ims.append(im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.NEAREST if k >= 1 else Image.LANCZOS))
    rows.append((g, names, ims))
W = max(sum(i.width + 6 for i in r[2]) for r in rows) + 10
H = sum(max(i.height for i in r[2]) + 18 for r in rows) + 10
sheet = Image.new("RGBA", (min(W, 2600), H), (70, 70, 70, 255))
dr = ImageDraw.Draw(sheet)
y = 4
for g, names, ims in rows:
    h = max(i.height for i in ims)
    dr.text((4, y), "%s  (%d frame, kanvas %dx%d)" % (re.sub(r"^LongJuan_", "", g), len(ims), fr[names[0]].width, fr[names[0]].height), fill="yellow")
    x = 4
    for n, im in zip(names, ims):
        sheet.paste(im, (x, y + 14 + h - im.height), im)
        dr.text((x, y + 14 + h - 10), n[-7:-4], fill="cyan")
        x += im.width + 6
    y += h + 18
sheet.convert("RGB").save(outp)
print(len(rows), "kelompok ->", outp, sheet.size)
