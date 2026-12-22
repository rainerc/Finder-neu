#!/usr/bin/env python3
"""Instagram-Bild „Sechs verworfen. Eins geblieben.“ (1080 × 1350): frühere App-Icons und das fertige.

Aufruf:  python3 -I video/iconbild.py    → build/video/iconbild/icons.jpg
Die Fassung mit Eule und Gipfeln (Commit 3b2493d) fehlt absichtlich: zu nah an „Twin Peaks“.
"""
import pathlib
import subprocess
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bilderstrecke as strecke

WURZEL, DESIGN = strecke.WURZEL, strecke.WURZEL / "docs/design"
strecke.ZIEL = WURZEL / "build/video/iconbild"
KANTE = 226


def kachel(bild, rand=0):
    """rand: durchsichtiger Rand der Vorlage in 1024stel; die älteren Icons haben 100."""
    gross = KANTE * 1024 / (1024 - 2 * rand)
    versatz = (gross - KANTE) / 2
    return (f'<div style="width:{KANTE}px;height:{KANTE}px;border-radius:{KANTE * .225:.0f}px;overflow:hidden;box-shadow:0 14px 30px #0002">'
            f'<img src="{bild.as_uri()}" style="width:{gross:.1f}px;margin:-{versatz:.1f}px"></div>')


strecke.ZIEL.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory() as ordner:
    alt = []
    for commit in ("7b8affc", "ab5632c"):         # App-Icons vom 27. und 30.11.2026
        datei = pathlib.Path(ordner) / f"{commit}.png"
        datei.write_bytes(subprocess.run(["git", "-C", WURZEL, "show", f"{commit}:Support/Icon/AppIcon-1024.png"], check=True, capture_output=True).stdout)
        alt.append(kachel(datei, 100))
    alt += [kachel(DESIGN / "icon-3c-1024.png")] + [kachel(DESIGN / f"icon-varianten/{v}.svg") for v in "ABC"]
    strecke.zeichne(("icons",
        '<div class="mitte" style="top:146px;font:800 84px/1.06 Archivo;letter-spacing:-.03em">Sechs verworfen.<br><span style="color:#c8250c">Eins geblieben.</span></div>'
        f'<div style="position:absolute;top:366px;left:0;right:0;display:grid;grid-template-columns:repeat(3,{KANTE}px);gap:32px 46px;justify-content:center">{"".join(alt)}</div>'
        f'<img src="{(DESIGN / "icon-d.svg").as_uri()}" style="position:absolute;left:155px;top:900px;width:300px;border-radius:68px;box-shadow:0 34px 60px #0004">'
        '<div class="marke" style="position:absolute;left:500px;top:940px;font-size:88px">Twin<i>Panes</i></div>'
        '<div style="position:absolute;left:504px;top:1052px;font:600 40px/1.3 Archivo">Zwei Ordner, ein Pfeil.<br>Mehr braucht es nicht.</div>'))
print(strecke.ZIEL / "icons.jpg")
