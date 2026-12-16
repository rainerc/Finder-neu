#!/usr/bin/env python3
"""Logo „TwinPanes for Mac“: Icon D + Wortmarke 3c + Zeile „for Mac“, als SVG ohne Schriftabhängigkeit.

Rainers Wahl am 16.12.2026 (Variante A aus dem Entwurf „TwinPanes Logo mit Zusatzzeile“).
Die Zeile ist Archivo 600 (aus website/public/fonts, variable Schrift), per HarfBuzz gesetzt
und in Pfade umgewandelt, wie die Wortmarke selbst (Archivo 800).

Braucht fonttools, brotli und uharfbuzz, z. B. in einer eigenen Umgebung:
  python3 -m venv /tmp/fontenv && /tmp/fontenv/bin/pip install fonttools brotli uharfbuzz
  /tmp/fontenv/bin/python docs/design/logo/make-logo.py

Schreibt nach docs/design/logo/ und website/public/brand/:
  logo-for-mac-hell.svg / -dunkel.svg            waagerecht (Icon links)
  logo-for-mac-gestapelt-hell.svg / -dunkel.svg  gestapelt (Icon oben, mittig)
"""
import io
import re
from pathlib import Path

import uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

REPO = Path(__file__).resolve().parents[3]
DESIGN = REPO / "docs/design"
SCHRIFT = REPO / "website/public/fonts/Archivo-latin.woff2"
ZIELE = [DESIGN / "logo", REPO / "website/public/brand"]

ZEILE = "for Mac"
GEWICHT = 600
GROESSE = 32          # in Einheiten der Wortmarke (deren Versalhöhe ≈ 60,5)
LAUFWEITE = -0.01     # em
FARBE = {"hell": "#5f5b5a", "dunkel": "#bdb7b5"}

# Wortmarke 3c: viewBox 482,5 × 103,7; Grundlinie 81,26, Versalhöhe 60,46, „T“ beginnt bei x = 6,11
WM_B, WM_H, WM_GRUND, WM_LINKS, WM_RECHTS = 482.5, 103.7, 81.264, 6.112, 475.33


def zeile_als_pfad(text, groesse, x0, grundlinie):
    """Text in einen SVG-Pfad (absolute Koordinaten) und seine Breite."""
    tt = TTFont(SCHRIFT)
    roh = io.BytesIO()  # HarfBuzz liest kein woff2: als TrueType-Daten übergeben
    tt.flavor = None
    tt.save(roh)
    daten = roh.getvalue()
    tt = TTFont(io.BytesIO(daten))
    upem = tt["head"].unitsPerEm
    glyphen = tt.getGlyphSet(location={"wght": GEWICHT})
    face = hb.Face(daten)
    font = hb.Font(face)
    font.set_variations({"wght": GEWICHT})
    puffer = hb.Buffer()
    puffer.add_str(text)
    puffer.guess_segment_properties()
    hb.shape(font, puffer, {"kern": True, "liga": True})
    skala = groesse / upem
    sperren = LAUFWEITE * upem
    namen = tt.getGlyphOrder()
    stifte, x = [], 0.0
    for info, pos in zip(puffer.glyph_infos, puffer.glyph_positions):
        pen = SVGPathPen(glyphen)
        # Schriftkoordinaten (y nach oben) → SVG (y nach unten)
        tp = TransformPen(pen, (skala, 0, 0, -skala, x0 + (x + pos.x_offset) * skala, grundlinie - pos.y_offset * skala))
        glyphen[namen[info.codepoint]].draw(tp)
        stifte.append(pen.getCommands())
        x += pos.x_advance + sperren
    breite = (x - sperren) * skala
    return " ".join(s for s in stifte if s), breite


def innenteil(svg_text):
    """Inhalt eines SVG ohne äußeres <svg> und <title>."""
    innen = re.sub(r"^.*?<svg[^>]*>|</svg>\s*$", "", svg_text, flags=re.S)
    innen = re.sub(r"<metadata>.*?</metadata>", "", innen, flags=re.S)  # C2PA-Nachweis der Wortmarke gilt nicht fürs neue Logo
    return re.sub(r"<title>.*?</title>", "", innen, flags=re.S).strip()


def eindeutig(innen, praefix):
    """ids im Icon eindeutig machen (falls mehrere Logos auf einer Seite stehen)."""
    for id_ in set(re.findall(r'id="([^"]+)"', innen)):
        innen = innen.replace(f'id="{id_}"', f'id="{praefix}-{id_}"').replace(f"url(#{id_})", f"url(#{praefix}-{id_})")
    return innen


def logo(art, gestapelt):
    icon = eindeutig(innenteil((DESIGN / ("icon-d.svg" if art == "hell" else "icon-d-dunkel.svg")).read_text()),
                     f"tp{'s' if gestapelt else 'w'}{art[0]}")
    wort = innenteil((DESIGN / f"wordmark-3c-{art}.svg").read_text())
    titel = f"TwinPanes for Mac, {'gestapelt' if gestapelt else 'waagerecht'}, für {art}en Grund"
    if not gestapelt:
        # Icon links, so hoch wie Wortmarke + Zeile; Zeile linksbündig unter dem „T“
        grund_zeile = WM_GRUND + 38
        oben, unten = WM_GRUND - 60.46, grund_zeile
        icon_g = 116
        icon_y = (oben + unten) / 2 - icon_g / 2
        wm_x = icon_g + 29
        pfad, _ = zeile_als_pfad(ZEILE, GROESSE, wm_x + WM_LINKS + 1.5, grund_zeile)
        breite, y0, hoehe = wm_x + WM_RECHTS + 6, icon_y, icon_g
        teile = [f'<svg x="0" y="{icon_y:.2f}" width="{icon_g}" height="{icon_g}" viewBox="0 0 256 256">{icon}</svg>',
                 f'<g transform="translate({wm_x} 0)">{wort}</g>']
    else:
        # Icon oben mittig, Wortmarke darunter, Zeile mittig unter der Wortmarke
        icon_g, wm_y = 160, 150
        grund_zeile = wm_y + WM_GRUND + 40
        mitte = (WM_LINKS + WM_RECHTS) / 2
        _, zb = zeile_als_pfad(ZEILE, GROESSE, 0, 0)
        pfad, _ = zeile_als_pfad(ZEILE, GROESSE, mitte - zb / 2, grund_zeile)
        breite, y0, hoehe = WM_B, 0, grund_zeile + 12
        teile = [f'<svg x="{mitte - icon_g / 2:.2f}" y="0" width="{icon_g}" height="{icon_g}" viewBox="0 0 256 256">{icon}</svg>',
                 f'<g transform="translate(0 {wm_y})">{wort}</g>']
    teile.append(f'<path fill="{FARBE[art]}" d="{pfad}"/>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{breite:.1f}" height="{hoehe:.1f}" '
            f'viewBox="0 {y0:.2f} {breite:.1f} {hoehe:.1f}" role="img" aria-label="TwinPanes for Mac">'
            f'<title>{titel}</title>{"".join(teile)}</svg>\n')


def main():
    for ziel in ZIELE:
        ziel.mkdir(parents=True, exist_ok=True)
    for art in ("hell", "dunkel"):
        for gestapelt in (False, True):
            name = f"logo-for-mac{'-gestapelt' if gestapelt else ''}-{art}.svg"
            svg = logo(art, gestapelt)
            for ziel in ZIELE:
                (ziel / name).write_text(svg)
            print(name, len(svg), "Bytes")


if __name__ == "__main__":
    main()
