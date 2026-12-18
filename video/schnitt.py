#!/usr/bin/env python3
"""Setzt die Szenen mit Einblendungen zum Film zusammen. Rendert nichts neu.

Aufruf:  python3 -I video/schnitt.py [--sprache de|en] [--quelle build/video/roh]
         [--film build/video/twinpanes-rohfassung.mp4] [--ton build/video/ton.wav]
"""
import argparse
import pathlib
import subprocess
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from zeiten import LAENGE, RUHE, VORSPANN, dauer as szenendauer, filmbild

WURZEL = pathlib.Path(__file__).resolve().parent.parent
p = argparse.ArgumentParser()
p.add_argument("--sprache", default="de")
p.add_argument("--quelle", default="build/video/roh")
p.add_argument("--film", default="build/video/twinpanes-rohfassung.mp4")
p.add_argument("--ton", default="")
a = p.parse_args()
EBENEN = WURZEL / "build/video/ebenen" / a.sprache
QUELLE, FILM = WURZEL / a.quelle, WURZEL / a.film
# Szene: Einblendungen (Ebene, von, bis, Höhe im Bild); Zeiten ohne Ruhephasen, filmbild() rechnet sie um
SCHNITT = [(1, [("text1", 2.4, 5.5, .845), ("text9", 5.95, 8.2, .865), ("text2", 8.6, 99, .865)]), (3, [("text3", 9.7, 99, .865)]), (4, [("text4", 7.0, 99, .865)]),
           (5, [("text5", 7.8, 99, .865)]), (6, [("text6", 5.5, 99, .865)]), (7, [("text7", 5.5, 99, .865)]), (8, [("abspann", 2.0, 99, .72)])]


def lauf(*befehl):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, befehl)], check=True)


teile = []
for n, texte in SCHNITT:
    halt = LAENGE[n][1]
    bilder = sorted((QUELLE / f"szene_{n}").glob("bild_*.png"))
    if not bilder:
        sys.exit(f"Szene {n} fehlt in {QUELLE}")
    if len(bilder) != LAENGE[n][0]:
        sys.exit(f"Szene {n}: {len(bilder)} statt {LAENGE[n][0]} Bilder")
    folge, ab = [], 0
    for i, (von, bis, laenge) in enumerate(RUHE.get(n, []), 1):
        ruhe = sorted((QUELLE / f"szene_{n}/ruhe_{i}").glob("ruhe_*.png"))
        if len(ruhe) != bis - von + round(laenge * 30) - 1:
            sys.exit(f"Szene {n}: Ruhephase {i} unvollständig ({len(ruhe)} Bilder)")
        folge += bilder[ab:von] + ruhe
        ab = bis - 1
    folge += bilder[ab:]
    reihe = QUELLE / f"szene_{n}/reihe"          # durchgehend nummerierte Verweise auf alle Bilder
    reihe.mkdir(exist_ok=True)
    for alt in reihe.iterdir():
        alt.unlink()
    for i, b in enumerate(folge, 1):
        (reihe / f"{i:04d}.png").symlink_to(b)
    dauer = szenendauer(n)
    texte = [(e, filmbild(n, von * 30) / 30, filmbild(n, bis * 30) / 30, h) for e, von, bis, h in texte]
    ein, kette, v = ["-framerate", 30, "-i", reihe / "%04d.png"], [f"[0]tpad=stop_mode=clone:stop_duration={halt}[v0]"], "v0"
    for i, (ebene, von, bis, hoch) in enumerate(texte, 1):
        ein += ["-loop", 1, "-framerate", 30, "-t", dauer, "-i", EBENEN / f"{ebene}.png"]
        ende = f",fade=out:st={bis}:d=0.3:alpha=1" if bis < dauer else ""
        # Breite der Ebene im Verhältnis zur Filmbreite (Texte 1280, Abspann 900 von 1920)
        kette += [f"[{i}]format=rgba,fade=in:st={von}:d=0.35:alpha=1{ende}[r{i}]",
                  f"[r{i}]scale={{B{i}}}:-1[t{i}]",
                  f"[{v}][t{i}]overlay=(W-w)/2:H*{hoch}[v{i}]"]
        v = f"v{i}"
    breite = int(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=width", "-of", "csv=p=0", bilder[0]], capture_output=True, text=True, check=True).stdout)
    graf = ";".join(kette)
    for i, (ebene, *_) in enumerate(texte, 1):
        graf = graf.replace(f"{{B{i}}}", str(round(breite * (900 if ebene == "abspann" else 1280) / 1920)))
    ziel = QUELLE / f"szene_{n}.mp4"
    lauf(*ein, "-filter_complex", f"{graf};[{v}]format=yuv420p[aus]", "-map", "[aus]", "-t", dauer, "-c:v", "libx264", "-crf", 16, "-preset", "slow",
         "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", ziel)
    teile.append(ziel)
# Vorspann: die Titelfrage über dem unscharfen ersten Bild, das in die Szene hinein scharf wird
mit = QUELLE / "szene_1_vorspann.mp4"
lauf("-i", teile[0], "-loop", 1, "-framerate", 30, "-t", VORSPANN + .7, "-i", QUELLE / "szene_1/bild_0001.png", "-loop", 1, "-framerate", 30, "-t", VORSPANN + .7, "-i", EBENEN / "text8.png",
     "-filter_complex", f"[0]tpad=start_mode=clone:start_duration={VORSPANN}[film];[1]gblur=sigma={breite / 87:.1f},eq=brightness=0.05,format=rgba,fade=out:st={VORSPANN - .1}:d=0.7:alpha=1[weich];"
     f"[2]format=rgba,fade=in:st=0.25:d=0.4:alpha=1,fade=out:st={VORSPANN - .2}:d=0.35:alpha=1,scale={round(breite * 1800 / 1920)}:-1[titel];"
     "[film][weich]overlay=eof_action=pass[a];[a][titel]overlay=(W-w)/2:(H-h)/2:eof_action=pass,format=yuv420p[aus]",
     "-map", "[aus]", "-c:v", "libx264", "-crf", 16, "-preset", "slow", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", mit)
teile[0] = mit
liste = QUELLE / "teile.txt"
liste.write_text("".join(f"file '{t}'\n" for t in teile))
ton = ["-i", WURZEL / a.ton, "-c:a", "aac", "-b:a", "256k", "-af", "apad", "-shortest"] if a.ton else []
lauf("-f", "concat", "-safe", 0, "-i", liste, *ton, "-c:v", "copy", "-movflags", "+faststart", FILM)
print(FILM)
