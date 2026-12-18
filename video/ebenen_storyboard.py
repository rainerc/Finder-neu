#!/usr/bin/env python3
"""Oberflächenebenen für die Storyboard-Szenen.

Alle Namen sind erfunden, siehe oberflaeche.py.
Aufruf:  python3 -I video/ebenen_storyboard.py [de|en]   → build/video/ebenen/<sprache>/*.png
"""
import pathlib
import re
import sys
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from oberflaeche import B, BILD, DOK, H, ORDNER, SEITE, SPALTE, SYMBOL, TEXTE, WURZEL, ZEILE, dokument, e, fenster, rendere, seite, zeile

SPRACHE = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] in TEXTE else "de"
T = TEXTE[SPRACHE]
D = T["dateien"]
ZUSATZ = '''
.los{height:100%;background:#fff}.los .oben{height:46px;background:#ececee;border-bottom:1px solid #d3d3d6;display:flex;align-items:center;gap:8px;padding:0 16px;font-weight:700}
.los .oben s{width:13px;height:13px;border-radius:50%}.los .oben span{color:#8b8b90;font-size:20px;font-weight:400;margin-left:10px}
.stueck{height:100%;display:flex;align-items:center;gap:8px;padding:0 12px;background:#fff;font-weight:500;white-space:nowrap}
.chip{height:100%;display:flex;align-items:center;justify-content:center;background:#cfe0fb;color:#124aa8;font-weight:600;white-space:nowrap;gap:8px}
.suche{position:absolute;left:190px;top:126px;width:544px;height:118px;background:#fafafa;border-bottom:1px solid #dcdcdf;padding:12px 14px}
.feld{height:44px;background:#fff;border:1.5px solid #8fb4f5;border-radius:10px}.wo{display:flex;gap:8px;align-items:center;margin-top:12px;font-size:14px;color:#66666b}
.wo b{background:#fff;border:1px solid #d2d2d6;border-radius:6px;padding:4px 10px;font-weight:500}.wo b.an{background:#8e8e93;color:#fff;border-color:#8e8e93}
.treffer{position:absolute;left:190px;top:244px;width:544px;height:436px;background:#fff;overflow:hidden}
.leiste{position:absolute;left:190px;right:0;top:616px;height:92px;background:#f3f3f4;border-top:1px solid #d3d3d6}
.leiste h5{position:absolute;left:18px;top:34px;font-size:15px}.leiste p{position:absolute;right:16px;top:28px;display:flex;gap:8px}.leiste p b{background:#fff;border:1px solid #d2d2d6;border-radius:7px;padding:8px 12px;font-weight:500}.leiste p b.an{background:#0a6cff;border-color:#0a6cff;color:#fff}
.tafel{height:100%;background:#f1f1f2;padding:26px 30px;position:relative}.tafel h3{font-size:21px;margin-bottom:16px}
.tafel .f{display:flex;gap:10px;align-items:center;margin-bottom:10px}.tafel .f i{font-style:normal;width:110px;color:#66666b}.tafel .f q{quotes:none;flex:1;background:#fff;border:1px solid #c9c9ce;border-radius:7px;padding:7px 12px;font:15px ui-monospace,Menlo}
.alt{position:absolute;left:30px;width:300px;height:44px;display:flex;gap:9px;align-items:center;color:#66666b}.pfeil{position:absolute;left:346px;font-size:22px;line-height:44px;color:#a0a0a5}
.baustein{height:100%;display:grid;place-items:center;background:#fff;font-weight:600;font-size:17px}.baustein.rot{background:#c8250c;color:#fff}
.v{height:100%;display:flex;align-items:center;background:#fff;padding:0 16px;gap:10px;white-space:nowrap}.v b{width:210px;font-weight:500}.v em{font-style:normal;width:150px;font-weight:600}.v i{font-style:normal;width:170px;color:#66666b}
.v .p{width:30px;font-size:20px;font-weight:700}.neu em,.neu .p{color:#d97706}.nur em,.nur .p{color:#0a6cff}
.summe{display:flex;gap:26px;font-weight:600;margin:18px 0 14px}.ta{position:absolute;left:30px;right:30px;top:130px;background:#fff;height:300px;border:1px solid #dcdcdf}.ta .v{height:44px}.ta .v.k{height:38px;color:#66666b;border-bottom:1px solid #dcdcdf}.ta .v.g{background:#f4f5f6}
.unten{position:absolute;left:30px;right:30px;bottom:24px;display:flex;gap:10px}.unten b{background:#fff;border:1px solid #d2d2d6;border-radius:7px;padding:8px 14px;font-weight:500}.unten b.an{margin-left:auto;background:#0a6cff;border-color:#0a6cff;color:#fff}
'''
AMPEL = '<s style="background:#ff5f57"></s><s style="background:#febc2e"></s><s style="background:#28c840"></s>'
GRUND = seite(T)[0]                      # enthält das ganze Fenster als erste Ebene
GRUND = GRUND[GRUND.index('<div class="seite">'):GRUND.index('<div class="e" style="left:0px;top:780px')].rsplit("</div>", 1)[0]


