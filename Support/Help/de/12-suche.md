# Suchen
@symbol: magnifyingglass
@section: Suchen und Ordnen
@keywords: Suche, finden, Spotlight, Dieser Mac, Bedingungen, Chips, Inhalt, Tag, Datum, Größe, intelligenter Ordner, zuletzt benutzt, Platzhalter

## Suche starten

{{key:search}} (oder die Lupe) öffnet die Suchleiste im aktiven Fenster. Die Treffer ersetzen dort vorübergehend den Ordnerinhalt; „Zurück zum Ordner“ in der Statuszeile beendet die Suche.

- **Bereich**: „Dieser Mac“ (über Spotlight, sehr schnell) oder der aktuelle Ordner mit Unterordnern.
- Die Suche startet automatisch kurz nachdem du aufgehört hast zu tippen.
- Treffer kannst du in Liste, Symbolen, Miniaturen oder Galerie ansehen und wie gewohnt öffnen, kopieren, umbenennen …

## Bedingungen als Chips

Wie in Apple Mail macht die Suchleiste aus deiner Eingabe **Chips**. Beim Tippen erscheinen Vorschläge, zum Beispiel:

- Name enthält / beginnt mit …
- Inhalt enthält …
- Tag, Art (Bild, PDF, Ordner …), Endung
- heute, gestern, diese Woche, diesen Monat, dieses Jahr – oder eine Jahreszahl wie `2024`

Ein Klick auf einen Chip ändert ihn (z. B. von Name auf Inhalt), × oder die Rücktaste entfernt ihn. Mehrere Chips grenzen die Suche ein; umstellbar zwischen **Alle** und **Eine** Bedingung muss passen.

Für genauere Angaben schaltest du **Bedingungen** ein: dann bekommt jede Bedingung eine eigene Zeile mit Feld, Vergleich und Wert (Art, Name, Endung, Inhalt, Änderungs-/Erstellungsdatum, zuletzt geöffnet, Größe, Tag). Mit − und + entfernst oder ergänzt du Zeilen.

## Namen mit Platzhaltern oder Regex

Neben „enthält“ kennt die Namenssuche Platzhalter (`*.jpg; *.png`) und reguläre Ausdrücke. Für Regex gibt es den [Regex-Assistenten](help:regex) (Zauberstab in der Suchleiste).

## Intelligente Ordner

Eine Suche, die du öfter brauchst, sicherst du mit **Sichern …** in der Suchleiste (oder {{key:saveSearch}}). Sie erscheint in der Seitenleiste unter **Intelligente Ordner** und zeigt bei jedem Klick die aktuellen Treffer.

- Neuer intelligenter Ordner: {{key:newSmartFolder}} oder „Neuer intelligenter Ordner …“ in der Seitenleiste
- Ändern: Rechtsklick → **Suchkriterien bearbeiten …**, danach „Änderungen sichern“
- **Zuletzt benutzt** ({{key:recents}}) und die **Tags** in der Seitenleiste funktionieren genauso.

> Netzwerkfreigaben sind meist nicht von Spotlight indiziert. Dort prüft TwinFolders jede Datei selbst – das dauert länger, findet aber zuverlässig.
