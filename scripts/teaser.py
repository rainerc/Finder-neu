#!/usr/bin/env python3
"""Setzt den gelben Teaser („Neu · … →“) über die Überschrift der beiden Startseiten.

Aufruf: python3 -I scripts/teaser.py <gebauter public-Ordner> [JJJJ-MM-TT]

- website.sh ruft das Skript beim Bauen auf; die Dateien in website/public bleiben unberührt.
- Neuer Hinweis: unten TEASER ändern (immer nur einer, das Neueste ersetzt das Vorherige).
  Kein Hinweis: TEASER = None
- „bis“ ist der letzte Tag. Danach baut website.sh die Seiten ohne Teaser; von der
  Live-Seite verschwindet er also erst mit dem nächsten Hochladen.
- {anzahl} wird durch die Zahl der Funktionen auf der Seite „Alle Funktionen“ ersetzt.
- Das Datum als zweites Argument ist nur zum Testen da.
"""
import datetime, html, sys
from pathlib import Path

# Links relativ zur jeweiligen Startseite: de/index.html und index.html
TEASER = {
    "bis": "2027-01-18",
    "de": ("Neu", "Alle {anzahl} Funktionen auf einer Seite", "funktionen.html"),
    "en": ("New", "All {anzahl} features on one page", "features.html"),
}

SEITEN = {"de": "de/index.html", "en": "index.html"}
STELLE = '<div class="htxt">\n'
CSS = """.neu{align-self:flex-start;display:inline-flex;align-items:center;gap:14px;padding:10px 22px 10px 10px;border-radius:99px;background:#ffd02e;color:#201e1d;font-size:20px;line-height:1.25;font-weight:700;text-decoration:none;box-shadow:inset 0 1.5px 0 rgba(255,255,255,.7),0 12px 28px rgba(214,158,0,.38);transition:transform .15s}
.neu b{flex:none;padding:8px 16px;border-radius:99px;background:#201e1d;color:#ffd02e;font-size:17px;font-weight:800}
.neu span{text-wrap:balance}
.neu i{font-style:normal;font-size:24px;line-height:1}
.neu:hover{transform:translateY(-2px)}
@media(max-width:600px){.neu{font-size:17px;gap:10px;padding:8px 14px 8px 8px}.neu b{font-size:15px;padding:7px 12px}.neu i{font-size:20px}}
@media(prefers-reduced-motion:reduce){.neu{transition:none}.neu:hover{transform:none}}
"""


def einmal(text, alt, neu, datei):
    if text.count(alt) != 1:
        sys.exit(f"Teaser: {alt.strip()!r} in {datei} nicht genau einmal gefunden")
    return text.replace(alt, neu)


def main():
    public = Path(sys.argv[1])
    heute = datetime.date.fromisoformat(sys.argv[2]) if len(sys.argv) > 2 else datetime.date.today()
    if not TEASER:
        return print("Kein Teaser eingetragen")
    if heute > datetime.date.fromisoformat(TEASER["bis"]):
        return print(f"Teaser abgelaufen (galt bis {TEASER['bis']}), Startseiten ohne Teaser")
    for lang, datei in SEITEN.items():
        marke, text, ziel = TEASER[lang]
        p = public / datei
        if not ziel.startswith("https://") and not (p.parent / ziel.split("#")[0]).is_file():
            sys.exit(f"Teaser: Ziel {ziel} fehlt neben {datei}")
        if "{anzahl}" in text:
            anzahl = (p.parent / ziel.split("#")[0]).read_text(encoding="utf8").count("<li><h3>")
            if not anzahl:
                sys.exit(f"Teaser: keine Funktionen in {ziel} gefunden")
            text = text.replace("{anzahl}", str(anzahl))
        s = p.read_text(encoding="utf8")
        e = html.escape
        zeile = f'   <a class="neu" href="{e(ziel)}"><b>{e(marke)}</b><span>{e(text)}</span><i aria-hidden="true">→</i></a>\n'
        s = einmal(s, STELLE, STELLE + zeile, datei)
        s = einmal(s, "</style>", CSS + "</style>", datei)
        p.write_text(s, encoding="utf8")
        print(f"Teaser {lang} (bis {TEASER['bis']}): {marke} · {text}")


if __name__ == "__main__":
    main()
