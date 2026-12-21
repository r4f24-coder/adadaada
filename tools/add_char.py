#!/usr/bin/env python3
"""Tambah karakter baru ke characters/<id>/ dari file atlas (.plist + .png) milikmu.

Pemakaian:
  python3 tools/add_char.py <id> Atlas.plist Atlas.png [Skill.plist Skill.png] [--name NAMA] [--color #rrggbb]

Yang dilakukan:
  - menyalin atlas ke characters/<id>/ (nama file asli dipertahankan),
  - memeriksa ukuran gambar cocok dengan plist dan menyebut file yang tidak berpasangan,
  - mendeteksi awalan animasi (Idle, Walk, NAttack, Skill01.., Hurt, KnockDown) dan menulis <id>.json,
  - menyalin kerangka jurus ke <id>.gd (sunting jurusnya di sana).
Atlas pertama = sprite karakter, atlas kedua (opsional) = efek jurus (stats.fx_plist).
"""
import argparse
import json
import re
import shutil
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    Image = None

ROOT = Path(__file__).resolve().parent.parent


def frames_of(plist: Path):
    t = plist.read_text(encoding="utf-8", errors="replace")
    size = re.search(r"<key>size</key>\s*<string>\{(\d+),(\d+)\}", t)
    tex = re.search(r"<key>textureFileName</key>\s*<string>([^<]*)", t)
    names = re.findall(r"<key>([^<]+?\.png)</key>\s*<dict>", t)
    return names, (tuple(map(int, size.groups())) if size else None), (tex.group(1) if tex else None)


def prefix_groups(names):
    g = {}
    for n in names:
        m = re.match(r"^(.*?_)(\d+)\.png$", n)
        if m:
            g.setdefault(m.group(1), []).append(n)
    return g


def pick(groups, *keys):
    for p in sorted(groups):
        low = p.lower()
        if any(k in low for k in keys):
            return p
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("id")
    ap.add_argument("files", nargs="+", help="plist dan png (pasangan: nama sama, atau urut plist png plist png)")
    ap.add_argument("--name", default=None)
    ap.add_argument("--color", default="#3b6ea5")
    a = ap.parse_args()

    cid = re.sub(r"[^a-z0-9_]", "", a.id.lower())
    dest = ROOT / "characters" / cid
    plists = [Path(f) for f in a.files if f.lower().endswith(".plist")]
    pngs = [Path(f) for f in a.files if f.lower().endswith(".png")]
    if not plists or len(plists) != len(pngs):
        print("Butuh pasangan .plist + .png (jumlahnya harus sama).")
        return 1
    dest.mkdir(parents=True, exist_ok=True)

    sheets = []
    for pl in plists:
        names, size, tex = frames_of(pl)
        png = next((p for p in pngs if tex and p.name == tex), None) or next((p for p in pngs if p.stem == pl.stem), None)
        if png is None:
            print(f"PERINGATAN: gambar untuk {pl.name} tidak ketemu (plist minta {tex}).")
            return 1
        if Image is not None and size is not None:
            real = Image.open(png).size
            if real != size:
                print(f"GALAT: {png.name} berukuran {real} tetapi {pl.name} mengharapkan {size}. File tidak berpasangan.")
                return 1
        shutil.copy(pl, dest / pl.name)
        shutil.copy(png, dest / (tex or png.name))
        sheets.append((pl.name, names))
        print(f"OK  {pl.name}: {len(names)} frame, ukuran gambar cocok")

    main_names = sheets[0][1]
    g = prefix_groups(main_names)
    anim = {}
    p = pick(g, "idle");   anim["idle"] = {"prefix": p, "fps": 6, "loop": True} if p else None
    p = pick(g, "walk", "run"); anim["walk"] = {"prefix": p, "fps": 12, "loop": True} if p else None
    p = pick(g, "nattack", "attack"); anim["attack1"] = {"prefix": p} if p else None
    skills = sorted(k for k in g if re.search(r"skill\d+", k.lower()))
    for i, k in enumerate(skills[:4]):
        anim[["skill1", "skill2", "skill3", "ultimate"][i]] = {"prefix": k}
    p = pick({k: v for k, v in g.items() if "air" not in k.lower()}, "hurt"); anim["hurt"] = {"prefix": p} if p else None
    kd = pick(g, "knockdown", "down")
    if kd:
        fr = sorted(g[kd])
        anim["down"] = {"frames": fr}
        anim["dead"] = {"frames": fr[:3]}
    anim = {k: v for k, v in anim.items() if v}

    cfg = {
        "name": (a.name or cid).upper(), "desc": "", "color": a.color, "accent": "#f2c14e",
        "sheets": [{"plist": f"res://characters/{cid}/{sheets[0][0]}"}],
        "stats": {"hp": 400, "speed": 220, "nattack_damage": 20},
        "scale": 2.0, "anchor": [0.5, 1.0], "offset": [0, 0], "faces_right": True, "rotate_back": "ccw",
        "animations": anim,
    }
    if len(sheets) > 1:
        cfg["stats"]["fx_plist"] = f"res://characters/{cid}/{sheets[1][0]}"
    (dest / f"{cid}.json").write_text(json.dumps(cfg, indent=2, ensure_ascii=False), encoding="utf-8")
    gd = dest / f"{cid}.gd"
    if not gd.exists():
        shutil.copy(ROOT / "characters" / "_template" / "template.gd", gd)

    print(f"\ncharacters/{cid}/ siap. Animasi terdeteksi: {', '.join(anim)}")
    print("Periksa/atur: <id>.json (stats, fps) dan <id>.gd (jurus). Lalu commit dan push.")
    miss = [k for k in ("idle", "walk", "attack1", "skill1", "skill2", "skill3", "ultimate", "hurt", "down") if k not in anim]
    if miss:
        print("Tidak terdeteksi (isi manual di json bila perlu):", ", ".join(miss))
    return 0


if __name__ == "__main__":
    sys.exit(main())
