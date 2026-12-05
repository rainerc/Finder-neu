# Blog für twinpanes.com

- Beiträge: `posts/JJJJ-MM-TT-adresse.md`, Bilder: `img/` (im Text `![Beschreibung](img/datei.webp)`)
- Kopf jedes Beitrags zwischen zwei Zeilen `---`: `title`, `date` (JJJJ-MM-TT), `lang` (de/en), `summary`, optional `slug`, `translation` (slug der anderen Sprachfassung), `draft: true`
- Ein Beitrag erscheint in der Sprache, in der er geschrieben ist; mit `translation` werden zwei Fassungen verknüpft. Die deutsche Übersicht (`/de/blog/`) zeigt dann die deutsche, die englische (`/blog/`) die englische Fassung
- Erzeugen in den Upload-Ordner: `python3 -I scripts/blog.py ~/Downloads/twinpanes-website-upload/public` (leert und schreibt nur `blog/` und `de/blog/`), Entwürfe zum Ansehen mit `--entwuerfe`
- Danach hochladen wie in `docs/VERKAUF.md` → „Website hochladen“
- Das Skript warnt bei Gedankenstrichen und geraden Anführungszeichen in deutschen Texten
- Die drei Beiträge vom 10./12.12.2026 sind Beispiele (`draft: true`): ersetzen oder löschen
