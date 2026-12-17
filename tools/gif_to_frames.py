#!/usr/bin/env python3
"""Ubah GIF menjadi urutan PNG untuk cut-in (Godot tidak memutar .gif).

Pemakaian:
    python3 tools/gif_to_frames.py animasi.gif characters/hiruzen/fx/ultimate [prefix]

Hasil: characters/hiruzen/fx/ultimate/f_001.png, f_002.png, ... dan fps yang disarankan.
Butuh Pillow:  pip install pillow
Tanpa Python, bisa dengan ffmpeg:
    ffmpeg -i animasi.gif -vsync 0 characters/hiruzen/fx/ultimate/f_%03d.png
"""
import os
import sys

from PIL import Image, ImageSequence


def main() -> None:
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    src, out_dir = sys.argv[1], sys.argv[2]
    prefix = sys.argv[3] if len(sys.argv) > 3 else "f_"
    os.makedirs(out_dir, exist_ok=True)
    im = Image.open(src)
    total_ms = 0
    n = 0
    for frame in ImageSequence.Iterator(im):
        n += 1
        total_ms += frame.info.get("duration", 100) or 100
        frame.convert("RGBA").save(os.path.join(out_dir, "%s%03d.png" % (prefix, n)))
    fps = round(n / (total_ms / 1000.0), 1) if total_ms else 12
    print("%d frame disimpan di %s. fps yang disarankan: %s" % (n, out_dir, fps))


if __name__ == "__main__":
    main()
