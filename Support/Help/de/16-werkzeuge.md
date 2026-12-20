# Dateiwerkzeuge
@symbol: wrench.and.screwdriver
@section: Werkzeuge
@keywords: Archiv, ZIP, packen, entpacken, 7z, tar, Passwort, Prüfsumme, MD5, SHA-256, Attribute, Rechte, Eigentümer, Gruppe, aufteilen, zusammenfügen, Tags, teilen, öffnen mit

## Archive

| Aufgabe | So geht's |
|---|---|
| Schnell als ZIP komprimieren | {{key:compress}} bzw. Kontextmenü |
| Packen mit Optionen | {{key:packArchive}}: ZIP (auch mit Passwort), 7z, tar.gz, tar.bz2, tar.xz, tar |
| Entpacken hierher / ins andere Fenster | Doppelklick auf das Archiv oder {{key:extractHere}} / {{key:extractToOther}} |
| Archiv wie einen Ordner durchsehen | Kontextmenü „Archiv wie Ordner durchsehen“ |
| Inhalt auflisten, ohne zu entpacken | {{key:listArchive}} |

Entpacken kann TwinPanes ZIP (auch mit Passwort, TwinPanes fragt danach), tar-Varianten, 7z, RAR und weitere Formate.

## Prüfsummen

{{key:checksums}} berechnet MD5, SHA-1, SHA-256 oder SHA-512 der ausgewählten Dateien. Du kannst die Werte kopieren, mit einer eingefügten Prüfsumme vergleichen (z. B. von einer Download-Seite) oder als `.sha256`-Datei sichern. Ist eine `.md5`- oder `.sha…`-Datei ausgewählt, prüft TwinPanes alle darin genannten Dateien.

## Attribute, Rechte und Eigentümer

{{key:changeAttributes}} ändert für die Auswahl – auf Wunsch rekursiv für ganze Ordner:

- Erstellungs- und Änderungsdatum
- Rechte (Lesen/Schreiben/Ausführen für Besitzer, Gruppe, Andere)
- gesperrt, unsichtbar, Endung ausblenden
- **Eigentümer und Gruppe** – braucht das Administratorpasswort, wenn die Dateien dir nicht gehören

## Aufteilen und Zusammenfügen

{{key:splitFile}} teilt eine große Datei in Teile fester Größe (`.001`, `.002` …), z. B. für Datenträger mit Größengrenze. {{key:joinFiles}} setzt sie im anderen Fenster wieder zusammen. Im Kontextmenü eines Teils gibt es außerdem **Teile hier zusammenfügen**: Die Datei entsteht dann im selben Ordner wie die Teile.

## Aus dem Kontextmenü

- **Öffnen mit** einer anderen App
- **Tags** setzen (Farbpunkte erscheinen in der Liste)
- **Teilen** per AirDrop, Mail, Nachrichten …
- **Paketinhalt anzeigen** ({{key:packageContents}})
- **Im Finder zeigen** ({{key:reveal}})

## Informationen

{{key:getInfo}} zeigt alle Angaben zu einem Objekt – siehe [Vorschau und Schnellansicht](help:vorschau).
