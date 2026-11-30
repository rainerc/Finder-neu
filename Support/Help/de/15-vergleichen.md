# Vergleichen und Aufräumen
@symbol: arrow.left.arrow.right.square
@section: Werkzeuge
@keywords: Verzeichnisse vergleichen, synchronisieren, Unterschiede, Dateien vergleichen, diff, Duplikate, doppelte Dateien, Größen-Browser, Speicherplatz

## Verzeichnisse vergleichen

{{key:compareFolders}} vergleicht die Ordner beider Fenster und zeigt jede Datei mit ihrem Status: nur links, nur rechts, links neuer, rechts neuer, unterschiedlich oder gleich.

- **Methode**: Datum und Größe (Standard, ±2 Sekunden Toleranz), nur Größe oder Inhalt (genau, aber langsamer)
- **Rekursiv**: auch alle Unterordner vergleichen
- **Nach rechts / nach links kopieren**: ausgewählte Zeilen auf die andere Seite bringen
- **Synchronisieren**: beide Seiten angleichen – die neuere Datei gewinnt. Ersetzte Dateien gehen in den Papierkorb.

Für einen schnellen Blick ohne Dialog: {{key:markDifferences}} wählt in beiden Fenstern alles aus, was es nur auf einer Seite gibt oder was sich unterscheidet.

## Dateien nach Inhalt vergleichen

{{key:compareFiles}} zeigt zwei Textdateien nebeneinander mit farbig markierten Unterschieden. Nimm zwei ausgewählte Dateien, je eine links und rechts, oder eine Datei, deren Namensvetter im anderen Fenster liegt. ⌥⌘↑ / ⌥⌘↓ springen zum vorigen/nächsten Unterschied. Leerzeichen und Groß-/Kleinschreibung lassen sich ignorieren. Binärdateien werden Byte für Byte verglichen.

## Doppelte Dateien

{{key:findDuplicates}} (Menü Gehe zu) sucht in den Ordnern beider Fenster (samt Unterordnern) nach doppelten Dateien – nach Inhalt (genau), nach Name oder nach Name und Größe. Die Treffer erscheinen in Gruppen; mit „Markieren außer älteste/neueste“ wählst du die überzähligen aus und legst sie in den Papierkorb (widerrufbar). Eine ganze Gruppe zu löschen verhindert TwinFolders.

## Größen-Browser

{{key:sizeBrowser}} zeigt, was in einem Ordner wie viel Platz belegt: größte zuerst, mit Balken, Prozent und Anzahl. Doppelklick geht hinein, ⌘↑ hinauf. Von hier kannst du Objekte im Fenster zeigen oder direkt in den Papierkorb legen.