# Englische Wörter wie in der App (Support/Localization/en.lproj). Die Dateinamen sind so
# gewählt, dass die Listen auch auf Englisch alphabetisch sortiert sind.
WORTE = {
    "„Notizen.md“ verschieben": "Move “Readme.md”", "4 Objekte umbenennen": "Rename 4 Items",
    "Nach rechts: 3, nach links: 1. Ersetzte Objekte kommen in den Papierkorb.": "To the right: 3, to the left: 1. Replaced items go to the Trash.",
    "Ordner synchronisieren?": "Synchronize folders?", "Synchronisieren …": "Synchronize …", "Ersetzen durch": "Replace with",
    "Änderungsdatum dieses Jahr": "Date Modified this year", "Name enthält „Foto“": "Name contains “Photo”", "Art Bild": "Kind Image",
    "Nach rechts kopieren": "Copy to Right", "Nach links kopieren": "Copy to Left", "Hierher kopieren": "Copy Here", "Hierher verschieben": "Move Here",
    "Zurück zum Ordner": "Back to Folder", "Suchen in:": "Search in:", "Dieser Mac": "This Mac", "„Projekt A“": "“Project A”", "Projekt A": "Project A",
    "nur links": "left only", "links neuer": "left newer", "rechts neuer": "right newer", "gleich": "identical", "Sammelablage": "Stash", "Alle": "All",
    "Links": "Left", "Rechts": "Right", "Nach:": "To:", "Größe": "Size", "Geändert": "Modified", "Muster": "Pattern", "Umbenennen": "Rename",
    "Abbrechen": "Cancel", "Verschieben": "Move", "Kopieren": "Copy", "Objekte": "items", "ausgewählt": "selected", "Sicherung": "Backup",
    "Dokumente": "Documents", "Dokument_": "Document_", "Foto_Liste": "Photo_List", "Foto_": "Photo_", "Notizen": "Readme", "Tabelle_": "Table_",
    "Archiv": "Archive", "Anleitung": "Agenda", "Entwurf": "Drafts", "Grafik_": "Picture_", "Bericht": "Article", "Liste": "List",
    "(.+)_(\\d+)\\.(\\d+)\\.(\\d+)": "(.+)_(\\d+)-(\\d+)-(\\d+)", "$4-$3-$2_$1": "$4-$2-$3_$1",
}
SUCHE = re.compile("|".join(re.escape(w) + (r"(?!e)" if w == "Archiv" else "") for w in sorted(WORTE, key=len, reverse=True)))


