#!/bin/bash
# Kleine Fassung und Standbild für die Website.  Aufruf: video/webfassung.sh de|en
set -e
cd "$(dirname "$0")/.."
s=$1; ziel=website/public/film; quelle=build/video/twinpanes-film-$s.mp4
mkdir -p "$ziel"
ffmpeg -v error -y -i "$quelle" -c:v libx264 -preset slower -tune animation -crf 27 -pix_fmt yuv420p -g 90 -c:a aac -b:a 128k -movflags +faststart "$ziel/twinpanes-$s.mp4"
bild=$(mktemp -d)/bild.png
ffmpeg -v error -y -ss 11.8 -i "$quelle" -frames:v 1 -vf scale=1280:-1 "$bild"
cwebp -quiet -q 82 "$bild" -o "$ziel/twinpanes-$s.webp"
ls -l "$ziel"/twinpanes-"$s".*
