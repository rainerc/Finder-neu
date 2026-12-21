#!/usr/bin/env python3
"""Startet die Demo-App für die Store-Screenshots (docs/store/screenshots.md).

  python3 -I scripts/store-screenshots.py bauen      Demo-App bauen (Store-Version, eigene Kennung)
  python3 -I scripts/store-screenshots.py 1 de       Motiv 1 auf Deutsch zeigen
  python3 -I scripts/store-screenshots.py ende       Demo-App beenden
  python3 -I scripts/store-screenshots.py montieren 1 de aufnahme.png
                                                     Aufnahme mit Überschrift auf 2880 × 1800 setzen (build/store-bilder/de/1.png)

Die Demo-App hat die Bundle-ID de.clodius.twinfold.demo und damit einen eigenen Container: Einstellungen der direkten
und der Store-Version bleiben unberührt. Alles, was ein Motiv braucht, kommt als Startparameter (UserDefaults liest sie
vorrangig), nichts wird in fremde Einstellungen geschrieben.
"""
import base64, html, json, pathlib, plistlib, subprocess, sys, time, uuid

REPO = pathlib.Path(__file__).resolve().parent.parent
BAU = REPO / "build/appstore/DemoData"
APP = BAU / "Build/Products/Debug/TwinPanes.app"
GROESSE = (1440, 840)   # Fenster in Punkten → 2880 × 1680 Pixel, in der Vorlage auf 1200 × 700 verkleinert
ORTE = {
    "de": dict(wurzel="TwinPanes-Demo", projekte="Projekte", backup="Backup-Platte", fotos="Fotos 2026", umbenennen="Umbenennen",
               bild="Hochzeit_0412.heic", auswahl="Auswahl.pdf", texte="Texte/Angebot_v2.txt", logo="Website/assets/logo.png",
               album="Export/Album.pdf"),
    "en": dict(wurzel="TwinPanes-Demo-EN", projekte="Projects", backup="Backup Drive", fotos="Photos 2026", umbenennen="Rename",
               bild="Wedding_0412.heic", auswahl="Selection.pdf", texte="Documents/Quote_v2.txt", logo="Website/assets/logo.png",
               album="Export/Album.pdf"),
}
HINWEIS = {
    1: "Im linken Fenster das Bild …_0412.heic anklicken, dann aufnehmen.",
    2: "⇧⌘D drücken und warten, bis der Vergleich fertig ist. Dann aufnehmen.",
    3: r"⌘A, F2, „Regex“, Muster ^(\d{4})-(\d{2})-(\d{2})_(.+)$ und Ersetzung $4 $3.$2.$1 (englisch $4 $2-$3-$1), dann „Werkstatt …“.",
    4: "Direkt aufnehmen (Sammelablage unten).",
    5: "Vorher scripts/store-demo-ftp.py starten. Server links in der Seitenleiste anklicken, warten, aufnehmen.",
    6: "⌘F, „Hochzeit“ tippen → „Name enthält“, dann „2026“ → „Geändert im Jahr 2026“. Dann aufnehmen.",
}


TITEL = {
    1: {"de": "Beide Seiten im Blick.", "en": "Keep both sides in view."},
    2: {"de": "Sieh, was fehlt und was neuer ist.", "en": "See what is missing and what is newer."},
    3: {"de": "Umbenennen in Serie, gut erklärt.", "en": "Batch renaming, clearly explained."},
    4: {"de": "Einsammeln und gemeinsam ablegen.", "en": "Collect first, drop together."},
    5: {"de": "Dein Server als ganz normaler Ordner.", "en": "Your server, just like a folder."},
    6: {"de": "Finden, was du meinst.", "en": "Find what you mean."},
}


def beenden():
    subprocess.run(["pkill", "-f", str(APP / "Contents/MacOS/TwinPanes")])
    time.sleep(1)


def bauen():
    subprocess.run(["xcodegen", "generate", "--quiet"], cwd=REPO, check=True)
    nummer = subprocess.run(["git", "rev-list", "--count", "HEAD"], cwd=REPO, capture_output=True, text=True).stdout.strip()
    subprocess.run(["xcodebuild", "-quiet", "-project", "FinderErsatz.xcodeproj", "-scheme", "TwinPanesAppStore",
                    "-derivedDataPath", str(BAU), "-configuration", "Debug", f"DEVELOPMENT_TEAM={(REPO / '.team-id').read_text().strip()}",
                    f"CURRENT_PROJECT_VERSION={nummer}", "PRODUCT_BUNDLE_IDENTIFIER=de.clodius.twinfold.demo", "build"],
                   cwd=REPO, check=True)