def uebersetze(inhalt):
    """Deutsche Texte zwischen den Tags ersetzen, Daten und Zahlen umstellen."""
    if SPRACHE == "de":
        return inhalt

    def text(m):
        s = SUCHE.sub(lambda w: WORTE[w[0]], m[1])
        s = re.sub(r"_(\d\d)\.(\d\d)\.(\d{4})", r"_\2-\1-\3", s)
        s = re.sub(r"(\d\d)\.(\d\d)\.(\d{4})", lambda d: f"{int(d[2])}/{int(d[1])}/{d[3]}", s)
        s = re.sub(r"(\d\d)\.(\d\d)\.", lambda d: f"{int(d[2])}/{int(d[1])}", s)
        return ">" + re.sub(r"(\d),(\d)", r"\1.\2", s) + "<"
    return re.sub(r">([^<]+)<", text, inhalt)


def bogen(*ebenen):
    """(Name, Breite, Höhe, Inhalt) untereinander auf einen Bogen legen."""
    y, teile, schnitte = 0, [], {}
    for name, b, h, inhalt in ebenen:
        inhalt = uebersetze(inhalt)
        teile.append(f'<div class="e" style="left:0;top:{y}px;width:{b}px;height:{h}px;overflow:hidden{"" if name == "abspann" else ";background:#fff"}">{inhalt}</div>')
        schnitte[name] = (0, y, b, h)
        y += h + 12
    return dokument(teile, y, ZUSATZ), schnitte, y


def los(name, dateien):
    zeilen = "".join(zeile(d, "g" if i % 2 else "") for i, d in enumerate(dateien))
    zeilen += "".join(f'<div class="z {"g" if i % 2 else ""}"></div>' for i in range(len(dateien), 12))
    return f'<div class="los"><div class="oben">{AMPEL}<span>‹ ›</span>{e(name)}</div>{zeilen}</div>'


def stueck(art, name):
    return f'<div class="stueck">{SYMBOL[art]}{e(name)}</div>'


def vgl(name, status, links, rechts, art, p, extra=""):
    return f'<div class="v {art} {extra}"><span class="p">{p}</span>{DOK if "Foto" not in name else BILD}<b>{name}</b><em>{status}</em><i>{links}</i><i>{rechts}</i></div>'


fotos = [d for d in D if d[0] == "b"]
suche = f'''{GRUND}<div class="suche"><div class="feld"></div><div class="wo">Suchen in: <b>Dieser Mac</b><b class="an">„Projekt A“</b></div></div>
<div class="treffer"><div class="spalten"><b>Name</b><i>Größe</i><u>Geändert</u></div>{"".join(zeile(d, "g" if i % 2 else "") for i, d in enumerate(fotos))}{"".join(f'<div class="z {"g" if i % 2 else ""}"></div>' for i in range(len(fotos), 13))}</div>'''
ablage = f'''{GRUND}<div class="leiste"><h5>Sammelablage</h5><p><b>Alle</b><b class="an">Hierher kopieren</b><b>Hierher verschieben</b></p></div>'''
alte = ["Foto_01_14.09.2026.jpg", "Foto_02_14.09.2026.jpg", "Foto_03_21.09.2026.jpg", "Foto_04_02.10.2026.jpg"]
neue = [("2026-09-14", "_Foto_01.jpg"), ("2026-09-14", "_Foto_02.jpg"), ("2026-09-21", "_Foto_03.jpg"), ("2026-10-02", "_Foto_04.jpg")]
umbenennen = '<div class="tafel"><h3>4 Objekte umbenennen</h3><div class="f"><i>Muster</i><q>(.+)_(\\d+)\\.(\\d+)\\.(\\d+)</q></div><div class="f"><i>Ersetzen durch</i><q>$4-$3-$2_$1</q></div>'
umbenennen += "".join(f'<div class="alt" style="top:{190 + 62 * i}px">{BILD}{n}</div><div class="pfeil" style="top:{190 + 62 * i}px">→</div>' for i, n in enumerate(alte)) + "</div>"
paare = [vgl("Dokument_A.pdf", "links neuer", "2,4 MB · 29.11.", "2,2 MB · 03.11.", "neu", "«"),
         vgl("Foto_02.jpg", "nur links", "3,8 MB · 14.09.", "–", "nur", "←"),
         vgl("Foto_03.jpg", "nur links", "4,4 MB · 14.09.", "–", "nur", "←"),
         vgl("Notizen.md", "rechts neuer", "4 KB · 30.11.", "5 KB · 02.12.", "neu", "»")]
