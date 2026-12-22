#!/usr/bin/env python3
"""Schneidet das Instagram-Reel „Kennst du das vom Finder?“ (1080 × 1920) aus den Filmbildern. Rendert nichts neu.

Aufruf:  python3 -I video/reel.py    → build/video/reel/reel-1-de.mp4 und reel-1-de-titelbild.jpg
Alle Texte liegen im mittleren Quadrat (y 420 bis 1500): Instagram schneidet beim Hochladen im Browser ohne Nachfrage auf 1:1 zu
(dort „Original“ oder 9:16 wählen), und oben, unten und rechts liegen Bedienelemente.
"""
import pathlib
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from oberflaeche import CHROME
from zeiten import LAENGE, VORSPANN, dauer

WURZEL = pathlib.Path(__file__).resolve().parent.parent
QUELLE, ZIEL = WURZEL / "build/video/end/de", WURZEL / "build/video/reel"
TON = WURZEL / "build/video/ton-cool.wav"
B, H = 1080, 1920
HALT = {1: 37 / 30, 8: 1.8}                       # 37 Bilder: So bleibt die Musik über den Schnitt hinweg im Takt
# Szene: Kamerafahrt (Bild, Mitte x, Breite des Ausschnitts), Maße im Filmbild 1920 × 1080
FAHRT = {1: [(0, 900, 1400), (50, 960, 1400), (90, 1000, 1400), (130, 830, 1500), (160, 830, 1500), (195, 920, 1720), (400, 950, 1720)],
         8: [(0, 950, 1720), (45, 960, 1250), (400, 960, 1250)]}
MITTE = {1: [(0, 1090), (400, 1090)], 8: [(0, 1090), (45, 880), (400, 880)]}    # Höhe der Bildmitte im Reel (Bild, y)
TEXTE = {1: [("Kennst du das<br>vom Finder?", 0, 3.0), ("Zwei Ordner,<br>viel Geschiebe.", 3.3, 5.6),
             ("Das geht<br>auch anders.", 5.95, 8.2), ("Zwei Fenster.<br>Ein Blick.", 8.5, 99)],
         8: [('<div class="ende"><b>Twin<i>Panes</i></b><p>Der Dateimanager mit zwei&nbsp;Fenstern</p><p>Für den Mac</p><small>Link im Profil</small></div>', 2.0, 99)]}
CSS = f"""@font-face{{font-family:Archivo;src:url({(WURZEL / 'website/public/fonts/Archivo-latin.woff2').as_uri()});font-weight:100 900}}
*{{box-sizing:border-box;margin:0}}html,body{{background:transparent;width:{B}px;height:{H}px;overflow:hidden}}
body{{font-family:Archivo;color:#201e1d;text-align:center;letter-spacing:-.02em}}
.t{{position:absolute;top:450px;left:0;right:0;font:800 112px/1.08 Archivo}}
.ende{{position:absolute;top:760px;left:0;right:0;font-size:46px;line-height:1.35;font-weight:600;letter-spacing:0}}
.t .ende{{top:590px}}.ende b{{display:block;font:800 150px/1.2 Archivo;letter-spacing:-.03em}}.ende i{{font-style:normal;color:#c8250c}}
.ende small{{display:inline-block;margin-top:34px;padding:18px 44px;border-radius:50px;background:#201e1d;color:#fff;font-size:44px;font-weight:700}}"""


def lauf(*befehl):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, befehl)], check=True)


def textbild(html, ziel, tmp):
    seite = tmp / f"{ziel.stem}.html"
    seite.write_text(f'<!doctype html><meta charset="utf-8"><style>{CSS}</style><div class="t">{html}</div>', encoding="utf-8")
    subprocess.run([CHROME, "--headless=new", f"--user-data-dir={tmp / ziel.stem}", "--no-first-run", "--allow-file-access-from-files", "--hide-scrollbars",
                    "--default-background-color=00000000", f"--window-size={B},{H}", "--virtual-time-budget=2000", f"--screenshot={ziel}", seite.as_uri()],
                   check=True, stderr=subprocess.DEVNULL, timeout=90)


def weich(punkte, spalte):
    """ffmpeg-Ausdruck: weiche Übergänge zwischen den Stützpunkten, abhängig vom Bild „on“."""
    ausdruck = str(punkte[-1][spalte])
    for a, b in reversed(list(zip(punkte, punkte[1:]))):
        t = f"((on-{a[0]})/{b[0] - a[0]})"
        ausdruck = f"if(lt(on,{b[0]}),{a[spalte]}+({b[spalte] - a[spalte]})*{t}*{t}*(3-2*{t}),{ausdruck})"
    return ausdruck


