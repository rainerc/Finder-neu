---
title: TwinPanes für den Mac App Store
date: 2026-12-20
lang: de
summary: Neben der direkten Version bereite ich eine Ausgabe für den Mac App Store vor. Was sie anders macht und wie es weitergeht.
tags: Neuigkeiten, App Store
translation: twinpanes-for-the-mac-app-store
---
TwinPanes soll es künftig auf zwei Wegen geben: wie bisher direkt von dieser Website und zusätzlich im Mac App Store. Die Store-Version läuft inzwischen auf meinem Mac, und den ersten großen Test hat sie hinter sich.

## Warum eine eigene Version?

Apps aus dem App Store laufen in einer „Sandbox“. Sie dürfen nur die Ordner öffnen, die du ihnen ausdrücklich freigibst. Für die meisten Programme ist das kein Problem, für einen Dateimanager schon: Er soll ja gerade überall hinkommen.

Die Store-Version fragt deshalb beim ersten Start nach deiner Festplatte. Du wählst einmal „Macintosh HD“ aus, und TwinPanes merkt sich die Freigabe. Externe Laufwerke und Netzwerkfreigaben gibst du auf dieselbe Weise frei.

## Was geht, was fehlt?

Getestet habe ich alles, was in der Sandbox heikel ist. Netzlaufwerke, SFTP und FTP, die Suche, Archive und die Sammelablage funktionieren auch in der Store-Version.

Einiges ist in der Sandbox nicht erlaubt oder passt nicht zu den Regeln des App Store. Diese Funktionen bleiben der direkten Version vorbehalten:

- die Befehlszeile unter den Fenstern und Knöpfe mit Shell-Befehlen
- Befehle im Terminal ausführen („Terminal hier öffnen“ soll bleiben)
- das Informationsfenster des Finders (TwinPanes hat ein eigenes)
- Eigentümer und Tags mit Administrator-Passwort ändern
- den Papierkorb in der App anzeigen, Objekte zurücklegen und ihn leeren. In den Papierkorb legen geht, öffnen kannst du ihn wie gewohnt über das Dock.

Beide Versionen haben getrennte Einstellungen und Favoriten. Wer von der einen zur anderen wechselt, richtet sie neu ein.

## Was heißt das für die direkte Version?

Sie bleibt und behält alle Funktionen. Beide Ausgaben entstehen aus demselben Quellcode, neue Funktionen kommen also beiden zugute, soweit die Sandbox sie zulässt.

Der Test hat sich auch für die direkte Version gelohnt. Dabei sind Fehler aufgefallen, die in beiden Ausgaben steckten: ZIP-Dateien mit Passwort ließen sich nicht entpacken, und die Anmeldung per SFTP mit Passwort klappte nicht. Beides ist behoben. Außerdem entpackt ein Doppelklick auf ein Archiv jetzt wie im Finder direkt daneben.

## Wie geht es weiter?

Die Store-Version soll sich in der Beta über TestFlight ausprobieren lassen, Apples Weg für Testversionen. Danach muss Apple die App noch prüfen. Einen Termin nenne ich deshalb erst, wenn er feststeht.

Welche Version würdest du nehmen, und warum? Schreib es mir gern im [Forum](https://forum.twinpanes.com/).
