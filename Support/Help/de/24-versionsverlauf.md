# Versionsverlauf
@symbol: clock.arrow.circlepath
@section: Einstellungen und Hilfe
@keywords: Version, Versionshinweise, Neuigkeiten, neu, Änderungen, Build, Beta, Update, Verlauf, Changelog

@nur direkt
Welche Fassung du hast, zeigt **TwinPanes → Über TwinPanes**. Neue Fassungen holst du mit **TwinPanes → Nach Updates suchen …**.
@ende
@nur store
Welche Fassung du hast, zeigt **TwinPanes → Über TwinPanes**. Neue Fassungen kommen über den App Store.

## 1.0

Die erste Fassung von TwinPanes im Mac App Store. Einen Überblick gibt [Erste Schritte](help:erste-schritte).
@ende
@nur direkt

## 1.0 Beta 2 – Build 327 (21. Dezember 2026)

- **Ziehen und Ablegen:** Objekte lassen sich jetzt auch in den Symbol-, Miniatur-, Galerie- und Spaltenansichten auf Ordner ziehen, mehrere ausgewählte zusammen. Ein Plus am Mauszeiger heißt: Es wird kopiert.
- **Umbenennen mit Regex:** Das Menü „Vorlagen“ merkt sich deine letzten 15 Muster, nimmt eigene Vorlagen auf und bringt Beispiele mit. „Mehrere umbenennen“ öffnet sich mit der zuletzt benutzten Art.
- **Archive:** Ein Doppelklick entpackt jetzt wie im Finder neben das Archiv. Durchsehen geht weiter über das Kontextmenü („Archiv wie Ordner durchsehen“).
- **ZIP mit Passwort** lässt sich entpacken, TwinPanes fragt nach dem Passwort.
- **Hochladen auf einen Server** direkt aus dem Kontextmenü markierter Dateien.
- **Server entfernen:** Ein Rechtsklick auf einen Server in der Seitenleiste löscht die gespeicherte Verbindung samt Passwort im Schlüsselbund.
- **Geschützte Objekte löschen:** Gehört ein Objekt dem System (z. B. viele Apps aus dem App Store), fragt der Finder nach dem Administrator-Passwort und legt es in den Papierkorb.

Behoben:

- SFTP: Die Anmeldung mit Passwort funktioniert jetzt, und die Dateiliste bleibt bei Mac-Servern nicht mehr leer.
- FTP/SFTP: TwinPanes fragt das Passwort nicht mehr bei jedem Serverwechsel ab. Bei älteren Einträgen fragt macOS einmal nach dem Schlüsselbund: „Immer erlauben“ wählen.
- FTP/SFTP: Die Knöpfe im Verbindungsdialog sind wieder ganz lesbar.
- Komprimieren und Entpacken in aufgeklappten Unterordnern legen das Ergebnis neben die Objekte, nicht mehr in den Ordner des Fensters.

## 1.0 Beta 1 – Build 269 (15. Dezember 2026)

- **Englisch:** TwinPanes gibt es jetzt komplett auf Englisch. Die Sprache lässt sich unter Einstellungen → Darstellung → Sprache wählen.
- **Menüs neu geordnet:** Ablage, Bearbeiten, Werkzeuge, Darstellung, Gehe zu. Jedes Menü hat eine klare Aufgabe; Archiv-Befehle stehen in Ablage → Archiv, Vergleichen und Prüfen im neuen Menü Werkzeuge.
- **Problembericht:** Hilfe → „Problembericht erstellen …“ fasst Protokoll, Diagnosen und Absturzberichte zusammen, ersetzt Namen durch Platzhalter und öffnet eine Mail an den Support. Siehe [Probleme lösen](help:probleme).
- **Website, Blog und Forum** direkt aus dem Hilfe-Menü.
- **Umbenennen:** ein Befehl (F2) für eine oder mehrere Dateien; „Mehrere umbenennen“ (⇧F2) entfällt.
- **Tabs:** Hat ein Fenster mehrere Tabs, zeigen beide eine Tab-Leiste – Titel und Spalten bleiben auf gleicher Höhe.
- **Aktionsleiste:** Knöpfe „Fenster wechseln“ und „Tab wechseln“.
- **Sammelablage:** „Alle“, „Hierher kopieren“ und „Hierher verschieben“ als Knöpfe.
- **Neuer Ordner / Neue Datei** auch im Kontextmenü markierter Objekte.
- **Zusammenfügen:** „Teile hier zusammenfügen“ im selben Ordner, nicht nur im anderen Fenster.
- **Git:** Von Git ignorierte Objekte erscheinen kursiv statt grau und lassen sich unter Darstellung ausblenden.
- **Quick Look:** Die Hilfe erklärt, wie andere Apps Quick Look erweitern.

## 1.0 Beta 1 – Build 224 (15. Dezember 2026)

- **Pfadleiste** unter der Liste, klein wie im Finder – der Fensterkopf ist wieder gut lesbar.
- **Sortierung je Tab** bleibt beim Beenden und in Arbeitsbereichen erhalten.
- **Knopfleiste:** Knöpfe lassen sich per Ziehen umsortieren; Dateien auf einen Knopf zu ziehen klappt jetzt zuverlässig.
- Die Liste springt beim Aufklappen eines Ordners nicht mehr zur Auswahl zurück.

## 1.0 Beta 1 – Build 209 (14. Dezember 2026)

- **Neues App-Symbol** „Ordnerpaar“, auch unter macOS 14 und 15 gut zu erkennen.

## 1.0 Beta 1 – Build 202 (14. Dezember 2026)

- App-Symbol im Stil von macOS 26 (Liquid Glass).
- **Beenden nach dem letzten Fenster** (abschaltbar), mit Rückfrage, wenn noch Aufträge laufen.
- **Aliasse auf Ordner** öffnen im selben Fenster; Dateien lassen sich direkt auf Ordnerzeilen ablegen.
- Aktionsleiste: Die Pfeile bei F5/F6 zeigen vom aktiven ins andere Fenster.

## 1.0 Beta 1 – Build 176 (13. Dezember 2026)

- **Erste Beta.** Sie läuft bis zum 31. März 2027 und braucht keine Lizenz.
- **Automatische Updates:** TwinPanes → Nach Updates suchen …; ob TwinPanes selbst nachsieht, stellst du unter Einstellungen → Updates ein.
- **Feedback senden …** im Hilfe-Menü öffnet eine vorausgefüllte Mail.
- **Netzwerkfreigaben** (z. B. FRITZ!Box): Lehnt das Ziel Metadaten ab, kopiert TwinPanes nur den Inhalt; auf Laufwerken ohne Papierkorb bietet es sofortiges Löschen an.

## 0.9 (4. Dezember 2026)

Erste Fassung für Tester – Universal (Apple Silicon und Intel), ab macOS 14, notarisiert. Enthalten waren unter anderem:

- zwei Fenster mit Tabs, Liste, Symbole, Spalten, Galerie und Ordnerbaum
- Kopieren und Verschieben mit Warteschlange, Überschreiben-Dialog und Widerrufen
- Suche mit Bedingungen, intelligente Ordner, Regex-Werkstatt
- Ordner und Dateien vergleichen, Duplikate, Größen-Browser, Prüfsummen
- Sammelablage, Archive, FTP/SFTP, Befehlszeile, Knopfleiste, Arbeitsbereiche
@ende
