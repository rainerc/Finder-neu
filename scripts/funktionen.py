#!/usr/bin/env python3
"""Erzeugt die Seiten mit allen Funktionen der App:
website/public/de/funktionen.html und website/public/features.html.

Aufruf: python3 -I scripts/funktionen.py

- Texte stehen unten in GRUPPEN, Deutsch und Englisch nebeneinander.
- Die Tastenkürzel (Standardbelegung) kommen aus Model/Shortcuts.swift.
- Fehlt ein Befehl der App (ShortcutAction) in der Liste, bricht das Skript ab. Neue
  Befehle also hier eintragen oder bewusst in OHNE_EINTRAG aufnehmen.
- Gestaltung, Menü und Fuß kommen aus den Startseiten. Nach Änderungen dort neu erzeugen.
"""
import html, json, re, sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
PUBLIC = REPO / "website/public"
SWIFT = REPO / "Sources/FinderErsatz/Model/Shortcuts.swift"

# Verweise auf Website, Blog und Forum sind keine Funktion, die jemand in der Liste sucht.
OHNE_EINTRAG = {"website", "blog", "forum"}

# Gruppe: (id, (Titel de, Titel en), [Einträge])
# Eintrag: (Befehle der App, (Name de, Text de), (Name en, Text en))
GRUPPEN = [
("fenster", ("Zwei Fenster und Tabs", "Two panes and tabs"), [
 ("switchPane", ("Zwei Dateifenster nebeneinander", "Das aktive Fenster ist die Quelle, das andere das Ziel – in beide Richtungen. Das aktive ist farbig umrandet."),
  ("Two panes side by side", "Source on one side, destination on the other. The active pane has a colored border.")),
 ("newTab nextTab previousTab", ("Tabs in jedem Fenster", "Beliebig viele Tabs je Fenster, jeder mit eigener Ansicht und Sortierung."),
  ("Tabs in every pane", "As many tabs as you like, each with its own view and sort order.")),
 ("syncPanes swapPanes", ("Angleichen und tauschen", "Das andere Fenster auf denselben Ordner stellen oder beide Seiten tauschen."),
  ("Match and swap", "Point the other pane to the same folder, or swap both sides.")),
 ("syncBrowsing", ("Synchrones Blättern", "Beide Fenster wechseln gemeinsam in gleichnamige Unterordner und wieder hinauf."),
  ("Synchronized browsing", "Both panes move into same-named subfolders and back up together.")),
 ("saveWorkspace manageWorkspaces", ("Arbeitsbereiche", "Beide Seiten mit allen Tabs, Ansichten und Vorschau sichern und zurückholen, die ersten neun mit ⌃⌘1 bis ⌃⌘9."),
  ("Workspaces", "Save both sides with all tabs, views and previews and bring them back, the first nine with ⌃⌘1 to ⌃⌘9.")),
 ("", ("Letzter Stand beim Start", "TwinPanes öffnet beide Fenster mit allen Tabs so, wie du sie verlassen hast. Abschaltbar."),
  ("Picks up where you left off", "TwinPanes reopens both panes with all their tabs. You can turn this off.")),
]),
("navigation", ("Navigieren", "Getting around"), [
 ("back forward up", ("Zurück, vorwärts, hinauf", "Jeder Tab hat seinen eigenen Verlauf. Auch die Rücktaste führt eine Ebene höher."),
  ("Back, forward, up", "Every tab keeps its own history. Delete also takes you up one level.")),
 ("", ("Anklickbare Pfadleiste", "Jedes Element springt in seinen Ordner. Per Rechtsklick öffnest du ihn im neuen Tab, im anderen Fenster oder kopierst den Pfad."),
  ("Clickable path bar", "Every element jumps to its folder. Right-click to open it in a new tab or the other pane, or to copy its path.")),
 ("goToFolder", ("Gehe zu Ordner", "Pfad eintippen und hinspringen."), ("Go to folder", "Type a path and jump there.")),
 ("", ("Zuletzt besuchte Ordner", "Die letzten 20 Ordner beider Fenster in einem Menü."),
  ("Recent folders", "The last 20 folders from both panes in one menu.")),
 ("favoritesMenu", ("Favoriten-Menü am Mauszeiger", "Favoriten über die Ziffern 1 bis 9, dazu zuletzt besuchte Ordner und Volumes."),
  ("Favorites menu at the pointer", "Favorites on the digits 1 to 9, plus recent folders and volumes.")),
 ("toggleSidebar addFavorite", ("Seitenleiste", "Favoriten, intelligente Ordner, Tags, Cloud-Ordner, Netzwerk, Arbeitsbereiche, Server und Laufwerke. Favoriten sortierst und benennst du frei, jeder Abschnitt lässt sich zuklappen."),
  ("Sidebar", "Favorites, smart folders, tags, cloud folders, network, workspaces, servers and drives. Arrange and name favorites freely; every section collapses.")),
 ("", ("Cloud-Ordner", "iCloud Drive, Dropbox, Google Drive, OneDrive und andere Anbieter, die sich in macOS einbinden."),
  ("Cloud folders", "iCloud Drive, Dropbox, Google Drive, OneDrive and other providers that integrate with macOS.")),
 ("", ("Laufwerke auswerfen", "Externe Laufwerke und Freigaben direkt in der Seitenleiste auswerfen oder trennen."),
  ("Eject drives", "Eject external drives and disconnect shares right in the sidebar.")),
 ("packageContents", ("Paketinhalt und Aliasse", "In Apps und andere Pakete hineinsehen. Ein Alias auf einen Ordner öffnet das Original im selben Fenster."),
  ("Packages and aliases", "Look inside apps and other packages. An alias to a folder opens the original in the same pane.")),
 ("reload", ("Aktualisiert sich selbst", "Änderungen im Ordner erscheinen sofort. Von Hand geht es auch."),
  ("Updates itself", "Changes in the folder appear right away. You can also refresh by hand.")),
]),
("ansichten", ("Ansichten und Filter", "Views and filters"), [
 ("viewList", ("Liste", "Spalten wählen, verschieben und sortieren, darunter Daten, Endung, Tags, Rechte und Eigentümer. Doppelklick passt die Breite an."),
  ("List", "Choose, move and sort columns, including dates, extension, tags, permissions and owner. Double-click to fit the width.")),
 ("", ("Ordner aufklappen", "Unterordner direkt in der Liste öffnen, per Dreieck oder Pfeiltaste, mit ⌥ samt allen Ebenen."),
  ("Expand folders", "Open subfolders right in the list with the triangle or arrow keys; hold ⌥ for all levels.")),
 ("viewBrief", ("Kurz", "Viele Namen in mehreren Spalten."), ("Brief", "Many names in several columns.")),
 ("viewIcons", ("Miniaturen", "Vorschaubilder für Fotos, PDFs und mehr."), ("Thumbnails", "Preview images for photos, PDFs and more.")),
 ("viewColumns", ("Spalten", "Wie im Finder, mit ← und → durch die Ebenen."), ("Columns", "Like the Finder, with ← and → through the levels.")),
 ("viewGallery", ("Galerie", "Großes Bild, darunter eine Leiste mit allen Dateien."), ("Gallery", "A large image with a strip of all files below.")),
 ("viewTree", ("Ordnerbaum", "Links die Struktur, rechts der Inhalt: Ein Klick zeigt den Ordner im anderen Fenster."),
  ("Folder tree", "Structure on one side, contents on the other: a click shows the folder in the other pane.")),
 ("quickFilter", ("Schnellfilter", "Blendet beim Tippen aus, was nicht passt. * und ? sind erlaubt."),
  ("Quick filter", "Hides whatever does not match as you type. * and ? are allowed.")),
 ("branchView", ("Zweigansicht", "Alle Dateien aus allen Unterordnern in einer Liste, bis zu 20.000."),
  ("Branch view", "All files from all subfolders in one list, up to 20,000.")),
 ("showOnlySelected", ("Nur Ausgewähltes anzeigen", "Blendet alles andere aus."), ("Show only selected", "Hides everything else.")),
 ("toggleHidden foldersFirst", ("Was die Liste zeigt", "Unsichtbare Dateien ein- und ausblenden, Ordner zuerst oder gemischt einsortieren."),
  ("What the list shows", "Show or hide invisible files, sort folders first or mixed in.")),
 ("", ("Ordnergrößen", "Werden im Hintergrund berechnet, auf lokalen Laufwerken."),
  ("Folder sizes", "Calculated in the background on local drives.")),
]),
("vorschau", ("Vorschau und Informationen", "Preview and info"), [
 ("quickLook systemQuickLook", ("Quick Look", "Die Schnellansicht von macOS auf der Leertaste, samt installierter Erweiterungen. Ordner zeigt TwinPanes in einer eigenen, schnellen Übersicht."),
  ("Quick Look", "The macOS preview on the space bar, including installed extensions. Folders get a fast overview of their own.")),
 ("toggleInspector", ("Vorschau-Spalte", "Große Vorschau und Angaben wie Abmessungen, Dauer, Seitenzahl, Kamera und Herkunft."),
  ("Preview column", "A large preview with details such as dimensions, duration, page count, camera and origin.")),
 ("togglePanePreview", ("Vorschaubereich je Fenster", "Unter beiden Fenstern eine eigene Vorschau, gut zum Vergleichen."),
  ("Preview area per pane", "A preview of its own below each pane, good for comparing.")),
 ("viewer", ("Betrachter für Text und Hex", "Text mit Suche, Kodierung und Umbruch bis 16 MB, Hex-Ansicht für beliebig große Dateien."),
  ("Text and hex viewer", "Text with search, encoding and wrapping up to 16 MB, hex view for files of any size.")),
 ("getInfo", ("Informationen", "Größe, Daten, Pfad, Tags, Rechte, Eigentümer und Gruppe."),
  ("Get Info", "Size, dates, path, tags, permissions, owner and group.")),
]),
("kopieren", ("Kopieren und Verschieben", "Copying and moving"), [
 ("copy move", ("Ins andere Fenster", "Ein kurzer Dialog zeigt Ziel und Namen, beides kannst du vor dem Start ändern."),
  ("To the other pane", "A short dialog shows destination and name; you can change both before it starts.")),
 ("", ("Warteschlange", "Aufträge laufen im Hintergrund, mit Fortschritt und Abbrechen. Du arbeitest weiter."),
  ("Queue", "Jobs run in the background with progress and cancel. You keep working.")),
 ("", ("Überschreiben-Dialog", "Zeigt Vorschaubild, Größe und Datum beider Seiten. Du entscheidest je Datei oder für alle, etwa „Ersetzen außer neuere“."),
  ("Replace dialog", "Shows thumbnail, size and date of both sides. Decide per file or for all, for example “Replace unless newer”.")),
 ("copyFiles pasteFiles moveFilesHere", ("Zwischenablage", "Kopieren, einsetzen und hierher bewegen wie im Finder."),
  ("Clipboard", "Copy, paste and move here, just like in the Finder.")),
 ("duplicate makeAlias", ("Duplizieren und Alias", "Mit einem Tastendruck."), ("Duplicate and alias", "With a single keystroke.")),
 ("", ("Ziehen und Ablegen", "Zwischen Fenstern, auf Ordner und Aliasse, in andere Apps. ⌥ kopiert immer, ⌘ verschiebt immer."),
  ("Drag and drop", "Between panes, onto folders and aliases, into other apps. ⌥ always copies, ⌘ always moves.")),
 ("undo", ("Widerrufen", "Macht fast jede Dateiaktion rückgängig, das Menü nennt den Schritt."),
  ("Undo", "Reverses almost every file action; the menu names the step.")),
 ("actionLog", ("Protokoll", "Alle Dateiaktionen und Fehler mit Zeitpunkt, durchsuchbar und kopierbar."),
  ("Log", "All file actions and errors with their time, searchable and copyable.")),
]),
("sammelablage", ("Sammelablage", "Stash"), [
 ("addToDropStack toggleDropStack", ("Erst sammeln, dann ablegen", "Dateien aus verschiedenen Ordnern in der Leiste unter den Fenstern sammeln und gemeinsam kopieren, verschieben oder in eine Mail ziehen."),
  ("Collect first, drop later", "Gather files from different folders in the bar below the panes, then copy, move or drag them into an email together.")),
 ("toggleDropShelf", ("Schwebende Ablage", "Liegt über allen Apps und erscheint, wenn du eine gezogene Datei kurz schüttelst, auch aus dem Finder. Auf Wunsch."),
  ("Floating shelf", "Stays above all apps and appears when you shake a dragged file, even from the Finder. Optional.")),
]),
("auswahl", ("Auswählen", "Selecting"), [
 ("selectAll deselectAll invertSelection", ("Alles, nichts, umkehren", "Auch über +, − und * auf dem Ziffernblock."),
  ("All, none, invert", "Also with +, − and * on the numeric keypad.")),
 ("selectPattern deselectPattern", ("Nach Eigenschaften", "Namensmuster, Art, Größe, Änderungsdatum und Inhalt, frei kombinierbar."),
  ("By properties", "Name pattern, kind, size, modification date and content in any combination.")),
 ("selectSameExtension", ("Dieselbe Endung", "Wählt alle Dateien mit der Endung der Auswahl."), ("Same extension", "Selects all files that share the extension.")),
 ("restoreSelection", ("Auswahl wiederherstellen", "Holt die letzte Auswahl zurück, etwa nach einem Ordnerwechsel."),
  ("Restore selection", "Brings back your last selection, for example after changing folders.")),
 ("copyPath copyNames", ("Pfade und Namen kopieren", "Als Text in die Zwischenablage, auch für mehrere Dateien."),
  ("Copy paths and names", "As text to the clipboard, for several files too.")),
]),
("umbenennen", ("Umbenennen", "Renaming"), [
 ("rename", ("Einzeln", "Im Dialog oder direkt in der Liste. Heutiges Datum, Änderungs- oder Erstellungsdatum fügst du per Menü ein."),
  ("One item", "In a dialog or right in the list. Insert today’s, the modification or the creation date from a menu.")),
 ("", ("Viele auf einmal", "Text ersetzen, hinzufügen, nummerieren, Datum einsetzen oder Regex, mit Live-Vorschau und als ein Schritt widerrufbar."),
  ("Many at once", "Replace text, add text, number, insert dates or use regex, with live preview and undoable as one step.")),
 ("renameInEditor", ("Als Text bearbeiten", "Alle Namen in einem Textfeld, eine Zeile je Datei. TwinPanes prüft auf leere und doppelte Namen."),
  ("Edit as text", "All names in a text field, one line per file. TwinPanes checks for empty and duplicate names.")),
 ("", ("Regex-Werkstatt", "Muster mit Syntaxfarben an deinen echten Dateinamen testen. Jedes Zeichen wird erklärt, Warnungen melden Probleme vorab."),
  ("Regex workshop", "Test patterns with syntax colors on your real file names. Every token is explained, warnings flag problems up front.")),
 ("", ("Regex-Assistent", "Ziel wählen, etwa „Datum umstellen“ oder „Teile tauschen“, Felder ausfüllen, fertig. Muster lassen sich auch aus Beispielnamen ableiten."),
  ("Regex assistant", "Pick a goal such as “reorder a date” or “swap parts”, fill in the fields, done. Patterns can also be derived from example names.")),
 ("", ("Regex-Vorlagen und Anleitung", "Eigene Vorlagen sichern, die letzten 15 Muster wiederverwenden, in acht Kapiteln lernen."),
  ("Regex templates and guide", "Save your own templates, reuse the last 15 patterns, learn in eight chapters.")),
]),
("neu", ("Neue Dateien und Vorlagen", "New files and templates"), [
 ("newFolder newFile", ("Neuer Ordner, neue Datei", "Im aktuellen Ordner, auch per Rechtsklick: Text, Markdown, RTF, HTML, CSV, JSON, Python- und Shell-Skript."),
  ("New folder, new file", "In the current folder, also by right-click: text, Markdown, RTF, HTML, CSV, JSON, Python and shell scripts.")),
 ("manageTemplates saveAsTemplate", ("Eigene Vorlagen", "Jede Datei und jeder Ordner kann Vorlage sein, samt Inhalt und Dateirechten. Auch ganze Projektstrukturen."),
  ("Your own templates", "Any file or folder can be a template, including content and permissions. Whole project structures, too.")),
]),
("suche", ("Suchen und Ordnen", "Searching and organizing"), [
 ("search", ("Suche mit Bedingungen", "Auf dem ganzen Mac über Spotlight oder im aktuellen Ordner. Name, Inhalt, Art, Endung, Datum, Größe und Tag werden zu Chips wie in Apple Mail."),
  ("Search with conditions", "Across the Mac via Spotlight or in the current folder. Name, content, kind, extension, date, size and tag become tokens as in Apple Mail.")),
 ("", ("Platzhalter und Regex", "Auch in der Namenssuche, mit dem Regex-Assistenten."), ("Wildcards and regex", "In name search too, with the regex assistant.")),
 ("newSmartFolder saveSearch", ("Intelligente Ordner", "Suchen sichern, in der Seitenleiste öffnen und später ändern."),
  ("Smart folders", "Save searches, open them in the sidebar and change them later.")),
 ("recents", ("Zuletzt benutzt", "Deine letzten Dateien auf einen Blick."), ("Recents", "Your latest files at a glance.")),
 ("", ("Finder-Tags", "Farb-Tags setzen, in der Liste sehen und in der Seitenleiste abrufen."),
  ("Finder tags", "Set color tags, see them in the list and open them from the sidebar.")),
 ("", ("Suche in Netzwerkfreigaben", "Wo Spotlight keinen Index hat, prüft TwinPanes jede Datei selbst."),
  ("Search network shares", "Where Spotlight has no index, TwinPanes checks every file itself.")),
]),
("vergleichen", ("Vergleichen und Aufräumen", "Comparing and cleaning up"), [
 ("compareFolders", ("Ordner vergleichen und synchronisieren", "Nach Datum und Größe, nur Größe oder Inhalt, auch mit Unterordnern. Einzeln hinüberkopieren oder beide Seiten angleichen."),
  ("Compare and sync folders", "By date and size, size only or content, including subfolders. Copy single files across or make both sides match.")),
 ("markDifferences", ("Unterschiede markieren", "Wählt in beiden Fenstern aus, was abweicht oder fehlt."),
  ("Mark differences", "Selects whatever differs or is missing in both panes.")),
 ("compareFiles", ("Dateien nach Inhalt vergleichen", "Zwei Texte nebeneinander mit farbigen Unterschieden, Binärdateien Byte für Byte."),
  ("Compare files by content", "Two texts side by side with highlighted differences, binary files byte by byte.")),
 ("findDuplicates", ("Doppelte Dateien finden", "Nach Inhalt, Name oder Name und Größe. Von jeder Gruppe bleibt mindestens eine Datei erhalten."),
  ("Find duplicate files", "By content, name or name and size. At least one file of each group is always kept.")),
 ("sizeBrowser", ("Größen-Browser", "Zeigt, was wie viel Platz belegt, das Größte zuerst, mit Balken und Prozent."),
  ("Size browser", "Shows what takes up space, largest first, with bars and percentages.")),
]),
("papierkorb", ("Papierkorb", "Trash"), [
 ("trash showTrash putBack", ("Papierkorb in der App", "Ursprünglichen Ort sehen und Objekte zurücklegen. Fehlende Ordner legt TwinPanes wieder an."),
  ("Trash in the app", "See where items came from and put them back. TwinPanes recreates missing folders.")),
 ("emptyTrash deleteImmediately", ("Entleeren und sofort löschen", "Nach Rückfrage, beim Entleeren auch auf externen Laufwerken."),
  ("Empty and delete immediately", "After confirmation; emptying includes external drives.")),
]),
("archive", ("Archive und Dateiwerkzeuge", "Archives and file tools"), [
 ("compress packArchive", ("Packen", "ZIP, auch mit Passwort, 7z, tar, tar.gz, tar.bz2 und tar.xz."),
  ("Pack", "ZIP, with a password if needed, 7z, tar, tar.gz, tar.bz2 and tar.xz.")),
 ("extractHere extractToOther listArchive", ("Entpacken und hineinsehen", "ZIP, 7z, RAR, tar und weitere, hier oder ins andere Fenster. Archive wie Ordner durchsehen oder nur den Inhalt auflisten."),
  ("Extract and look inside", "ZIP, 7z, RAR, tar and more, here or to the other pane. Browse archives like folders or just list their contents.")),
 ("checksums", ("Prüfsummen", "MD5, SHA-1, SHA-256 und SHA-512 berechnen, vergleichen, sichern und Prüfsummen-Dateien prüfen."),
  ("Checksums", "Calculate, compare and save MD5, SHA-1, SHA-256 and SHA-512, and verify checksum files.")),
 ("changeAttributes", ("Attribute, Rechte, Eigentümer", "Daten, Zugriffsrechte, Eigentümer, Gruppe, Sperre und Sichtbarkeit ändern, auch für ganze Ordner."),
  ("Attributes, permissions, owner", "Change dates, permissions, owner, group, lock and visibility, for whole folders too.")),
 ("splitFile joinFiles", ("Aufteilen und zusammenfügen", "Große Dateien in Teile fester Größe zerlegen und wieder verbinden."),
  ("Split and join", "Cut large files into parts of a fixed size and put them back together.")),
 ("reveal", ("Öffnen, teilen, zeigen", "Öffnen mit einer anderen App, per AirDrop, Mail oder Nachrichten teilen, im Finder zeigen."),
  ("Open, share, reveal", "Open with another app, share via AirDrop, Mail or Messages, show in the Finder.")),
]),
("server", ("Netzwerk und Server", "Network and servers"), [
 ("connectServer", ("Freigaben im lokalen Netz", "Server (SMB, AFP) erscheinen von selbst in der Seitenleiste und öffnen sich mit einem Klick."),
  ("Local network shares", "Servers (SMB, AFP) show up in the sidebar by themselves and open with a click.")),
 ("connectRemote", ("SFTP, FTP und FTPS im Fenster", "Hoch- und herunterladen, umbenennen, Ordner anlegen und löschen wie auf dem Mac. Passwörter liegen im Schlüsselbund."),
  ("SFTP, FTP and FTPS in a pane", "Upload, download, rename, create folders and delete as on your Mac. Passwords are kept in the keychain.")),
 ("", ("Import aus FileZilla", "Übernimmt Verbindungen samt gespeicherter Passwörter."), ("Import from FileZilla", "Brings over connections including saved passwords.")),
]),
("entwickler", ("Befehlszeile, Skripte und Git", "Command line, scripts and Git"), [
 ("commandLine", ("Befehlszeile", "Shell-Befehle im aktuellen Ordner, mit Platzhaltern für die Auswahl und beide Fenster, Verlauf und Ausgabe in der App."),
  ("Command line", "Shell commands in the current folder, with placeholders for the selection and both panes, history and output in the app.")),
 ("terminal", ("Terminal hier öffnen", "Im Ordner des aktiven Fensters."), ("Open Terminal here", "In the folder of the active pane.")),
 ("toggleButtonBar", ("Knopfleiste", "Eigene Knöpfe für Programme und Skripte. Dateien auf einen Knopf ziehen übergibt sie."),
  ("Button bar", "Your own buttons for apps and scripts. Drag files onto a button to hand them over.")),
 ("hideGitIgnored", ("Git-Status", "Geänderte, neue und umbenannte Dateien farbig, Branch und Zahl der Änderungen im Fensterkopf. Ignoriertes lässt sich ausblenden."),
  ("Git status", "Changed, new and renamed files in color, branch and number of changes in the pane header. Ignored items can be hidden.")),
 ("", ("AppleScript", "Andere Apps fragen Auswahl und aktuellen Ordner ab, zum Beispiel Hookmark."),
  ("AppleScript", "Other apps can ask for the selection and the current folder, Hookmark for example.")),
]),
("anpassen", ("Anpassen", "Making it yours"), [
 ("", ("Tastenkürzel frei belegen", "Fast alle Befehle, auch die Funktionstasten. Die Hilfe zeigt immer deine Belegung."),
  ("Remap shortcuts", "Almost every command, function keys included. The help always shows your own keys.")),
 ("", ("Zwei Layouts", "Klassisch mit Leisten je Fenster oder ruhig mit einer gemeinsamen Symbolleiste."),
  ("Two layouts", "Classic with bars per pane, or calm with one shared toolbar.")),
 ("", ("Aussehen", "Hell, dunkel oder wie das System, Schriftgröße, Farben für Ordner und aktives Fenster, Leisten einzeln ein- und ausblenden."),
  ("Appearance", "Light, dark or system, font size, colors for folders and the active pane, each bar on or off.")),
 ("", ("Menüleiste und Dock", "Favoriten und zuletzt besuchte Ordner vom Menüleisten- und Dock-Symbol aus öffnen. Ordner aufs Dock-Symbol ziehen."),
  ("Menu bar and Dock", "Open favorites and recent folders from the menu bar and Dock icons. Drag folders onto the Dock icon.")),
 ("", ("Deutsch und Englisch", "App und Hilfe in beiden Sprachen, unabhängig von der Systemsprache einstellbar."),
  ("English and German", "App and help in both languages, independent of the system language.")),
]),
("rundum", ("Hilfe, Updates und Technik", "Help, updates and technology"), [
 ("help", ("Eingebaute Hilfe", "Durchsuchbar, mit Übersicht aller Tastenkürzel und Versionsverlauf."),
  ("Built-in help", "Searchable, with an overview of all shortcuts and the version history.")),
 ("checkForUpdates", ("Updates", "Auf Wunsch automatisch, digital signiert."), ("Updates", "Automatic if you like, digitally signed.")),
 ("problemReport feedback", ("Problembericht und Feedback", "Du siehst vorher, was der Bericht enthält, und schickst ihn selbst per Mail. Dateinamen werden ersetzt."),
  ("Problem report and feedback", "You see what the report contains and send it yourself by email. File names are replaced.")),
 ("", ("Alles bleibt lokal", "Kein Konto, kein Cloud-Dienst. Von sich aus fragt die App nur nach Updates."),
  ("Everything stays local", "No account, no cloud service. The only thing the app contacts on its own is the update check.")),
 ("", ("Für den Mac gebaut", "Swift, SwiftUI und AppKit, nativ auf Apple Silicon und Intel, ab macOS 14 Sonoma. Von Apple notarisiert."),
  ("Made for the Mac", "Swift, SwiftUI and AppKit, native on Apple silicon and Intel, macOS 14 Sonoma or later. Notarized by Apple.")),
 ("license", ("Lizenz", "Einmal kaufen, auf allen deinen Macs nutzen, kein Abo."), ("Licence", "Buy once, use it on all your Macs, no subscription.")),
]),
]

