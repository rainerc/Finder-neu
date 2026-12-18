#!/usr/bin/env python3
"""Zusätzliche Oberflächenebenen für den bewegten Film.

Alle Namen sind erfunden, siehe oberflaeche.py. Voraussetzung: oberflaeche.py und
ebenen_storyboard.py sind gelaufen.
Aufruf:  python3 -I video/ebenen_film.py [de|en]   → build/video/ebenen/<sprache>/*.png
"""
import pathlib
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from ebenen_storyboard import D, GRUND, SPRACHE, T, alte, bogen, neue, stueck, vgl
from oberflaeche import B, BILD, H, SEITE, SPALTE, WURZEL, ZEILE, e, fenster, status, zeile

LEER = '<div class="z{}"></div>'
TITEL = f'<div class="titel">{e(T["links"])}</div>'
LINKS, RECHTS = fenster(SEITE, T["links"], D, True, T), fenster(SEITE + SPALTE, T["rechts"], D[:3], False, T)
assert LINKS in GRUND and RECHTS in GRUND and TITEL in GRUND


def weiss(inhalt):
    return f'<div style="background:#fff">{inhalt}</div>'


def verschieben(klick):
    return (f'<div class="dialog" style="height:200px"><h3>„Notizen.md“ verschieben</h3><label>Nach:&nbsp;&nbsp;<q>/Volumes/Sicherung</q></label>'
            f'<label>Name: <q>Notizen.md</q></label><div><a>Abbrechen</a><a class="ok {klick}">Verschieben</a></div></div>')


# Szene 4: neun Treffer, die nach und nach wegfallen
TREFFER = [D[0], D[1], *D[2:6], ("b", "Foto_05.jpg", "3,9 MB", "14.06.2024"), ("d", "Foto_Liste.pdf", "96 KB", "20.09.2026"), D[7]]
suche = f'''{GRUND}<div class="suche"><div class="feld"></div><div class="wo">Suchen in: <b>Dieser Mac</b><b class="an">„Projekt A“</b></div></div>
<div class="treffer"><div class="spalten"><b>Name</b><i>Größe</i><u>Geändert</u></div></div>
<div style="position:absolute;left:{SEITE}px;top:680px;width:{SPALTE}px">{status("Zurück zum Ordner")}</div>'''

# Szene 5: links wechselt der Ordner, am Ende ist rechts aktiv
DOKUMENTE = [("d", "Bericht.pdf", "3,1 MB", "05.12.2026"), ("d", "Liste.csv", "12 KB", "22.11.2026"), ("d", "Plan_B.pdf", "1,8 MB", "03.12.2026")]
DOWNLOADS = [("d", "Anleitung.pdf", "1,2 MB", "01.12.2026"), ("o", "Entwurf", "--", "20.11.2026"), ("b", "Grafik_A.png", "640 KB", "18.11.2026")]
ABLAGE = '''<div class="leiste"><h5>Sammelablage</h5><p style="right:0;left:0;top:0"><b style="position:absolute;right:332px;top:28px">Alle</b><b style="position:absolute;right:16px;top:28px">Hierher verschieben</b></p></div>'''
if SPRACHE == "en":  # „Move Here“ ist kürzer: linke Kante an „Copy Here“ statt rechts anschlagen
    ABLAGE = ABLAGE.replace("right:16px", "left:914px")


def ablage(name, dateien, rechts_aktiv=False):
    s = GRUND.replace(LINKS, fenster(SEITE, name, dateien, not rechts_aktiv, T)).replace(RECHTS, fenster(SEITE + SPALTE, T["rechts"], D[:3], rechts_aktiv, T))
    return s.replace(TITEL, f'<div class="titel">{e(T["rechts"] if rechts_aktiv else name)}</div>') + ABLAGE


def knopf(text, klick=False):
    return f'<div class="baustein" style="background:{"#0046b8" if klick else "#0a6cff"};color:#fff;font-size:15px;font-weight:500">{text}</div>'


umb = '<div class="tafel"><h3>4 Objekte umbenennen</h3><div class="f"><i style="width:200px">Muster</i><q>(.+)_(\\d+)\\.(\\d+)\\.(\\d+)</q></div><div class="f"><i style="width:200px">Ersetzen durch ($1, $2 …)</i><q>$4-$3-$2_$1</q></div>'
umb += "".join(f'<div class="alt" style="top:{190 + 62 * i}px">{BILD}{n}</div><div class="pfeil" style="top:{190 + 62 * i}px">→</div>' for i, n in enumerate(alte))
umb += '<div class="unten" style="right:170px;justify-content:flex-end"><b>Abbrechen</b></div></div>'

SUMME = '<div style="height:100%;background:#f1f1f2;display:flex;gap:26px;align-items:center;font-weight:600">{}</div>'
BLAU, ORANGE, GRAU = (f'<span style="color:{f}">' for f in ("#0a6cff", "#d97706", "#66666b"))
alt_summe = f'{BLAU}← nur links: 2</span>{ORANGE}« links neuer: 1</span>{ORANGE}» rechts neuer: 1</span>{GRAU}= gleich: 5</span>'
kopf = '<div class="v k"><span class="p"></span><b style="width:240px">Name</b><em>Status</em><i>Links</i><i>Rechts</i></div>'
ver = f'''<div class="tafel"><div>Links: &nbsp;&nbsp;<b>Projekt A</b><br>Rechts: <b>Sicherung</b></div><div style="position:absolute;left:30px;top:84px;width:838px;height:30px">{SUMME.format(alt_summe)}</div>
<div class="ta">{kopf}</div><div class="unten"><b>Nach rechts kopieren</b><b>Nach links kopieren</b></div></div>'''
gleich = [vgl(n, "gleich", g, g, "", "=") for n, g in (("Dokument_A.pdf", "2,4 MB · 29.11."), ("Foto_02.jpg", "3,8 MB · 14.09."), ("Foto_03.jpg", "4,4 MB · 14.09."), ("Notizen.md", "5 KB · 02.12."))]