def daten(objekt):
    return "<data>" + base64.b64encode(json.dumps(objekt).encode()).decode() + "</data>"


def spalten(name_breite, datum=140, groesse=80):
    """Spalten der Liste (Name, Datum, Größe) in dem Format, in dem NSTableView sie sichert (NSKeyedArchiver)."""
    breiten = [("name", name_breite, False), ("modified", datum, False), ("size", groesse, False), ("kind", 120, True), ("created", 140, True),
               ("accessed", 140, True), ("extension", 70, True), ("tags", 100, True), ("permissions", 130, True), ("owner", 90, True)]
    U, objekte = plistlib.UID, ["$null"]

    def neu(x):
        objekte.append(x)
        return U(len(objekte) - 1)

    k_dict = neu({"$classname": "NSDictionary", "$classes": ["NSDictionary", "NSObject"]})
    k_array = neu({"$classname": "NSArray", "$classes": ["NSArray", "NSObject"]})
    schluessel = [neu(x) for x in ("Identifier", "Width", "Hidden")]
    eintraege = [neu({"$class": k_dict, "NS.keys": schluessel, "NS.objects": [neu(i), neu(float(b)), neu(v)]}) for i, b, v in breiten]
    wurzel = neu({"$class": k_array, "NS.objects": eintraege})
    archiv = {"$version": 100000, "$archiver": "NSKeyedArchiver", "$top": {"Array": wurzel}, "$objects": objekte}
    return "<data>" + base64.b64encode(plistlib.dumps(archiv, fmt=plistlib.FMT_BINARY)).decode() + "</data>"


def zeigen(motiv, sprache):
    o = ORTE[sprache]
    wurzel = pathlib.Path("/Users/Shared") / o["wurzel"]
    projekte = wurzel / o["projekte"]
    fotos, backup = projekte / o["fotos"], wurzel / o["backup"] / o["fotos"]
    links = {3: projekte / o["umbenennen"], 5: projekte / "Website", 6: projekte}.get(motiv, fotos)
    for p in (links, backup):
        if not p.is_dir():
            sys.exit(f"Demo-Ordner fehlt: {p}")

    def seite(*pfade):
        return {"selected": 0, "tabs": [{"path": str(p), "viewMode": "list", "showHidden": False, "sortKey": "name", "sortAscending": True}
                                        for p in pfade]}

    # Motiv 1 zeigt eigene Tabs je Seite
    mehr_links = [projekte / ("Texte" if sprache == "de" else "Documents"), projekte / "Website"] if motiv == 1 else []
    mehr_rechts = [backup / "Export"] if motiv == 1 else []
    for p in mehr_links + mehr_rechts:
        if not p.is_dir():
            sys.exit(f"Demo-Ordner fehlt: {p}")

    sitzung = {"id": str(uuid.uuid4()).upper(), "name": "lastSession", "left": seite(links, *mehr_links), "right": seite(backup, *mehr_rechts),
               "activeIsLeft": motiv != 5, "showInspector": motiv == 1, "showPanePreview": False, "saved": 0}
    favoriten = [{"id": str(uuid.uuid4()).upper(), "name": p.name, "url": p.as_uri() + "/"}
                 for p in (projekte, fotos, wurzel / o["backup"])]
    ablage = [fotos / o["bild"], fotos / o["album"], projekte / o["texte"], projekte / o["logo"]] if motiv == 4 else []
    ja, nein = "<true/>", "<false/>"
    werte = {
        "AppleLanguages": f"({sprache})", "AppleLocale": "de_DE" if sprache == "de" else "en_US",
        "lastSession": daten(sitzung), "sidebarFavorites": daten(favoriten),
        "dropStack": "(" + ",".join(json.dumps(str(p), ensure_ascii=False) for p in ablage) + ")",
        "recentFolders": "()", "ApplePersistenceIgnoreState": ja, "AppleShowScrollBars": "WhenScrolling", "appearance": "light", "restoreLastSession": ja, "showDropStack": ja if motiv == 4 else nein,
        "showButtonBar": nein, "showActionBar": nein, "menuBar.enabled": nein, "dropShelf.enabled": nein,
        "sidebar.favorites": ja, "sidebar.tags": ja,
        **{f"sidebar.{x}": nein for x in ("places", "cloud", "network", "remote", "smart", "workspaces")},
    }
    if motiv == 5:
        werte["sidebar.remote"] = ja
        werte["sidebar.tags"] = nein
        werte["remoteConnections"] = daten([{"id": str(uuid.uuid4()).upper(), "name": "Webserver" if sprache == "de" else "Web server",
                                             "kind": "ftp", "host": "127.0.0.1", "port": 2121, "user": "demo", "path": "/website"}])
    werte["NSTableView Columns v3 FileListColumns"] = (
        spalten(195 if motiv == 1 else 345) if sprache == "de"  # englische Daten sind länger
        else spalten(180 if motiv == 1 else 325, 167, 68))
    kern = "SwiftUI.ModifiedContent<FinderErsatz.ContentView, SwiftUI._EnvironmentKeyWritingModifier<Swift.Optional<FinderErsatz.BrowserState>>>"
    b, h = GROESSE
    rahmen = f"400 400 {b} {h} 0 0 2560 1409 "
    for modul in ("FinderErsatz", "TwinPanes", "TwinPanesAppStore"):
        k = kern.replace("FinderErsatz.", modul + ".")
        for name in (f"SwiftUI.ModifiedContent<{k}, SwiftUI._AppearanceActionModifier>-1-AppWindow-1",
                     f"SwiftUI.ModifiedContent<SwiftUI.ModifiedContent<{k}, SwiftUI._AppearanceActionModifier>, SwiftUI._FlexFrameLayout>-1-AppWindow-1",
                     f"SwiftUI.WindowGroup<SwiftUI.ModifiedContent<{k}, SwiftUI._AppearanceActionModifier>>-1-AppWindow-1"):
            werte["NSWindow Frame " + name] = rahmen
    args = [x for k, v in werte.items() for x in ("-" + k, v)]
    beenden()
    # Keine Datei mitgeben: Die App öffnet dafür ein zweites Fenster (als Tab)
    subprocess.run(["open", "-n", "-a", str(APP), "--args", *args], check=True)
    print(f"Motiv {motiv} ({sprache}): {HINWEIS[motiv]}")


