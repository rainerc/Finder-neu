# Vorschau und Schnellansicht
@symbol: eye
@section: Grundlagen
@keywords: Quick Look, Leertaste, XRay, Erweiterung, Plug-in, qlgenerator, Markdown, Vorschau-Spalte, Vorschaubereich, Betrachter, Hex, Text, Metadaten

## Schnellansicht

Leertaste oder {{key:quickLook}} zeigt die ausgewählte Datei in der macOS-Schnellansicht. Mit den Pfeiltasten wanderst du durch die Liste, die Vorschau folgt.

Bei **Ordnern** zeigt die Leertaste eine eigene, schnelle Inhaltsübersicht (eine Ebene). Grund: Quick-Look-Erweiterungen wie XRay durchsuchen den ganzen Ordnerbaum, was bei großen Ordnern Minuten dauern kann. Die Quick-Look-Ansicht des Systems bekommst du trotzdem:

- ⇧-Leertaste oder {{key:systemQuickLook}}
- Knopf im Vorschaufenster
- oder dauerhaft per Einstellung „Leertaste auf Ordnern: Quick Look“

Was Quick Look bei Ordnern zeigt, hängt von installierten Erweiterungen ab (siehe unten). Ohne solche Erweiterung zeigt macOS nur Symbol, Name, Größe und Datum des Ordners.

## Quick Look erweitern

TwinPanes nutzt das Quick Look von macOS – in der Schnellansicht, in der Vorschau-Spalte und im Vorschaubereich. Was dort erscheint, ist deshalb dasselbe wie im Finder, und es lässt sich durch andere Apps erweitern: Viele Apps bringen eine **Quick-Look-Erweiterung** mit, die macOS beibringt, weitere Dateiarten anzuzeigen oder bekannte ausführlicher darzustellen. Beispiele:

- **Ordner und Archive**: z. B. XRay von DEVONtechnologies zeigt den Inhalt von Ordnern und ZIP-Dateien samt Größen.
- **Markdown**: formatierte Ansicht statt reinem Text.
- **Quelltext und Skripte**: Syntaxfarben, auch für Dateien, die macOS sonst gar nicht anzeigt.
- **Programme und Pakete**: Signatur, Version und Inhalt einer App.
- Daneben Erweiterungen für Fachformate, etwa aus Grafik-, Layout- oder Datenbank-Apps.

So geht es:

- Die Erweiterung steckt in der App. Es genügt, die App zu installieren und **einmal zu öffnen**, damit macOS die Erweiterung kennt.
- Ein- und ausschalten: unter macOS 15 und neuer in **Systemeinstellungen → Allgemein → Anmeldeobjekte und Erweiterungen → Quick Look**, unter macOS 14 in **Systemeinstellungen → Datenschutz & Sicherheit → Erweiterungen → Quick Look**.
- Alte Quick-Look-Plug-ins (Dateien mit der Endung `.qlgenerator`) unterstützt macOS seit Version 15 nicht mehr; es braucht eine aktuelle Fassung der App.
- Die schnelle Ordnerübersicht auf der Leertaste und der eingebaute Betrachter gehören zu TwinPanes und ändern sich durch Erweiterungen nicht.

> Erweiterungen, die große Ordner oder Archive durchsuchen, können die Vorschau verlangsamen. Darum zeigt TwinPanes Ordner auf der Leertaste zunächst mit der eigenen Übersicht.

## Vorschau-Spalte rechts

{{key:toggleInspector}} blendet rechts eine Spalte ein: große Vorschau der Auswahl und Angaben wie Abmessungen, Dauer, Herkunft (Download-Adresse), Daten und Ordnergröße. Die Vorschau lädt erst, wenn du kurz auf einem Objekt stehen bleibst – so bleibt das Durchklicken schnell.

## Vorschaubereich unten

{{key:togglePanePreview}} zeigt unter **jedem** der beiden Fenster einen eigenen Vorschaubereich. Die Höhe stellst du durch Ziehen der Trennlinie ein.

## Betrachter für Text und Hex

{{key:viewer}} öffnet die ausgewählte Datei im eingebauten Betrachter:

- **Text**: Suche mit ⌘F, Zeilenumbruch, Kodierung und Schriftgröße wählbar (bis 16 MB).
- **Hex**: Byte-Ansicht für beliebig große Dateien, Sprung zu einer Position. Binärdateien öffnen automatisch in Hex.

## Informationen

{{key:getInfo}} zeigt Größe (auch von Ordnern), Daten, Pfad, Tags, Rechte, Eigentümer und Gruppe. Von dort geht es mit „Rechte und Eigentümer ändern …“ weiter zu [Attribute ändern](help:werkzeuge).
