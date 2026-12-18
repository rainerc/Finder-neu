# Kopieren und Verschieben
@symbol: doc.on.doc
@section: Dateien
@keywords: F5, F6, kopieren, verschieben, Warteschlange, Fortschritt, Konflikt, ersetzen, überspringen, Zwischenablage, ziehen, Drag and Drop, duplizieren, Alias, widerrufen, Protokoll

## In das andere Fenster

Der schnellste Weg: Objekte im aktiven Fenster auswählen, dann

- {{key:copy}} – **kopieren** in den Ordner des anderen Fensters
- {{key:move}} – **verschieben** in den Ordner des anderen Fensters

Ein kurzer Dialog zeigt Ziel und Namen; beides kannst du vor dem Start ändern (z. B. um beim Kopieren gleich umzubenennen).

## Warteschlange und Fortschritt

Kopieren und Verschieben laufen im Hintergrund. Unten im Fenster siehst du jeden Auftrag mit Fortschritt und kannst ihn abbrechen. Du kannst währenddessen normal weiterarbeiten und weitere Aufträge starten.

## Wenn es das Ziel schon gibt

Gibt es gleichnamige Objekte im Ziel, erscheint der **Überschreiben-Dialog**: Vorschaubilder, Größe und Datum beider Seiten, ein Hinweis, welche neuer ist. Für jede Zeile wählst du Ersetzen, Überspringen oder Beide behalten – oder für alle auf einmal, z. B. „Ersetzen außer neuere“. Mit „Vergleichen“ siehst du den Inhaltsunterschied zweier Textdateien.

Ersetzte Dateien landen im Papierkorb (auf Laufwerken ohne Papierkorb, z. B. Netzwerkfreigaben, werden sie direkt gelöscht).

## Zwischenablage wie im Finder

| Befehl | Kürzel |
|---|---|
| Kopieren | {{key:copyFiles}} |
| Einsetzen | {{key:pasteFiles}} |
| Hierher bewegen (verschieben) | {{key:moveFilesHere}} |
| Duplizieren | {{key:duplicate}} |
| Alias erstellen | {{key:makeAlias}} |

Steht der Cursor in einem Textfeld, wirken diese Befehle ganz normal auf den Text.

## Ziehen und Ablegen

Objekte lassen sich zwischen den Fenstern, in die Seitenleiste, auf Ordner, in die [Sammelablage](help:sammelablage) und in andere Apps ziehen. Auf demselben Laufwerk wird verschoben, auf ein anderes kopiert – wie im Finder. Mit gedrückter ⌥-Taste wird immer kopiert, mit ⌘ immer verschoben. Ein Plus am Mauszeiger heißt: Es wird kopiert.

Objekte, die du auf einen Ordner ziehst, landen in diesem Ordner (er wird hervorgehoben); das gilt auch für Aliasse auf Ordner und in allen Ansichten außer dem Ordnerbaum. Auf freier Fläche oder auf einer Datei abgelegt, landen sie im angezeigten Ordner, in der Spaltenansicht im Ordner der jeweiligen Spalte. Sind mehrere Objekte ausgewählt, ziehst du sie alle zusammen.

## Widerrufen und Protokoll

- Fast jede Dateiaktion lässt sich mit {{key:undo}} widerrufen; das Menü Bearbeiten nennt den Schritt, z. B. „Widerrufen: Umbenennen“.
- Das **Protokoll** {{key:actionLog}} listet alle Dateiaktionen und Fehler mit Zeitpunkt – durchsuchbar und kopierbar.
