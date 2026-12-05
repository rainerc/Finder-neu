# Verkauf über Paddle

Verkaufsstart Januar 2027, eigene Website twinpanes.com, Paddle als Merchant of Record.
Keine Schlüssel, Tokens oder Passwörter in diese Datei oder ins Repo.

## Konditionen
- 29 € einmalig, inklusive Steuer (`tax_mode: internal`); USA 29 USD
- Einführungspreis 19 € / 19 USD bis 28.02.2027 23:59 Uhr (Europe/Berlin)
- 30 Tage Test, 30 Tage Geld zurück, Lizenz pro Person für alle eigenen Macs, Updates 1.x frei
- Lizenzprüfung offline, die App sendet keine Daten

## Paddle Sandbox (angelegt 05.12.2026)
| Objekt | ID | Inhalt |
|---|---|---|
| Produkt | `pro_01m93ngvn5vjjypchetgkrgngm` | „TwinPanes“, Steuerkategorie `standard` |
| Preis | `pri_01m93nh1frda12fscx45mz6hc4` | 29,00 EUR inkl. Steuer, einmalig, Menge 1; Länderausnahme US: 29,00 USD |
| Rabatt EUR | `dsc_01m93nh74kcppmyz82fr4bf2mg` | 10 EUR fest, nur dieser Preis, läuft ab 2027-02-28T23:00:00Z (Code `VA46PQ83CE`, von Paddle vergeben) |
| Rabatt USD | `dsc_01m93nme21pd9dm71fyf4jfpkf` | 10 USD fest, sonst wie oben (Code `WV14AKWZH5`) |

Preisvorschau geprüft: DE 29,00 € bzw. 19,00 €; US 29,00 $ bzw. 19,00 $; AT/CH/GB zahlen in EUR.

**Feste Rabatte gelten nur in ihrer Währung** (Paddle: „Flat discounts must be in the same currency as the transaction“). Die Website muss deshalb erst die Währung per `Paddle.PricePreview` ermitteln und dann die passende Rabatt-ID an `Paddle.Checkout.open({ discountId })` geben.

**Ab 01.03.2027** sind die Rabatte abgelaufen: Rabatt-IDs vorher aus der Website entfernen, sonst lehnt der Checkout ab.

## API-Zugriff
- Schlüssel im Schlüsselbund: Dienst `paddle-sandbox-api` (Rechte: Products/Prices/Discounts Write, Transactions Read; läuft am 05.03.2027 ab)
- Aufruf: `python3 -I scripts/paddle-api.py METHODE PFAD [JSON-DATEI]`, z. B. `GET /products`
- Das Skript spricht nur die Sandbox an (`sandbox-api.paddle.com`)

## Website-Checkout (`~/Downloads/twinpanes-website/checkout.js`)
- Paddle.js wird erst beim Klick auf `a[data-buy]` geladen (Datenschutz: vorher keine fremden Server)
- Danach `PricePreview` (Land/Währung per IP), Preis im Abschnitt `#laden .price` wird in Landeswährung ersetzt, Checkout-Overlay mit passendem Rabatt (`discounts[currency]`), `locale` = Sprache der Seite
- Ab `discountUntil` (01.03.2027 00:00 Berlin) keine Rabatt-ID mehr
- Sandbox-Client-Token `test_e193c8ba10e2c71c7bd15a87040` (öffentlich, darf im HTML stehen)
- Sandbox: Default payment link `https://twinpanes.com/`, Domain freigegeben (05.12.2026)
- Sicherung der Seiten vor dem Umbau: `~/Downloads/twinpanes-website-sicherung/2026-12-05/`

## Website hochladen (seit 05.12.2026 mit wrangler)
- Worker `solitary-mountain-3734` (nur statische Dateien), Domains twinpanes.com/.de mit und ohne www
- Upload-Ordner `~/Downloads/twinpanes-website-upload/` mit `wrangler.toml` und `public/`; `cd ~/Downloads/twinpanes-website-upload && WRANGLER_SEND_METRICS=false ~/finder-neu/license-worker/node_modules/.bin/wrangler deploy`. **Ersetzt alle Dateien** durch `public/`
- `public/` = Live-Stand ohne Checkout; der Arbeitsordner `~/Downloads/twinpanes-website/` enthält schon `checkout.js` und den Kaufen-Knopf (Sandbox) und kommt erst zum Start hoch
- Rückweg: Cloudflare-Dashboard → Worker → Deployments → frühere Version