UI = {
 "de": dict(i=0, quelle="de/index.html", ziel="de/funktionen.html", url="https://twinpanes.de/de/funktionen", locale="de_DE",
            anders="../features.html", marke="Alle Funktionen", h1="Alle Funktionen <em>von TwinPanes.</em>",
            titel="Alle Funktionen von TwinPanes – Dateimanager für macOS",
            beschreibung="Die vollständige Liste: was der Zwei-Fenster-Dateimanager TwinPanes für macOS kann, nach Themen geordnet und mit Tastenkürzeln.",
            lead="Die vollständige Liste, nach Themen geordnet. Die Tastenkürzel zeigen die Standardbelegung, du kannst sie in den Einstellungen ändern.",
            nav="Themen", preis="Preis und Testversion", zurueck="Zur Startseite", start="./"),
 "en": dict(i=1, quelle="index.html", ziel="features.html", url="https://twinpanes.com/features", locale="en_US",
            anders="de/funktionen.html", marke="All features", h1="Everything <em>TwinPanes does.</em>",
            titel="All TwinPanes features – dual-pane file manager for macOS",
            beschreibung="The complete list: everything the dual-pane file manager TwinPanes for macOS can do, sorted by topic, with keyboard shortcuts.",
            lead="The complete list, sorted by topic. Shortcuts show the default keys; you can change them in Settings.",
            nav="Topics", preis="Pricing and trial", zurueck="Back to the home page",
            start="./?lang=en")  # ohne ?lang=en leitet die Startseite auf twinpanes.de nach /de/ um,
}