def rueckfrage(klick):
    return (f'<div class="dialog"><h3>Ordner synchronisieren?</h3><p style="line-height:1.35">Nach rechts: 3, nach links: 1. Ersetzte Objekte kommen in den Papierkorb.</p>'
            f'<div><a>Abbrechen</a><a class="ok {klick}">Kopieren</a></div></div>')


TEXTE = {"de": ["Zwei Ordner, viel Geschiebe.", "Zwei Fenster. Ein Blick.", "F5 kopiert. F6 verschiebt.", "Suchen, bis es passt.",
         "Erst sammeln, dann ablegen.", "Viele Namen, ein Muster.", "Vergleichen. Angleichen.", "Kennst du das vom Finder?", "Das geht auch anders."],
         "en": ["Two folders, endless shuffling.", "Two panes. One view.", "F5 copies. F6 moves.", "Search until it fits.",
                "Collect first, drop later.", "Many names, one pattern.", "Compare. Synchronize.", "Does your Finder look like this?", "There’s another way."]}[SPRACHE]

BOGEN = [
    bogen(("notizen_blau", SPALTE, ZEILE, zeile(D[6], "blau")), ("notizen_weiss", SPALTE, ZEILE, zeile(D[6])),
          ("leer678", SPALTE, 3 * ZEILE, LEER.format("") + LEER.format(" g") + LEER.format("")),
          ("z7a", SPALTE, ZEILE, zeile(D[7], "g")), ("z7b", SPALTE, ZEILE, zeile(D[7])), ("z8a", SPALTE, ZEILE, zeile(D[8])), ("z8b", SPALTE, ZEILE, zeile(D[8], "g")),
          ("taste6", 160, 160, '<div class="taste">F6</div>'), ("dialog6", 520, 200, verschieben("")), ("dialog6_klick", 520, 200, verschieben("klick")),
          ("status_l1", SPALTE, 28, status("9 Objekte · 1 ausgewählt")), ("status_l8", SPALTE, 28, status("8 Objekte")), ("status_r7", SPALTE, 28, status("7 Objekte"))),
    bogen(("suche_leer", B, H, suche), *((f"sr{i}", 540, ZEILE, zeile(d)) for i, d in enumerate(TREFFER))),
    bogen(("ab1", B, H, ablage(T["links"], D)), ("ab2", B, H, ablage("Dokumente", DOKUMENTE))),
    bogen(("ab3", B, H, ablage("Downloads", DOWNLOADS)), ("ab4", B, H, ablage("Downloads", DOWNLOADS, True))),
    bogen(("samm0", 170, 42, stueck("b", "Foto_02.jpg")), ("samm1", 170, 42, stueck("d", "Plan_B.pdf")), ("samm2", 170, 42, stueck("b", "Grafik_A.png")),
          ("rr0", 540, ZEILE, zeile(D[3], "g")), ("rr1", 540, ZEILE, zeile(DOWNLOADS[2])), ("rr2", 540, ZEILE, zeile(DOKUMENTE[2], "g")),
          ("kop", 140, 36, knopf("Hierher kopieren")), ("kop_klick", 140, 36, knopf("Hierher kopieren", True)),
          ("umb", 780, 520, umb), ("umb_ok", 130, 36, knopf("Umbenennen")), ("umb_ok_klick", 130, 36, knopf("Umbenennen", True)),
          *((f"dat_a{i}", 150, 44, f'<div class="baustein rot">_{n[8:]}</div>') for i, n in enumerate(alte)),
          *((f"dat_b{i}", 150, 44, f'<div class="baustein rot">{a}</div>') for i, (a, _) in enumerate(neue))),
    bogen(*((f"rest_a{i}", 130, 44, f'<div class="baustein">{n[:7]}</div>') for i, n in enumerate(alte)),
          *((f"rest_b{i}", 130, 44, f'<div class="baustein">{b}</div>') for i, (_, b) in enumerate(neue)),
          ("ver", 900, 560, ver), ("summe2", 838, 30, SUMME.format(GRAU + "= gleich: 9</span>")), *((f"vn{i}", 838, 44, g) for i, g in enumerate(gleich)),
          ("syn", 160, 36, knopf("Synchronisieren …")), ("syn_klick", 160, 36, knopf("Synchronisieren …", True)),
          ("frage", 520, 160, rueckfrage("")), ("frage_klick", 520, 160, rueckfrage("klick"))),
]


def texte():
    from oberflaeche import dokument
    teile, schnitte = [], {}
    for i, t in enumerate(TEXTE, 1):
        teile.append(f'<div class="e" style="left:0;top:{130 * (i - 1)}px;width:{B}px;height:120px"><div class="text" style="font-size:76px">{e(t)}</div></div>')
        schnitte[f"text{i}"] = (0, 130 * (i - 1), B, 120)
    return dokument(teile, 130 * len(TEXTE)), schnitte, 130 * len(TEXTE)


if __name__ == "__main__":
    from oberflaeche import rendere
    ziel = WURZEL / "build/video/ebenen" / SPRACHE
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda b: rendere(*b, ziel), [*BOGEN, texte()]))
    # Fensterhälften für Übergang und Schluss
    for name, ausschnitt in (("halb_links", "2940:3040:0:0"), ("halb_rechts", "2180:3040:2940:0")):
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", ziel / "fenster.png", "-vf", f"crop={ausschnitt}", "-frames:v", "1", "-update", "1", ziel / f"{name}.png"], check=True)
