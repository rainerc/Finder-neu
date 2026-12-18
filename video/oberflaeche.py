#!/usr/bin/env python3
"""Zeichnet die TwinPanes-Oberfläche für den 3D-Film als einzelne PNG-Ebenen.

Alle Datei- und Ordnernamen sind erfunden und stehen in TEXTE. Das Skript liest
keine Ordner und benutzt keine Bildschirmfotos, private Namen können also nicht
in den Film geraten.

Aufruf:  python3 -I video/oberflaeche.py [de|en]
Ergebnis: build/video/ebenen/<sprache>/*.png
"""
import html
import pathlib
import subprocess
import sys
import tempfile

CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
WURZEL = pathlib.Path(__file__).resolve().parent.parent
SKALA = 4

# Maße in Punkten; szene_f5.py benutzt dieselben Zahlen.
B, H = 1280, 760
SEITE, SPALTE = 190, 545          # Seitenleiste, Breite eines Fensters
ZEILE0, ZEILE = 158, 32           # erste Listenzeile, Zeilenhöhe
NEU_LINKS, NEU_RECHTS = 3, 3      # Zeilennummer der drei Fotos links und rechts

TEXTE = {
    "de": dict(
        fav="Favoriten", orte="Orte", tags="Tags",
        seite=["Projekt A", "Downloads", "Dokumente"], platte=["Festplatte", "Sicherung"],
        tagnamen=[("#ff3b30", "Wichtig"), ("#34c759", "Erledigt")],
        links="Projekt A", rechts="Sicherung", name="Name", groesse="Größe", datum="Geändert",
        dateien=[("o", "Archiv", "--", "12.11.2026"), ("d", "Dokument_A.pdf", "2,4 MB", "29.11.2026"),
                 ("b", "Foto_01.jpg", "4,1 MB", "14.09.2026"), ("b", "Foto_02.jpg", "3,8 MB", "14.09.2026"),
                 ("b", "Foto_03.jpg", "4,4 MB", "14.09.2026"), ("b", "Foto_04.jpg", "4,2 MB", "14.09.2026"),
                 ("d", "Notizen.md", "4 KB", "30.11.2026"), ("d", "Tabelle_B.csv", "18 KB", "01.12.2026"),
                 ("d", "Video_01.mov", "52,4 MB", "02.10.2026")],
        status=["9 Objekte", "9 Objekte · 3 ausgewählt", "3 Objekte", "6 Objekte"],
        tasten=[("F2", "Umbenennen"), ("F3", "Ansicht"), ("F5", "Kopieren"), ("F6", "Verschieben")],
        dialog="3 Objekte kopieren", nach="Nach:", ziel="/Volumes/Sicherung", ab="Abbrechen", ok="Kopieren",
        zeile="F5 kopiert."),
    "en": dict(
        fav="Favorites", orte="Locations", tags="Tags",
        seite=["Project A", "Downloads", "Documents"], platte=["Disk", "Backup"],
        tagnamen=[("#ff3b30", "Important"), ("#34c759", "Done")],
        links="Project A", rechts="Backup", name="Name", groesse="Size", datum="Modified",
        dateien=[("o", "Archive", "--", "11/12/2026"), ("d", "Document_A.pdf", "2.4 MB", "11/29/2026"),
                 ("b", "Photo_01.jpg", "4.1 MB", "9/14/2026"), ("b", "Photo_02.jpg", "3.8 MB", "9/14/2026"),
                 ("b", "Photo_03.jpg", "4.4 MB", "9/14/2026"), ("b", "Photo_04.jpg", "4.2 MB", "9/14/2026"),
                 ("d", "Readme.md", "4 KB", "11/30/2026"), ("d", "Table_B.csv", "18 KB", "12/1/2026"),
                 ("d", "Video_01.mov", "52.4 MB", "10/2/2026")],
        status=["9 items", "9 items · 3 selected", "3 items", "6 items"],
        tasten=[("F2", "Rename"), ("F3", "View"), ("F5", "Copy"), ("F6", "Move")],
        dialog="Copy 3 items", nach="To:", ziel="/Volumes/Backup", ab="Cancel", ok="Copy",
        zeile="F5 copies."),
}

