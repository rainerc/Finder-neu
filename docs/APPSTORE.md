# TwinPanes im Mac App Store

TwinPanes gibt es aus einem Quellcode in zwei Ausgaben:

| | Direkte Version | App-Store-Version |
| --- | --- | --- |
| Xcode-Ziel | `FinderErsatz` | `TwinPanesAppStore` |
| Bau | `./scripts/build-app.sh` (täglich), `./scripts/release.sh` (DMG) | `./scripts/build-appstore.sh test\|archive\|upload` |
| Bundle-ID | `de.clodius.twinfold` | `de.clodius.twinfold.store` |
| Sandbox | nein | ja (`Support/TwinPanes-AppStore.entitlements`) |
| Info.plist | `Support/Info.plist` | `Support/Info-AppStore.plist` (bei Änderungen mitziehen) |
| Kompilierschalter | – | `APPSTORE` → `Distribution.isAppStore` |

## Was die Store-Version anders macht

- **Freigaben statt Vollzugriff:** Beim ersten Start bittet ein Begrüßungsfenster, „Macintosh HD“ freizugeben
  (`VolumeAccess`, Security-Scoped Bookmarks in UserDefaults `volumeAccess.bookmarks`). Weitere Laufwerke:
  „Zugriff erlauben …“ im Fenster bei fehlender Berechtigung oder Einstellungen → Zugriff.
- **Ausgeblendet:** Befehlszeile, Knöpfe mit Shell-Befehlen, „Im Terminal ausführen“, Finder-Informationsfenster,
  Eigentümer/Tags mit Administrator-Passwort. Hilfe-Thema „Zugriff und App-Store-Version“ erklärt das.
- **Echter Benutzerordner:** In der Sandbox zeigen `homeDirectoryForCurrentUser`/`~` in den Container. Der Code
  nutzt deshalb überall `UserHome` (`getpwuid`) – das gilt auch für die direkte Version und ändert dort nichts.
- **Eigene Daten** (Einstellungen, Vorlagen, Protokoll) liegen im Container
  `~/Library/Containers/de.clodius.twinfold.store/`. Nichts wird aus der direkten Version übernommen.

## Noch auf dem Mac zu testen (Sandbox-Testbau)

```
cd ~/finder-neu && git pull && echo <TEAMID> > .team-id && ./scripts/build-appstore.sh test
```

Dann der Reihe nach prüfen und Ergebnis melden:

1. Begrüßungsfenster → „Festplatte freigeben …“ → Macintosh HD → Ordner überall lesbar? Nach Neustart noch?
2. USB-Stick / Netzlaufwerk: erscheint „Zugriff erlauben …“, klappt die Freigabe?
3. Server in „Netzwerk“ (Bonjour) und ⌘K einhängen (NetFS)
4. SFTP mit SSH-Schlüssel und mit Passwort, FTP
5. Suche und intelligente Ordner (mdfind)
6. Git-Status in einem Repo
7. Packen/Entpacken (ditto, zip, tar), Archivinhalt auflisten
8. Papierkorb: Löschen, Papierkorb anzeigen, Zurücklegen, Entleeren (mit und ohne Festplattenvollzugriff)
9. Schwebende Ablage: Schütteln beim Ziehen aus dem Finder
10. Hookmark (AppleScript) – Skript muss dafür auf die Store-App zeigen

### Ergebnisse (20.12.2026, macOS 27.3, Xcode 27.3)

Der Testbau läuft, die Sandbox-Berechtigungen stimmen. „Probe“ heißt: gemessen mit einer kleinen Sandbox-App mit
denselben Berechtigungen, Zugriff nur auf einen Testordner, also noch nicht in TwinPanes selbst.

