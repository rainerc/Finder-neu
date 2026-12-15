# Ansichten
@symbol: list.bullet.rectangle
@section: Grundlagen
@keywords: Liste, Kurz, Miniaturen, Spalten, Galerie, Ordnerbaum, aufklappen, Spalten wählen, Sortieren, Ordnergrößen, unsichtbare Dateien, Schnellfilter, Zweigansicht

Jedes Fenster (und jeder Tab) hat seine eigene Ansicht. Umschalten über die Symbole im Fensterkopf oder per Tastatur:

| Ansicht | Kürzel | Wofür |
|---|---|---|
| Liste | {{key:viewList}} | Details, Sortieren, Ordner aufklappen |
| Kurz | {{key:viewBrief}} | viele Namen in mehreren Spalten |
| Miniaturen | {{key:viewIcons}} | Vorschaubilder (Fotos, PDFs) |
| Spalten | {{key:viewColumns}} | wie im Finder, ←/→ wechselt die Spalte |
| Galerie | {{key:viewGallery}} | großes Bild mit Leiste darunter |
| Ordnerbaum | {{key:viewTree}} | Baum ab dem aktuellen Ordner |

## Liste

- **Sortieren**: Klick auf einen Spaltenkopf, erneuter Klick dreht die Richtung um.
- **Spalten wählen**: Rechtsklick auf den Spaltenkopf (z. B. Erstellt, Zuletzt geöffnet, Endung, Tags, Rechte, Eigentümer). Spalten lassen sich verschieben; Breite und Reihenfolge werden gemerkt.
- **Spaltenbreite anpassen**: Doppelklick auf die Trennlinie im Spaltenkopf passt die Spalte an den längsten Inhalt an.
- **Ordner aufklappen** wie im Finder: Klick auf das Dreieck vor einem Ordner, oder → / ←. Mit gedrückter ⌥-Taste werden auch alle Unterordner aufgeklappt.

## Ordnerbaum

Zeigt den aktuellen Ordner als Baum. Ein Klick auf einen Ordner zeigt ihn im **anderen** Fenster an – so hast du links die Struktur und rechts den Inhalt. Doppelklick oder Return öffnet ihn im selben Fenster.

## Was angezeigt wird

- **Unsichtbare Dateien** ein/aus: {{key:toggleHidden}}
- **Ordner zuerst** oder gemischt einsortiert: Menü Darstellung bzw. Einstellungen.
- **Ordnergrößen**: werden im Hintergrund berechnet (nur auf lokalen Laufwerken). Pakete wie Apps oder Datenbanken zeigen immer ihre volle Größe.
- **Git-Status**: In Git-Projekten zeigt die Liste geänderte (M), neue (U/A), umbenannte (R) und ignorierte Dateien farbig; der Ordnertitel nennt Branch und Anzahl Änderungen. **Kursiv mit „I“** sind Objekte, die die `.gitignore` des Projekts ausschließt (z. B. `__pycache__`) – das sind normale Dateien, keine unsichtbaren (die erscheinen als ganze Zeile abgeblendet); „Unsichtbare Dateien“ ändert daran nichts. Ausblenden lassen sie sich mit {{key:hideGitIgnored}} (Menü Darstellung, auch in den Einstellungen).

## Filtern

- **Schnellfilter** {{key:quickFilter}}: Leiste über der Liste, blendet alles aus, was nicht passt. `*` und `?` sind erlaubt. Esc schließt.
- **Zweigansicht** {{key:branchView}}: zeigt alle Dateien aus allen Unterordnern in einer Liste (bis 20.000) – praktisch zum Sortieren nach Größe oder Datum über einen ganzen Baum.
- **Nur Ausgewähltes anzeigen** {{key:showOnlySelected}}: blendet alles außer der Auswahl aus.

Mehr zur Vorschau: [Vorschau und Schnellansicht](help:vorschau).