CSS = """
/* Seite „Alle Funktionen“ (scripts/funktionen.py) */
.fkopf{gap:28px;margin-top:-32px}
.fkopf .lead{max-width:640px}
.fkopf h1{max-width:820px;overflow-wrap:break-word}
.themen{display:flex;flex-wrap:wrap;gap:8px}
.themen a{font-size:14px;color:var(--ink);text-decoration:none;padding:8px 14px;border-radius:99px}
.fliste{display:flex;flex-direction:column;gap:20px}
.fgruppe{padding:32px 36px 36px;border-radius:28px;scroll-margin-top:96px}
.fgruppe h2{font-size:clamp(24px,3vw,32px);margin-bottom:22px}
.fgruppe ul{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,300px),1fr));gap:22px 36px}
.fgruppe h3{font-size:17px;line-height:1.35;letter-spacing:-.005em;font-weight:700}
.fgruppe li p{font-size:15px;line-height:1.5;color:var(--text);margin-top:4px}
.fgruppe .kuerzel{display:flex;flex-wrap:wrap;gap:5px;margin-top:7px;font-size:14px}
.fgruppe kbd{font-family:-apple-system,system-ui,sans-serif;font-size:13px;letter-spacing:.06em}
@media(max-width:600px){.fgruppe{padding:24px 20px 26px;border-radius:24px}}
"""