| Punkt | Stand |
| --- | --- |
| 1 Festplatte freigeben, Neustart | geht (Macintosh HD, Ordner lesbar, Freigabe übersteht Neustart; Git-Status geht) |
| 2 USB-Stick, Netzlaufwerk | geht („Zugriff erlauben …“ erscheint, Freigabe klappt) |
| 3 NetFS/Bonjour | geht (Server unter „Netzwerk“ und ⌘K einhängen) |
| 4 SFTP/FTP | FTP/FTPS geht in TwinPanes grundsätzlich (Rainer, Teil A: FileZilla-Übernahme, Verbindung, Übertragung); Bedienung noch mangelhaft, rainerc/twinpanes-issues#34, Issue angelegt. Probe: SFTP mit Schlüssel geht, SFTP mit Passwort umgebaut (siehe unten). SFTP mit Passwort (localhost): Anmeldung geht, Liste blieb leer – Linkanzahl „?“ vom Mac-Server, Leser korrigiert (betraf auch die direkte Version), danach Liste da. SFTP mit Schlüssel in TwinPanes geht (localhost, ohne Passwort: Liste, Herunter- und Hochladen; 20.12.2026) |
| 5 Suche | geht in TwinPanes (im Ordner, Dieser Mac, Zuletzt benutzt, Tags, Inhalt). Probe: `mdfind -onlyin` liefert ohne Freigabe des Ordners nichts |
| 6 Git-Status | geht (Markierungen M/U/I in `~/finder-neu`, mit Entwicklerwerkzeugen) |
| 7 Archive | geht in TwinPanes (Packen mit ⌃F5 auch mit Passwort, Entpacken mit Passwort, Doppelklick). Dabei behoben (betraf beide Versionen): Komprimieren/Entpacken landeten bei aufgeklappten Unterordnern im Fensterordner; ZIPs mit Passwort ließen sich nicht entpacken (jetzt Abfrage + `unzip`); Doppelklick entpackt jetzt wie im Finder neben das Archiv, Durchsehen über das Kontextmenü |
| 8 Papierkorb | In den Papierkorb legen geht. `~/.Trash` bleibt trotz Freigabe „/“ gesperrt (Festplattenvollzugriff nötig; macOS 27 rät bei Store-Apps davon ab), und den Finder kann die Sandbox nicht auf den Papierkorb lenken (`NSWorkspace.open`: „keine Berechtigung“, `selectFile`: nichts). Store-Version hat deshalb keinen Papierkorb-Eintrag (Seitenleiste, Gehe zu) und kein Zurücklegen/Entleeren (Rainers Wahl: Papierkorb im Dock reicht). Geschützte Objekte (z. B. App-Store-Apps, gehören root): `NSWorkspace.recycle` fragt in der Sandbox nicht nach dem Passwort (getestet 21.12.2026) → Dialog mit „Im Finder zeigen“; die direkte Version löscht sie über den Finder. Apps, die dem Benutzer selbst gehören (`FileService.needsAppManagement`): eigener Dialog mit „App-Verwaltung öffnen“ (Datenschutz & Sicherheit), danach löscht TwinPanes selbst. Test 21.12.2026 (Testbau, im Finder dupliziertes EasyFind): ging ohne Dialog in den Papierkorb, `tccd` protokollierte keine Prüfung der App-Verwaltung. Der Dialog ist also nur ein Auffangnetz, falls macOS doch ablehnt, und wurde noch nie ausgelöst |
| 9 Schwebende Ablage | geht (Schütteln einer Datei aus dem Finder öffnet die Ablage, Datei landet in der Sammelablage). Läuft die direkte Version gleichzeitig mit eingeschalteter Ablage, reagieren beide; die Listen sind getrennt |
| 10 Hookmark | geht: `selected paths` per AppleScript von außen liefert den Pfad (Terminal mit Automation-Erlaubnis). Hookmark-Skript braucht den Pfad der installierten Store-App |
| Neustart nach Sprachwechsel | geht in TwinPanes: „Jetzt neu starten“ startet die App selbst neu, danach alles englisch, Fenster und Ordner wie vorher; zurück auf „Wie das System“ ebenso (Probe vorher: `/bin/sh` + `open` geht in der Sandbox) |
| Problembericht | geht in TwinPanes: „Per Mail senden“ öffnet einen Mail-Entwurf mit ZIP-Anhang (nicht abgeschickt) |
| Terminal hier öffnen | geht (Terminal öffnet im gewählten Ordner) |

