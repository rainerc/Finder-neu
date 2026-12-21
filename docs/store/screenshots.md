# Screenshot-Plan

Format: **2880 × 1800** (16:10), PNG ohne Transparenz, 1 bis 10 Bilder je Sprache. Sechs reichen, die ersten drei zählen
am meisten. Immer die **Store-Version** aufnehmen, sie sieht anders aus als die direkte (keine Befehlszeile, kein Papierkorb
in der Seitenleiste).

| Nr. | Motiv | Überschrift de | Überschrift en |
| --- | --- | --- | --- |
| 1 | Zwei Fenster, links `Projekte/Fotos 2026`, rechts Backup-Platte, je Seite eigene Tabs, Vorschau-Spalte an | Beide Seiten im Blick. | Keep both sides in view. |
| 2 | Ordner vergleichen (⇧⌘D), Unterschiede in beide Richtungen | Sieh, was fehlt und was neuer ist. | See what is missing and what is newer. |
| 3 | Mehrere umbenennen, Regex-Werkstatt mit farbigen Gruppen | Umbenennen in Serie, gut erklärt. | Batch renaming, clearly explained. |
| 4 | Sammelablage mit Dateien aus drei Ordnern | Einsammeln und gemeinsam ablegen. | Collect first, drop together. |
| 5 | Links Mac, rechts Server (FTP) | Dein Server als ganz normaler Ordner. | Your server, just like a folder. |
| 6 | Suche mit Bedingungen als Chips | Finden, was du meinst. | Find what you mean. |

## Aufbau

Heller Hintergrund wie auf der Website, Überschrift oben, darunter das App-Fenster. Fenster mit **1440 × 840 pt**
aufnehmen (ergibt 2880 × 1680 Pixel, bei 1200 pt waren Spalten und Knöpfe gekürzt); die Vorlage verkleinert es auf 1200 × 700 pt,
dann bleibt oben Platz für eine Zeile. Zusammengesetzt wird es aus einer HTML-Vorlage mit
`docs/design/signatur/render-banner.swift`, wie beim Signatur-Banner.

## Aufnehmen

`scripts/store-screenshots.py` baut eine eigene Demo-App (Store-Version mit der Bundle-ID `de.clodius.twinfold.demo`, eigener
Container) und startet sie je Motiv mit passenden Ordnern, Fenstergröße und neutraler Seitenleiste. Die Einstellungen der
anderen TwinPanes-Fassungen bleiben unberührt.

1. `python3 -I scripts/store-screenshots.py bauen`, dann `… 1 de` (Motiv, Sprache). Beim ersten Start gibt Rainer die
   Festplatte frei.
2. Demo-Daten liegen in `/Users/Shared/TwinPanes-Demo` (deutsch) und `/Users/Shared/TwinPanes-Demo-EN` (englische Namen).
   Keine echten Dateien, Servernamen oder Favoriten im Bild; für Motiv 5 vorher
   `python3 -I scripts/store-demo-ftp.py de` starten (FTP, nur 127.0.0.1, erfundene Dateiliste).
3. Rainer nimmt auf: ⌘⇧4, Leertaste, ⌥-Klick aufs Fenster (ohne Schatten).
4. `… montieren 1 de <aufnahme.png>` setzt die Überschrift darüber (Vorlage `screenshot-vorlage.html`) und legt
   `build/store-bilder/de/1.png` ab, 2880 × 1800 ohne Alphakanal.
5. Am Ende `… ende`.

Stand 21.12.2026: alle zwölf Bilder (de und en) fertig in `build/store-bilder/`, die Aufnahmen in `aufnahmen/`; alle zwölf in App Store Connect hochgeladen.
