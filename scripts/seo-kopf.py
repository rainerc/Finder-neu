#!/usr/bin/env python3
"""Setzt Vorschaukarten (Open Graph/Twitter) und Datenfelder (JSON-LD) in die
beiden Startseiten der Website ein: website/public/index.html und de/index.html.

Aufruf: python3 -I scripts/seo-kopf.py
Der Block steht zwischen <!-- seo:anfang --> und <!-- seo:ende --> und wird bei jedem
Lauf ersetzt. Preise, Termine und Funktionen hier pflegen, wenn sie sich auf der Seite ändern.
"""
import json, re
from pathlib import Path

PUBLIC = Path(__file__).resolve().parent.parent / "website/public"
SITE = "https://twinpanes.com"
BILD = f"{SITE}/brand/og-image.png"
SCREENSHOTS = [f"{SITE}/screenshots/{n}" for n in
               ("01-zwei-fenster.webp", "02-vergleichen.webp", "03-regex.webp", "04-suche.webp")]
AUTOR = {"@type": "Person", "@id": "https://clodius.de/#rainer", "name": "Rainer Clodius", "url": "https://clodius.de/",
         "sameAs": ["https://mastodon.social/@rainerc"]}

TEXTE = {
    "en": dict(
        datei="index.html", url=f"{SITE}/", locale="en_US", alt_locale="de_DE",
        titel="TwinPanes – the dual-pane file manager for macOS",
        beschreibung="TwinPanes is a native dual-pane file manager for macOS: copy queue, stash, Mail-style search. No subscription.",
        bild_alt="TwinPanes with two folder panes side by side on macOS",
        os="macOS 14 Sonoma or later", kategorie="File manager",
        funktionen=["Two panes side by side, each with its own tabs",
                    "Six views: list, icons, thumbnails, columns, gallery, folder tree",
                    "Batch rename with regular expressions, assistant and live preview",
                    "Compare and sync folders, compare text files, find duplicates",
                    "Stash: collect files from several folders and drop them at once",
                    "SFTP, FTP and FTPS servers in a pane; SMB and AFP network shares",
                    "Templates for new files, including folder structures and permissions",
                    "Spotlight search with conditions, saved as smart folders",
                    "Remappable keyboard shortcuts, function keys included",
                    "Git status, checksums, text and hex viewer, archives (ZIP, 7z, tar)",
                    "Workspaces, log and undo for almost every change",
                    "Built-in help in English and German"],
        preis_url=f"{SITE}/#laden"),
    "de": dict(
        datei="de/index.html", url="https://twinpanes.de/de/", locale="de_DE", alt_locale="en_US",
        titel="TwinPanes – Dateimanager mit zwei Fenstern für macOS",
        beschreibung="TwinPanes ist ein nativer Dateimanager mit zwei Fenstern für macOS: Kopier-Warteschlange, Sammelablage, Suche wie in Apple Mail. Ohne Abo.",
        bild_alt="TwinPanes mit zwei Ordnerfenstern nebeneinander unter macOS",
        os="macOS 14 Sonoma oder neuer", kategorie="Dateimanager",
        funktionen=["Zwei Fenster nebeneinander, jedes mit eigenen Tabs",
                    "Sechs Ansichten: Liste, Symbole, Miniaturen, Spalten, Galerie, Ordnerbaum",
                    "Stapel-Umbenennen mit regulären Ausdrücken, Assistent und Live-Vorschau",
                    "Ordner vergleichen und synchronisieren, Textdateien vergleichen, Duplikate finden",
                    "Sammelablage: Dateien aus mehreren Ordnern sammeln und gemeinsam ablegen",
                    "SFTP-, FTP- und FTPS-Server im Fenster; SMB- und AFP-Freigaben",
                    "Vorlagen für neue Dateien, auch Ordnerstrukturen mit Rechten",
                    "Spotlight-Suche mit Bedingungen, als intelligenter Ordner speicherbar",
                    "Alle Tastenkürzel frei belegbar, auch die Funktionstasten",
                    "Git-Status, Prüfsummen, Text- und Hex-Betrachter, Archive (ZIP, 7z, tar)",
                    "Arbeitsbereiche, Protokoll und Widerrufen fast aller Änderungen",
                    "Eingebaute Hilfe auf Deutsch und Englisch"],
        preis_url="https://twinpanes.de/de/#laden"),
}