**Umgebaut:**

- **SFTP mit Passwort** (`RemoteFiles.sftp`): `sftp -b` schaltet Passwortabfragen ab, jetzt steht `BatchMode=no` davor.
  Der Fehler betraf auch die direkte Version. Zusätzlich darf die Sandbox kein selbst geschriebenes Skript starten,
  deshalb liegt `Support/AppStore/sftp-askpass.sh` im Bundle der Store-Version.
- **Bekannte SFTP-Server:** `ssh` nimmt auch in der Sandbox den echten Benutzerordner (nicht `HOME`). Ohne Zugriff
  auf `~/.ssh` merkt sich die Store-Version die Serverschlüssel im Container (`Application Support/TwinPanes/known_hosts`).
- **Git:** `/usr/bin/git` bricht in der Sandbox ab („xcrun: cannot be used within an App Sandbox“). Die Store-Version nimmt
  das `git` aus den Command Line Tools bzw. Xcode, danach Homebrew.
- **Quarantäne:** Ohne `com.apple.security.files.user-selected.executable` bekam jede kopierte, entpackte oder geladene
  Datei ein Quarantäne-Kennzeichen. Mit der Berechtigung nicht mehr (Probe).
- **Testbau ohne `-allowProvisioningUpdates`**, damit Xcode im Entwicklerkonto nichts anlegt.

**Layout (erledigt):** Gegen das aktuelle SDK legte `NSSplitViewController` unter Liquid Glass eigene Titelleisten-Hintergründe
über Knopfleiste und Ordnernamen. Die Split-View reicht jetzt bis an den oberen Fensterrand (`LiquidGlass.isActive`,
nur bei Bau gegen SDK 26+ auf macOS 26+; direkte Version unverändert).

**Zusätzlich ausgeblendet:** Hilfe-Thema „Lizenz“; Befehlszeile, Lizenz und „Nach Updates suchen“ in den Einstellungen
für Tastenkürzel und in der Kürzel-Übersicht (`ShortcutAction.available`).