tabelle = '<div class="v k"><span class="p"></span><b style="width:240px">Name</b><em>Status</em><i>Links</i><i>Rechts</i></div>' + "".join(p.replace('class="v ', f'class="v {"g " if i % 2 else ""}') for i, p in enumerate(paare))
vergleich = f'''<div class="tafel"><div>Links: &nbsp;&nbsp;<b>Projekt A</b><br>Rechts: <b>Sicherung</b></div><div class="summe"><span style="color:#0a6cff">← nur links: 2</span><span style="color:#d97706">« links neuer: 1</span><span style="color:#d97706">» rechts neuer: 1</span><span style="color:#66666b">= gleich: 5</span></div>
<div class="ta">{tabelle}</div><div class="unten"><b>Nach rechts kopieren</b><b>Nach links kopieren</b><b class="an">Synchronisieren …</b></div></div>'''
SYSTEM = {"de": "Für den Mac · ab macOS 14 Sonoma", "en": "For Mac · macOS 14 Sonoma or later"}[SPRACHE]
CHIPS = {"de": (168, 92, 216), "en": (184, 100, 194)}[SPRACHE]
marke = WURZEL / "docs/design"

BOGEN = [
    bogen(("los_a", 560, 400, los("Projekt A", D)), ("los_b", 560, 400, los("Sicherung", D[:3])),
          ("los_c", 560, 400, los("Downloads", [("d", "Anleitung.pdf", "1,2 MB", "01.12.2026"), ("o", "Entwurf", "--", "20.11.2026"), ("b", "Grafik_A.png", "640 KB", "18.11.2026")])),
          ("los_d", 560, 400, los("Dokumente", [("d", "Bericht.pdf", "3,1 MB", "05.12.2026"), ("d", "Liste.csv", "12 KB", "22.11.2026")])),
          ("stueck_foto", 190, 44, stueck("b", "Foto_02.jpg"))),
    bogen(("suche", B, H, suche), ("chip1", CHIPS[0], 32, '<div class="chip">Name enthält „Foto“</div>'), ("chip2", CHIPS[1], 32, '<div class="chip">Art Bild</div>'),
          ("chip3", CHIPS[2], 32, '<div class="chip">Änderungsdatum dieses Jahr</div>'), *((f"weg{i}", SPALTE, ZEILE, f'<div style="background:#fff">{zeile(D[n])}</div>') for i, n in enumerate((1, 7, 8)))),
    bogen(("ablage", B, H, ablage), ("st0", 170, 42, stueck("b", "Foto_02.jpg")), ("st1", 170, 42, stueck("d", "Bericht.pdf")), ("st2", 170, 42, stueck("d", "Tabelle_B.csv"))),
    bogen(("umbenennen", 780, 460, umbenennen), *((f"dat{i}", 120, 44, f'<div class="baustein rot">{a}</div>') for i, (a, _) in enumerate(neue)), *((f"rest{i}", 130, 44, f'<div class="baustein">{b}</div>') for i, (_, b) in enumerate(neue))),
    bogen(("vergleich", 900, 560, vergleich), *((f"vz{i}", 838, 44, p) for i, p in enumerate(paare))),
    bogen(("icon", 512, 512, f'<div style="background:#f1edec"><img src="{(marke / "icon-d.svg").as_uri()}" width="512" height="512" style="display:block"></div>'),
          ("abspann", 900, 250, f'<div style="text-align:center"><img src="{(marke / "wordmark-3c-hell.svg").as_uri()}" height="92"><div style="font:600 34px/52px Archivo;color:#201e1d">{SYSTEM}</div><div style="font:600 40px/64px Archivo;color:#5f5b5a">twinpanes.com</div></div>')),
]

if __name__ == "__main__":
    ziel = WURZEL / "build/video/ebenen" / SPRACHE
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda b: rendere(*b, ziel), BOGEN))
