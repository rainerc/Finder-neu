# Hookmark mit TwinFolders verwenden (⌃H)

**Erst ohne Skript probieren:** TwinFolders meldet das ausgewählte Objekt (bzw. den Ordner) als „Dokument“
des Fensters. Hookmark erkennt das bei vielen Apps automatisch. Klappt ⌃H damit nicht, das Skript unten einrichten.

Hookmark erkennt sonst nur Apps, für die es ein Skript kennt. TwinFolders stellt dafür per AppleScript
die Eigenschaften `selected paths` (ausgewählte Objekte im aktiven Fenster) und `current folder` bereit.

Voraussetzung: Hookmark Pro (eigene Skripte gibt es nur dort) und TwinFolders als echte App
(`./scripts/build-app.sh`), nicht per `swift run`.

## Einrichten (einmalig)

1. TwinFolders starten und in den Vordergrund holen.
2. Hookmark → Einstellungen → **Scripts** → „+“ bzw. die App „TwinFolders“ wählen
   (Bundle-ID `de.clodius.twinfold`; seit der Umbenennung in TwinFolders am 30.11. muss im Skript der Pfad `/Applications/TwinFolders.app` stehen).
3. Bei **Get Address** dieses AppleScript einfügen (getestet, funktioniert; JavaScript nimmt Hookmark hier nicht an):

```applescript
use framework "Foundation"
use scripting additions
tell application "/Applications/TwinFolders.app"
	set thePaths to selected paths
	if thePaths is {} then set thePaths to {current folder}
end tell
return ((current application's NSURL's fileURLWithPath:(item 1 of thePaths))'s absoluteString()) as text
```

   Wichtig: die App über ihren Pfad ansprechen, nicht über die Bundle-ID (die findet macOS nicht zuverlässig).

4. **Get Name** leer lassen (Hookmark nimmt bei Datei-Links den Dateinamen).
5. Beim ersten ⌃H fragt macOS, ob Hookmark TwinFolders steuern darf → **Erlauben**.

Danach öffnet ⌃H auf einer markierten Datei oder einem Ordner das Hookmark-Fenster wie im Finder.
Ohne Auswahl wird der aktuelle Ordner verwendet.

Test im Terminal: `osascript -e 'tell application "/Applications/TwinFolders.app" to get selected paths'`
