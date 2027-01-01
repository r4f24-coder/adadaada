#!/usr/bin/env python3
"""Buat characters/_sasuke_akatsuki/sasuke_akatsuki.json dari atlas YingZuo_*.plist (uji di TES NINJA).
Titik kaki = tengah kanvas + 27 px (idle); Walk memakai telapak tiap frame."""
import json
import plistlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIR = ROOT / "characters" / "_sasuke_akatsuki"
RES = "res://characters/_sasuke_akatsuki/"
PL = ["Basic", "NormalAttack", "Skill1", "Skill2", "Combo", "Ultimate", "Damage", "Fx"]
FEET = 27.0


def nums(s):
    return [float(x) for x in re.findall(r"-?[\d.]+", s)]


anims, anchors = {}, {}
for p in PL:
    data = plistlib.load(open(DIR / ("YingZuo_%s.plist" % p), "rb"))["frames"]
    for name in sorted(data):
        act = re.sub(r"_\d+\.png$", "", name[len("YingZuo_"):])
        a = anims.setdefault(act, {"frames": [], "fps": 10, "loop": True, "sheet": p})
        assert a["sheet"] == p, "nama aksi ganda: " + act
        a["frames"].append(name)
        w, h = nums(data[name]["sourceSize"])
        x, y, rw, rh = nums(data[name]["sourceColorRect"])
        anchors[name] = [w / 2.0, y + rh if act == "Walk" else h / 2.0 + FEET]
anims["idle"] = {"frames": anims["Idle"]["frames"], "fps": 8, "loop": True}

cfg = {
    "name": "SASUKE AKATSUKI",
    "desc": "Pedang, petir, api hitam",
    "color": "#2b2d3a",
    "accent": "#7a1f2b",
    "sheets": [{"plist": RES + "YingZuo_%s.plist" % p} for p in PL],
    "scale": 2.0,
    "faces_right": True,
    "display_height": 160,
    "use_plist_offset": False,
    "frame_anchors": anchors,
    "animations": anims,
}
(DIR / "sasuke_akatsuki.json").write_text(json.dumps(cfg, indent=1) + "\n", encoding="utf-8")
n = 0
for k in anims:
    if k != k.lower():
        n += 1
        print(n, k, len(anims[k]["frames"]), anims[k]["sheet"])
print(len(anchors), "frame")
