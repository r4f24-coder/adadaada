#!/usr/bin/env python3
"""Buat characters/kurotsuchi/kurotsuchi.json dari atlas HeiTuDaRen_*.plist (semua aksi + pemetaan jurus).
Titik kaki tiap frame = tengah kanvas + 39 px (idle: kanvas 48x78, kaki di dasar kanvas), dipasang lewat frame_anchors."""
import json
import plistlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIR = ROOT / "characters" / "kurotsuchi"
RES = "res://characters/kurotsuchi/"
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


def join(*acts, last=0):
    out = []
    for a in acts:
        out += anims[a]["frames"]
    return {"frames": out[:last] if last else out, "fps": 10, "loop": False}


U = anims["Ultimate"]["frames"]
for n, bottom in zip(anims["Walk"]["frames"], (39, 37, 37, 38, 38, 37)):
    anchors[n][1] = 40.0 + bottom   # kanvas jalan 80x80; telapak tiap frame menempel tanah

# animasi permainan (nama huruf kecil) = gabungan aksi mentah; dipilih pemilik lewat TES NINJA
anims.update({
    # lari meluncur: frame 2/4/6 posisi kakinya hampir sama, hanya jubah yang berkibar. Frame langkah (1,3,5)
# sengaja tidak dipakai karena tampak pincang seperti kuda berjalan.
    "walk": {"frames": [anims["Walk"]["frames"][k - 1] for k in (2, 4, 6, 4)], "fps": 9, "loop": True},
    "jump": join("Fall"),
    "hurt": join("Hurt"),
    "down": join("KnockDown"),
    "dead": join("Dead"),
    "grabbed": join("GrabHurt"),
    "attack1": join("Kong_Zhong_NAttack_Stage1"),
    "attack2": join("Kong_Zhong_NAttack_Stage2"),
    "attack3": join("Kong_Zhong_NAttack_Stage3"),
    "attack4": join("Kong_Zhong_NAttack_Stage4_Hit"),
    "skill1": join("Zhong_Yan_NAttack_Stage2", "Zhong_Yan_NAttack_Stage3", "Zhong_Yan_Skill1",
                   "Zhong_Yan_Skill1_Hit", "Zhong_Yan_Skill2"),
    "skill2": join("NAttack_Stage2", "NAttack_Stage3", "NAttack_Stage4", "Zhong_Yan_NAttack_Stage1"),
    "skill3": join("Skill1_Stage1", "Kong_Zhong_Skill1"),
    # badan frame 1-22 (frame hitam 23-43 sudah dihapus dari atlas): naik, menyembur sambil melayang, turun
    "ultimate": {"frames": U[0:10] + U[10:16] * 3 + U[16:20] * 3 + U[20:22], "fps": 14, "loop": False},
})

stats = {
    "hp": 320, "speed": 270, "nattack_damage": 15, "attack_step": 45,
    "combo_hits": 4,
    "atk_dur": [0.55, 0.38, 0.38, 0.65],
    "atk_hit": [0.24, 0.18, 0.18, 0.26],
    "atk_mult": [1.0, 1.0, 1.0, 2.0],
    "atk_reach": [130, 125, 135, 125], "atk_back": 45,
    "skill1_cost": 30, "skill1_punch": 20, "skill1_blast": 25, "skill1_slam": 45, "skill1_finish": 70,
    "skill2_cost": 30, "skill2_damage": 25, "skill2_finish": 55,
    "skill3_cost": 45, "skill3_damage": 20, "skill3_blast": 35, "skill3_finish": 70, "skill3_spin": 12,
    "ultimate_cost": 100, "ultimate_duration": 3.0, "ultimate_float": 190, "ultimate_damage": 260, "ultimate_radius": 300,
}

cfg = {
    "name": "KUROTSUCHI",
    "desc": "Tanah, cengkeraman, banting",
    "stats": stats,
    "color": "#8e3b46",
    "accent": "#4a1c24",
    "sheets": [{"plist": RES + "HeiTuDaRen_%s.plist" % p} for p in PL],
    "scale": 2.0,   # sama dengan karakter lain
    "faces_right": True,
    "display_height": 160,
    "use_plist_offset": False,
    "frame_anchors": anchors,
    "animations": anims,
}
(DIR / "kurotsuchi.json").write_text(json.dumps(cfg, indent=1) + "\n", encoding="utf-8")
print(sum(1 for a in anims if a != a.lower()), "aksi,", len(anchors), "frame")