**Für die Prüfung durch Apple (erledigt 20.12.2026, rainerc/twinpanes-issues#35):** Die Website wirbt mit Kauf und
Download der direkten Version. Deshalb gibt es in der Store-Version kein Hilfe → Website/Blog (`ShortcutAction.isAvailable`,
das Forum bleibt) und kein Thema „Versionsverlauf“ (beschreibt die Betas der direkten Version; wieder aufnehmen, sobald es
eine zweite Store-Fassung gibt). `Distribution.unavailableMessage` sagt nur noch „in der App-Store-Version nicht verfügbar“.
Hilfetexte nennen die direkte Version nur in Abschnitten `@nur direkt` … `@ende` (`HelpCenter.editionFiltered`,
Gegenstück `@nur store`).

Was nicht geht, wird entweder umgebaut (z. B. Suche über `NSMetadataQuery`) oder in der Store-Version ausgeblendet.

## Einreichen (einmalig einrichten)

**Stand 20.12.2026 (rainerc/twinpanes-issues#35):** Schritte 1, 2 und 5 erledigt. App-ID `de.clodius.twinfold.store`
(Beschreibung „TwinPanes App Store“, keine Capabilities) und App-Eintrag „TwinPanes“ (macOS, Deutsch, SKU `twinpanes`,
Vollzugriff; der Name war frei) angelegt, App-Store-Connect-ID 6849980954. Erster Upload: Version 1.0, Build 315 –
Xcode hat dabei die Distributions-Zertifikate angelegt. TestFlight: interne Gruppe „Intern“ (Rainer, automatische Verteilung neuer Builds) angelegt. Build 315 über TestFlight
installiert und angesehen: Freigaben aus dem Testbau gelten weiter (Ordner sofort lesbar), Layout, Über-Fenster 1.0 (315),
kein „(Beta)“, Ordner/Kopieren/Suche/FTP gehen. **Offen:** TestFlight installiert als „TwinPanes 2.app“, weil die
direkte Version schon „TwinPanes.app“ heißt – wer beide hat, bekommt zwei ähnliche Namen (Hookmark-Skript, Dock). TestFlight-Testinformationen (de) eingetragen: Beta-Beschreibung, Feedback support@twinpanes.com, Datenschutz-URL
https://twinpanes.com/datenschutz.html (Abschnitt 6 beschreibt die App), keine Marketing-URL (Website wirbt mit dem
Kauf der direkten Version), Prüfkontakt Rainer, keine Anmeldung, Prüfanmerkungen (englisch) zur Sandbox-Freigabe.
Build 318 enthält die Prüfpunkte. Externe Gruppe „Beta“ (noch ohne Tester) angelegt, Build 318 am 20.12.2026 zur
Beta-App-Prüfung eingereicht („Warten auf Prüfung“, Testhinweis: Freigabe der Startfestplatte, Laufwerke/Netzwerk,
große Ordner, FTP/SFTP). Build 343 am 21.12.2026 hochgeladen (Korrekturen aus den Store-Aufnahmen, kein zweites
Fenster beim Öffnen einer Datei); nur intern, nicht zur Beta-Prüfung eingereicht. Build 358 am 21.12.2026 hochgeladen (Versionsverlauf in der Hilfe). Build 361 am 21.12.2026 hochgeladen (Testzeitraum und Kauf per StoreKit, rainerc/twinpanes-issues#37), verarbeitet, in der Gruppe „Intern“. Build 318 hat Apples Beta-App-Prüfung bestanden („Genehmigt“, Gruppe „Beta“). Store-Eintrag, Händlerstatus und Preis: siehe unten bzw. `docs/store/README.md`.

**Store-Eintrag (Entwurf 21.12.2026):** Texte de/en, Prüfhinweise und Screenshot-Plan in `docs/store/` (README dort zuerst
lesen). Support-Seiten `website/public/support.html` und `de/support.html`, bewusst ohne Links auf Startseite und Kauf –
am 21.12.2026 hochgeladen und live geprüft (Version 421ed0b6). Am 21.12.2026 samt Screenshots, Preis und Geschäftsangaben in App Store Connect eingetragen, Stand in `docs/store/README.md`.

1. developer.apple.com → Certificates, IDs & Profiles → Identifiers: App-ID `de.clodius.twinfold.store` anlegen.
   (Zertifikate „Apple Distribution“ und „Mac Installer Distribution“ legt Xcode bei `-allowProvisioningUpdates`
   selbst an, wenn der Account in Xcode angemeldet ist.)
2. App Store Connect → Apps → „+“ → Neue App: macOS, Name, Sprache Deutsch, Bundle-ID wählen, SKU z. B. `twinpanes`.
   **Name:** „Twin Folders“ (Dmitry Kozhinov, Ordner-Synchronisierung) ist im Store schon vergeben – die
   App deshalb in **TwinPanes** umbenannt (30.11.; im Web keine App dieses Namens gefunden, Nachbarn: Twin Commander,
   DoublePane, 2UP). App Store Connect sagt beim Anlegen verbindlich, ob der Name frei ist; Markenregister (DPMA/EUIPO) prüfen.
3. Datenschutz: „Keine Daten erfasst“. Datenschutzerklärung und Support als URL (Website nötig).
4. Exportkontrolle: `ITSAppUsesNonExemptEncryption = false` steht im Info.plist (nur Prüfsummen/System-SSH).
5. Bauen und hochladen: `./scripts/build-appstore.sh upload` (Build-Nummer = Anzahl der Commits).
6. TestFlight (Mac) zum Ausprobieren, dann Screenshots (16:10, z. B. 2880×1800), Beschreibung de/en, Preis,
   „Zur Prüfung einreichen“. Im Feld „Hinweise für die Prüfung“ erklären: Dateimanager, bittet beim Start um
   Freigabe der Startfestplatte über den Öffnen-Dialog; keine Daten verlassen den Mac.

## Regeln für neuen Code

- Hilfetexte, die nur für eine Ausgabe stimmen (Website, Kauf, Lizenz, Sparkle-Updates, direkte Version), in
  `@nur direkt` … `@ende` bzw. `@nur store` … `@ende` setzen – die Store-Version darf nicht auf andere Kaufwege verweisen.
- Funktionen, die Apple Events an andere Apps schicken, Shell-Befehle des Nutzers ausführen oder Administrator-
  Rechte brauchen, in der Store-Version per `Distribution.isAppStore` ausblenden.
- Pfade im Benutzerordner nie über `homeDirectoryForCurrentUser`, `NSHomeDirectory()`, `urls(for:…)` oder
  `expandingTildeInPath` bilden, sondern über `UserHome` (sonst landet die Store-Version im Container).
- Werkzeuge, die die App startet, müssen mitgeliefert sein oder zum System gehören; zur Laufzeit geschriebene Skripte
  starten in der Sandbox nicht. `/usr/bin/git` und andere xcrun-Platzhalter gehen dort ebenfalls nicht.
- Neue Befehle, die es im Store nicht gibt, in `ShortcutAction.isAvailable` eintragen.
- Versionsverlauf (`24-versionsverlauf.md`): Beta-Einträge und Hinweise auf „Nach Updates suchen“ nur in `@nur direkt`;
  Einträge ab 1.0 gelten für beide Ausgaben.
- Neue „Required Reason“-APIs (z. B. freier Speicher, Startzeit) in `Support/PrivacyInfo.xcprivacy` eintragen.
- Updates nur über den Store: eine künftige eigene Update-Prüfung (Sparkle o. ä.) in der Store-Version abschalten.

## Testzeitraum und Kauf (StoreKit, rainerc/twinpanes-issues#37)

Die Store-Version ist kostenlos zu laden und wird per In-App-Kauf freigeschaltet (Rainers Wahl, 21.12.2026):

- `de.clodius.twinfold.store.unlock` – Nicht verbrauchbar, 29 €, schaltet dauerhaft frei
- `de.clodius.twinfold.store.trial` – Nicht verbrauchbar, kostenlos, startet den Test (30 Tage ab Kaufdatum der Transaktion)

Code: `Model/StorePurchase.swift` (StoreKit 2, Zustand, Erinnerung in den letzten 5 Tagen),
`Views/StorePurchaseView.swift` (Kauffenster; ohne Test/Kauf ersetzt es in `ContentView` die Dateifenster,
Menübefehle und Tastenkürzel sind dann gesperrt außer Hilfe/Feedback/Forum, `ShortcutAction.worksWhileLocked`).
Nach Ablauf startet die App nur mit dem Kauffenster; die direkte Version läuft nach dem Test weiter.
Die Demo-App für die Store-Bilder (`.demo`) ist ausgenommen.

Testen:
- Debug-Bau mit `-storeSimulate notStarted|trial|ending|expired|purchased` zeigt den Zustand ohne App Store
- Aus Xcode (Schema TwinPanesAppStore) gilt `Support/AppStore/TwinPanes.storekit`: Kauf und Test lokal
- TestFlight kauft in der Sandbox (kostenlos); dafür müssen die Käufe in App Store Connect angelegt sein
- Testbauten per xcodebuild mit `DEVELOPMENT_TEAM=$(cat .team-id)` bauen, sonst hängt die App beim Sandbox-Start
