# Entwurf 3c: Liquid-Glass-Icon und Landing Page

> **Icon abgelöst (14.12.2026):** Das App-Icon ist jetzt Variante D „Ordnerpaar“ (`icon-d.svg`, Varianten in `icon-varianten/`). Das Icon 3c war klein und unter macOS 14 nicht zu erkennen. Die Landing Page nach 3c bleibt, sie zeigt jetzt `icon-d.svg`.

Stand 14.12.2026. Entstanden in Claude Design (Projekt „TwinPanes Logo-Design“), von Rainer ausgewählt. Dieser Ordner ist die Übergabe an Claude Code.

## Dateien

| Datei | Inhalt |
|---|---|
| `landing-3c.html` | Landing Page (deutsch) als eigenständige HTML-Datei. Im Browser direkt aus dem Repo öffnen, die Screenshots kommen aus `../../website/public/screenshots/`. Im Headless-Chromium getestet: keine Konsolenfehler, Leiste und Popover funktionieren |
| `icon-3c.svg` | App-Icon 3c als Vektor (1024 × 1024, viewBox 256). Der Glaseffekt ist mit unscharfen Kopien der Farbflecken nachgebaut |
| `icon-3c-1024.png` | daraus gerendert |
| `icon-3c-1-grund.svg` … `icon-3c-4-dokument.svg` | dieselben Formen als Ebenen für Icon Composer, ohne Glaseffekt (den rechnet Icon Composer selbst) |
| `wordmark-3c-hell.svg`, `wordmark-3c-dunkel.svg` | Wortmarke „TwinPanes“ für hellen bzw. dunklen Grund, Schrift in Pfade umgewandelt (Archivo 800, Kerning per HarfBuzz), transparent, 482 × 104 |

## Icon 3c

