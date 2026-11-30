# Auswählen
@symbol: checklist
@section: Dateien
@keywords: Auswahl, markieren, Muster, umkehren, Endung, wiederherstellen, Ziffernblock, Eigenschaften

## Mit Maus und Tastatur

- Klick wählt ein Objekt, ⌘-Klick fügt hinzu oder entfernt, ⇧-Klick wählt einen Bereich.
- Pfeiltasten bewegen die Auswahl, mit ⇧ wird sie erweitert.
- Alles auswählen {{key:selectAll}}, nichts auswählen {{key:deselectAll}}.

## Auswählen nach Eigenschaften

{{key:selectPattern}} öffnet den Dialog **Auswählen …**, {{key:deselectPattern}} den Dialog **Auswahl aufheben …**. Du kannst kombinieren:

- Namensmuster wie `*.jpg` oder `IMG_*` (mehrere mit `;` trennen)
- Art (Dateien und Ordner, nur Dateien, nur Ordner)
- Größe (größer / kleiner als)
- Änderungsdatum: in den letzten / vor mehr als N Tagen, nach oder vor einem Datum
- Inhalt enthält (Text in der Datei – wird im Hintergrund geprüft)

Auf dem Ziffernblock gehen auch `+` (auswählen), `−` (aufheben) und `*` (umkehren).

## Weitere Auswahlbefehle

| Befehl | Kürzel |
|---|---|
| Auswahl umkehren | {{key:invertSelection}} |
| Alle mit derselben Endung | {{key:selectSameExtension}} |
| Auswahl wiederherstellen | {{key:restoreSelection}} |
| Nur Ausgewähltes anzeigen | {{key:showOnlySelected}} |
| Unterschiede zum anderen Fenster markieren | {{key:markDifferences}} |

> **Auswahl wiederherstellen** holt die letzte Auswahl zurück – zum Beispiel nach dem Kopieren, nach dem Löschen, nach einem Ordnerwechsel oder wenn du versehentlich woanders hingeklickt hast.

## Namen und Pfade kopieren

- Pfad kopieren: {{key:copyPath}} (im Kontextmenü: „Kopieren“ mit gedrückter ⌥-Taste)
- Nur Namen kopieren: {{key:copyNames}}
