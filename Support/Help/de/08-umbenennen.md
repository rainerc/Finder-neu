# Umbenennen
@symbol: character.cursor.ibeam
@section: Dateien
@keywords: F2, umbenennen, Datum einfügen, mehrere, Stapel, Batch, Texteditor, Regex, Nummerieren, Vorlagen, Verlauf

## Ein Objekt

- {{key:rename}} öffnet den Umbenennen-Dialog. Mit **Datum einfügen** setzt du das heutige Datum, das Änderungs- oder Erstellungsdatum in einem Format deiner Wahl an der Schreibmarke ein.
- In der Listenansicht geht es auch wie im Finder: auf den **Namen eines bereits ausgewählten Objekts klicken** und kurz warten. Return übernimmt, Esc bricht ab.

## Mehrere auf einmal

Sind mehrere Objekte ausgewählt, öffnet derselbe Befehl **Umbenennen** ({{key:rename}}) den Dialog **Mehrere umbenennen** mit Live-Vorschau. Er öffnet sich mit der zuletzt benutzten Art:

- **Ersetzen**: Text suchen und ersetzen
- **Regex**: reguläre Ausdrücke mit `$1`, `$2` … in der Ersetzung – mit [Regex-Assistent](help:regex). Das Menü **Vorlagen** bietet die letzten 15 Muster, deine eigenen Vorlagen („Als Vorlage sichern …“) und mitgelieferte Beispiele an.
- **Hinzufügen**: Text vor oder nach dem Namen
- **Formatieren**: neuer Name mit fortlaufender Nummer
- **Datum**: Änderungs-, Erstellungs- oder heutiges Datum davor oder dahinter

Das Ganze ist ein einziger Schritt und lässt sich mit {{key:undo}} komplett widerrufen.

## Im Texteditor umbenennen

{{key:renameInEditor}} zeigt alle ausgewählten Namen als Text, eine Zeile pro Name. Bearbeite sie wie in einem Editor. Endungen kannst du schützen. Vor dem Übernehmen prüft TwinPanes Zeilenzahl, leere und doppelte Namen.