## Lizenz-Worker (`license-worker/`)
Cloudflare Worker `twinpanes-license`, Endpunkt `/api/paddle-webhook`. Details im Kopf von `src/index.js`.
- Läuft seit 05.12.2026 (Sandbox) unter `https://twinpanes-license.rainer-clodius.workers.dev/api/paddle-webhook`; KV `LICENSES` = `e902a5a76df947bb98ec030ca91de442`; Secret `LICENSE_PRIVATE_KEY` gesetzt
- Hochladen: `cd license-worker && WRANGLER_SEND_METRICS=false npx wrangler deploy` (macht Rainer selbst)
- `transaction.completed` mit einem Preis aus `PRICE_IDS` → Kunde per Paddle-API holen → Lizenz signieren → Mail über Brevo (`lizenz@twinpanes.com`, Antwort an `support@`), Sprache nach `customer.locale`
- `adjustment.created/updated` mit `action=refund`, `status=approved` → Hinweis-Mail an `NOTIFY_TO` mit der Lizenz-ID für die Sperrliste der App
- KV `LICENSES`: nur `txn:<id>` / `adj:<id>` gegen doppelte Mails, keine Personendaten
- Signaturprüfung: `Paddle-Signature` (HMAC-SHA256 über `ts:body`, max. 5 min alt)
- Test ohne Netz: `cd license-worker && npm test` (Paddle, Brevo, KV als Attrappen)

**Lizenzformat 1:** `-----BEGIN TWINPANES LICENSE-----`, dann `base64url(JSON) "." base64url(Ed25519-Signatur über die JSON-Bytes)` in 64er-Zeilen, `-----END TWINPANES LICENSE-----`. JSON: `v` Format (1), `id` Paddle-Transaktion = Lizenz-ID, `e` E-Mail, `n` Name (optional), `d` Kaufdatum JJJJ-MM-TT, `m` Hauptversion (1). In der App: Leerraum und Kopf/Fuß entfernen, an `.` trennen, `Curve25519.Signing.PublicKey.isValidSignature` (mit CryptoKit getestet).

**Link in der Mail:** `https://twinpanes.com/lizenz#<Schlüssel ohne Zeilen>` (deutsche Käufer, `LICENSE_LINK_DE`) bzw. `https://twinpanes.com/license#…` (alle anderen, `LICENSE_LINK`). Der Teil nach `#` wird nie an einen Server geschickt.
- Seiten `lizenz.html` / `license.html` (online seit 05.12.2026): lesen den Schlüssel aus `location.hash`, zeigen ihn als Block mit „Schlüssel kopieren“ (Clipboard-API, ersatzweise `execCommand('copy')`), dazu E-Mail, Name, Lizenz-ID, Kaufdatum (nur dekodiert, die Signatur prüft die App), Knopf „In TwinPanes eintragen“ = `twinpanes://license?key=<Schlüssel>`. Keine automatische Weiterleitung (Safari zeigt sonst einen Fehler, wenn die App fehlt). Ohne oder mit kaputtem Schlüssel: Anleitung von Hand und Support-Hinweis. `noindex`, `no-referrer`, keine fremden Server
- App: URL-Schema `twinpanes` registriert, `twinpanes://license?key=…` öffnet das Lizenzfenster und trägt den Schlüssel ein (05.12.2026, siehe unten)

**In der App (05.12.2026):** `Sources/FinderErsatz/Model/License.swift` (Prüfung, Testzeitraum, Erinnerung), `Views/LicenseWindow.swift` (Menü TwinPanes → Lizenz …). 30 Tage Test, danach läuft alles weiter, Lizenzfenster beim Start und höchstens einmal am Tag. Lizenzen ohne Namen werden angenommen. Gesperrte Lizenz-IDs (Rückerstattungen) in `LicenseBlocklist.revoked` eintragen, sie gelten ab der nächsten Version.
- `./scripts/build-app.sh` nimmt Sandbox- und Live-Schlüssel an; `./scripts/release.sh` baut mit `LIVE_LICENSE_ONLY` und nimmt **nur Live-Schlüssel** an. Solange `LicenseKeys.live` leer ist, lässt sich ein Release also nicht lizenzieren (Test läuft trotzdem).

**Schlüsselpaare (Ed25519):**
| Umgebung | Privat (Schlüsselbund-Dienst) | Öffentlich (Base64, 32 Byte roh) |
|---|---|---|
| Sandbox | `twinpanes-license-sandbox` | `fwWOyalADGvPmUJl8Q9HbHZu4EE75Nz3HKCrSZlYSwE=` |
| Live | noch nicht erzeugt | |

Beim Wechsel auf live: öffentlichen Live-Schlüssel in `LicenseKeys.live` (License.swift) eintragen. Privaten Schlüssel zusätzlich sicher aufbewahren (1Password). Ohne ihn passen neue Schlüssel nicht mehr zur App.

