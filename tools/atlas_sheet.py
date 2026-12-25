#!/usr/bin/env python3
"""Lembar kontak berlabel dari sebuah atlas TexturePacker (plist+png), untuk memeriksa frame sebelum menyusun animasi.

Pemakaian: python3 tools/atlas_sheet.py Atlas.plist keluar.png [lebar_sel=150] [kolom=8]
Tiap sel menampilkan frame penuh (ukuran sourceSize), garis hijau = bawah kanvas, nama dipendekkan.
"""
import plistlib
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def nums(s):
    return [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", s)]


def load_frames(plist_path):
    plist_path = Path(plist_path)
    d = plistlib.load(open(plist_path, "rb"))
    img = Image.open(plist_path.with_suffix(".png")).convert("RGBA")
    out = {}
    for name, v in d["frames"].items():
        f, ss, sc = nums(v["frame"]), nums(v["sourceSize"]), nums(v["sourceColorRect"])
        if f[2] == 0 or f[3] == 0:
            continue
        w, h = int(f[2]), int(f[3])
        box = (int(f[0]), int(f[1]), int(f[0]) + (h if v["rotated"] else w), int(f[1]) + (w if v["rotated"] else h))
        reg = img.crop(box)
        if v["rotated"]:
            reg = reg.rotate(90, expand=True)
        canvas = Image.new("RGBA", (int(ss[0]), int(ss[1])), (0, 0, 0, 0))
        canvas.paste(reg, (int(sc[0]), int(sc[1])))
        out[name] = canvas
    return out


if __name__ == "__main__":
    plist, outp = sys.argv[1], sys.argv[2]
    cw = int(sys.argv[3]) if len(sys.argv) > 3 else 150
    cols = int(sys.argv[4]) if len(sys.argv) > 4 else 8
    fr = load_frames(plist)
    names = sorted(fr)
    ch = cw + 16
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cw, rows * ch), (70, 70, 70, 255))
    dr = ImageDraw.Draw(sheet)
    for i, n in enumerate(names):
        im = fr[n]
        k = min(1.0, (cw - 4) / im.width, (cw - 4) / im.height)
        if k < 1.0:
            im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
        else:
            z = min(3, int((cw - 4) / im.width), int((cw - 4) / im.height))
            if z > 1:
                im = im.resize((im.width * z, im.height * z), Image.NEAREST)
        x, y = (i % cols) * cw, (i // cols) * ch
        sheet.paste(im, (x + (cw - im.width) // 2, y + 14 + (cw - im.height)), im)
        dr.text((x + 2, y + 1), re.sub(r"^LongJuan_", "", n).replace(".png", "")[-22:], fill="white")
    sheet.convert("RGB").save(outp)
    print(len(names), "frame ->", outp)
