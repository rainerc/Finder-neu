# Testliste: TwinPanes auf einer macOS-Version prüfen

Für Tests auf älteren Systemen (macOS 14, 15) in einer Parallels-VM, aber auch für jedes neue macOS. Für jeden Lauf ein Issue in `rainerc/twinpanes-issues` anlegen und die Liste hineinkopieren (Titel z. B. „Test unter macOS 14.6.1, Build 202“). Abweichungen als eigene Issues mit Label Fehler, im Lauf-Issue verlinken.

Die Kürzel sind die Standardbelegung. Wer sie umbelegt hat, nimmt die eigenen.

## 0. Vorbereitung

- [ ] **VM:** macOS-Version und Build notieren (`sw_vers`), dazu Mac und Chip des Wirts
- [ ] **App:** Version und Build der DMG notieren (Über-Fenster), dazu den Commit
- [ ] **DMG im Gast:** in die VM übertragen. Die Parallels-Ordnerfreigabe erschien unter macOS 14 nicht, deshalb per `cat … | prlctl exec "<VM>" "cat > /Users/Shared/<datei>.dmg"`, danach SHA-256 auf beiden Seiten vergleichen
- [ ] **Quarantäne setzen,** damit Gatekeeper wie bei einem Download prüft: `xattr -w com.apple.quarantine "0081;$(printf %x $(date +%s));Safari;" <dmg>`

## 1. Installation und erster Start

- [ ] DMG öffnet sich, Fenster zeigt TwinPanes und die Verknüpfung „Programme“
- [ ] App nach „Programme“ ziehen und starten: nur die Rückfrage „aus dem Internet geladen“, **keine** Warnung „nicht geprüft“ oder „beschädigt“
- [ ] Fenstertitel zeigt „(Beta)“ (nur Beta-Builds)
- [ ] TwinPanes → Über TwinPanes: richtige Version, Laufzeit der Beta, Support-Adresse
- [ ] Zweiter Start: Sparkle fragt, ob automatisch nach Updates gesucht werden soll
- [ ] TwinPanes → Nach Updates suchen …: meldet „aktuell“ (oder bietet die neuere Version an)

## 2. App-Icon

- [ ] Dock: Icon scharf, nicht verpixelt, gleich groß wie andere Programme
- [ ] Finder → Programme in Symbol- und Listenansicht (16/32 px): erkennbar
- [ ] ⌘⇥ (Programmumschalter): Icon richtig
- [ ] Nur macOS 26: Systemeinstellungen → Erscheinungsbild → Icon-Stil Dunkel, Getönt, Klar: Icon wirkt in allen Stilen stimmig

## 3. Berechtigungen

- [ ] Ohne Festplattenvollzugriff: Schreibtisch, Dokumente, Downloads öffnen; macOS fragt nach Zugriff bzw. TwinPanes zeigt einen verständlichen Hinweis
- [ ] Festplattenvollzugriff erteilen (Systemeinstellungen → Datenschutz & Sicherheit), App neu starten: Ordner öffnen ohne Rückfrage
- [ ] Netzwerk-Abschnitt der Seitenleiste lädt ohne Absturz (in der VM meist leer)

## 4. Fenster und Layout

- [ ] Zwei Fenster nebeneinander, ⇥ wechselt das aktive Fenster, Pfeile bei F5/F6 zeigen die Richtung
- [ ] Hauptfenster vergrößern und verkleinern: Seitenleiste und Vorschau-Spalte behalten ihre Breite, kein Ruckeln, nichts abgeschnitten
- [ ] Seitenleiste ein/aus ⌃⌘S
- [ ] Vorschau-Spalte ⇧⌘P, Vorschaubereich unten ⌃⌘P
- [ ] Neuer Tab ⌘T, Tab schließen ⌘W
- [ ] Zweiter Tab in einem Fenster: beide Fenster zeigen eine Tab-Leiste, Titel auf gleicher Höhe; „Neuer Tab“ im Fensterkopf verschwindet
- [ ] Aktionsleiste rechts: „Fenster wechseln“ / „Tab wechseln“ (bei einem Tab ausgegraut)
- [ ] Rechtsklick auf markiertes Objekt: „Neuer Ordner“ / „Neue Datei ▸“ legen im aktuellen Ordner an
- [ ] Ansichten ⌘1 Liste, ⌘2 Kurz, ⌘3 Miniaturen, ⌘4 Spalten, ⌘5 Galerie, ⌘6 Ordnerbaum
- [ ] Hell- und Dunkelmodus des Systems umschalten: alles lesbar

