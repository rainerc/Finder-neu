# Blog für twinpanes.com

## Blog-Editor (grafisch)

```
python3 -I scripts/blog-editor.py
```

Startet eine lokale Oberfläche (http://localhost:8790/, nur auf diesem Mac erreichbar) und öffnet sie im Standardbrowser. Strg-C im Terminal beendet den Editor samt Vorschau.

Ohne Terminal: Kurzbefehl **„Blog-Editor“** (Kurzbefehle-App, auch in der Menüleiste). Er führt `~/finder-neu/scripts/blog-editor-starten.sh` aus: startet den Editor im Hintergrund (Ausgabe in `~/Library/Logs/blog-editor.log`) oder öffnet ihn nur, wenn er schon läuft. Hat sich der Code des Editors seit dem Start geändert, startet der Kurzbefehl ihn selbst neu (ungesicherte Änderungen im alten Fenster lassen sich danach nicht mehr sichern). Beenden über den Knopf **Beenden** im Editor oder `scripts/blog-editor-starten.sh --beenden`. Der Kurzbefehl braucht in Kurzbefehle → Einstellungen → Erweitert „Skripte ausführen erlauben“.

**Zwei Websites:** Oben links wählst du, ob du für twinpanes.com oder clodius.de schreibst. clodius.de erscheint nur, wenn es `~/clodius-website/blog.py` gibt. Unterschiede dort:

- Beiträge und Bilder liegen in `~/clodius-website/blog/`, nicht in diesem (öffentlichen) Repo; nur Deutsch, keine Übersetzungen, kein Committen
- Veröffentlichte deutsche TwinPanes-Beiträge erscheinen dort automatisch als Anriss mit Link auf twinpanes.com. Ein Streifen oben im Editor nennt die, die auf clodius.de noch fehlen oder geändert wurden. Reihenfolge: erst twinpanes.com hochladen, dann clodius.de (was auf twinpanes.com noch nicht online ist, bleibt weg)
- „Seiten erzeugen“ schreibt immer ohne Entwürfe; Entwürfe zeigt nur die Vorschau (http://localhost:8789/)
- „Auf clodius.de hochladen …“ ersetzt die ganze Website clodius.de. Ohne Editor: `python3 -I ~/clodius-website/blog.py --hochladen`

Alles Folgende beschreibt twinpanes.com, gilt sonst aber für beide.

- **Links** alle Beiträge mit Datum, Sprache, ⇄ für verknüpfte Übersetzung und „Entwurf“; Suchfeld oben
- **Neuer Beitrag** legt einen Entwurf mit heutigem Datum an. Adresse (slug) entsteht aus dem Titel, bis man sie selbst ändert; Datei ist immer `posts/<Datum>-<Adresse>.md`. Datum oder Adresse ändern benennt die Datei um (bei veröffentlichten Beiträgen warnt der Editor, weil sich die Adresse ändert)
- **Sichern** (⌘S) schreibt die Datei. Ungesicherte Änderungen zeigt „ungesichert“; beim Wechseln fragt der Editor nach
- **Themen**: mit Komma getrennt; darunter stehen die schon benutzten Themen der Sprache zum Anklicken. Themen gelten je Sprache (deutsch „Neuigkeiten“, englisch „News“). Duplizieren übernimmt sie, eine neue Übersetzung nicht
- **Übersetzung**: Auswahl eines Beitrags der anderen Sprache; der Editor trägt die Verknüpfung in beiden Dateien ein und löst alte Verknüpfungen. **Übersetzung anlegen** öffnet eine neue Fassung in der anderen Sprache, schon verknüpft, mit Titel, Kurzfassung und Text des Originals zum Übersetzen (Adresse folgt dem Titel, bis man sie ändert)
- **Mehrere Beiträge auf einmal**: ⌘-Klick in der Liste wählt einzeln dazu, ⇧-Klick einen Bereich. Dann zeigt die Mitte die Sammelbearbeitung: Themen allen hinzufügen (vorhandene zum Anklicken), Themen bei allen entfernen (Kärtchen mit Anzahl), alle als Entwurf markieren oder „Entwurf“ bei allen entfernen. Ein normaler Klick öffnet wieder einen einzelnen Beitrag
- **Duplizieren** legt eine Kopie als neuen, noch ungesicherten Entwurf mit heutigem Datum und „(Kopie)“ im Titel an, ohne Verknüpfung
- **Text** in Markdown mit Knöpfen für Überschrift, fett (⌘B), kursiv (⌘I), Link (⌘K), Listen, Zitat, Code, Trennlinie. Rechts die Vorschau im Stil der Website, darüber die Hinweise von `blog.py` (Gedankenstriche, gerade Anführungszeichen) sowie fehlende Kurzfassung oder Bilder
- **Bilder**: „Bild hinzufügen …“, ins Textfeld ziehen oder einsetzen (⌘V). PNG, JPEG, HEIC und TIFF werden per `cwebp` (Qualität 85, höchstens 1440 px breit, gedreht nach EXIF) als WebP nach `img/` gesichert, WebP, GIF und SVG unverändert. Der Verweis `![Beschreibung](img/…)` landet an der Schreibmarke, „Beschreibung“ ist markiert zum Überschreiben. „Vorhandenes Bild …“ fügt ein schon abgelegtes Bild ein
- **Löschen …** legt die Datei in den Papierkorb und entfernt Verknüpfungen auf sie; Bilder bleiben
- **Seiten erzeugen** ruft `blog.py` auf; mit „Entwürfe mitnehmen“ (Standard) einschließlich Entwürfen. Ausgabe und Hinweise stehen im Protokoll unten
- **Vorschau öffnen** erzeugt die Seiten und startet `website.sh --vorschau` (http://localhost:8788/, öffnet den aktuellen Beitrag)
- **Committen und pushen** (Zahl = offene Änderungen): erzeugt die Seiten **ohne** Entwürfe neu, committet nur `blog/`, `website/public/blog/` und `website/public/de/blog/` und pusht auf `main` (bei Ablehnung einmal `git pull --rebase`, dann erneut)
- **Auf twinpanes.com hochladen …** (rot): zwei Rückfragen (die nennen Beiträge, die als Entwurf **nicht** mit hochgehen), erzeugt die Seiten ohne Entwürfe und lädt mit `website.sh --hochladen` die **ganze** Website hoch. Vorher committen, sonst warnt der Editor

## Von Hand

- Beiträge: `posts/JJJJ-MM-TT-adresse.md`, Bilder: `img/` (im Text `![Beschreibung](img/datei.webp)`)
- Kopf jedes Beitrags zwischen zwei Zeilen `---`: `title`, `date` (JJJJ-MM-TT), `lang` (de/en), `summary`, optional `slug`, `translation` (slug der anderen Sprachfassung), `tags` (Themen, mit Komma getrennt), `draft: true`
- Navigation: Übersichten sind nach Monaten gegliedert, oben stehen Themen und Monate als Links. Jedes Thema hat eine eigene Seite (`blog/tag/<thema>.html`, deutsch `de/blog/tag/<thema>.html`), Beitragsseiten haben oben „← Alle Beiträge“ und unter dem Datum ihre Themen
- Ein Beitrag erscheint in der Sprache, in der er geschrieben ist; mit `translation` werden zwei Fassungen verknüpft. Die deutsche Übersicht (`/de/blog/`) zeigt dann die deutsche, die englische (`/blog/`) die englische Fassung
- Erzeugen in den Upload-Ordner: `python3 -I scripts/blog.py website/public` (leert und schreibt nur `blog/` und `de/blog/`), Entwürfe zum Ansehen mit `--entwuerfe`
- Danach hochladen wie in `docs/VERKAUF.md` → „Website hochladen“
- Das Skript warnt bei Gedankenstrichen und geraden Anführungszeichen in deutschen Texten
- Die drei Beiträge vom 10./12.12.2026 sind Beispiele (`draft: true`): ersetzen oder löschen
