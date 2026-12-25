#!/usr/bin/env python3
"""Buat characters/madara/madara.json dari atlas Madara (frame, animasi, titik pijak kaki per frame).

Pemakaian:  python3 tools/make_madara_json.py
Titik pijak kaki (frame_anchors) dihitung dari piksel: dasar = baris piksel paling bawah yang bukan api/kubah biru,
x = tengah kanvas (kecuali frame gunbai, lihat X_OVERRIDE). Frame yang melayang diangkat (LIFT).
"""
import json
import plistlib
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DIR = ROOT / "characters" / "madara"


def nums(s):
    return [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", s)]


def load_frames(plist_name, png_name):
    d = plistlib.load(open(DIR / plist_name, "rb"))
    img = Image.open(DIR / png_name).convert("RGBA")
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


def base_row(im):
    """Baris paling bawah milik badan (bukan api jingga atau kubah chakra biru)."""
    a = np.array(im)
    r, g, b, al = (a[..., i].astype(int) for i in range(4))
    fire = (r > 180) & (g > 90) & (b < 140)
    blue = (b > 200) & (r < 120)
    body = (al > 40) & ~fire & ~blue
    ys = np.where(body.any(axis=1))[0]
    return int(ys.max()) + 1 if len(ys) else im.height


frames = {}
frames.update(load_frames("Madara.plist", "Madara.png"))
frames.update(load_frames("MadaraSkl.plist", "MadaraSkl.png"))


def seq(prefix, a, b):
    return ["%s%02d.png" % (prefix, i) for i in range(a, b + 1)]


ANIMS = {
    "idle": {"frames": seq("Madara_Idle_", 1, 6), "fps": 6, "loop": True},
    "walk": {"frames": seq("Madara_Walk_", 1, 6), "fps": 10, "loop": True},
    "jump": {"frames": seq("Madara_Float_", 1, 3), "fps": 8, "loop": False},
    "attack1": {"frames": seq("Madara_NAttack_", 1, 3)},
    "attack2": {"frames": seq("Madara_NAttack_", 4, 7)},
    "attack3": {"frames": seq("Madara_NAttack_", 8, 13)},
    "skill1": {"frames": seq("Madara_Skill01_", 1, 10)},                                  # Katon: bola api besar
    "skill2": {"frames": seq("Madara_Skill06_", 1, 12)},                                  # tendang + Mokuton
    "skill3": {"frames": seq("Madara_Skill04_", 1, 3) + seq("Madara_Skill02_", 1, 3)},    # segel tangan (S3 meteor)
    "ultimate": {"frames": seq("Madara_Skill03_", 1, 11)},                                # kubah chakra biru, lalu mode Susanoo
    "hurt": {"frames": seq("Madara_Hurt_", 1, 2)},
    "down": {"frames": ["Madara_KnockDown_01.png", "Madara_KnockDown_02.png", "Madara_KnockDown_03.png", "Madara_KnockDown_05.png"]},
    "dead": {"frames": seq("Madara_KnockDown_", 1, 3)},
}

# titik x kaki untuk frame yang badannya tidak di tengah kanvas (frame gunbai 185x147: badan di kanan gunbai)
X_OVERRIDE = {"Madara_NAttack_10.png": 84, "Madara_NAttack_11.png": 84, "Madara_NAttack_12.png": 84, "Madara_NAttack_13.png": 84}
# frame melayang: titik pijak diturunkan (sprite tampil lebih tinggi dari tanah), dalam piksel gambar
LIFT = {"Madara_Float_01.png": 16, "Madara_Float_02.png": 22, "Madara_Float_03.png": 22}
for i in range(5, 10):
    LIFT["Madara_Skill06_%02d.png" % i] = 12

anchors = {}
# walk: titik pijak SAMA untuk semua frame (garis tanah tetap), supaya naik-turun badan
# dan ayunan kaki dari animasi aslinya tidak hilang (kalau tiap frame dipaku ke kaki terendahnya, jalannya jadi pincang)
for key in ("walk",):
    fr = ANIMS[key]["frames"]
    gy = max(base_row(frames[n]) for n in fr)
    if key == "walk":
        # (idle tidak di sini: tiap frame idle dipaku ke kaki terendahnya sendiri supaya kaki tidak goyang naik-turun)
        # badan atas dibuat stabil: titik pijak x mengikuti pusat badan atas tiap frame (ayunan kaki tetap terlihat)
        cxs = {}
        for n in fr:
            al = np.array(frames[n])[..., 3] > 40
            ys, xs = np.where(al[: int(al.shape[0] * 0.6)])
            cxs[n] = float(xs.mean())
        mean = sum(cxs.values()) / len(cxs)
        for n in fr:
            anchors[n] = [round(frames[n].width / 2.0 + cxs[n] - mean, 1), float(gy)]
        continue
    for n in fr:
        anchors[n] = [frames[n].width / 2.0, float(gy)]
for a in ANIMS.values():
    for n in a["frames"]:
        if n in anchors:
            continue
        im = frames[n]
        x = X_OVERRIDE.get(n, im.width / 2.0)
        y = base_row(im) + LIFT.get(n, 0)
        anchors[n] = [round(x, 1), float(y)]

cfg = {
    "name": "MADARA",
    "desc": "Api, kayu, meteor, Susanoo",
    "color": "#7b2d8e",
    "accent": "#3fa7ff",
    "sheets": [
        {"plist": "res://characters/madara/Madara.plist"},
        {"plist": "res://characters/madara/MadaraSkl.plist"},
    ],
    "stats": {
        "hp": 450, "speed": 240, "nattack_damage": 22, "attack_step": 40,
        "skill1_cost": 25, "skill1_damage": 65, "skill1_range": 330,
        "skill2_cost": 40, "skill2_damage": 70, "skill2_kick_damage": 40, "skill2_range": 340, "skill2_root": 2.0,
        "skill2_dash": 760, "skill2_target_range": 750, "skill2_duration": 1.6,
        "skill3_cost": 45, "skill3_damage": 85, "skill3_radius": 450, "skill3_pull": 380, "skill3_duration": 2.2,
        "ultimate_cost": 100, "ultimate_duration": 1.6, "ultimate_range": 600,
        "susanoo_time": 60, "susanoo_mult": 1.3, "susanoo_slash_damage": 30, "susanoo_slash_reach": 720, "susanoo_scale": 1.8,
        "fx_plist": "res://characters/madara/Madara_Skill.plist",
        "fx_plists": ["res://characters/madara/Madara.plist"],
    },
    "scale": 2.0,
    "anchor": [0.5, 1.0],
    "offset": [0, 0],
    "faces_right": True,
    "rotate_back": "ccw",
    "display_height": 190,
    "use_plist_offset": False,
    "frame_anchors": anchors,
    "animations": ANIMS,
}
(DIR / "madara.json").write_text(json.dumps(cfg, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
missing = [n for a in ANIMS.values() for n in a["frames"] if n not in frames]
print("frame_anchors:", len(anchors), "| frame hilang:", missing or "tidak ada")
