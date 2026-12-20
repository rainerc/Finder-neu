# Netzwerk und Server
@symbol: network
@section: Verbindungen
@keywords: SMB, AFP, Server, Freigabe, NAS, verbinden, trennen, FTP, SFTP, FTPS, FileZilla, Schlüsselbund, Passwort, hochladen

## Freigaben im lokalen Netz

Unter **Netzwerk** in der Seitenleiste erscheinen Server im lokalen Netz (z. B. NAS, andere Macs). Ein Klick verbindet und öffnet die Freigabe im aktiven Fenster – Anmeldung und Freigabewahl übernimmt der macOS-Dialog.

- **Mit Server verbinden**: {{key:connectServer}}, Adresse wie `smb://nas.local/Daten`
- **Trennen**: Rechtsklick auf die Freigabe in der Seitenleiste

> Beim ersten Start fragt macOS, ob TwinPanes auf das lokale Netzwerk zugreifen darf – das ist für die Serversuche nötig.

## FTP und SFTP

TwinPanes kann einen FTP-, FTPS- oder SFTP-Server direkt in einem der beiden Fenster zeigen.

1. {{key:connectRemote}} öffnet die Verbindungsverwaltung.
2. Verbindung anlegen (Server, Benutzer, Passwort, Startordner) – Passwörter liegen sicher im Schlüsselbund.
3. Öffnen: Das aktive Fenster zeigt jetzt den Server.

Im Server-Fenster funktioniert das Gewohnte: Doppelklick öffnet Ordner, {{key:copy}} / {{key:move}} laden herunter bzw. hoch (das andere Fenster ist das Gegenstück), {{key:rename}} benennt um, {{key:newFolder}} legt Ordner an, {{key:trash}} löscht auf dem Server. Dateien ins Server-Fenster ziehen lädt sie hoch. Im Kontextmenü markierter Dateien steht **Hochladen nach …** (wenn das andere Fenster einen Server zeigt) bzw. **Hochladen auf Server** – dann öffnet sich der gewählte Server im anderen Fenster, und die Dateien landen in seinem Startordner. **Trennen** im Fensterkopf kehrt zum lokalen Ordner zurück.

Gespeicherte Verbindungen stehen auch in der Seitenleiste unter **FTP/SFTP** (der Abschnitt lässt sich zuklappen – wer ihn nicht sieht, klickt auf die Überschrift). Ein Rechtsklick auf einen Server bietet **Entfernen …**: Die gespeicherte Verbindung und ihr Passwort im Schlüsselbund werden gelöscht, die Dateien auf dem Server bleiben.

### Aus FileZilla übernehmen

In der Verbindungsverwaltung lassen sich die Server aus dem FileZilla-Servermanager importieren – auch gespeicherte Passwörter (sie werden in den Schlüsselbund übernommen).
