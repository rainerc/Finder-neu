#!/bin/zsh
# Testszene „F5 kopiert“: Ebenen zeichnen, rendern, Text einblenden, Film schreiben.
# Aufruf: ./video/film_f5.sh [de|en]   → build/video/twinpanes-f5-<sprache>.mp4
set -euo pipefail
cd "$(dirname "$0")/.."
s=${1:-de}
python3 -I video/oberflaeche.py "$s"
rm -rf "build/video/f5/$s"
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 \
  -P video/szene_f5.py -- --sprache "$s" > "build/video/render-$s.log" 2>&1
grep GESAMT "build/video/render-$s.log"
ffmpeg -v error -y -framerate 30 -i "build/video/f5/$s/bild_%04d.png" \
  -loop 1 -framerate 30 -t 8 -i "build/video/ebenen/$s/text.png" -filter_complex \
  "[0]tpad=stop_mode=clone:stop_duration=2[v];[1]format=rgba,scale=1000:-1,fade=in:st=5.6:d=0.4:alpha=1[t];[v][t]overlay=(W-w)/2:935:shortest=1,format=yuv420p" \
  -c:v libx264 -crf 16 -preset slow -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart \
  "build/video/twinpanes-f5-$s.mp4"
