# Checkliste: Wechsel auf Paddle live (Verkaufsstart Januar 2027)

Stand 05.12.2026. Details zu allen Teilen in `docs/VERKAUF.md`.
Regeln: Jede Änderung im Paddle-Live-Konto erst nach Rainers ausdrücklicher Freigabe. Keine Schlüssel, Tokens oder Passwörter in Git, Chat oder Website-Ordner, sondern nur in den Schlüsselbund und in Cloudflare-Secrets. Deployments macht Rainer selbst.

Reihenfolge: A bis C lassen sich vorab erledigen, ohne dass Kunden etwas sehen. D bis F sind der Starttag.

## A. Vorab klären (Dezember)

- [ ] **Paddle-Konto freischalten lassen:** Verifizierung (Identität, Bankverbindung für Auszahlungen) und Prüfung der Domain twinpanes.com. Paddle verlangt dafür auf der Website Preis, Produktbeschreibung, AGB, Rückerstattung, Datenschutz und Impressum. Alles ist vorhanden: `agb.html`, `rueckerstattung.html`, `datenschutz.html`, `impressum.html` und die englischen Seiten.
- [ ] **Datenschutzerklärung fertigstellen:** CDCK-Anschrift und DPF-Status klären, Speicherdauer der Versandprotokolle bei Scaleway erfragen und den AV-Vertrag in der Scaleway-Konsole prüfen (HTML-Kommentare in `datenschutz.html`/`privacy.html`)
- [ ] **Zustellung der Mails:** seit 05.12.2026 Scaleway (Gmail Posteingang, mail-tester 9,6/10). iCloud sortiert Mails an support@twinpanes.com weiter in den Junk (gleicher Score wie bei Brevo). Auch an rainer.clodius@icloud.com Junk (06.12.2026), liegt an der neuen Domain. Vor dem Start erneut prüfen; Hinweise auf den Spam-Ordner eingebaut (06.12.2026): Kaufbereich und Meldung nach dem Kauf (`checkout.js`, Ereignis `checkout.completed`, nur im Arbeitsordner, geht am Starttag mit dem Kaufen-Knopf live), Lizenzseite, Lizenzfenster der App, Hilfe
- [x] **Brevo abgebaut** (06.12.2026): Worker-Secret, Schlüsselbund-Eintrag, DNS-Einträge, `rua` in `_dmarc` und Konto gelöscht
- [ ] **Scaleway-Preise ab 01.01.2027** prüfen (Änderung angekündigt)
- [ ] **Marke:** Recherche in DPMAregister/TMview (Klassen 9 und 42), dann Anmeldung DPMA
- [ ] **Download zum Testen:** Auf der Website gibt es noch keinen Link zum Herunterladen. Festlegen, wo die DMG liegt (z. B. `twinpanes.com/download/TwinPanes-1.0.dmg` als statische Datei im Upload-Ordner; Cloudflare-Assets erlauben bis 25 MiB pro Datei) und einen Knopf „Kostenlos testen“ neben „Kaufen“ setzen

## B. Live-Schlüsselpaar für Lizenzen (vorab, lokal)

