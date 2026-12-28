#!/usr/bin/env bash
# Build versi browser ke build/web/ (Godot 4.3, tanpa thread, bisa dipasang di GitHub Pages).
# Mengubah project.godot dan export_presets.cfg di tempat, jadi jalankan di salinan / runner CI, lalu jangan di-commit.
# Pemakaian: tools/web_build.sh <perintah godot> <nomor build>
set -euo pipefail
GODOT="${1:-godot}"
BUILD="${2:-0}"
# Web: tanpa layar pembaruan OTA (boot), dan renderer Compatibility (satu-satunya yang didukung browser).
sed -i 's#^run/main_scene=.*#run/main_scene="res://mode_select.tscn"#' project.godot
sed -i 's#^renderer/rendering_method="mobile"#renderer/rendering_method="gl_compatibility"#' project.godot
echo "{\"build\": $BUILD}" > build_info.json
rm -f save_key.json   # berkas web bisa diunduh siapa saja: kunci simpanan tidak boleh ikut
cat >> export_presets.cfg <<'P'

[preset.1]

name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.plist,*.json"
exclude_filter="server/*,tools/*"
export_path="build/web/index.html"

[preset.1.options]

variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=true
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=true
progressive_web_app/enabled=false
P
mkdir -p build/web
touch build/.gdignore
"$GODOT" --headless --import || true
# Perkecil unduhan: gambar JPG (banner, latar) disimpan lossy, bukan lossless (hemat puluhan MB). Hanya untuk web.
find . -name '*.jpg.import' -not -path './.godot/*' -exec sed -i 's#^compress/mode=0#compress/mode=1#; s#^compress/lossy_quality=.*#compress/lossy_quality=0.85#' {} +
# Banyak browser HP hanya sanggup tekstur 4096 px: gambar yang lebih besar diperkecil saat import. Hanya untuk web.
# (Gambar atlas .plist tidak boleh lebih dari 4096 px karena koordinat frame tidak ikut diperkecil.)
find . \( -name '*.png.import' -o -name '*.jpg.import' \) -not -path './.godot/*' -exec sed -i 's#^process/size_limit=0#process/size_limit=4096#' {} +
"$GODOT" --headless --import || true
"$GODOT" --headless --export-release "Web" build/web/index.html
test -s build/web/index.pck && test -s build/web/index.wasm