- Motiv wie 2c („Gespiegelte Ordner“): zwei Ordner, Reiter nach außen, oben ein Dokument, das die Seite wechselt.
- Grund hell (#f8f4f4 → #eae7e7), darunter drei Farbflecken: Rot #ff563c unten links, Tinte #2d2b2b unten rechts, Rosé #ffc4b8 oben. Sie machen die Unschärfe des Glases sichtbar.
- Ordner: Rauchglas (Tinte, 42 % Deckkraft), Vorderklappe helles Glas mit Lichtkante.
- Dokument: rotes Glas (#ec3013, 82 %) mit drei weißen Zeilen.
- Ecken abgerundet, entgegen der Modernist-Regel „keine Rundungen“, weil Glas sonst nicht nach Glas aussieht.
- Offen: Wirkung bei 16 und 32 px ist nicht geprüft. Das bisherige Icon (`Support/Icon/AppIcon.svg`, Petrol/Bernstein) wird damit nicht automatisch ersetzt, das entscheidet Rainer.
- Hinweis macOS vor 26: Mit einer Icon-Composer-Datei (.icon) erzeugt Xcode 26 die Varianten für ältere Systeme selbst. Eigene Icons im Asset-Katalog werden laut Berichten im Apple-Entwicklerforum dann ignoriert. Vor einer Umstellung prüfen, wie `build-app.sh` heute das `.icns` baut.

## Wortmarke 3c

- „Twin“ + „Panes“ ohne Abstand, Archivo 800, Laufweite −0,02 em.
- Heller Grund: „Twin“ #201e1d, „Panes“ #c8250c. Dunkler Grund: „Twin“ #f3f2f2, „Panes“ #ff563c.
- Im Designentwurf stand „Panes“ noch in #dd2b0f. Vereinheitlicht auf das Akzentrot der Seite #c8250c (Rainers Entscheidung, 14.12.2026).
- Mit Icon davor (Icon-Höhe ≈ 1,6 × Versalhöhe, Abstand ≈ 0,45 × Schriftgröße), wie in der Logo-Übersicht des Designprojekts.
- In den SVGs ist die Schrift als Pfad gespeichert, sie braucht keine installierte Archivo. Für Fließtext und Überschriften der Website weiter die echte Schrift verwenden.

## Logo „TwinPanes for Mac“

- Rainers Wahl (16.12.2026, Variante A aus dem Entwurf https://claude.ai/artifact/BmfMHtsWpUMrajGc41Yq97): Icon D + Wortmarke 3c, darunter linksbündig unter dem „T“ die Zeile „for Mac“, Archivo 600, Grau #5f5b5a (hell) bzw. #bdb7b5 (dunkel). Eine Fassung für beide Sprachen; „Made for Mac“ bewusst nicht (erinnert an Apples Lizenzsiegel).
- Dateien in `docs/design/logo/` und `website/public/brand/`: `logo-for-mac-hell.svg`, `-dunkel.svg` (waagerecht), `logo-for-mac-gestapelt-hell.svg`, `-dunkel.svg` (Icon oben, alles mittig). Schrift als Pfade, keine Abhängigkeiten.
- Erzeugt mit `docs/design/logo/make-logo.py` (fonttools, brotli, uharfbuzz in eigener venv; Aufruf steht im Skript). Bei Änderungen an Icon oder Wortmarke neu laufen lassen.
- Kleinste Größe waagerecht etwa 56 px Höhe; darunter (z. B. Signatur-Logo, Favicon) Icon + Wortmarke ohne Zeile.
- Eingesetzt im Kopf beider Startseiten (16.12.2026, 52 px hoch; hochgeladen, Version 6e7d437b); unter 1000 px Breite zeigt der Kopf weiter Icon + Wortmarke ohne Zeile. Fußzeile (16.12.2026): Logo 48 px statt Icon + Wortmarke + „· Dateimanager …“ (sonst brach die Linkzeile um). Signatur und OG-Bild unverändert.

## Landing Page

Grundlage ist `website/public/de/index.html`. **Texte, Reihenfolge, Preise und Links sind unverändert**, nur die Gestaltung ist neu.

- Schrift Archivo (400/600/800), Mono IBM Plex Mono. Auf der Live-Seite die Schriften wie bisher lokal unter `website/public/fonts/` einbinden, nicht von Google Fonts laden (Datenschutz).
- Farben: Tinte #201e1d, Hintergrund #f3f2f2, Text gedämpft #5f5b5a, Akzentrot **#c8250c** (nicht #ec3013: weiße Schrift auf #ec3013 hat nur 4,2:1, #c8250c 5,6:1). Das hellere Rot nur für Flächen ohne Text.
- Glasflächen: `rgba(255,255,255,.55)` + `backdrop-filter: blur(22px) saturate(170%)` + Lichtkante `inset 0 1.5px 0` weiß. Dunkler Abschnitt „Für den Mac gebaut“ mit Rauchglas (`rgba(32,30,29,.42)`).
- Weiche Farbflecken (unscharfe Kreise) im Hintergrund über die ganze Seite verteilt.
- Navigation: links Icon + Wortmarke (`wordmark-3c-hell.svg`, ca. 22 px hoch) statt des einfarbigen Schriftzugs „TwinPanes“. Im Entwurf noch einfarbig, bei der Umsetzung ersetzen; in der Fußzeile ebenso.
- Hero: Überschrift links, großes Icon rechts, darunter das nachgebaute Programmfenster aus Glas.
- Highlights als große Glaskarten, Text und Beispiel nebeneinander, bei „Vergleichen“ und „Server“ seitenverkehrt.

### Mitlaufende Leiste („ruhige Variante“)

Ersetzt die geschwungene Spur der jetzigen Seite. Rainer hat die ruhige Variante gewählt.

- Gerade, fein gepunktete Linie links neben dem Inhaltsbereich (x = linker Rand des 1120-px-Containers − 30 px).
- Zehn Haltepunkte = Elemente mit `data-wp`: „Zwei Fenster haben viele …“, die fünf Highlight-Überschriften, „Werkzeugkiste“, „So sieht TwinPanes aus“, „Für den Mac gebaut“, „Einmal kaufen“. Die Linie läuft also durch Screenshots und dunklen Abschnitt bis zur Preisbox (Rainers Wunsch).
- Beim Scrollen füllt sich die Linie rot (bis 62 % Fensterhöhe), erreichte Punkte werden rot, an der Spitze wandert das rote Glasdokument aus dem Icon.
- Im dunklen Abschnitt (`#nativ`) sind Linie und Punkte hell.
- Ausgeblendet, wenn links weniger als ca. 40 px Rand bleiben (Fenster unter ca. 1200 px). Bei „Bewegung reduzieren“ ist die Linie gleich voll.

### Screenshot-Popover auf den Haltepunkten

- Haltepunkte mit `data-shot` sind echte `<button>` mit weißem Ring, `aria-label`, `aria-haspopup`, `aria-expanded`.
- Zuordnung: Zwei Fenster → 01, Regex → 03, Vergleichen → 02, Sammelablage → 05, Für den Mac gebaut → 04 (Suche/Spotlight). Server, Vorlagen und Werkzeugkiste ohne Bild.
- Hover oder Fokus zeigt eine Glaskarte (max. 480 px) rechts neben dem Punkt, Wegfahren schließt nach 180 ms. Klick hält offen, zweiter Klick, Klick daneben oder Esc schließt. Klick aufs Bild öffnet eine Großansicht (Esc oder Klick schließt).
- Die Bilder werden über `data-shot-key` an den Galeriebildern gefunden, nicht über den Dateipfad (der Design-Export hatte die Pfade ersetzt).
- Die Galerie „So sieht TwinPanes aus“ bleibt, weil die Leiste auf schmalen Bildschirmen fehlt.

### Bewusst nicht übernommen

- Nachtbild mit Bäumen, Bergen und Sternen im Kopf
- automatischer Hell-/Dunkel-Wechsel (`light-dark()`, `data-theme`)
- Paddle-Kaufknopf: in der jetzigen Seite ein TODO bis 01.03.2027, im Entwurf steht nur „Beta-Tester werden“

## Umsetzung (Aufgabe für Claude Code)

1. `website/public/de/index.html` nach diesem Entwurf umbauen. Struktur, `id`s (`highlights`, `werkzeuge`, `nativ`, `laden`), Meta-Tags, `hreflang`, Favicon und `checkout.js`-Einbindung der bestehenden Seite erhalten. Inline-Styles des Entwurfs in einen `<style>`-Block mit Klassen überführen, das Skript als eigenes `<script>` (kein DCLogic-Stub nötig).
2. Danach `website/public/index.html` (englisch) genauso, Texte aus der jetzigen englischen Fassung.
3. Prüfen mit `scripts/website.sh --vorschau`. **Nicht hochladen** ohne Rainers Freigabe.
4. Das App-Icon nur auf ausdrückliche Anweisung umstellen.
