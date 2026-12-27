#!/usr/bin/env python3
"""Buat characters/_kurotsuchi/kurotsuchi.json dari atlas HeiTuDaRen_*.plist (SEMUA aksi, untuk diuji di layar TES NINJA).
Titik kaki tiap frame = tengah kanvas + 39 px (idle: kanvas 48x78, kaki di dasar kanvas), dipasang lewat frame_anchors."""
import json
import plistlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIR = ROOT / "characters" / "_kurotsuchi"
RES = "res://characters/_kurotsuchi/"
PL = ["Basic", "NormalAttack", "Skill1", "Skill2", "Ultimate", "Damage"]
FEET = 39.0

anims, anchors = {}, {}
for p in PL:
    data = plistlib.load(open(DIR / ("HeiTuDaRen_%s.plist" % p), "rb"))["frames"]
    for name in sorted(data):
        act = re.sub(r"_\d+\.png$", "", name[len("HeiTuDaRen_"):])
        anims.setdefault(act, {"frames": [], "fps": 10, "loop": True, "sheet": p})["frames"].append(name)
        w, h = [float(x) for x in re.findall(r"-?[\d.]+", data[name]["sourceSize"])]
        anchors[name] = [w / 2.0, h / 2.0 + FEET]
anims["idle"] = {"frames": anims["Idle"]["frames"], "fps": 8, "loop": True}

cfg = {
    "name": "KUROTSUCHI",
    "desc": "Belum dirilis (uji sprite)",
    "color": "#8e3b46",
    "accent": "#4a1c24",
    "sheets": [{"plist": RES + "HeiTuDaRen_%s.plist" % p} for p in PL],
    "scale": 3.0,
    "faces_right": True,
    "display_height": 190,
    "use_plist_offset": False,
    "frame_anchors": anchors,
    "animations": anims,
}
(DIR / "kurotsuchi.json").write_text(json.dumps(cfg, indent=1) + "\n", encoding="utf-8")
print(len(anims) - 1, "aksi,", len(anchors), "frame")
