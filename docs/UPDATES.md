# Updates über Sparkle

Nur die direkte Version (twinpanes.com). Die App-Store-Version bekommt kein Sparkle (`#if !APPSTORE`,
Xcode-Ziel `TwinPanesAppStore` ohne Paket).

## Aufbau

- Sparkle 2.10.1 als Swift-Paket (`Package.swift`, feste Version; `project.yml` ebenso). Werkzeuge nach
  `swift package resolve` in `.build/artifacts/sparkle/Sparkle/bin` (`generate_keys`, `sign_update`, `generate_appcast`).
- `scripts/sparkle-lib.sh`: Feed-Adressen, Einbetten nach `Contents/Frameworks` (ohne XPC-Dienste, die
  braucht Sparkle nur mit Sandbox), Signieren von innen nach außen. Genutzt von `build-app.sh` und `release.sh`.
- `App/Updater.swift`: `AppUpdater` (startet `SPUStandardUpdaterController`), Menü TwinPanes →
  „Nach Updates suchen …“, Einstellungen → Updates. Startet nur mit `SUPublicEDKey` und `SUFeedURL` im
  Info.plist und nur aus einem .app-Bundle; sonst sind Menü und Einstellungen ausgeblendet.
- `SUEnableAutomaticChecks` ist absichtlich nicht gesetzt: Sparkle fragt beim zweiten Start, ob automatisch
  geprüft werden soll. `SUEnableSystemProfiling` ist aus. Übertragen werden IP-Adresse und der User-Agent
  `TwinPanes/<Version> Sparkle/<Version>`.
- Sparkle vergleicht `CFBundleVersion` (= Zahl der Commits, `build-app.sh`). Releases deshalb immer von
  `main` bauen, sonst kann eine neue Version eine kleinere Zahl haben.

## Feeds

| Version | Feed in der App | Eintrag landet in |
|---|---|---|
| Beta (`1.0b<n>`) | `https://twinpanes.com/appcast-beta.xml` | `appcast-beta.xml` |
| 1.0 und später | `https://twinpanes.com/appcast.xml` | `appcast.xml` und `appcast-beta.xml` |

Weil 1.0 auch im Beta-Feed steht, bekommen Tester sie als Update und lesen danach den normalen Feed.
Nach Ablauf der Beta (31.03.2027) bietet der Hinweis „Nach Update suchen“ an.

Später für 2.0 (kostenpflichtiges Upgrade): `generate_appcast --major-version 2.0`, damit 1.x-Nutzer
nicht ungefragt auf 2.0 wechseln.

## Schlüssel (einmalig)

```
.build/artifacts/sparkle/Sparkle/bin/generate_keys
```

legt das EdDSA-Schlüsselpaar im Anmelde-Schlüsselbund an (Eintrag „https://sparkle-project.org“, Konto
`ed25519`) und zeigt den öffentlichen Schlüssel. Der kommt als `SUPublicEDKey` in `Support/Info.plist`.
Der private Schlüssel bleibt im Schlüsselbund: nie ins Repo, in den Website-Ordner oder in einen Chat.

Sicherung: `generate_keys -x ~/sparkle-privat.key`, Datei in 1Password ablegen und löschen.
Ohne den privaten Schlüssel nimmt keine installierte TwinPanes mehr ein Update an.
Wiederherstellen auf einem anderen Mac: `generate_keys -f datei`.

## Neue Version veröffentlichen

```
./scripts/release.sh            # signierte, notarisierte DMG
./scripts/appcast.sh            # signiert die DMG für Sparkle, schreibt den Feed, kopiert die DMG
git diff website/public/*.xml   # prüfen
./scripts/website.sh --hochladen
```

- Versionshinweise: `docs/release-notes/<Version>.md` (optional, wird in den Feed eingebettet).
- `appcast.sh` arbeitet in `build/updates/beta|release` (nicht im Git), behält die letzten 3 Versionen im
  Feed und kopiert die DMGs nach `website/public/downloads/` (in Git ausgeschlossen, wird aber hochgeladen).
- Cloudflare Workers liefern Dateien bis 25 MiB aus; `appcast.sh` bricht bei größeren DMGs ab.
- Der Upload ersetzt alle Dateien der Website. Die DMGs, auf die der Feed zeigt, müssen deshalb beim
  Hochladen in `website/public/downloads/` liegen.