JS = """<script>
{const nav=document.querySelector('.topnav'),btn=document.getElementById('menubtn'),n=document.getElementById('navbar'),t=document.getElementById('totop'),h=document.querySelector('.hero');
 const zu=()=>{nav.classList.remove('open');btn.setAttribute('aria-expanded','false')};
 btn.addEventListener('click',()=>btn.setAttribute('aria-expanded',String(nav.classList.toggle('open'))));
 nav.addEventListener('click',e=>{if(e.target.closest('a'))zu()});
 document.addEventListener('keydown',e=>{if(e.key==='Escape'&&nav.classList.contains('open')){zu();btn.focus()}});
 const upd=()=>{n.classList.toggle('stuck',scrollY>8);t.classList.toggle('show',h.getBoundingClientRect().bottom<0)};
 addEventListener('scroll',upd,{passive:true});upd()}
</script>"""


def kuerzel():
    """Standardkürzel je Befehl aus Shortcuts.swift, None ohne Kürzel."""
    quelle = SWIFT.read_text(encoding="utf8")
    block = re.search(r"var defaultShortcut: Shortcut\? \{\n(.*?)\n    \}\n", quelle, re.S).group(1)
    zeichen = {"\\t": "⇥", "Shortcut.deleteKey": "⌫", "Shortcut.upArrowKey": "↑"}
    ergebnis = {}
    for namen, wert in re.findall(r"^\s*case ([^:]+): (.+)$", block, re.M):
        m = re.fullmatch(r'Shortcut\((functionKey: \d+|"(?:\\.|[^"])+"|Shortcut\.\w+)(?:, (.+))?\)', wert.strip())
        if wert.strip() == "nil":
            text = None
        elif m:
            taste, mods = m.group(1), m.group(2) or ""
            if taste.startswith("functionKey"):
                taste = "F" + taste.split()[-1]
            else:
                taste = zeichen.get(taste.strip('"'), taste.strip('"').upper())
            unbekannt = set(re.findall(r"\.(\w+)", mods)) - {"control", "option", "shift", "command"}
            if unbekannt:
                sys.exit(f"Unbekannte Zusatztaste {unbekannt} in: {wert}")
            text = "".join(s for s, k in (("⌃", "control"), ("⌥", "option"), ("⇧", "shift"), ("⌘", "command")) if "." + k in mods) + taste
        else:
            sys.exit(f"Kürzel nicht verstanden: case {namen}: {wert}")
        for n in namen.split(","):
            ergebnis[n.strip().lstrip(".")] = text
    return ergebnis


