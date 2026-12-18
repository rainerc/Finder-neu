# 3D-Film für TwinPanes: Plan

Stand 18.12.2026. Vorbild: [„Claude Motion ist absolut irre“](https://www.youtube.com/watch?v=u_vmqnU8az8) von Dominik Lebersorger (Kalender-Animation).

## Empfehlung

- **Blender lokal auf dem Mac, von Claude per Skript gesteuert** (im Video „Level 3“, dort auf einem gemieteten Rechner).
- **Die Oberfläche ist der echten App nachgezeichnet**, nicht von einem KI-Videomodell erzeugt.
- **Nur erfundene Datei- und Ordnernamen** (Rainers Vorgabe, 18.12.2026): „Projekt A“, „Foto_02.jpg“, „Sicherung“. Keine Screenshots, keine echten Ordner, kein Benutzername.
- **Nur echte Abläufe:** Der Film zeigt, was TwinPanes wirklich kann, und die Schrift bleibt lesbar.
- **Ein Hauptfilm von gut 50 Sekunden** für YouTube. Aus denselben Szenen entstehen kurze Schleifen für die Website.
- **Zuerst eine Testszene von 6 Sekunden.** Erst wenn der Look stimmt, folgt der Rest.

## Was das Video zeigt

Der Autor geht auf jeder Stufe gleich vor: Referenzen sammeln, Briefing als `.md`, Storyboard mit sechs Bildern freigeben, dann bauen. Diese Reihenfolge übernehmen wir.

| Stufe | Technik | Kosten laut Einblendung (Kalender) |
|---|---|---|
| 1 | Claude schreibt die Animation als Webseite, ein Browser nimmt sie Bild für Bild auf | 0 € extra |
| 2 | dazu Bild- und Videomodelle über Higgsfield, dazu Skills | ca. 185 Credits (ca. 8 $) |
| 3 | Blender, von Claude gesteuert, auf gemietetem Grafikrechner bei Higgsfield | ca. 45 Credits (ca. 2 $) |

Das Video enthält bezahlte Werbung, Higgsfield ist der Sponsor. Das Lob dafür ist entsprechend einzuordnen.

## Welche Tools wir nutzen

| Tool aus dem Video | Für TwinPanes | Begründung |
|---|---|---|
| Claude (Code) | **ja** | Schreibt Oberfläche, Szenen, Kamera und Schnitt |
| Blender | **ja, lokal** | Kostenlos. Echtes Licht, Tiefenschärfe, Schatten. Dein M1 Max (32 Grafikkerne, 64 GB) sollte reichen, die Testszene zeigt es |
| Higgsfield: gemieteter Grafikrechner | **nur bei Bedarf** | Falls das Rendern hier zu lange dauert. Higgsfield nennt für 62 Bilder in 1080p rund 7 Minuten (ganze Miete 14) |
| Higgsfield: Bild-/Videomodelle | **nein** | Sie verfremden Schrift und Bedienelemente. Höchstens für einen Hintergrund |
| Skill `breakdown` | **als Anregung** | Zerlegt ein Produkt in Schichten. Anregung für schwebende Schichten, liefert aber nur Hochformat 1080 × 1920 |
| Skill `minimal-graphics` | nein | 2D, Hochformat |
| Skill `zachdfilms` | nein | Fotorealistische Was-wäre-wenn-Clips, braucht Higgsfield (ca. 80 Credits je 5 Sekunden) |
| Skills `stick-figure`, `map-route`, `graph` | nein | Passen nicht zum Thema |
| Claude Motion | nein | Laut Video und Presseberichten nur in Team- und Enterprise-Tarifen |

Zusätzlich, nicht aus dem Video:

- **Blender-Connector für Claude** (offiziell, ab Blender 4.2): praktisch, um in der geöffneten Szene etwas nachzustellen. Nicht nötig, weil Claude Blender auch über die Befehlszeile steuert.
- **ffmpeg, Node und Chrome** sind installiert. Damit entstehen Oberflächenebenen, Schnitt und Webfassungen.
- **Remotion** (Videos aus Code, für Einzelpersonen kostenlos) lassen wir weg. ffmpeg genügt für diesen Schnitt.

Higgsfield kostet nach aktuellen Angaben ab etwa 19 $ im Monat. Die Preise haben sich 2026 mehrfach geändert, deshalb vor einem Abo auf higgsfield.ai prüfen.

## Look

- **Grundidee:** Das TwinPanes-Fenster liegt als dünne Platte im Raum. Zeilen, Chips und Dateien sind eigene Plättchen mit Kante und Schatten, die sich lösen und fliegen können.
- **Farben wie die Website:** Grund #f3f2f2, Tinte #201e1d, Rot #c8250c als einziger Akzent. Die Oberfläche behält ihre echten Farben.
- **Licht:** große weiche Fläche von links oben, schwache Kante von hinten.
- **Kamera:** langsame Fahrten, leichte Schräge, 50 bis 85 mm, geringe Tiefenschärfe. Während einer Aktion steht sie ruhig.
- **Tempo:** Der Autor fand seine 1,5 Sekunden je Einstellung selbst zu schnell. Wir planen 5 bis 8 Sekunden je Funktion.
- **Schrift:** Archivo wie auf der Website, höchstens fünf Wörter je Einblendung.

## Storyboard (geplant 51 Sekunden, fertig 77,5, 16:9)

Standbilder: `build/video/storyboard/storyboard.png` (Skripte `video/ebenen_storyboard.py`, `storyboard.py`, `storyboard_bogen.py`). Look von Rainer freigegeben am 18.12.2026, der Einstieg mit losen Fenstern ist Rainers Idee.

| Nr. | Zeit | Bild | Einblendung |
|---|---|---|---|
| 1 | 0–6 s | Vier lose Fenster verdecken sich. Eine Datei soll von „Projekt A“ nach „Sicherung“, immer wieder schiebt sich ein Fenster davor | Zwei Ordner, viel Geschiebe. |
| 2 | 6–10 s | Überflüssige Fenster gleiten weg, die beiden richtigen rücken zusammen und rasten zu einem TwinPanes-Fenster ein | Zwei Fenster. Ein Blick. |
| 3 | 10–18 s | F5: drei Fotos fliegen in die rechte Liste (Testszene). Danach F6: Eine Datei wandert hinüber, links schließt sich die Lücke | F5 kopiert. F6 verschiebt. |
| 4 | 18–26 s | Chips rasten im Suchfeld ein, unpassende Dateien fallen weg | Suchen, bis es passt. |
| 5 | 26–34 s | Dateien aus drei Ordnern landen in der Sammelablage, „Hierher kopieren“ legt alle gemeinsam ab | Erst sammeln, dann ablegen. |
| 6 | 34–40 s | Das Datum löst sich hinten vom Namen und rastet vorn ein | Viele Namen, ein Muster. |
| 7 | 40–46 s | Fehlende Dateien heben sich ab und gleiten nach rechts, bis beide Ordner gleich sind | Vergleichen. Angleichen. |
| 8 | 46–51 s | Das Fenster klappt zum Icon zusammen, Name und Adresse | twinpanes.com |

**Rohfassung (18.12.2026):** Storyboard freigegeben, alle Szenen animiert: `build/video/twinpanes-rohfassung.mp4` (960 × 540, ohne Ton). Sie ist 61,5 s lang statt 51 s, davon gut 8 s Standbilder an den Szenenenden, die sich im Schnitt ohne Rendern kürzen lassen. Gerendert sind 1600 Bilder in 27 Minuten. Nacheinander: `oberflaeche.py`, `ebenen_storyboard.py`, `ebenen_film.py` (Ebenen), `film.py` in Blender (`--szenen 4` für eine einzelne Szene), `schnitt.py` (Einblendungen, Standzeiten).

**Neuer Einstieg (Rainers Wunsch, 18.12.2026):** Vor Szene 1 steht 2,4 s die Frage „Kennst du das vom Finder?“ über dem unscharfen ersten Bild („Does your Finder look like this?“). Während die überflüssigen Fenster weggleiten, folgt „Das geht auch anders.“ („There’s another way.“), dann „Zwei Fenster. Ein Blick.“ Alles entsteht im Schnitt (`VORSPANN` in `zeiten.py`), ohne Rendern. Der Finder wird damit doch genannt, aber nur als Frage, ohne Logo.

**Einstieg fair halten:** Die Fenster sind neutral gezeichnet, ohne Apple- oder Finder-Logo. macOS kann Fenster auch nebeneinander anordnen, deshalb zeigt die Szene nur das Hin und Her und behauptet nicht, es ginge dort nicht.

Reserve für spätere Kurzfilme: FTP/SFTP im Dateifenster, Größen-Browser, Git-Status, Ansichten, Vorlagen.

Damit der Film nicht veraltet: keine Preise, keine Termine, kein „(Beta)“ im Fenstertitel. Das alles steht in der YouTube-Beschreibung.

## Fassungen

| Fassung | Format | Zweck |
|---|---|---|
| Hauptfilm | 1920 × 1080, 30 Bilder/s, 77,5 s, deutsch und englisch | YouTube |
| Startbild-Schleife | 1920 × 1080, 6–8 s, stumm | Kopf der Startseite |
| Vier Funktionsschleifen | je 5–8 s, stumm | Highlights: Regex, Vergleichen, Sammelablage; Suche bei „Für den Mac gebaut“ |
| Kurzfassung | 1080 × 1920, 15–20 s | YouTube Shorts, eigener Bildausschnitt |

**Sprachen:** Alle Texte der Oberfläche und Einblendungen kommen aus einer Textdatei je Sprache. Die englische Fassung braucht nur einen zweiten Renderlauf.

**Website:**
- Schleifen selbst ausliefern, MP4 (H.264) mit Standbild. Cloudflare erlaubt höchstens 25 MiB je Datei, Ziel sind unter 3 MB je Schleife.
- Laden erst, wenn sie ins Bild kommen. Bei „Bewegung reduzieren“ bleibt das Standbild.
- Den Hauptfilm als Standbild mit Link auf YouTube zeigen. So lädt die Seite nichts von Google, und die Datenschutzerklärung muss dafür nicht um einen eingebetteten Player ergänzt werden.

**YouTube:** Beim Hochladen fragt YouTube nach KI-Inhalten. Offen animierte, nicht realistische Inhalte sind laut YouTube ausgenommen. Vor dem Hochladen die aktuelle Hilfeseite prüfen.

**Link am Schluss (Rainers Wahl, 18.12.2026):** Der Film bleibt ohne Link. Auf der Website kommt über die letzten gut 4 Sekunden eine sichtbare Schaltfläche „Beta laden“ / „Download beta“ (ab 1.0 Kauf), derselbe Link steht zusätzlich unter dem Video, weil die Schaltfläche im Vollbild fehlt. Auf YouTube `https://twinpanes.com/de/` bzw. `https://twinpanes.com/` in die erste Zeile der Beschreibung; anklickbar erst mit freigeschalteten „erweiterten Funktionen“, ein Abspann-Link verlangt das Partnerprogramm.

**Zwei Sprachfassungen (Rainers Wahl):** Deutsch zuerst, Englisch nach der Abnahme. Ebenen mit `de` / `en` als Argument, `film.py -- --sprache en`.

**Musik und Ton (Rainers Wahl, 18.12.2026: Cool-Jazz):** 32 Takte AABA in D, Tempo 124, Kontrabass, Jazzgitarre, Klavier, Fingerschnippen, Becken und Snare. Die Noten stehen in `video/akustik.py`, gespielt werden Aufnahmen echter Instrumente (`video/instrumente.py`, stimmt jede Aufnahme nach). `video/ton.py -- cool` schreibt `build/video/ton-cool.wav`, der Film wird mit `schnitt.py --ton build/video/ton-cool.wav` geschnitten. Synthesizer-Klänge lehnte Rainer ab („bieder“, „zu sehr nach Synthesizer“). Weitere Stücke im selben Skript: `bebop`, `trio`, `zupf`. Der schräge Einstieg ist gewollt. Kein Sprecher, so funktioniert der Film stumm und in jeder Sprache.

**Klangquellen (alle CC0, keine Namensnennung nötig), unter `build/video/klaenge/`, nicht im Git:** [dsmolken.double-bass](https://github.com/sfzinstruments/dsmolken.double-bass), [karoryfer.emilyguitar](https://github.com/sfzinstruments/karoryfer.emilyguitar), [body_percussion](https://github.com/sfzinstruments/body_percussion), [VSCO 2 CE](https://github.com/sgossner/VSCO-2-CE).

**Lesezeiten (18.12.2026):** Die Dialoge waren zu kurz zu sehen. `video/zeiten.py` dehnt sechs Stellen weich (Dialoge zu F5 und F6, Umbenennen, Vergleich, „Ordner synchronisieren?“), `film.py -- --ruhe` rendert dafür nur 454 Zusatzbilder. Bildzahlen und Standzeiten stehen seitdem nur noch in dieser Datei.

**Deutsche Fassung abgenommen (18.12.2026):** `build/video/twinpanes-film-de.mp4`, 1920 × 1080, 77,5 s mit neuem Einstieg, Cool-Jazz. Die englische Fassung wird danach gerendert.

## Ablauf

| Schritt | Claude | Rainer |
|---|---|---|
| 1. Referenzen | Merkmale aus deinen Beispielen ableiten | 2–3 Videos nennen, deren Look dir gefällt |
| 2. Oberfläche | App in Ebenen nachzeichnen (`video/oberflaeche.py`), nur mit erfundenen Namen | – |
| 3. Testszene | Szene 3 (F5), 6 Sekunden; Renderzeit je Bild messen | Look freigeben |
| 4. Storyboard | Acht Standbilder in Blender | freigeben oder ändern |
| 5. Rohfassung | Alle Szenen grob gerendert, mit Schnitt | Tempo und Reihenfolge freigeben |
| 6. Endfassung | Rendern, Ton, deutsch und englisch, Schleifen | Musik auswählen, Abnahme |
| 7. Veröffentlichen | Website einbauen, Texte für YouTube entwerfen | Kanal und Upload, Freigabe der Website |

**Renderzeit** (gemessen am 18.12.2026 auf dem M1 Max mit der Testszene, 64 Samples): 7,2 s je Bild in 1080p, rund 31 s in 4K. 51 Sekunden sind 1530 Bilder je Sprache, also etwa 3 Stunden in 1080p und 13 Stunden in 4K. Das geht über Nacht, ein Grafikrechner ist nicht nötig.

**Testszene:** `./video/film_f5.sh de` zeichnet, rendert und schneidet nach `build/video/twinpanes-f5-de.mp4`.

**Termine:** Zum öffentlichen Beta-Aufruf am 18.01.2027 Startbild-Schleife und Szene 3 als Kurzclip. Der ganze Film zur Version 1.0 am 01.03.2027.

## Risiken

- **Oberfläche ändert sich bis 1.0:** Ebenen und Texte bleiben getrennt von Kamera und Licht, dann genügt ein neuer Renderlauf.
- **Schrift flimmert bei schräger Kamera:** Oberflächenebenen mindestens in doppelter Auflösung, in der Testszene prüfen.
- **Film verspricht zu viel:** Jede Aktion läuft in der Reihenfolge der echten App, nur gerafft. Bei F5 gehört der Dialog dazu.

## Ablage

- Skripte, Texte und Oberflächenebenen: `video/` im Repo (öffentlich)
- Gerenderte Bilder und Filme: `build/video/`, nicht im Git

## Quellen

- Skills aus dem Video: <https://github.com/maverickmaltin/claude-animate-skills> (Code unter MIT-Lizenz; Anleitung gelesen, nicht installiert)
- Blender-Connector: <https://claude.com/resources/tutorials/using-the-blender-connector-in-claude>
- Higgsfield: [Preise](https://higgsfield.ai/blog/higgsfield-pricing-explained), [Grafikrechner](https://higgsfield.ai/blog/higgsfield-gpu-harness)
- Claude Motion: <https://www.mindstudio.ai/blog/claude-motion-pricing-access>
- Remotion-Lizenz: <https://www.remotion.dev/docs/license/pricing>
- Cloudflare-Grenzen: <https://developers.cloudflare.com/workers/platform/limits/>
- YouTube zu KI-Inhalten: <https://support.google.com/youtube/answer/14328491>

## Website-Einbau (hochgeladen am 18.12.2026, Version 53b00ab1)
- Knopf „Film ansehen“ / „Watch the film“ im Kopf beider Startseiten öffnet ein Fenster (`<dialog id="film">`) mit dem Film der jeweiligen Sprache; in den letzten gut 4 s erscheint der Beta-Knopf im Bild.
- Dateien `website/public/film/twinpanes-de|en.mp4` und `.webp` erzeugt `video/webfassung.sh de|en` (nach jedem neuen Schnitt erneut ausführen).
- Der Film liegt auf dem eigenen Server (kein YouTube, sonst stimmt die Datenschutzerklärung nicht mehr). Er lädt erst beim Klick und ganz, weil die Live-Seite auf Range-Anfragen mit 200 statt 206 antwortet und Safari Videos so nicht abspielt.
- Abspann nennt „Für den Mac · ab macOS 14 Sonoma“ („For Mac · macOS 14 Sonoma or later“).
- Nach der Beta Beta-Text und Beta-Knöpfe im Filmfenster anpassen.