def montieren(motiv, sprache, aufnahme):
    quelle = pathlib.Path(aufnahme).expanduser().resolve()
    if not quelle.is_file():
        sys.exit(f"Aufnahme fehlt: {quelle}")
    masse = subprocess.run(["sips", "-g", "pixelWidth", "-g", "pixelHeight", str(quelle)], capture_output=True, text=True).stdout.split()
    masse = (int(masse[masse.index("pixelWidth:") + 1]), int(masse[masse.index("pixelHeight:") + 1]))
    if masse != (GROESSE[0] * 2, GROESSE[1] * 2):
        print(f"Achtung: Aufnahme hat {masse[0]} × {masse[1]} statt {GROESSE[0] * 2} × {GROESSE[1] * 2} Pixel (Fenstergröße oder Schatten?)")
    ordner = REPO / "build/store-bilder" / sprache
    ordner.mkdir(parents=True, exist_ok=True)
    seite, roh, ziel = ordner / f"{motiv}.html", ordner / f"{motiv}-roh.png", ordner / f"{motiv}.png"
    vorlage = (REPO / "docs/store/screenshot-vorlage.html").read_text()
    seite.write_text(vorlage.replace("{{sprache}}", sprache).replace("{{titel}}", html.escape(TITEL[motiv][sprache]))
                     .replace("{{repo}}", REPO.as_uri()).replace("{{bild}}", quelle.as_uri()))
    subprocess.run(["swift", str(REPO / "docs/design/signatur/render-banner.swift"), str(seite), str(roh), "1440", "900"], check=True)
    # App Store Connect nimmt keine Bilder mit Alphakanal
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(roh), "-pix_fmt", "rgb24", str(ziel)], check=True)
    roh.unlink()
    print(ziel)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a == ["bauen"]:
        bauen()
    elif a == ["ende"]:
        beenden()
    elif len(a) == 2 and a[0].isdigit() and int(a[0]) in HINWEIS and a[1] in ORTE:
        zeigen(int(a[0]), a[1])
    elif len(a) == 4 and a[0] == "montieren" and a[1].isdigit() and int(a[1]) in TITEL and a[2] in ORTE:
        montieren(int(a[1]), a[2], a[3])
    else:
        sys.exit(__doc__)