ORDNER = '<svg width="20" height="17" viewBox="0 0 20 17"><path d="M1 3a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v1H1z" fill="#2f9fd6"/><rect x="1" y="4.6" width="18" height="11.4" rx="2" fill="#55bdf0"/></svg>'
DOK = '<svg width="20" height="19" viewBox="0 0 20 19"><path d="M4.5 1h7.5l4 4v12.5H4.5z" fill="#fff" stroke="#a9adb3"/><path d="M12 1v4h4M7 9h6.5M7 11.5h6.5M7 14h4" fill="none" stroke="#a9adb3"/></svg>'
BILD = '<svg width="20" height="19" viewBox="0 0 20 19"><rect x="1.5" y="2.5" width="17" height="14" rx="1.5" fill="#fff" stroke="#a9adb3"/><rect x="3" y="4" width="14" height="11" fill="#bfe0f5"/><circle cx="13.3" cy="7" r="1.6" fill="#ffd34d"/><path d="M3 15l4.5-6 3.2 4 2-2 4.3 4z" fill="#4f9a68"/></svg>'
SYMBOL = {"o": ORDNER, "d": DOK, "b": BILD}
e = html.escape


def zeile(d, art=""):
    s, n, g, t = d
    return f'<div class="z {art}">{SYMBOL[s]}<b>{e(n)}</b><i>{g}</i><u>{t}</u></div>'


def fenster(x, titel, dateien, aktiv, t, frei=0):
    kopf = "ak" if aktiv else ""
    zeilen = "".join(zeile(d, "g" if i % 2 else "") for i, d in enumerate(dateien))
    for i in range(len(dateien), 15):
        zeilen += f'<div class="z {"g" if i % 2 else ""}"></div>'
    ansichten = "".join(f'<em class="{"an" if i == 0 else ""}">{s}</em>' for i, s in enumerate((
        '<path d="M2 4h12M2 8h12M2 12h12"/>', '<path d="M2 2h5v5H2zM9 2h5v5H9zM2 9h5v5H2zM9 9h5v5H9z"/>',
        '<path d="M2 2h12v12H2zM6 2v12M10 2v12"/>')))
    ansichten = ansichten.replace("<path", '<svg width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.4"><path').replace("/></em>", "/></svg></em>")
    return f'''<section style="left:{x}px"><div class="kopf {kopf}">{ORDNER}{e(titel)}</div>
<div class="nav"><span>‹</span><span>›</span><span>↑</span><p>{ansichten}</p></div>
<div class="spalten"><b>{t["name"]}</b><i>{t["groesse"]}</i><u>{t["datum"]}</u></div>
<div class="liste">{zeilen}</div></section>'''


def status(text):
    return f'<div class="status">{e(text)}</div>'


