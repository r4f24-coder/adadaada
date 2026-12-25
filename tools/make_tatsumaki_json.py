#!/usr/bin/env python3
"""Buat characters/tatsumaki/tatsumaki.json dari atlas LongJuan_*.plist (nama berkas bawaan sprite).

Pemakaian:  python3 tools/make_tatsumaki_json.py
Semua frame dipasang memakai kanvas bawaan (titik pijak = tengah-bawah kanvas), jadi tidak perlu frame_anchors.
Skrip ini juga memeriksa bahwa tiap nama frame yang dipakai benar-benar ada di salah satu atlas.
"""
import json
import plistlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIR = ROOT / "characters" / "tatsumaki"
RES = "res://characters/tatsumaki/"
PL = ["Basic", "NormalAttack", "Damage", "Skill1", "Skill2", "SubSkill", "Combo", "Ultimate_0", "Ultimate_1", "Fx"]

have = set()
for p in PL:
    have |= set(plistlib.load(open(DIR / ("LongJuan_%s.plist" % p), "rb"))["frames"].keys())


def seq(prefix, a, b):
    return ["LongJuan_%s%03d.png" % (prefix, i) for i in range(a, b + 1)]


ANIMS = {
    "idle": {"frames": seq("Idle_", 1, 7), "fps": 8, "loop": True},
    "walk": {"frames": seq("Walk_", 1, 2), "fps": 5, "loop": True},
    "jump": {"frames": seq("Walk_Fly_", 1, 2), "fps": 5, "loop": True},
    "attack1": {"frames": seq("NAttack_Stage1_", 1, 4)},
    "attack2": {"frames": seq("NAttack_Stage2_", 1, 6)},
    "attack3": {"frames": seq("NAttack_Stage4_", 1, 15)},
    # S1: sinar psikis (ring hijau di tangan, lalu melesat, sinar meluncur)
    "skill1": {"frames": seq("Skill1_Stage1_", 1, 10) + seq("Skill1_Stage2_", 1, 5)},
    # S2: serbuan kombo (melesat ke musuh, pukulan beruntun)
    "skill2": {"frames": seq("Combo_", 1, 9)},
    # S3: lengan terentang, pusaran angin dan perisai bola
    "skill3": {"frames": seq("Skill2_Stage1_", 1, 4) + seq("Skill2_Stage2_", 1, 6)},
    # ULT: bersedekap lalu mengangkat tangan memanggil meteor
    "ultimate": {"frames": seq("Fx_Ultimate_Fx_", 31, 34) + seq("Ultimate_", 1, 11)},
    "hurt": {"frames": seq("Hurt_", 1, 2)},
    "down": {"frames": seq("KnockDown_", 1, 3) + seq("KnockDown_", 5, 7)},
    "dead": {"frames": seq("Dead_", 1, 2)},
    "grabbed": {"frames": seq("GrabHurt_", 1, 2)},
}
missing = [n for a in ANIMS.values() for n in a["frames"] if n not in have]

cfg = {
    "name": "TATSUMAKI",
    "desc": "Psikokinesis: sinar, kombo, angin, meteor",
    "color": "#2ecc71",
    "accent": "#145a32",
    "sheets": [{"plist": RES + "LongJuan_%s.plist" % p} for p in PL if p != "Fx"],
    "stats": {
        "hp": 410, "speed": 235, "nattack_damage": 20, "attack_step": 30,
        "skill1_cost": 25, "skill1_damage": 60, "skill1_duration": 1.4, "skill1_speed": 900,
        "skill2_cost": 35, "skill2_hit_damage": 14, "skill2_finisher_damage": 40, "skill2_duration": 1.6,
        "skill2_dash": 950, "skill2_target_range": 750,
        "skill3_cost": 45, "skill3_damage": 42, "skill3_count": 3, "skill3_gap": 150, "skill3_duration": 1.3,
        "ultimate_cost": 100, "ultimate_duration": 2.8, "ultimate_range": 900,
        "ultimate_damage": 160, "ultimate_radius": 380, "ultimate_fall_time": 0.8,
        "fx_plist": RES + "LongJuan_Fx.plist",
        "fx_plists": [RES + "LongJuan_%s.plist" % p for p in PL if p != "Fx"],
    },
    "scale": 3.4,
    "anchor": [0.5, 1.0],
    "offset": [0, 0],
    "faces_right": True,
    "rotate_back": "ccw",
    "display_height": 190,
    "use_plist_offset": False,
    "animations": ANIMS,
}
(DIR / "tatsumaki.json").write_text(json.dumps(cfg, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print("frame hilang:", missing or "tidak ada")