def block(lang, t):
    daten = {
        "@context": "https://schema.org",
        "@graph": [
            {"@type": "WebSite", "@id": f"{SITE}/#website", "url": f"{SITE}/", "name": "TwinPanes",
             "inLanguage": ["en", "de"], "publisher": {"@id": "https://clodius.de/#rainer"}},
            AUTOR,
            {"@type": "SoftwareApplication", "@id": f"{SITE}/#app", "name": "TwinPanes",
             "url": t["url"], "description": t["beschreibung"], "inLanguage": lang,
             "applicationCategory": "UtilitiesApplication", "applicationSubCategory": t["kategorie"],
             "operatingSystem": t["os"], "processorRequirements": "Apple silicon, Intel (Universal)",
             "image": BILD, "screenshot": SCREENSHOTS, "featureList": t["funktionen"],
             "author": {"@id": "https://clodius.de/#rainer"}, "publisher": {"@id": "https://clodius.de/#rainer"},
             "releaseNotes": f"{SITE}/blog/",
             "offers": [
                 {"@type": "Offer", "name": "Launch price" if lang == "en" else "Einführungspreis",
                  "price": "19.00", "priceCurrency": "EUR", "validFrom": "2027-03-01",
                  "priceValidUntil": "2027-04-30", "availability": "https://schema.org/PreOrder",
                  "url": t["preis_url"]},
                 {"@type": "Offer", "name": "Licence" if lang == "en" else "Lizenz",
                  "price": "29.00", "priceCurrency": "EUR", "validFrom": "2027-05-01",
                  "availability": "https://schema.org/PreOrder", "url": t["preis_url"]}]},
        ]}
    e = lambda s: s.replace("&", "&amp;").replace('"', "&quot;").replace("<", "&lt;")
    zeilen = [
        "<!-- seo:anfang (erzeugt von scripts/seo-kopf.py, dort ändern) -->",
        f'<meta property="og:type" content="website">',
        f'<meta property="og:site_name" content="TwinPanes">',
        f'<meta property="og:title" content="{e(t["titel"])}">',
        f'<meta property="og:description" content="{e(t["beschreibung"])}">',
        f'<meta property="og:url" content="{t["url"]}">',
        f'<meta property="og:locale" content="{t["locale"]}">',
        f'<meta property="og:locale:alternate" content="{t["alt_locale"]}">',
        f'<meta property="og:image" content="{BILD}">',
        '<meta property="og:image:width" content="1200">',
        '<meta property="og:image:height" content="630">',
        f'<meta property="og:image:alt" content="{e(t["bild_alt"])}">',
        '<meta name="twitter:card" content="summary_large_image">',
        '<script type="application/ld+json">',
        json.dumps(daten, ensure_ascii=False, indent=1).replace("</", "<\\/"),
        "</script>",
        "<!-- seo:ende -->",
    ]
    return "\n".join(zeilen)


def main():
    for lang, t in TEXTE.items():
        datei = PUBLIC / t["datei"]
        html = datei.read_text(encoding="utf8")
        neu = block(lang, t)
        if "<!-- seo:anfang" in html:
            html = re.sub(r"<!-- seo:anfang.*?<!-- seo:ende -->", lambda m: neu, html, count=1, flags=re.S)
        else:
            m = re.search(r'<link rel="icon"', html)
            if not m:
                raise SystemExit(f"{datei}: <link rel=\"icon\"> nicht gefunden")
            html = html[: m.start()] + neu + "\n" + html[m.start():]
        datei.write_text(html, encoding="utf8")
        print(f"{t['datei']}: Kopfdaten gesetzt")


if __name__ == "__main__":
    main()