def seite(t):
    """Alle Ebenen auf einem Bogen; liefert HTML und die Ausschnitte."""
    d = t["dateien"]
    teile, schnitte = [], {}

    def ab(name, x, y, b, h, inhalt, stil=""):
        schnitte[name] = (x, y, b, h)
        teile.append(f'<div class="e" style="left:{x}px;top:{y}px;width:{b}px;height:{h}px;{stil}">{inhalt}</div>')

    leiste = f'<h4>{t["fav"]}</h4>' + "".join(f"<p>{ORDNER}{e(n)}</p>" for n in t["seite"])
    leiste += f'<h4>{t["orte"]}</h4>' + "".join(f'<p><svg width="20" height="14"><rect x="1" y="2" width="18" height="10" rx="2" fill="#b9bdc3"/><circle cx="15" cy="7" r="1.4" fill="#34c759"/></svg>{e(n)}</p>' for n in t["platte"])
    leiste += f'<h4>{t["tags"]}</h4>' + "".join(f'<p><svg width="20" height="14"><circle cx="10" cy="7" r="6" fill="{f}"/></svg>{e(n)}</p>' for f, n in t["tagnamen"])
    tasten = "".join(f"<span><b>{k}</b> {e(n)}</span>" for k, n in t["tasten"])
    ab("fenster", 0, 0, B, H, f'''<div class="seite"><div class="ampel"><s style="background:#ff5f57"></s><s style="background:#febc2e"></s><s style="background:#28c840"></s></div>{leiste}</div>
<div class="titel">{e(t["links"])}</div>
{fenster(SEITE, t["links"], d, True, t)}{fenster(SEITE + SPALTE, t["rechts"], d[:3], False, t)}
<div style="position:absolute;left:{SEITE}px;top:680px;width:{SPALTE}px">{status(t["status"][0])}</div>
<div style="position:absolute;left:{SEITE + SPALTE}px;top:680px;width:{SPALTE}px">{status(t["status"][2])}</div>
<div class="tasten">{tasten}</div>''', "background:#fff;overflow:hidden")

    y = H + 20
    for i in range(3):
        f = d[NEU_LINKS + i]
        ab(f"blau{i}", 0, y, SPALTE, ZEILE, zeile(f, "blau"))
        ab(f"weiss{i}", SPALTE + 20, y, SPALTE, ZEILE, zeile(f, "g" if (NEU_RECHTS + i) % 2 else ""), "background:#fff")
        y += ZEILE + 10
    ab("status_links", 0, y, SPALTE, 28, status(t["status"][1]))
    ab("status_rechts", SPALTE + 20, y, SPALTE, 28, status(t["status"][3]))
    y += 50
    for n, art in (("dialog", ""), ("dialog_klick", "klick")):
        x = 0 if not art else 540
        ab(n, x, y, 520, 160, f'<div class="dialog"><h3>{e(t["dialog"])}</h3><label>{e(t["nach"])}<q>{e(t["ziel"])}</q></label><div><a>{e(t["ab"])}</a><a class="ok {art}">{e(t["ok"])}</a></div></div>')
    ab("taste", 1080, y, 160, 160, '<div class="taste">F5</div>')
    y += 180
    ab("text", 0, y, 1000, 120, f'<div class="text">{e(t["zeile"])}</div>')
    hoehe = y + 140
    return dokument(teile, hoehe), schnitte, hoehe


