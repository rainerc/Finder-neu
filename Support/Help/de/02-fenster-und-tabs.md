# Zwei Fenster und Tabs
@symbol: rectangle.split.2x1
@section: Grundlagen
@keywords: Dual Pane, aktives Fenster, Tabs, tauschen, synchron, Arbeitsbereich, Sitzung, wiederherstellen

## Das aktive Fenster

Von den beiden Dateifenstern ist immer eines **aktiv** (farbiger Rand). Menübefehle, Tastenkürzel und Klicks in der Seitenleiste wirken auf das aktive Fenster; das andere ist das **Ziel** beim Kopieren und Verschieben.

- Wechseln: Klick in das Fenster oder {{key:switchPane}}
- Anderes Fenster auf denselben Ordner stellen: {{key:syncPanes}}
- Beide Fenster tauschen: {{key:swapPanes}}
- Über jedem Fenster steht sein Ordnername (abschaltbar in den Einstellungen).

## Tabs

Jedes Fenster kann beliebig viele Tabs haben.

| Aufgabe | Tastenkürzel |
|---|---|
| Neuer Tab | {{key:newTab}} |
| Tab schließen (der letzte bleibt offen) | `⌘W` |
| Nächster / vorheriger Tab | {{key:nextTab}} / {{key:previousTab}} |
| Ordner in neuem Tab öffnen | Kontextmenü → „In neuem Tab öffnen“ |

## Synchrones Blättern

Mit {{key:syncBrowsing}} (Menü Gehe zu) folgen beide Fenster einander: Öffnest du links einen Unterordner, öffnet das rechte Fenster den gleichnamigen Unterordner; gehst du hoch, geht auch das andere hoch. Praktisch, um zwei ähnlich aufgebaute Ordnerbäume (z. B. Original und Sicherung) gemeinsam zu durchlaufen. Im Ordnertitel erscheint dann „Synchron“.

## Arbeitsbereiche

Ein Arbeitsbereich speichert beide Seiten mit allen Tabs, Ansichten, dem aktiven Fenster und den Vorschau-Einstellungen.

1. Ordner und Tabs so einrichten, wie du sie brauchst.
2. Menü **Fenster → Arbeitsbereiche → Arbeitsbereich sichern …** und einen Namen vergeben.
3. Später über dasselbe Menü, die Seitenleiste („Arbeitsbereiche“) oder `⌃⌘1` bis `⌃⌘9` wieder laden.

Fehlt ein gespeicherter Ordner inzwischen, öffnet TwinPanes den nächsten vorhandenen übergeordneten Ordner. Umbenennen, sortieren und löschen unter **Arbeitsbereiche verwalten …**.

## Letzter Stand beim Start

TwinPanes merkt sich laufend beide Fenster mit allen Tabs (bei jedem Ordnerwechsel, beim Wechsel in eine andere App und beim Beenden) und stellt sie beim nächsten Start wieder her – auch wenn die App nicht über „Beenden“ geschlossen wurde. Ist ein Ordner nicht mehr da, öffnet sich der nächste vorhandene übergeordnete Ordner; liegt er auf einem nicht verbundenen Laufwerk (z. B. einem Netzlaufwerk), der Benutzerordner. Abschalten in den [Einstellungen](help:einstellungen).
