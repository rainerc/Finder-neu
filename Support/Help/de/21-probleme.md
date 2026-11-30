# Probleme lösen
@symbol: stethoscope
@section: Einstellungen und Hilfe
@keywords: Fehler, Berechtigung, Zugriff verweigert, Festplattenvollzugriff, Netzwerkvolumes, langsam, XRay, Diagnose, Funktionstasten, Spotlight

## „Zugriff verweigert“ oder leere Ordner

macOS schützt viele Orte (Schreibtisch, Dokumente, externe Laufwerke, Netzwerkvolumes). Am einfachsten:

1. **Systemeinstellungen → Datenschutz & Sicherheit → Festplattenvollzugriff** öffnen.
2. TwinFolders einschalten (fehlt es, mit „+“ aus dem Ordner Programme hinzufügen).
3. TwinFolders beenden und neu starten.

Festplattenvollzugriff deckt auch Netzwerkvolumes und Wechseldatenträger ab.

## Die Leertaste auf einem Ordner braucht ewig

Quick-Look-Erweiterungen wie XRay durchsuchen den ganzen Ordnerbaum. TwinFolders zeigt deshalb mit der Leertaste eine eigene schnelle Übersicht; Quick Look gibt es mit ⇧-Leertaste oder {{key:systemQuickLook}}. Siehe [Vorschau](help:vorschau).

## F-Tasten tun nichts

Auf Mac-Tastaturen steuern F-Tasten zuerst Helligkeit, Lautstärke usw. Drücke zusätzlich **fn** oder stelle in den Systemeinstellungen → Tastatur die Standard-Funktionstasten ein. Alle Kürzel lassen sich auch [umbelegen](help:einstellungen).

## Ein Kürzel funktioniert nicht

Manche Kombinationen belegen andere Apps systemweit (z. B. Alfred, Raycast, Hookmark). Lege den Befehl in den Einstellungen auf ein anderes Kürzel; der Menüeintrag funktioniert immer.

## Suche findet nichts

- „Dieser Mac“ nutzt Spotlight. Ist ein Ordner oder Laufwerk von Spotlight ausgeschlossen, findet die Suche dort nichts – dann im Ordner selbst suchen.
- Netzwerkfreigaben werden direkt durchsucht und brauchen länger.

## Fehlerbericht

Im Menü **Hilfe → Diagnose** kopieren „Such-Diagnose“, „Kopier-Diagnose“ und „Layout-Diagnose“ technische Angaben in die Zwischenablage, die du einem Fehlerbericht beifügen kannst. Das [Protokoll](help:befehlszeile) zeigt alle Dateiaktionen und Fehler.