def dokument(teile, hoehe, zusatz=""):
    schrift = (WURZEL / "website/public/fonts/Archivo-latin.woff2").as_uri()
    css = f'''@font-face{{font-family:Archivo;src:url({schrift});font-weight:100 900}}
*{{box-sizing:border-box;margin:0}}html,body{{background:transparent;height:{hoehe}px;overflow:hidden}}
body{{font:15px -apple-system,system-ui;color:#1d1d1f;position:relative;width:{B}px}}
.e{{position:absolute}}svg{{flex:none}}
.seite{{position:absolute;inset:0 auto 0 0;width:{SEITE}px;background:#f0f0f1;border-right:1px solid #d9d9dc;padding:18px 16px}}
.ampel{{display:flex;gap:8px;margin-bottom:22px}}.ampel s{{width:13px;height:13px;border-radius:50%}}
.seite h4{{font-size:12px;color:#8b8b90;margin:16px 0 6px}}.seite p{{display:flex;gap:8px;align-items:center;height:30px}}
.titel{{position:absolute;left:{SEITE}px;right:0;top:0;height:48px;line-height:48px;padding-left:18px;font-weight:700;font-size:16px;border-bottom:1px solid #dcdcdf}}
section{{position:absolute;top:48px;width:{SPALTE}px;height:632px;overflow:hidden;border-right:1px solid #d9d9dc}}
.kopf{{height:38px;display:flex;gap:9px;align-items:center;padding-left:16px;font-weight:700;color:#77777c;background:#f5f5f6;border-top:3px solid transparent}}
.kopf.ak{{background:#e2ebf8;color:#1d1d1f;border-top-color:#2f74f0}}
.nav{{height:40px;display:flex;gap:16px;align-items:center;padding:0 16px;color:#6b6b70;font-size:20px;background:#fafafa}}
.nav p{{margin-left:auto;display:flex;gap:4px}}.nav em{{width:30px;height:26px;border-radius:6px;display:grid;place-items:center}}.nav em.an{{background:#cfe0fb;color:#1c62dd}}
.spalten{{height:32px;display:flex;align-items:center;font-size:13px;border:solid #dcdcdf;border-width:1px 0}}
.spalten b{{flex:1;padding-left:45px}}.spalten i,.spalten u,.z i,.z u{{font-style:normal;text-decoration:none;color:#77777c}}
.spalten i,.z i{{width:90px;text-align:right}}.spalten u,.z u{{width:130px;padding-left:26px;white-space:nowrap}}
.z{{height:{ZEILE}px;display:flex;align-items:center;padding-left:16px;gap:9px}}.z b{{flex:1;font-weight:500}}.z i,.z u{{margin-left:-9px}}
.z.g{{background:#f4f5f6}}.z.blau{{background:#0a62e6;color:#fff}}.z.blau i,.z.blau u{{color:#d5e4ff}}
.status{{height:28px;line-height:28px;padding-left:16px;font-size:13px;color:#66666b;background:#f5f5f6;border-top:1px solid #dcdcdf;border-right:1px solid #d9d9dc}}
.tasten{{position:absolute;left:{SEITE}px;right:0;bottom:0;height:52px;display:flex;gap:10px;align-items:center;padding:0 16px;background:#f0f0f1;border-top:1px solid #d9d9dc}}
.tasten span{{background:#fff;border:1px solid #d2d2d6;border-radius:7px;padding:5px 12px}}
.dialog{{height:160px;background:#f7f7f8;padding:20px 22px;display:flex;flex-direction:column;gap:14px}}.dialog h3{{font-size:17px}}
.dialog label{{display:flex;align-items:center;gap:10px}}.dialog q{{quotes:none;flex:1;background:#fff;border:1px solid #c9c9ce;border-radius:6px;padding:5px 10px}}
.dialog div{{margin-top:auto;display:flex;justify-content:flex-end;gap:10px}}.dialog a{{background:#fff;border:1px solid #d2d2d6;border-radius:7px;padding:5px 18px}}.dialog a.ok{{background:#0a6cff;border-color:#0a6cff;color:#fff}}.dialog a.klick{{background:#0046b8}}
.taste{{height:160px;background:#f7f5f4;display:grid;place-items:center;font:800 64px Archivo;color:#c8250c}}
.text{{text-align:center;font:800 84px/120px Archivo;letter-spacing:-.02em;color:#201e1d}}'''
    return f'<!doctype html><meta charset="utf-8"><style>{css}{zusatz}</style><body>{"".join(teile)}'


def rendere(quelle, schnitte, hoehe, ziel):
    """Bogen im Browser aufnehmen und in Ebenen schneiden."""
    ziel.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        (tmp / "bogen.html").write_text(quelle, encoding="utf-8")
        bogen = tmp / "bogen.png"
        subprocess.run([CHROME, "--headless=new", f"--user-data-dir={tmp / 'profil'}", "--no-first-run",
                        "--allow-file-access-from-files", "--hide-scrollbars", "--default-background-color=00000000",
                        f"--force-device-scale-factor={SKALA}", f"--window-size={B},{hoehe}",
                        "--virtual-time-budget=2000", f"--screenshot={bogen}", (tmp / "bogen.html").as_uri()],
                       check=True, stderr=subprocess.DEVNULL, timeout=90)
        befehl = ["ffmpeg", "-v", "error", "-y", "-i", str(bogen)]
        for name, (x, y, b, h) in schnitte.items():
            befehl += ["-vf", f"crop={b * SKALA}:{h * SKALA}:{x * SKALA}:{y * SKALA}", "-frames:v", "1", "-update", "1", str(ziel / f"{name}.png")]
        subprocess.run(befehl, check=True)
    print(f"{len(schnitte)} Ebenen in {ziel}")


def main():
    sprache = sys.argv[1] if len(sys.argv) > 1 else "de"
    rendere(*seite(TEXTE[sprache]), WURZEL / "build/video/ebenen" / sprache)


if __name__ == "__main__":
    main()