def szene(n, tmp):
    laenge = LAENGE[n][0] / 30 + HALT[n]
    ein = ["-framerate", 30, "-i", QUELLE / f"szene_{n}/bild_%04d.png"]
    x, b = weich(FAHRT[n], 1), weich(FAHRT[n], 2)
    ph = 3414                                     # Filmbild auf einer Fläche im Format 9:16, Ränder oben und unten weich
    oben = (ph - 1080) // 2
    links, rechts = f"({x})-({b})/2", f"({x})+({b})/2"
    m = f"({weich(MITTE[n], 1)})/{H}"              # Bildmitte des Films liegt im Reel auf dieser Höhe
    o, u = f"{ph / 2}-({b})*{16 / 9}*{m}", f"{ph / 2}+({b})*{16 / 9}*(1-{m})"
    # Ruhiger, fester Verlauf statt verwischter Filmränder: sonst schimmern Fenster und Icon im Hintergrund nach
    textbild('<div style="position:absolute;top:-450px;left:0;width:1080px;height:1920px;background:linear-gradient(155deg,#fdfcfc 0%,#efeded 42%,#dcdada 72%,#d2d0d0 100%)"></div>', tmp / f"grund_{n}.png", tmp)
    lauf("-f", "lavfi", "-i", "color=white:s=1920x1080,format=gray", "-vf", "geq=lum='255*pow(sin(PI/2*min(1,min(Y/120,(H-1-Y)/220))),2)'", "-frames:v", 1, "-update", 1, tmp / f"maske_{n}.png")
    zahl = len(TEXTE[n])
    graf = [f"[0]tpad=stop_mode=clone:stop_duration={HALT[n]},format=gbrp[f]", f"[{zahl + 2}]format=gray[mk]", f"[{zahl + 1}]format=gbrp[grund]",
            f"[f][mk]alphamerge,pad=1920:{ph}:0:{oben}:color=black@0,format=yuva444p,"
            f"perspective=x0='{links}':y0='{o}':x1='{rechts}':y1='{o}':x2='{links}':y2='{u}':x3='{rechts}':y3='{u}':interpolation=cubic:sense=source:eval=frame,"
            f"scale={B}:{H}:flags=area[bild]",
            "[grund][bild]overlay=format=gbrp[v0]"]
    for i, (html, von, bis) in enumerate(TEXTE[n], 1):
        bild = tmp / f"text_{n}_{i}.png"
        textbild(html, bild, tmp)
        ein += ["-loop", 1, "-framerate", 30, "-t", laenge, "-i", bild]
        blende = ("" if von == 0 else f",fade=in:st={von}:d=0.25:alpha=1") + (f",fade=out:st={bis}:d=0.25:alpha=1" if bis < laenge else "")
        graf += [f"[{i}]format=rgba{blende}[t{i}]", f"[v{i - 1}][t{i}]overlay=format=gbrp[v{i}]"]
    for bild in ("grund", "maske"):
        ein += ["-loop", 1, "-framerate", 30, "-t", laenge, "-i", tmp / f"{bild}_{n}.png"]
    ziel = tmp / f"szene_{n}.mp4"
    lauf(*ein, "-filter_complex", ";".join(graf) + f";[v{len(TEXTE[n])}]scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[aus]", "-map", "[aus]", "-t", laenge, "-r", 30,
         "-c:v", "libx264", "-crf", 12, "-preset", "fast", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", ziel)
    return ziel, laenge


ZIEL.mkdir(parents=True, exist_ok=True)
film = ZIEL / "reel-1-de.mp4"
with tempfile.TemporaryDirectory() as ordner:
    tmp = pathlib.Path(ordner)
    with ThreadPoolExecutor(2) as pool:
        (eins, d1), (acht, d8) = pool.map(lambda n: szene(n, tmp), (1, 8))
    start8 = VORSPANN + sum(dauer(n) for n in LAENGE if n != 8)
    lauf("-i", eins, "-i", acht, "-i", TON, "-filter_complex",
         f"[0][1]concat=n=2:v=1:a=0[v];[2]asplit[p][q];[p]atrim={VORSPANN}:{VORSPANN + d1 + .02},asetpts=PTS-STARTPTS[x];"
         f"[q]atrim={start8 - .02}:{start8 + d8},asetpts=PTS-STARTPTS[y];[x][y]acrossfade=d=0.04:c1=tri:c2=tri,apad,atrim=0:{d1 + d8},"
         f"afade=in:d=0.03,afade=out:st={d1 + d8 - .5}:d=0.5,loudnorm=I=-16:TP=-2:LRA=11,aresample=48000,alimiter=limit=0.7:level=0[t]",
         "-map", "[v]", "-map", "[t]", "-c:v", "libx264", "-crf", 17, "-preset", "slow", "-profile:v", "high", "-pix_fmt", "yuv420p",
         "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", film)


def titelbild():
    """Eigenes Bild fürs Profilraster: Überschrift und Fenster liegen im mittleren Quadrat (y 420 bis 1500), das jeder Zuschnitt zeigt."""
    bild = (QUELLE / "szene_1/bild_0130.png").as_uri()
    maske = "linear-gradient(transparent,#000 14%,#000 78%,transparent)"
    html = (f'<div style="position:absolute;top:-450px;left:0;width:{B}px;height:{H}px;background:linear-gradient(155deg,#fdfcfc 0%,#efeded 42%,#dcdada 72%,#d2d0d0 100%)">'
            f'<img src="{bild}" style="position:absolute;width:1330px;left:-60px;top:700px;-webkit-mask-image:{maske};mask-image:{maske}">'
            '<div style="position:absolute;top:475px;left:0;right:0">Kennst du das<br>vom Finder?</div></div>')
    with tempfile.TemporaryDirectory() as ordner:
        png = pathlib.Path(ordner) / "titel.png"
        textbild(html, png, pathlib.Path(ordner))
        lauf("-i", png, "-frames:v", 1, "-update", 1, "-q:v", 2, ZIEL / "reel-1-de-titelbild.jpg")


titelbild()
print(film)
