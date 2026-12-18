#!/usr/bin/env python3
"""Setzt die Standbilder mit Zeiten und Einblendungen zu einem Bogen zusammen.

Aufruf:  python3 -I video/storyboard_bogen.py   → build/video/storyboard/storyboard.png
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import oberflaeche
from oberflaeche import B, WURZEL, dokument, e, rendere

ORT = WURZEL / "build/video/storyboard"
SZENEN = [
    ("0–6 s", "Zwei Ordner, viel Geschiebe.", "Vier lose Fenster verdecken sich. Eine Datei soll von „Projekt A“ nach „Sicherung“, immer wieder schiebt sich ein Fenster davor."),
    ("6–10 s", "Zwei Fenster. Ein Blick.", "Die überflüssigen Fenster gleiten weg, die beiden richtigen rücken zusammen und rasten zu einem TwinPanes-Fenster ein."),
    ("10–18 s", "F5 kopiert. F6 verschiebt.", "Die Testszene, danach wandert mit F6 eine Datei hinüber und links schließt sich die Lücke."),
    ("18–26 s", "Suchen, bis es passt.", "Jeder Chip rastet im Suchfeld ein, unpassende Dateien fallen aus der Liste."),
    ("26–34 s", "Erst sammeln, dann ablegen.", "Dateien aus drei Ordnern landen in der Sammelablage, „Hierher kopieren“ legt alle gemeinsam ab."),
    ("34–40 s", "Viele Namen, ein Muster.", "Das Datum löst sich hinten vom Namen, dreht sich um und rastet vorn ein."),
    ("40–46 s", "Vergleichen. Angleichen.", "Fehlende Dateien heben sich ab und gleiten nach rechts, bis beide Ordner gleich sind."),
    ("46–51 s", "twinpanes.com", "Das Fenster klappt zum App-Icon zusammen, Name und Adresse erscheinen."),
]
karten = ""
for i, (zeit, text, bild) in enumerate(SZENEN, 1):
    datei = ORT / ("szene_8_text.png" if i == 8 else f"szene_{i}.png")
    karten += f'<article><img src="{datei.as_uri()}"><div class="zl"><b>{i}</b><strong>{e(text)}</strong><span>{zeit}</span></div><p>{e(bild)}</p></article>'
css = f'''body{{background:#f3f2f2;padding:36px 40px}}h1{{font:800 34px Archivo;letter-spacing:-.02em;color:#201e1d;margin-bottom:24px}}
main{{display:grid;grid-template-columns:1fr 1fr;gap:26px 28px}}img{{width:100%;border-radius:10px;display:block;border:1px solid #d9d6d5}}
.zl{{display:flex;align-items:baseline;gap:10px;margin:10px 0 4px}}.zl b{{font:800 20px Archivo;color:#c8250c}}.zl strong{{font:800 20px Archivo;flex:1;color:#201e1d}}.zl span{{color:#5f5b5a}}article p{{color:#3c3938;line-height:1.35}}'''
hoehe = 1860
oberflaeche.SKALA = 2
rendere(dokument([f"<h1>TwinPanes-Film: Storyboard, 51 Sekunden</h1><main>{karten}</main>"], hoehe, css), {"storyboard": (0, 0, B, hoehe)}, hoehe, ORT)
