#!/usr/bin/env python3
"""Bilderstrecke „5 Dinge, die TwinPanes anders macht“ für Instagram (7 Bilder, 1080 × 1350) aus den Filmbildern.

Aufruf:  python3 -I video/bilderstrecke.py    → build/video/bilderstrecke/1.jpg … 7.jpg
Alle Texte liegen im mittleren Quadrat (y 135 bis 1215), falls Instagram auf 1:1 zuschneidet.
"""
import pathlib
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from oberflaeche import CHROME

WURZEL = pathlib.Path(__file__).resolve().parent.parent
QUELLE, ZIEL = WURZEL / "build/video/end/de", WURZEL / "build/video/bilderstrecke"
B, H = 1080, 1350
# Überschrift, Erklärung, Filmbild, Ausschnitt (links, Breite im Filmbild 1920 × 1080), Oberkante im Bild
PUNKTE = [("Zwei Ordner,<br>ein Fenster", "Quelle links, Ziel rechts. Kein Fenster schiebt sich mehr davor.", "szene_1/bild_0300", 90, 1720, 520),
          ("F5 kopiert,<br>F6 verschiebt", "Auswählen, Taste drücken, bestätigen: Die Dateien landen im anderen Ordner.", "szene_3/bild_0060", 240, 1330, 480),
          ("Erst sammeln,<br>dann ablegen", "Dateien aus mehreren Ordnern sammeln und gemeinsam ans Ziel bringen.", "szene_5/bild_0120", 250, 1330, 435),
          ("Viele Namen,<br>ein Muster", "Das Datum nach vorn? Einmal festlegen, dann gilt es für alle Dateien.", "szene_6/bild_0186", 190, 1550, 500),
          ("Ordner vergleichen<br>und angleichen", "Du siehst, was fehlt und was neuer ist, und bringst beide Seiten auf denselben Stand.", "szene_7/bild_0001", 160, 1620, 500)]
CSS = f"""@font-face{{font-family:Archivo;src:url({(WURZEL / 'website/public/fonts/Archivo-latin.woff2').as_uri()});font-weight:100 900}}
*{{box-sizing:border-box;margin:0}}html,body{{width:{B}px;height:{H}px;overflow:hidden}}
body{{font-family:Archivo;color:#201e1d;background:linear-gradient(155deg,#fdfcfc 0%,#efeded 42%,#dcdada 72%,#d2d0d0 100%);position:relative}}
img.film{{position:absolute;-webkit-mask-image:linear-gradient(transparent,#000 12%,#000 90%,transparent)}}
.nr{{position:absolute;left:70px;top:158px;width:104px;height:104px;border-radius:28px;background:#c8250c;color:#fff;font:800 68px/104px Archivo;text-align:center}}
h1{{position:absolute;left:206px;top:148px;right:40px;font:800 84px/1.04 Archivo;letter-spacing:-.025em}}
p.text{{position:absolute;left:70px;right:70px;top:352px;font:500 41px/1.3 Archivo}}
.titel{{position:absolute;left:70px;top:150px;font:800 90px/1.04 Archivo;letter-spacing:-.03em}}
.titel b{{display:block;font:900 330px/.8 Archivo;color:#c8250c;letter-spacing:-.05em;margin:10px 0 34px -12px}}
.knopf{{display:inline-block;padding:20px 46px;border-radius:60px;background:#201e1d;color:#fff;font:700 44px/1.2 Archivo}}
.mitte{{position:absolute;left:60px;right:60px;text-align:center}}
.marke{{font:800 130px/1.1 Archivo;letter-spacing:-.03em}}.marke i{{font-style:normal;color:#c8250c}}"""


def film(name, links, breite, oben):
    f = B / breite
    return f'<img class="film" src="{(QUELLE / f"{name}.png").as_uri()}" style="width:{1920 * f:.0f}px;left:{-links * f:.0f}px;top:{oben}px">'


SEITEN = [film("szene_1/bild_0130", 60, 1420, 640) + '<div class="titel"><b>5</b>Dinge, die TwinPanes<br>anders macht</div>'
          '<div style="position:absolute;right:70px;top:200px" class="knopf">Wischen →</div>']
SEITEN += [film(bild, links, breite, oben) + f'<div class="nr">{i}</div><h1>{titel}</h1><p class="text">{text}</p>'
           for i, (titel, text, bild, links, breite, oben) in enumerate(PUNKTE, 1)]
SEITEN += [f'<img src="{(WURZEL / "docs/design/icon-d.svg").as_uri()}" style="position:absolute;left:390px;top:170px;width:300px;border-radius:68px;box-shadow:0 30px 60px #0003">'
           '<div class="mitte marke" style="top:500px">Twin<i>Panes</i></div>'
           '<div class="mitte" style="top:655px;font:600 44px/1.35 Archivo">Der Dateimanager mit zwei Fenstern.<br>Für den Mac.</div>'
           '<div class="mitte" style="top:850px;font:800 66px/1.1 Archivo;letter-spacing:-.02em">Welches der fünf Dinge<br>fehlt dir am meisten?</div>'
           '<div class="mitte" style="top:1060px"><span class="knopf">Link im Profil</span></div>']


def zeichne(auftrag):
    nr, inhalt = auftrag
    with tempfile.TemporaryDirectory() as ordner:
        tmp = pathlib.Path(ordner)
        (tmp / "seite.html").write_text(f'<!doctype html><html lang="de"><meta charset="utf-8"><style>{CSS}</style><body>{inhalt}', encoding="utf-8")
        subprocess.run([CHROME, "--headless=new", f"--user-data-dir={tmp / 'profil'}", "--no-first-run", "--allow-file-access-from-files", "--hide-scrollbars",
                        f"--window-size={B},{H}", "--virtual-time-budget=2000", f"--screenshot={tmp / 'bild.png'}", (tmp / "seite.html").as_uri()],
                       check=True, stderr=subprocess.DEVNULL, timeout=90)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp / "bild.png", "-vf", "scale=out_color_matrix=bt601:out_range=pc,format=yuvj444p", "-q:v", "2", "-update", "1", ZIEL / f"{nr}.jpg"], check=True)


if __name__ == "__main__":
    ZIEL.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(zeichne, enumerate(SEITEN, 1)))
    print(ZIEL)
