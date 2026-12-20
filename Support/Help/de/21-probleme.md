# Probleme lösen
@symbol: stethoscope
@section: Einstellungen und Hilfe
@keywords: Problembericht, Logdatei, Absturz, Absturzbericht, Feedback, Rückmeldung, Mail, Fehler, Berechtigung, Zugriff verweigert, Festplattenvollzugriff, Netzwerkvolumes, langsam, XRay, Diagnose, Funktionstasten, Spotlight

## „Zugriff verweigert“ oder leere Ordner

macOS schützt viele Orte (Schreibtisch, Dokumente, externe Laufwerke, Netzwerkvolumes). Am einfachsten:

1. **Systemeinstellungen → Datenschutz & Sicherheit → Festplattenvollzugriff** öffnen.
2. TwinPanes einschalten (fehlt es, mit „+“ aus dem Ordner Programme hinzufügen).
3. TwinPanes beenden und neu starten.

Festplattenvollzugriff deckt auch Netzwerkvolumes und Wechseldatenträger ab.

## Die Leertaste auf einem Ordner braucht ewig

Quick-Look-Erweiterungen wie XRay durchsuchen den ganzen Ordnerbaum. TwinPanes zeigt deshalb mit der Leertaste eine eigene schnelle Übersicht; Quick Look gibt es mit ⇧-Leertaste oder {{key:systemQuickLook}}. Siehe [Vorschau](help:vorschau).

## F-Tasten tun nichts

Auf Mac-Tastaturen steuern F-Tasten zuerst Helligkeit, Lautstärke usw. Drücke zusätzlich **fn** oder stelle in den Systemeinstellungen → Tastatur die Standard-Funktionstasten ein. Alle Kürzel lassen sich auch [umbelegen](help:einstellungen).

## Ein Kürzel funktioniert nicht

Manche Kombinationen belegen andere Apps systemweit (z. B. Alfred, Raycast, Hookmark). Lege den Befehl in den Einstellungen auf ein anderes Kürzel; der Menüeintrag funktioniert immer.

## Suche findet nichts

- „Dieser Mac“ nutzt Spotlight. Ist ein Ordner oder Laufwerk von Spotlight ausgeschlossen, findet die Suche dort nichts – dann im Ordner selbst suchen.
- Netzwerkfreigaben werden direkt durchsucht und brauchen länger.

## Problembericht

**Hilfe → Problembericht erstellen …** fasst alles zusammen, was bei einem Fehler weiterhilft:

- deine Beschreibung („Was hast du gerade gemacht, was ist passiert?“)
- App-Version, macOS, Mac-Modell
- die Einstellungen von TwinPanes – ohne Lizenz, Passwörter, Server, Favoriten, Verläufe und Pfade
- die letzten 200 Einträge aus dem Protokoll und das Kopier-Protokoll
- Such- und Layout-Diagnose
- Absturzberichte von TwinPanes aus den letzten 14 Tagen (abschaltbar)

Dein Benutzername wird immer ersetzt. Datei- und Ordnernamen werden durch Platzhalter wie „Name-3.pdf“ ersetzt; Endung und Ordnerstruktur bleiben erkennbar. Ist der Name selbst das Problem (z. B. Sonderzeichen), schalte „Dateinamen im Klartext“ ein. Im Fenster siehst du vorher den vollständigen Inhalt.

„Per Mail senden“ öffnet eine neue Mail an support@twinpanes.com mit dem Bericht als ZIP-Anhang; abschicken musst du sie selbst. Ohne eingerichtetes Mailprogramm zeigt TwinPanes die ZIP-Datei im Finder, damit du sie z. B. per Webmail an diese Adresse schicken kannst.

## Einzelne Diagnosen

Im Menü **Hilfe → Diagnose** kopieren „Such-Diagnose“, „Kopier-Diagnose“ und „Layout-Diagnose“ technische Angaben in die Zwischenablage, die du einem Fehlerbericht beifügen kannst. Das Protokoll (**Werkzeuge → Protokoll der Dateiaktionen …**) zeigt alle Dateiaktionen und Fehler.

## Feedback senden

**Hilfe → Feedback senden …** öffnet in deinem Mailprogramm eine neue Mail an support@twinpanes.com. Unten stehen schon App-Version, macOS-Version, Mac-Modell und Architektur (Apple Silicon oder Intel). Du kannst alles vor dem Absenden ändern oder löschen; TwinPanes selbst sendet nichts. Ohne eingerichtetes Mailprogramm kopiert TwinPanes Adresse und Angaben auf Wunsch in die Zwischenablage.

@nur direkt
## Website, Blog und Forum

Im Menü **Hilfe** öffnen „TwinPanes-Website“, „TwinPanes-Blog“ und „TwinPanes-Forum“ die jeweilige Seite im Browser – Website und Blog in der Sprache, in der TwinPanes läuft. Im Forum kannst du Fragen stellen, Ideen vorschlagen und sehen, was andere melden.
@ende
@nur store
## Forum

Im Menü **Hilfe** öffnet „TwinPanes-Forum“ das Forum im Browser. Dort kannst du Fragen stellen, Ideen vorschlagen und sehen, was andere melden.
@ende
