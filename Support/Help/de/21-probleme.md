# Probleme lösen
@symbol: stethoscope
@section: Einstellungen und Hilfe
@keywords: Feedback, Rückmeldung, Mail, Fehler, Berechtigung, Zugriff verweigert, Festplattenvollzugriff, Netzwerkvolumes, langsam, XRay, Diagnose, Funktionstasten, Spotlight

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

## Fehlerbericht

Im Menü **Hilfe → Diagnose** kopieren „Such-Diagnose“, „Kopier-Diagnose“ und „Layout-Diagnose“ technische Angaben in die Zwischenablage, die du einem Fehlerbericht beifügen kannst. Das [Protokoll](help:befehlszeile) zeigt alle Dateiaktionen und Fehler.

## Feedback senden

**Hilfe → Feedback senden …** öffnet in deinem Mailprogramm eine neue Mail an support@twinpanes.com. Unten stehen schon App-Version, macOS-Version, Mac-Modell und Architektur (Apple Silicon oder Intel). Du kannst alles vor dem Absenden ändern oder löschen; TwinPanes selbst sendet nichts. Ohne eingerichtetes Mailprogramm kopiert TwinPanes Adresse und Angaben auf Wunsch in die Zwischenablage.
