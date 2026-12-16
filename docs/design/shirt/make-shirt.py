#!/usr/bin/env python3
"""Druckdateien für das T-Shirt „Funktionstasten“ (Vorschlag B, dunkles Shirt).

Rainers Wahl am 16.12.2026 aus dem Entwurf „TwinPanes T-Shirts“.
  vorne   Logo „TwinPanes for Mac“ gestapelt, Fassung für dunklen Grund, als Druckfassung:
          ohne den dunklen Icon-Hintergrund (das Shirt ist der Grund), ohne Schatten,
          Verläufe durch Volltöne ersetzt
  hinten  Tasten F5 „Kopieren“ und F6 „Verschieben“, darunter ein QR-Code zu twinpanes.com

Schrift ist in Pfade umgewandelt (Archivo, über make-logo.py), die SVGs brauchen keine Schriften.
Braucht fonttools, brotli, uharfbuzz und segno (siehe make-logo.py):
  <venv>/bin/python docs/design/shirt/make-shirt.py

Schreibt nach docs/design/shirt/:
  shirt-b-vorne.svg, shirt-b-hinten.svg  (Maße in mm)
Die PNGs mit 300 dpi entstehen daraus per render-png.sh.
"""
import re
import sys
from pathlib import Path

import segno

HIER = Path(__file__).resolve().parent
sys.path.insert(0, str(HIER.parent / "logo"))
import importlib.util

spec = importlib.util.spec_from_file_location("makelogo", HIER.parent / "logo" / "make-logo.py")
ml = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ml)

HELL = "#f3f2f2"
QR_DUNKEL, QR_HELL = "#201e1d", "#ffffff"
URL = "https://twinpanes.com/"


def text(t, gewicht, groesse, mitte_x, grundlinie, laufweite=-0.01):
    ml.GEWICHT, ml.LAUFWEITE = gewicht, laufweite
    _, breite = ml.zeile_als_pfad(t, groesse, 0, grundlinie)
    pfad, _ = ml.zeile_als_pfad(t, groesse, mitte_x - breite / 2, grundlinie)
    return f'<path d="{pfad}" fill="{HELL}"/>'


# ---------- vorne ----------
DRUCKBREITE_VORNE = 220  # mm
quelle = (HIER.parent / "logo" / "logo-for-mac-gestapelt-dunkel.svg").read_text()
svg = re.sub(r'<rect width="256" height="256" rx="57" fill="url\(#tpsd-bg\)"/>', "", quelle)
svg = re.sub(r'\s*filter="url\(#tpsd-sh\)"', "", svg)
svg = svg.replace("url(#tpsd-ink)", "#5f5958").replace("url(#tpsd-cor)", "#f44a2c")
assert "url(#" not in svg, "Verlauf oder Filter übrig"
# Spreadshirt liest verschachtelte <svg> nicht (Icon rutschte auf die Wortmarke): flach als <g transform>
svg = re.sub(r"<defs>.*?</defs>", "", svg, count=1, flags=re.S)
innen = re.search(r'<svg x="([\d.]+)" y="([\d.]+)" width="([\d.]+)" height="[\d.]+" viewBox="0 0 (\d+) \d+">', svg)
assert innen, "Icon-SVG nicht gefunden"
ix, iy, ib, vb = (float(v) for v in innen.groups())
svg = svg.replace(innen.group(0), f'<g transform="translate({ix} {iy}) scale({ib / vb:g})">', 1)
erstes_ende = svg.index("</svg>")
svg = svg[:erstes_ende] + "</g>" + svg[erstes_ende + 6:]
assert svg.count("<svg") == 1
b, h = 482.5, 283.3
hoehe_mm = DRUCKBREITE_VORNE * h / b
svg = re.sub(r'width="482.5" height="283.3"', f'width="{DRUCKBREITE_VORNE}mm" height="{hoehe_mm:.1f}mm"', svg, count=1)
svg = re.sub(r"<title>.*?</title>", "<title>TwinPanes for Mac – T-Shirt vorne, Druckfassung für dunklen Stoff</title>", svg, count=1)
(HIER / "shirt-b-vorne.svg").write_text(svg)

# ---------- hinten (Einheiten = mm) ----------
TASTE_B, TASTE_H, LUECKE, RADIUS, STRICH = 60, 50, 24, 10, 2.4
BREITE = 2 * TASTE_B + LUECKE  # 144
teile = []
for i, (k, l) in enumerate([("F5", "Kopieren"), ("F6", "Verschieben")]):
    x = i * (TASTE_B + LUECKE)
    teile.append(
        f'<rect x="{x + STRICH / 2}" y="{STRICH / 2}" width="{TASTE_B - STRICH}" height="{TASTE_H - STRICH}" '
        f'rx="{RADIUS}" fill="none" stroke="{HELL}" stroke-width="{STRICH}"/>'
    )
    teile.append(text(k, 800, 21, x + TASTE_B / 2, TASTE_H / 2 + 7.6))
    teile.append(text(l, 600, 10, x + TASTE_B / 2, TASTE_H + 13))

qr = segno.make(URL, error="m")
module = qr.symbol_size(border=2)[0]
QR_B = 92
QR_Y = TASTE_H + 13 + 22
m = QR_B / module
punkte = []
for y, zeile in enumerate(qr.matrix_iter(border=2)):
    for x, an in enumerate(zeile):
        if an:
            punkte.append(f"M{x * m:.3f} {y * m:.3f}h{m:.3f}v{m:.3f}h-{m:.3f}z")
qr_x = (BREITE - QR_B) / 2
teile.append(f'<rect x="{qr_x}" y="{QR_Y}" width="{QR_B}" height="{QR_B}" rx="3" fill="{QR_HELL}"/>')
teile.append(f'<path transform="translate({qr_x} {QR_Y})" d="{"".join(punkte)}" fill="{QR_DUNKEL}" shape-rendering="crispEdges"/>')
HOEHE = QR_Y + QR_B

hinten = (
    f'<svg xmlns="http://www.w3.org/2000/svg" width="{BREITE}mm" height="{HOEHE}mm" viewBox="0 0 {BREITE} {HOEHE}" '
    f'role="img" aria-label="F5 Kopieren, F6 Verschieben, QR-Code zu twinpanes.com">'
    f"<title>TwinPanes – T-Shirt hinten, Druckfassung für dunklen Stoff</title>" + "".join(teile) + "</svg>\n"
)
(HIER / "shirt-b-hinten.svg").write_text(hinten)
print(f"vorne {DRUCKBREITE_VORNE} × {hoehe_mm:.0f} mm, hinten {BREITE} × {HOEHE:.0f} mm, QR {module} Module à {m:.2f} mm")
