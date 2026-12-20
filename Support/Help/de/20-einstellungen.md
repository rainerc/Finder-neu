# Einstellungen
@symbol: gearshape
@section: Einstellungen und Hilfe
@keywords: Einstellungen, beenden, letztes Fenster, Menüleiste, Darstellung, Layout, ruhig, klassisch, Farben, Schriftgröße, Hookmark, AppleScript, Dock, Sprache, Englisch, Updates, Aktualisierung, Sparkle, neue Version

Die Einstellungen öffnest du mit `⌘,`.

## Darstellung

- **Erscheinungsbild** hell, dunkel oder wie das System; **Schriftgröße** der Listen
- **Layout**: *Klassisch* (jedes Fenster mit eigener Leiste für Zurück, Ansicht, Suche) oder *Ruhig* (diese Knöpfe einmal oben in der Symbolleiste für das aktive Fenster, schmale Fensterköpfe)
- Was angezeigt wird: Funktionstasten-Leiste, Ordnername über jedem Fenster, Knopfleiste, Befehlszeile, Sammelablage, schwebende Ablage
- Abwechselnde Zeilenfarben, unsichtbare Dateien abgeblendet, Ordner zuerst, Ordnergrößen
- Leertaste auf Ordnern: schnelle Übersicht oder Quick Look
- Beim Start Fenster und Tabs wiederherstellen
- **Beim Schließen des letzten Fensters TwinPanes beenden** (Standard an): Es zählen nur Fenster mit Dateien, nicht Einstellungen, Hilfe oder die schwebende Ablage. Laufen noch Kopier- oder Verschiebeaufträge, fragt TwinPanes vorher (auch bei ⌘Q): *Nach Abschluss beenden*, *Weiterlaufen lassen* oder *Abbrechen und beenden*. Menüleisten-Symbol und schwebende Ablage verschwinden mit der App; wer sie ohne Fenster nutzen will, schaltet die Einstellung ab.
- **Symbol in der Menüleiste**: Ordner und Befehle, solange TwinPanes läuft
- **Sprache**: Deutsch, Englisch oder wie das System (siehe unten)
- **Farben**: Markierung des aktiven Fensters, Farbe der Ordnernamen

## Tastenkürzel

Feld anklicken und die neue Tastenkombination drücken. ⌫ entfernt das Kürzel, Esc bricht ab. Ist eine Kombination schon vergeben, wird sie dort entfernt. Übersicht: [Tastenkürzel](help:tastenkuerzel).

@nur direkt
## Updates

Nur in der Version von twinpanes.com. **TwinPanes → Nach Updates suchen …** prüft sofort, ob es eine neue Version gibt. Beim zweiten Start fragt TwinPanes einmal, ob es das selbst erledigen soll; ändern kannst du das unter **Einstellungen → Updates**:

- **Automatisch nach Updates suchen**: einmal am Tag
- **Updates automatisch laden**: die neue Version wird im Hintergrund geladen und beim Beenden installiert

Die Update-Prüfung ist die einzige Verbindung, die TwinPanes von sich aus aufbaut. Die App lädt dabei die Versionsliste von twinpanes.com. Der Server erfährt deine IP-Adresse und die Version von TwinPanes, aber nichts über deine Dateien. Updates sind digital signiert; TwinPanes installiert nur Versionen, deren Signatur passt.

In der Beta bekommst du neue Beta-Versionen und zum Schluss Version 1.0. Die App-Store-Version wird über den App Store aktualisiert.
@ende
@nur store
## Updates

TwinPanes wird über den App Store aktualisiert.
@ende

## Sprache

TwinPanes folgt der Sprache von macOS (Deutsch oder Englisch). Unter **Einstellungen → Darstellung → Sprache** stellst du nur für TwinPanes *Deutsch* oder *English* ein; *Wie das System* nimmt wieder die Sprache von macOS.

Die neue Sprache gilt nach einem Neustart. TwinPanes fragt, ob es sich gleich neu starten soll; mit *Später* wechselt die Sprache beim nächsten Start. Laufen noch Kopier- oder Verschiebeaufträge, startet TwinPanes nicht von selbst neu. Fenster und Tabs kommen nach dem Neustart wieder, wenn „Beim Start Fenster und Tabs wiederherstellen“ an ist.

Dieselbe Einstellung findest du auch in macOS: Systemeinstellungen → Allgemein → Sprache & Region → Apps.

## Zusammenspiel mit anderen Apps

- **Hookmark** und andere Werkzeuge fragen per AppleScript die ausgewählten Dateien (`selected paths`) und den aktuellen Ordner (`current folder`) ab.
- **Dock**: Rechtsklick auf das TwinPanes-Symbol öffnet Downloads, Favoriten und zuletzt besuchte Ordner; Ordner aufs Symbol ziehen öffnet sie.
- **Schwebende Ablage** mit Menüleisten-Symbol: siehe [Sammelablage](help:sammelablage).
