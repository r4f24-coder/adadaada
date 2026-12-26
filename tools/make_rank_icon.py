"""Membuat ikon tombol RANK (piala emas + pita) -> modes/tower/images/menu_rank.png (gaya sama dengan menu_shop.png). Gambar asli buatan sendiri."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
S = 4
W, H = 235 * S, 220 * S
im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
def P(*a): return [int(x * S) for x in a]
OUT = (72, 38, 8, 255)
def poly(pts, fill, w=7):
    d.polygon(P(*[c for p in pts for c in p]), fill=fill)
    d.line(P(*[c for p in pts + [pts[0]] for c in p]), fill=OUT, width=w * S // 2, joint="curve")
# pegangan
for sx in (-1, 1):
    cx = 117 + sx * 62
    d.arc(P(cx - 34, 40, cx + 34, 108), 0, 360, fill=OUT, width=22 * S // 2)
    d.arc(P(cx - 34, 40, cx + 34, 108), 0, 360, fill=(255, 196, 40, 255), width=12 * S // 2)
# cawan
cup = [(52, 28), (183, 28), (176, 92), (150, 128), (85, 128), (59, 92)]
poly(cup, (255, 200, 48, 255))
d.polygon(P(64, 34, 92, 34, 86, 112, 72, 92), fill=(255, 238, 150, 255))   # kilau
d.polygon(P(150, 34, 178, 34, 172, 92, 146, 124, 140, 124, 160, 90), fill=(226, 150, 20, 255))
d.line(P(52, 28, 183, 28), fill=OUT, width=7 * S // 2)
# bintang
cx, cy, R, r = 117, 74, 24, 10
import math
st = []
for i in range(10):
    a = -math.pi / 2 + i * math.pi / 5
    rr = R if i % 2 == 0 else r
    st.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
poly(st, (255, 250, 220, 255), 5)
# batang + alas
poly([(103, 128), (131, 128), (136, 156), (99, 156)], (240, 170, 30, 255))
poly([(78, 156), (157, 156), (165, 178), (70, 178)], (200, 120, 20, 255))
poly([(62, 178), (173, 178), (173, 192), (62, 192)], (120, 70, 22, 255))
# pita RANK
poly([(14, 168), (221, 168), (207, 190), (221, 212), (14, 212), (28, 190)], (214, 40, 40, 255), 7)
d.polygon(P(14, 168, 221, 168, 214, 176, 21, 176), fill=(240, 90, 80, 255))
f = ImageFont.truetype("/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf", 40 * S)
t = "Rank"
bb = d.textbbox((0, 0), t, font=f)
tx, ty = (W - (bb[2] - bb[0])) // 2 - bb[0], 190 * S - (bb[3] - bb[1]) // 2 - bb[1]
for ox in range(-3, 4):
    for oy in range(-3, 4):
        d.text((tx + ox * S, ty + oy * S), t, font=f, fill=OUT)
d.text((tx, ty), t, font=f, fill=(255, 226, 90, 255))
im = im.resize((235, 220), Image.LANCZOS)
im.save("modes/tower/images/menu_rank.png")
