"""Ubah GIF/PNG kiriman jadi aset game: avatar (strip kotak 128 px, 10 fps), banner gacha (6x5 frame 800x404), thumb, fragmen.
Pakai: python3 -I tools/make_profile_assets.py avatar <id> <gif> <pusat_x 0..1> <frame_diam 0..1>
       python3 -I tools/make_profile_assets.py banner <id> <gif> | fragment <id> <png>"""
import sys
from PIL import Image

OUT = "modes/tower/images/"


def frames(path):
    im = Image.open(path)
    out, t = [], 0
    for k in range(im.n_frames):
        im.seek(k)
        t += im.info.get("duration", 100) or 100
        out.append((t, im.convert("RGB")))
    return out


def square(f, cx):
    w, h = f.size
    s = min(w, h)
    x = max(0, min(w - s, int(cx * w - s / 2)))
    y = (h - s) // 2
    return f.crop((x, y, x + s, y + s))


mode, ident, src = sys.argv[1:4]
if mode == "avatar":
    cx, still = float(sys.argv[4]), float(sys.argv[5])
    fr = frames(src)
    total = fr[-1][0]
    n = max(1, round(total / 100))
    strip = Image.new("RGBA", (128 * n, 128))
    for i in range(n):
        f = next(img for t, img in fr if t > i * 100 or t == total)
        strip.paste(square(f, cx).resize((128, 128), Image.LANCZOS), (128 * i, 0))
    strip.save(OUT + "avatar_%s_anim.png" % ident, optimize=True)
    square(fr[int(still * (len(fr) - 1))][1], cx).resize((256, 256), Image.LANCZOS).save(OUT + "avatar_%s.png" % ident, optimize=True)
    print(ident, n, "frame")
elif mode == "banner":
    fr = frames(src)
    sheet = Image.new("RGB", (800 * 6, 404 * 5))
    cells = []
    for i in range(30):
        f = fr[i * len(fr) // 30][1]
        w, h = f.size
        ch = int(w * 404 / 800)
        y = int((h - ch) * 0.25)   # pangkas lebih banyak di bawah supaya kepala tidak terpotong
        cells.append(f.crop((0, y, w, y + ch)).resize((800, 404), Image.LANCZOS))
        sheet.paste(cells[-1], (800 * (i % 6), 404 * (i // 6)))
    sheet.save(OUT + "gacha/banner_%s.jpg" % ident, quality=85)
    cells[0].resize((200, 101), Image.LANCZOS).save(OUT + "gacha/thumb_%s.jpg" % ident, quality=88)
elif mode == "fragment":
    Image.open(src).convert("RGBA").resize((160, 160), Image.LANCZOS).save(OUT + "fragment_%s.png" % ident, optimize=True)
