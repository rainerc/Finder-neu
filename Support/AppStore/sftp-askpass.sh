#!/bin/sh
# Gibt ssh/sftp das Passwort aus der Umgebung (nur App-Store-Version, siehe RemoteFiles.sftp).
# Muss im App-Bundle liegen: Ein zur Laufzeit geschriebenes Skript darf in der Sandbox nicht starten (Quarantäne).
printf '%s\n' "$FE_REMOTE_PASSWORD"