**Einrichten (Sandbox erledigt 05.12.2026):**
1. ~~wrangler login, KV anlegen~~ erledigt
2. ~~Secrets~~ gesetzt, ohne Anzeige per Pipe aus dem Schlüsselbund, z. B. `security find-generic-password -s twinpanes-license-sandbox -w | npx wrangler secret put LICENSE_PRIVATE_KEY`. Schlüsselbund → Secret: `twinpanes-license-sandbox` → `LICENSE_PRIVATE_KEY`, `paddle-sandbox-worker-api` → `PADDLE_API_KEY`, `paddle-sandbox-webhook-secret` → `PADDLE_WEBHOOK_SECRET`, `brevo-api-twinpanes` → `BREVO_API_KEY`. Webhook-Secret = „Secret key“ des Ziels (`pdl_ntfset_…`, 70 Zeichen), nicht die Ziel-ID `ntfset_…` (ergab 401 „Invalid signature“)
3. ~~Brevo~~ erledigt (siehe unten)
4. ~~Paddle Sandbox~~ erledigt: zweiter API-Schlüssel „license-worker“ (Read: Customers, Transactions, Adjustments; angelegt 05.12.2026, läuft am 05.03.2027 ab, Schlüsselbund `paddle-sandbox-worker-api`, Secret `PADDLE_API_KEY`). Läuft er ab, scheitert der Mailversand (Worker antwortet 500, Paddle wiederholt); Notification destination `license-worker` auf die Worker-URL mit `transaction.completed`, `adjustment.created`, `adjustment.updated` (Platform and simulation)
5. Datenschutzerklärung um Brevo und Cloudflare (Webhook) ergänzen

**Testkauf Sandbox (05.12.2026):** `txn_01m93pb33sdah4gkhsknx7755d`, 19,00 € mit Rabatt, Testkarte 4242…, Käufer support@twinpanes.com. Webhook → 200 „Sent“, Mail angekommen (iCloud-Junk), Schlüssel mit CryptoKit gegen den Sandbox-Schlüssel gültig, Link = Block. Paddle-Kunden haben ohne eigene Angabe keinen Namen (`n` fehlt dann), die App muss ohne Namen auskommen. Protokoll: `npx wrangler tail` zeigt je Webhook Ereignis, ID, Status.

**Rückerstattung Sandbox (05.12.2026):** `adj_01m93vga6dczrmrzz59bs58n9e`, 19,00 €. `adjustment.created` (pending_approval) → „Ignored“; nach gut 10 Minuten `adjustment.updated` (approved) → „Notified“, Hinweismail mit Lizenz-ID an support@ (iCloud-Junk). Paddle behält bei Erstattungen die Gebühren des Kaufs

## Brevo (Mailversand, seit 05.12.2026)
- Konto mit support@twinpanes.com, Free-Tarif (300 Mails/Tag), Firmenname „Rainer Clodius“, AVV mit der Registrierung akzeptiert
- Domain `twinpanes.com` authentifiziert. DNS bei Cloudflare: TXT `brevo-code:…` (@), CNAME `brevo1._domainkey` → `b1.twinpanes-com.dkim.brevo.com`, `brevo2._domainkey` → `b2.…` (beide „DNS only“), TXT `_dmarc` = `v=DMARC1; p=none; rua=mailto:rua@dmarc.brevo.com`. SPF unverändert (`include:icloud.com`), Brevo braucht keinen SPF-Eintrag
- Keine gebrandete Tracking-Subdomain; Tracking „anonym“ (ganz aus lässt sich im Free-Tarif nicht einstellen)
- **Geprüft 05.12.2026:** In HTML-Mails schreibt Brevo Links auf `…sendibt2.com/tr/cl/…` um (der Schlüssel im Link liefe über Brevo) und setzt ein Zählpixel. Deshalb verschickt der Worker **nur Text** (`textContent`). Links im Text bleiben unverändert, Brevo verpackt die Mail aber als HTML und setzt trotzdem ein Zählpixel ein; dazu `List-Unsubscribe` auf Brevo. Support-Anfrage zum Abschalten des Trackings gestellt am 05.12.2026, Ticket #5714898 (Antwort: offen). Lehnt Brevo ab: Pixel in der Datenschutzerklärung nennen oder Anbieter wechseln (z. B. Postmark)
- Zustellung: beide Testmails landeten im iCloud-Junk (X-Icl-Score 4,33) trotz SPF/DKIM/DMARC pass. Vor dem Start erneut prüfen, auch mit Gmail
- Aufbewahrung: Logs 1 Monat, Vorschauen nie (Lizenzschlüssel liegen nicht bei Brevo)
- Absender `TwinPanes <lizenz@twinpanes.com>`, Antwort an support@
- API-Schlüssel: Schlüsselbund-Dienst `brevo-api-twinpanes`, als Worker-Secret `BREVO_API_KEY`
