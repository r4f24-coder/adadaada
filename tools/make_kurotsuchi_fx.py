#!/usr/bin/env python3
"""Efek pixel-art lumpur/batu ultimate Kurotsuchi (hitam, sama dengan gelombang gelap di frame Ultimate aslinya) -> characters/kurotsuchi/fx/.
1 piksel gambar = 3 piksel game (sama dengan skala sprite). Dipakai oleh wave_spray.gd."""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "characters" / "kurotsuchi" / "fx"
LINE = (8, 7, 11, 255)
DARK = (20, 18, 25, 255)
MID = (33, 30, 40, 255)
LIGHT = (58, 52, 70, 255)
HI = (108, 98, 128, 255)


def outline(img):
    grown = img.getchannel("A").filter(ImageFilter.MaxFilter(3))
    base = Image.new("RGBA", img.size, LINE)
    base.putalpha(grown)
    return base


def poly(cx, cy, r, n, jitter, rnd, squash=1.0):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        d = r * (1.0 + rnd.uniform(-jitter, jitter))
        pts.append((cx + math.cos(a) * d, cy + math.sin(a) * d * squash))
    return pts


def clipped(mask, draw_fn):
    layer = Image.new("RGBA", mask.size)
    draw_fn(ImageDraw.Draw(layer))
    out = Image.new("RGBA", mask.size)
    out.paste(layer, (0, 0), mask)
    return out


def mud(r, seed):
    rnd = random.Random(seed)
    s = r * 2 + 6
    c = s / 2.0
    mask = Image.new("L", (s, s))
    ImageDraw.Draw(mask).polygon(poly(c, c, r, 14, 0.14, rnd), fill=255)

    def paint(d):
        d.rectangle((0, 0, s, s), fill=DARK)
        d.ellipse((c - r * 1.15, c - r * 1.35, c + r * 1.05, c + r * 0.55), fill=MID)
        d.ellipse((c - r * 0.65, c - r * 0.75, c + r * 0.1, c - r * 0.2), fill=LIGHT)
        for _ in range(max(1, r // 3)):
            x, y = c + rnd.uniform(-r, r) * 0.6, c + rnd.uniform(-r, r) * 0.6
            d.point((x, y), fill=HI)

    return clipped(mask, paint)


def rock(r, seed):
    rnd = random.Random(seed)
    s = r * 2 + 6
    c = s / 2.0
    pts = poly(c, c, r, 7, 0.28, rnd)
    mask = Image.new("L", (s, s))
    ImageDraw.Draw(mask).polygon(pts, fill=255)

    def paint(d):
        d.rectangle((0, 0, s, s), fill=DARK)
        d.polygon([pts[3], pts[4], pts[5], (c, c)], fill=LIGHT)
        d.polygon([pts[5], pts[6], (c, c)], fill=MID)
        d.polygon([pts[2], pts[3], (c, c)], fill=MID)
        d.line([pts[4], (c, c)], fill=HI)

    img = outline(clipped(mask, paint))
    img.alpha_composite(clipped(mask, paint))
    return img


def spike(w, h, seed):
    rnd = random.Random(seed)
    tip = (w * rnd.uniform(0.4, 0.65), 2)
    left = [(2, h), (w * 0.18, h * rnd.uniform(0.62, 0.72)), (w * 0.22, h * 0.5), (w * 0.38, h * rnd.uniform(0.25, 0.34))]
    right = [(w * 0.7, h * rnd.uniform(0.28, 0.4)), (w * 0.76, h * 0.55), (w * 0.92, h * rnd.uniform(0.68, 0.8)), (w - 3, h)]
    mask = Image.new("L", (w, h))
    ImageDraw.Draw(mask).polygon(left + [tip] + right, fill=255)
    ridge = (w * 0.52, h * 0.55)

    def paint(d):
        d.rectangle((0, 0, w, h), fill=MID)
        d.polygon([tip] + right + [(w * 0.55, h), ridge], fill=DARK)
        d.polygon([left[1], left[2], left[3], tip, (w * 0.34, h * 0.6)], fill=LIGHT)
        d.line([tip, left[3], left[2]], fill=HI)
        for _ in range(4):
            x, y = rnd.uniform(w * 0.2, w * 0.8), rnd.uniform(h * 0.4, h * 0.9)
            d.line([(x, y), (x + rnd.uniform(-4, 4), y + rnd.uniform(4, 9))], fill=LINE)

    body = clipped(mask, paint)
    img = outline(body)
    img.alpha_composite(body)
    return img


OUT.mkdir(exist_ok=True)
for i, r in enumerate((3, 5, 7, 9, 11, 13)):
    m = mud(r, 10 + i)
    m.save(OUT / ("mud_%d.png" % i))
    outline(m).save(OUT / ("mud_%d_line.png" % i))
for i, r in enumerate((3, 4, 6)):
    rock(r, 30 + i).save(OUT / ("rock_%d.png" % i))
for i, (w, h) in enumerate(((34, 66), (28, 48), (22, 34))):
    spike(w, h, 50 + i).save(OUT / ("spike_%d.png" % i))
print("fx Kurotsuchi:", len(list(OUT.glob("*.png"))), "gambar")
