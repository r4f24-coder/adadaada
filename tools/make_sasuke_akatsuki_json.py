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


def body(act, count):
    return {"frames": anims[act]["frames"][:count], "fps": 16, "loop": False}


# pukulan 4 (tancap pedang) digeser jauh di kanvas aslinya: dipusatkan ke badan supaya tidak meloncat mundur
for name in anims["NAttack_Stage5"]["frames"]:
    data = plistlib.load(open(DIR / "YingZuo_NormalAttack.plist", "rb"))["frames"][name]
    x, y, rw, rh = nums(data["sourceColorRect"])
    # saat pedang menancap (frame 3-7) pedang harus diam di tempat
    anchors[name][0] = 51.5 if 3 <= int(name[-7:-4]) <= 7 else x + rw / 2.0

# telapak kaki frame jurus (kanvasnya tidak sejajar dengan idle)
for name in anims["Skill1"]["frames"][:16]:
    anchors[name][1] = 67.0
for name in anims["Skill1_Slide"]["frames"]:
    anchors[name][1] = 82.0 if name.endswith("_007.png") else 85.0
for name, y in zip(anims["Scroll_Summon"]["frames"], (85.0, 48.0, 86.0)):
    anchors[name][1] = y

for name in anims["Ultimate"]["frames"][:9]:
    anchors[name][0] = 20.0   # badan tidak di tengah kanvas 44x58

# animasi permainan (nama huruf kecil): hanya frame badan; tebasan dan petir digambar lightning_fx.gd
anims.update({
    "walk": {"frames": anims["Walk"]["frames"], "fps": 12, "loop": True},
    "hurt": body("Hurt", 2),
    "down": body("KnockDown", 8),
    "dead": body("Dead", 4),
    "grabbed": body("GrabHurt", 2),
    "skill1": {"frames": anims["Skill1_Slide"]["frames"], "fps": 14, "loop": False},
    "skill2": body("Skill1", 16),
    # frame 1-9 aksi Ultimate (0,86 detik), lalu frame 9 ditahan selama sorotan mata
    "skill3": {"frames": anims["Ultimate"]["frames"][:9] + [anims["Ultimate"]["frames"][8]] * 15, "fps": 10, "loop": False},
    "ultimate": body("Scroll_Summon", 3),
    "ride": {"frames": [anims["Scroll_Summon"]["frames"][1]], "fps": 8, "loop": True},
    "jump": {"frames": [anims["Walk"]["frames"][1]], "fps": 8, "loop": True},   # "Fall" tampak seperti tumbang
    "attack1": body("NAttack_Stage1", 6),
    "attack2": body("NAttack_Stage2", 6),
    "attack3": body("NAttack_Stage3", 9),
    # frame 4-7 (pedang menancap) diulang supaya musuh sempat terlihat tertusuk
    "attack4": {"frames": anims["NAttack_Stage5"]["frames"][:7] + anims["NAttack_Stage5"]["frames"][3:7]
                + anims["NAttack_Stage5"]["frames"][7:13], "fps": 16, "loop": False},
})

stats = {
    "hp": 320, "speed": 275, "nattack_damage": 15, "attack_step": 45,
    "combo_hits": 4,
    "hit_spark": False,
    "atk_dur": [0.36, 0.36, 0.46, 0.9],
    "atk_hit": [0.15, 0.16, 0.18, 0.28],
    "atk_mult": [1.0, 1.0, 1.2, 2.0],
    "atk_reach": [135, 140, 170, 140], "atk_back": 45,
    "fx_plists": [RES + "YingZuo_%s.plist" % p for p in ("NormalAttack", "Skill1", "Skill2", "Combo", "Ultimate", "Fx")] + [RES + "Ying.plist", "res://characters/tatsumaki/LongJuan_Fx.plist"],
}

cfg = {
    "name": "SASUKE AKATSUKI",
    "stats": stats,
    "desc": "Pedang, petir, api hitam",
    "color": "#2b2d3a",
    "accent": "#7a1f2b",
    "sheets": [{"plist": RES + "YingZuo_%s.plist" % p} for p in PL],
    "scale": 3.0,   # sprite aslinya kecil; 3x (bilangan bulat, tetap tajam) setara ninja lain
    "faces_right": True,
    "display_height": 160,
    "use_plist_offset": False,
    "frame_anchors": anchors,
    # frame salto (skill 1) digambar lebih besar daripada idle: dikecilkan supaya badannya sama
    "frame_scales": {name: 0.7 if name.endswith("_007.png") else 0.62 for name in anims["Skill1_Slide"]["frames"]} | {name: 0.62 for name in anims["Scroll_Summon"]["frames"][0::2]},
    "animations": anims,
}
(DIR / "sasuke_akatsuki.json").write_text(json.dumps(cfg, indent=1) + "\n", encoding="utf-8")
n = 0
for k in anims:
    if k != k.lower():
        n += 1
        print(n, k, len(anims[k]["frames"]), anims[k]["sheet"])
print(len(anchors), "frame")
