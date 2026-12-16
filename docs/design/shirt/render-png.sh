#!/bin/sh
# Rendert die Shirt-SVGs als PNG mit 300 dpi und transparentem Grund (per WebKit, @2x).
# Aufruf: docs/design/shirt/render-png.sh
set -e
cd "$(dirname "$0")"
render=../signatur/render-banner.swift
tmp=$(mktemp -d)
for seite in vorne hinten; do
  svg=shirt-b-$seite.svg
  # Maße in mm aus dem SVG → Pixel bei 300 dpi
  b=$(sed -n 's/.*width="\([0-9.]*\)mm".*/\1/p' $svg | head -1)
  h=$(sed -n 's/.*height="\([0-9.]*\)mm".*/\1/p' $svg | head -1)
  pb=$(python3 -c "print(round($b/25.4*300))"); ph=$(python3 -c "print(round($h/25.4*300))")
  printf '<!doctype html><style>html,body{margin:0;background:transparent}img{display:block;width:100vw;height:100vh}</style><img src="%s">' "$PWD/$svg" > $tmp/$seite.html
  swift $render $tmp/$seite.html shirt-b-$seite.png $(python3 -c "print($pb/2)") $(python3 -c "print($ph/2)")
  sips -s dpiWidth 300 -s dpiHeight 300 shirt-b-$seite.png >/dev/null
done
rm -rf $tmp
