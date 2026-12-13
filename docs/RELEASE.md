# TwinPanes weitergeben (Developer ID + Notarisierung)

Hauptweg ist die direkt verteilte Vollversion: wie Path Finder als signierte, von Apple notarisierte DMG.
Zusätzlich gibt es eine abgespeckte Mac-App-Store-Version mit Sandbox (eigenes Xcode-Ziel, ohne Befehlszeile,
Terminal-/Finder-Steuerung und Administrator-Rechte) – siehe `docs/APPSTORE.md`.

## Einmalig einrichten

1. **Apple Developer Program** (99 €/Jahr) unter developer.apple.com/programs – Team-ID steht danach unter
   developer.apple.com/account → Mitgliedschaft.
2. **Zertifikat „Developer ID Application“** anlegen: Xcode → Einstellungen → Accounts → Team wählen →
   „Zertifikate verwalten …“ → „+“ → „Developer ID Application“.
   Prüfen: `security find-identity -v -p codesigning` zeigt eine Zeile „Developer ID Application: …“.
3. **App-spezifisches Passwort** auf account.apple.com → Anmeldung und Sicherheit → App-spezifische Passwörter.
4. **Zugangsdaten für die Notarisierung** im Schlüsselbund speichern:
   ```
   xcrun notarytool store-credentials twinfold --apple-id <Apple-ID> --team-id <TEAMID>
   ```
   (fragt nach dem app-spezifischen Passwort; danach nie wieder)

## Version erstellen

Die Version steht nur in `project.yml` (`MARKETING_VERSION` des Ziels TwinPanes). `build-app.sh` und
`release.sh` lesen sie dort.

```
cd ~/finder-neu && git pull && ./scripts/release.sh
```

### Beta oder Vollversion

- **Beta** (`1.0b1`, `1.0b2` …): `build-app.sh` setzt den Schalter `BETA` (`App/Beta.swift`). „Beta“ im
  Fenstertitel und im Über-Dialog, Laufzeit bis 31.03.2027 (danach Hinweis beim Start und Beenden), keine
  Lizenzprüfung, kein Lizenzmenü, der Testzeitraum wird nicht gestartet. Für jede neue Beta die Zahl hinter
  `b` erhöhen.
- **1.0**: in `project.yml` `MARKETING_VERSION: "1.0"` eintragen und die Zeile
  `SWIFT_ACTIVE_COMPILATION_CONDITIONS: "$(inherited) BETA"` darunter löschen (gilt nur für Xcode-Builds).
  Dann greifen Lizenz und 30 Tage Testzeit wieder, gezählt ab dem ersten Start von 1.0.
- Laufzeit ändern: `Beta.lastDay` in `App/Beta.swift`.

Ergebnis: `build/release/TwinPanes-<Version>.dmg` (+ `.sha256`). Das Skript baut, signiert mit Hardened Runtime
und Zeitstempel, lässt App und DMG notarisieren, heftet die Tickets an und prüft mit `spctl` wie Gatekeeper.
Bei abgelehnter Notarisierung zeigt es Apples Protokoll.

Danach Update-Feed eintragen: `./scripts/appcast.sh`, dann Website hochladen (siehe `docs/UPDATES.md`).

Nur signieren, ohne Notarisierung (Test): `./scripts/release.sh --no-notarize`. Eine andere Version als in project.yml: `./scripts/release.sh 1.0b2` (warnt bei Abweichung).

## Hinweise

- Die tägliche Arbeitsversion baut weiter `./scripts/build-app.sh` (Apple-Development-Zertifikat).
  Die Developer-ID-Version hat eine andere Signatur → macOS fragt Berechtigungen (Festplattenvollzugriff)
  für sie einmal neu ab.
- Entitlements: `Support/TwinPanes.entitlements` (Apple Events für Terminal/Finder; ohne sie blockiert die
  Hardened Runtime diese Steuerung).
- Bundle-ID: `de.clodius.twinfold` (bis 27.11. `com.example.FinderErsatz`; Einstellungen werden beim ersten Start per `DefaultsMigration` übernommen).
