# Befehlszeile, Knopfleiste und Terminal
@symbol: terminal
@section: Werkzeuge
@keywords: Befehlszeile, Shell, Terminal, Knopfleiste, Programme, Skripte, Platzhalter, Git, Protokoll

## Befehlszeile

Unter den Fenstern gibt es eine Befehlszeile (einschalten in den [Einstellungen](help:einstellungen), Fokus mit {{key:commandLine}}). Befehle laufen in deiner Shell im Ordner des aktiven Fensters; die Ausgabe erscheint darunter.

Platzhalter, die TwinPanes vor dem Ausführen ersetzt:

| Platzhalter | Wird zu |
|---|---|
| `%s` | ausgewählte Dateien (Pfade) |
| `%n` | Namen der ausgewählten Dateien |
| `%p` | Ordner des aktiven Fensters |
| `%o` | Ordner des anderen Fensters |
| `%t` | ausgewählte Dateien im anderen Fenster |

- `cd Ordner` wechselt den Ordner des Fensters.
- ↑ / ↓ blättert durch frühere Befehle.
- ⌘↩ führt den Befehl im Terminal aus (beim ersten Mal fragt macOS nach der Erlaubnis).

## Knopfleiste

Die Knopfleiste über den Fenstern ({{key:toggleButtonBar}}) startet Programme und Skripte mit einem Klick:

- Programm hineinziehen legt einen Knopf an; per Rechtsklick bearbeitest du ihn.
- Ein Knopf kann ein Programm (mit oder ohne die Auswahl) oder einen Shell-Befehl starten, auf Wunsch im Terminal.
- Dateien auf einen Knopf ziehen übergibt sie dem Programm.
- Knöpfe ordnest du um, indem du sie mit der Maus nach links oder rechts ziehst (oder per Rechtsklick „Nach links“/„Nach rechts“).

## Terminal

{{key:terminal}} öffnet das Terminal im Ordner des aktiven Fensters.

## Git

Liegt der Ordner in einem Git-Projekt, zeigt die Liste den Status jeder Datei und der Ordnertitel den Branch. Dafür braucht es Git (Xcode-Befehlszeilenwerkzeuge oder Homebrew) – fehlt es, bietet TwinPanes die Installation an.

## Protokoll

{{key:actionLog}} zeigt alle Dateiaktionen, Befehle und Fehler mit Zeitpunkt. Durchsuchbar, filterbar nach Fehlern, kopierbar.
