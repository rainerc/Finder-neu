# Zugriff und App-Store-Version
@symbol: lock.open
@section: Einstellungen und Hilfe
@keywords: App Store, Sandbox, Zugriff erlauben, Freigabe, Macintosh HD, Laufwerk, Netzwerk, Befehlszeile, Administrator, Festplattenvollzugriff

@nur direkt
TwinPanes gibt es in zwei Ausgaben: direkt von der Website und im Mac App Store. Dieses Thema betrifft nur die **App-Store-Version**.
@ende
@nur store
Dieses Thema erklärt, was in der App-Store-Version von TwinPanes anders ist.
@ende

## Warum muss ich Ordner freigeben?

Apps aus dem App Store laufen in einer „Sandbox“: Sie dürfen nur Orte öffnen, die du ihnen ausdrücklich freigibst. Beim ersten Start fragt TwinPanes deshalb nach der Startfestplatte.

1. Im Begrüßungsfenster **Festplatte freigeben …** klicken.
2. Links „Macintosh HD“ wählen (oder einfach den angezeigten Ordner „/“ lassen).
3. **Zugriff erlauben** klicken.

Die Freigabe bleibt gespeichert, auch nach Neustarts und Updates.

## Externe Laufwerke und Netzwerkfreigaben

Jedes weitere Laufwerk braucht eine eigene Freigabe. Öffnest du einen Ort ohne Freigabe, zeigt das Fenster **Zugriff erlauben …** – damit das Laufwerk oder den Ordner wählen. Alle Freigaben stehen unter **Einstellungen → Zugriff** und lassen sich dort hinzufügen oder entfernen.

> Geschützte Ordner wie Mail oder Nachrichten bleiben trotz Freigabe gesperrt. Einen **Papierkorb** zeigt diese Ausgabe deshalb nicht an: Öffne ihn über das Papierkorb-Symbol im Dock und lege dort Objekte zurück oder leere ihn. In den Papierkorb legen ({{key:trash}}) geht wie gewohnt.

## Was fehlt in der App-Store-Version?

Apple erlaubt einige Dinge in der Sandbox nicht. In der App-Store-Version gibt es deshalb nicht:

| Funktion | Grund |
| --- | --- |
| Befehlszeile unter den Fenstern | keine Shell-Befehle in der Sandbox |
| Knöpfe mit Shell-Befehlen | wie oben; Knöpfe für Programme gehen weiter |
| Befehl im Terminal ausführen | Steuerung anderer Apps nicht erlaubt („Terminal hier öffnen“ geht) |
| Finder-Informationsfenster | wie oben; das eigene Informationsfenster geht |
| Eigentümer/Tags mit Administrator-Passwort ändern | Administrator-Rechte nicht erlaubt |

@nur direkt
Wer diese Funktionen braucht, nimmt die direkt geladene Version.
@ende
