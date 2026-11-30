# Regex-Assistent
@symbol: wand.and.stars
@section: Suchen und Ordnen
@keywords: regulärer Ausdruck, Regex, Muster, Ersetzen, Gruppen, Werkstatt, Assistent, Anleitung

Reguläre Ausdrücke sind Suchmuster für Text – etwa „alle Namen, die mit einem Datum beginnen“. TwinFolders hilft dir beim Erstellen, ohne dass du die Syntax kennen musst.

## Wo du ihn findest

- in der Suchleiste im Modus **Regex** (Zauberstab)
- in **Mehrere umbenennen** im Modus **Regex**

## Drei Reiter

1. **Werkstatt**: Muster mit farbiger Syntax, Ersetzung und deine echten Dateinamen als Testtexte. Rechts erklärt TwinFolders jedes Zeichen des Musters auf Deutsch und zeigt die Treffer mit Gruppen. Bausteine und Vorlagen fügst du per Klick ein; aus Beispielnamen kann TwinFolders ein Muster ableiten. Warnungen weisen auf Probleme hin (kein Treffer, doppelte oder leere Namen, fehlende Gruppe).
2. **Assistent**: Wähle ein Ziel wie „Datum umstellen“, „Teile tauschen“ oder „Enthält beide Wörter“, fülle ein paar Felder aus – fertig ist das Muster mit Erklärung und Vorschau. „In der Werkstatt verfeinern“ übergibt es zum Weiterbearbeiten.
3. **Anleitung & Beispiele**: eine Einführung in acht Kapiteln mit Beispielen, die du direkt an deinen Dateinamen ausprobieren kannst.

## Kleines Beispiel

Aus `Rechnung 2024-03-15.pdf` soll `2024-03-15 Rechnung.pdf` werden:

- Muster: `^(.+) (\d{4}-\d{2}-\d{2})`
- Ersetzung: `$2 $1`

`(…)` bildet eine Gruppe, `$1` und `$2` setzen die Gruppen in der Ersetzung wieder ein.