- [ ] Paar erzeugen, privaten Schlüssel direkt in den Schlüsselbund (wird nicht angezeigt; PKCS#8 DER als Base64, dasselbe Format wie beim Sandbox-Schlüssel). Braucht das Homebrew-`openssl` (`/opt/homebrew/bin/openssl`, am 05.12.2026 mit Wegwerf-Schlüssel geprüft):

  ```bash
  security add-generic-password -s twinpanes-license-live -a twinpanes -w "$(openssl genpkey -algorithm ed25519 -outform DER | base64)"
  ```

- [ ] Öffentlichen Schlüssel ausgeben (32 Byte roh, Base64):

  ```bash
  security find-generic-password -s twinpanes-license-live -w | base64 -d | openssl pkey -inform DER -pubout -outform DER | tail -c 32 | base64
  ```

- [ ] Ihn in `docs/VERKAUF.md` (Tabelle Schlüsselpaare) und in `LicenseKeys.live` in `Sources/FinderErsatz/Model/License.swift` eintragen
- [ ] Privaten Schlüssel zusätzlich in 1Password sichern. Ohne ihn lassen sich keine passenden Schlüssel mehr erzeugen, und alle verkauften Lizenzen hängen an diesem Paar
- [ ] Probe: mit dem privaten Schlüssel eine Testlizenz signieren (kleines Skript, liest den Schlüssel aus dem Schlüsselbund) und in einem Release-Build (`LIVE_LICENSE_ONLY`) eintragen

## C. Lizenz-Worker live (vorab)

- [ ] In `license-worker/wrangler.toml` eine Umgebung `[env.live]` anlegen: Name `twinpanes-license-live`, `PADDLE_ENV = "live"`, `PRICE_IDS` = Live-Preis (aus D), eigener KV-Namespace (`wrangler kv namespace create LICENSES --env live`), kein Cron, `SCW_PROJECT_ID`/`SCW_REGION` wie in der Sandbox, Route `twinpanes.com/api/paddle-webhook`. Der Sandbox-Worker bleibt für Tests bestehen
- [ ] Secrets für `--env live` setzen, per Pipe aus dem Schlüsselbund, **mit `| tr -d '\n'` vor `npx wrangler secret put`** (sonst lehnt Scaleway den Schlüssel ab):
  - `twinpanes-license-live` → `LICENSE_PRIVATE_KEY`
  - `paddle-live-worker-api` → `PADDLE_API_KEY` (neuer Live-Schlüssel, nur Lesen: Customers, Transactions, Adjustments; **lange Laufzeit wählen** und das Ablaufdatum im Kalender eintragen)
  - `paddle-live-webhook-secret` → `PADDLE_WEBHOOK_SECRET` (der „Secret key“ `pdl_ntfset_…` des Live-Ziels, nicht die Ziel-ID)
  - `scaleway-tem-twinpanes` → `SCW_SECRET_KEY` (derselbe wie in der Sandbox)
- [ ] `npm test`, dann `wrangler deploy --env live` (Rainer)

## D. Paddle live einrichten (nach Freigabe)

- [ ] **Live-Katalog anlegen** wie in der Sandbox: Produkt „TwinPanes“ (Steuerkategorie standard), Preis 29 EUR inkl. Steuer mit Länderausnahme US 29 USD, Rabatte 10 EUR und 10 USD fest, nur für diesen Preis, Ablauf 2027-02-28T23:00:00Z. `scripts/paddle-api.py` spricht nur die Sandbox an; für live erweitern (eigener Schlüsselbund-Dienst `paddle-live-api`) oder im Dashboard anlegen. Neue IDs in `docs/VERKAUF.md` notieren
- [ ] **Preisvorschau prüfen:** DE 29/19 €, US 29/19 $, AT/CH/GB in EUR
- [ ] **Benachrichtigung** `license-worker-live` auf `https://twinpanes.com/api/paddle-webhook`, Ereignisse `transaction.completed`, `adjustment.created`, `adjustment.updated`
- [ ] **Checkout-Einstellungen:** Default payment link `https://twinpanes.com/`, Domain twinpanes.com freigegeben
- [ ] **Client-Token** `live_…` anlegen (öffentlich, darf ins HTML)

## E. Starttag: App und Website

- [ ] App auf Version 1.0 setzen, `./scripts/release.sh 1.0` (universal, notarisiert, nur Live-Lizenzen). Prüfen: Lizenzfenster nimmt die Probelizenz aus B an, lehnt den Sandbox-Schlüssel ab
- [ ] `checkout.js` im Arbeitsordner auf live umstellen: `token` → `live_…`, `priceId` und `discounts` → Live-IDs. `Environment.set('sandbox')` greift dann nicht mehr, weil der Token nicht mit `test_` beginnt
- [ ] In `website/public/` Kaufen-Knopf einsetzen (TODO-Kommentare in `index.html` und `de/index.html`, auch den Satz zur Lizenzmail wieder einblenden), DMG ergänzen; Live-Stand ist per Git gesichert
- [ ] Texte prüfen: „erscheint im Januar 2027“ → „ist erschienen“, Version und Download-Größe
- [ ] Website hochladen (Rainer, `./scripts/website.sh --hochladen`; vorher Live-Token in `~/.config/twinpanes/paddle-client-token`)

## F. Starttag: Probe mit echtem Geld

- [ ] Selbst kaufen (19 € mit Rabatt): Mail kommt an, Link öffnet die Lizenzseite, „In TwinPanes eintragen“ trägt den Schlüssel in der Release-App ein. `wrangler tail --env live` zeigt `transaction.completed … 200 Sent`
- [ ] Mit Kunden-Land USA prüfen, dass 19 $ angezeigt werden (z. B. über die Preisvorschau)
- [ ] Den eigenen Kauf erstatten: Hinweismail mit Lizenz-ID kommt an. Paddle behält die Gebühren
- [ ] Sandbox-Worker: Benachrichtigung in der Sandbox auf „inaktiv“ setzen oder bewusst für Tests behalten

## G. Nach dem Start

- [ ] **Vor dem 01.03.2027:** Rabatt-IDs aus `checkout.js` entfernen und Preistexte auf 29 € ändern (abgelaufene Rabatte lehnt der Checkout ab; `discountUntil` fängt das zwar ab, die Texte aber nicht)
- [ ] **Rückerstattungen:** Lizenz-ID aus der Hinweismail in `LicenseBlocklist.revoked` eintragen; gilt ab der nächsten Version
- [ ] **Ablaufdaten:** Paddle-API-Schlüssel (live und Sandbox, Sandbox am 05.03.2027). Scaleway-Schlüssel läuft am **05.12.2027** ab (höchstens 1 Jahr möglich): vorher neuen Schlüssel für `twinpanes-license` anlegen, in den Schlüsselbund und als Secret setzen. Ohne gültigen Schlüssel scheitert der Mailversand (Worker 500, Paddle wiederholt)
- [x] **Blog und Forum** in Kopf- und Fußzeile verlinkt, Startbeitrag veröffentlicht (06.12.2026)
- [ ] **Später, Version 2.0:** Laut Website ist das Upgrade gratis für Käufe in den drei Monaten davor. Dafür muss die App das Kaufdatum `d` auswerten, nicht nur die Hauptversion `m` (`License.currentMajor`)