def pruefen(tasten):
    genannt = [b for _, _, eintraege in GRUPPEN for befehle, *_ in eintraege for b in befehle.split()]
    if fremd := set(genannt) - set(tasten):
        sys.exit(f"Befehle gibt es in der App nicht: {sorted(fremd)}")
    if fehlt := set(tasten) - set(genannt) - OHNE_EINTRAG:
        sys.exit(f"Befehle der App fehlen in der Liste: {sorted(fehlt)}")


def ausschnitt(text, muster, was):
    m = re.search(muster, text, re.S)
    if not m:
        sys.exit(f"Startseite: {was} nicht gefunden")
    return m.group(0)


def seite(lang, tasten):
    u = UI[lang]; i = u["i"]; e = html.escape
    start = (PUBLIC / u["quelle"]).read_text(encoding="utf8")
    up = "../" if lang == "de" else ""

    def umschreiben(stueck):  # Anker zeigen auf die Startseite, Flagge auf die andere Sprachfassung
        stueck = re.sub(r'href="#([^"]*)"', lambda m: f'href="{u["start"]}' + ("" if m[1] == "top" else "#" + m[1]) + '"', stueck)
        stueck, n = re.subn(r'(<a [^>]*class="lang" href=")[^"]*"', lambda m: f'{m[1]}{u["anders"]}"', stueck)
        if n != 1:
            sys.exit("Startseite: Sprachlink nicht genau einmal gefunden")
        return re.sub(rf'<a (?:class="l" )?href="(?:de/)?(?:funktionen|features)\.html">[^<]*</a>\s*', "", stueck)

    css = ausschnitt(start, r"<style>.*?</style>", "CSS").replace("</style>", CSS + "</style>")
    css = css.replace('a.l[href="#highlights"]', f'a.l[href="{u["start"]}#highlights"]')
    navbar = umschreiben(ausschnitt(start, r'<div class="navbar".*?</nav>\n</div>', "Menü"))
    fuss = umschreiben(ausschnitt(start, r'<footer class="foot">.*?</footer>', "Fuß"))
    totop = ausschnitt(start, r'<a class="totop.*?</a>', "Knopf nach oben")

    gruppen, themen, namen = [], [], []
    for gid, titel, eintraege in GRUPPEN:
        themen.append(f'<a class="glass" href="#{gid}">{e(titel[i])}</a>')
        punkte = []
        for befehle, *texte in eintraege:
            name, text = texte[i]
            namen.append(name)
            kbd = "".join(f"<kbd>{e(tasten[b])}</kbd>" for b in befehle.split() if tasten[b])
            punkte.append(f"   <li><h3>{e(name)}</h3><p>{e(text)}</p>" + (f'<div class="kuerzel">{kbd}</div>' if kbd else "") + "</li>")
        gruppen.append(f'  <section class="fgruppe glass" id="{gid}">\n   <h2>{e(titel[i])}</h2>\n   <ul>\n' + "\n".join(punkte) + "\n   </ul>\n  </section>")

    daten = {"@context": "https://schema.org", "@type": "WebPage", "url": u["url"], "name": u["titel"],
             "description": u["beschreibung"], "inLanguage": lang, "isPartOf": {"@id": "https://twinpanes.com/#website"},
             "mainEntity": {"@type": "SoftwareApplication", "@id": "https://twinpanes.com/#app", "name": "TwinPanes",
                            "operatingSystem": "macOS", "applicationCategory": "UtilitiesApplication", "featureList": namen}}
    de, en = UI["de"], UI["en"]
    return f"""<!doctype html>
<!-- erzeugt von scripts/funktionen.py, dort ändern -->
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(u["titel"])}</title>
<meta name="description" content="{e(u["beschreibung"])}">
<link rel="canonical" href="{u["url"]}">
<link rel="alternate" hreflang="de" href="{de["url"]}">
<link rel="alternate" hreflang="en" href="{en["url"]}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="TwinPanes">
<meta property="og:title" content="{e(u["titel"])}">
<meta property="og:description" content="{e(u["beschreibung"])}">
<meta property="og:url" content="{u["url"]}">
<meta property="og:locale" content="{u["locale"]}">
<meta property="og:image" content="https://twinpanes.com/brand/og-image.png">
<meta name="twitter:card" content="summary_large_image">
<script type="application/ld+json">
{json.dumps(daten, ensure_ascii=False, indent=1).replace("</", "<" + chr(92) + "/")}
</script>
<link href="{up}fonts/fonts.css" rel="stylesheet">
<link rel="icon" type="image/png" href="{up}icon.png?v=d">
<link rel="apple-touch-icon" href="{up}icon.png?v=d">
{css}
</head>
<body>
<div class="page" id="top">
<div class="blob b1" aria-hidden="true"></div><div class="blob b2" aria-hidden="true"></div><div class="blob b4" aria-hidden="true"></div><div class="blob b5" aria-hidden="true"></div>

{navbar}

<header class="hero fkopf">
 <div class="wrap htxt">
  <h1>{u["h1"]}</h1>
  <p class="lead">{e(u["lead"])}</p>
  <nav class="themen" aria-label="{u["nav"]}">{"".join(themen)}</nav>
 </div>
</header>

<main class="band">
 <div class="wrap fliste">
{chr(10).join(gruppen)}
  <div class="cta"><a class="btn" href="{u["start"]}#laden">{u["preis"]}</a><a class="btn ghost" href="{u["start"]}">{u["zurueck"]}</a></div>
 </div>
</main>

{fuss}
</div>

{totop}
{JS}
</body>
</html>
""", len(namen)


def main():
    tasten = kuerzel()
    pruefen(tasten)
    for lang, u in UI.items():
        text, n = seite(lang, tasten)
        (PUBLIC / u["ziel"]).write_text(text, encoding="utf8")
        print(f'{u["ziel"]}: {n} Funktionen in {len(GRUPPEN)} Themen')


if __name__ == "__main__":
    main()