## 5. Navigation

- [ ] Doppelklick öffnet Ordner, ⌘↑ eine Ebene hoch, Zurück/Vorwärts
- [ ] Pfadleiste: Klick auf ein Element springt dorthin
- [ ] Gehe zu Ordner ⇧⌘G, Favoriten-Menü ⌃⌘G, Uhr-Symbol „Zuletzt besucht“
- [ ] Ordner in der Liste per Dreieck oder → / ← aufklappen
- [ ] Favorit hinzufügen (Ordner in die Seitenleiste ziehen), umbenennen, entfernen

## 6. Dateiaktionen

- [ ] Neuer Ordner ⇧⌘N, Neue Textdatei ⌃⇧⌘N (danach Umbenennen-Dialog), Neu aus Vorlage
- [ ] Umbenennen mit F2 und per Klick auf den Namen in der Liste
- [ ] F5 Kopieren und F6 Verschieben ins andere Fenster, mit Fortschritt
- [ ] Kopieren auf eine vorhandene Datei: Überschreiben-Dialog erscheint, „Ersetzen“ und „Überspringen“ wirken
- [ ] In den Papierkorb ⌘⌫, danach ⌘Z legt zurück
- [ ] Duplizieren ⌘D, Alias ⌃⌘A, Informationen ⌘I
- [ ] Ziehen und Ablegen zwischen den Fenstern und auf eine Ordnerzeile (⌥ kopiert)
- [ ] Stapel-Umbenennen ⇧F2 mit Vorschau

## 7. Ansehen

- [ ] Leertaste / F3: Quick Look für Datei, eigene Vorschau für Ordner
- [ ] Betrachter ⇧F3: Text und Hex
- [ ] Vorschau-Spalte zeigt Bild, PDF, Text und Metadaten

## 8. Suchen und Filtern

- [ ] Suche ⌘F nach Namen, Treffer erscheinen, Esc beendet
- [ ] Schnellfilter ⌘J
- [ ] Seitenleiste „Zuletzt benutzt“ und ein Tag zeigen Treffer
- [ ] Intelligenten Ordner sichern und wieder öffnen

## 9. Werkzeuge

- [ ] Verzeichnisse vergleichen ⇧⌘D
- [ ] Dateien nach Inhalt vergleichen ⌃⇧⌘D
- [ ] Prüfsummen ⌃⌘K
- [ ] Packen ⌃F5 (ZIP), Archiv per Doppelklick bzw. „Entpacken“ öffnen
- [ ] Größen-Browser ⌃⇧⌘S
- [ ] Befehlszeile ⌃⌘X: `ls` zeigt eine Ausgabe
- [ ] Git-Status: Ordner eines Git-Repos öffnen. Ohne Entwicklerwerkzeuge (frische VM) muss ein Installationsdialog statt eines Fehlers kommen
- [ ] Sammelablage: Datei hineinziehen, ins andere Fenster kopieren
- [ ] Papierkorb in der Seitenleiste: Zurücklegen, Entleeren ⇧⌘⌫

## 10. Einstellungen und Hilfe

- [ ] Einstellungen ⌘,: ein Kürzel umbelegen, es wirkt sofort und steht so in der Hilfe
- [ ] Darstellung: Schriftgröße, Ordner zuerst, Menüleisten-Symbol aus/an
- [ ] Hilfe ⌘?: Themen öffnen, Suche findet etwas, Links zwischen Themen
- [ ] Hilfe → Feedback senden …: Mail öffnet sich mit Versions- und Systemangaben
- [ ] Englisch: `defaults write de.clodius.twinfold AppleLanguages '(en)'`, App neu starten, Menüs englisch; zurück mit `defaults delete de.clodius.twinfold AppleLanguages`

## 11. Beenden und Wiederöffnen

- [ ] Letztes Dateifenster schließen: App beendet sich (Standard), Menüleisten-Symbol verschwindet
- [ ] Während eines laufenden Kopierauftrags ⌘Q: Rückfrage erscheint
- [ ] Neu starten: Ordner, Tabs und Ansicht der letzten Sitzung sind wieder da
- [ ] Dock-Symbol rechts klicken: Downloads, Schreibtisch, Favoriten

## Ergebnis

- macOS: … · Wirt: … · TwinPanes: Version …, Build …, Commit …
- Getestet von / am: …
- Gefundene Fehler: Issue-Links
