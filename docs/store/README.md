# Store-Eintrag für App Store Connect

Texte zum Einfügen, je Feld eine Datei. **Am 21.12.2026 in App Store Connect als Entwurf
eingetragen** (de und en, mit Bildern, Kategorien, Prüfhinweisen und Build 343), nicht zur Prüfung eingereicht. Datenschutz („Keine Daten erfasst“,
veröffentlicht), Inhaltsrechte (keine Inhalte Dritter) und Altersfreigabe (4+) sind angegeben. Veröffentlichung: manuell
(nach Apples Freigabe selbst auslösen, geplant 01.03.2027). Prüfkontakt eingetragen. Vertrag für bezahlte Apps, Bank und Steuerformulare
(W-8BEN, Abkommen Art. 12(1), 0 %) am 21.12.2026 abgegeben, Vertrag, Bank und Steuer aktiv, Preis und Länder gesetzt (siehe unten). Nach Textänderungen dort nachziehen.
Merke: Eine neue Sprache erst sichern, dann Bilder hochladen, vorher gehen sie verloren.

| Feld in App Store Connect | Dateien | Grenze |
| --- | --- | --- |
| Untertitel | `de/untertitel.txt`, `en/untertitel.txt` | 30 Zeichen |
| Werbetext (ohne Prüfung änderbar) | `*/werbetext.txt` | 170 Zeichen |
| Beschreibung (nur reiner Text) | `*/beschreibung.txt` | 4000 Zeichen |
| Keywords (Kommas ohne Leerzeichen) | `*/keywords.txt` | 100 Byte (Umlaute zählen doppelt) |

Längen prüfen: `python3 -I docs/store/pruefen.py`

## Übrige Felder

| Feld | Vorschlag |
| --- | --- |
| Name | TwinPanes |
| Primärsprache | Deutsch, dazu Englisch (USA) |
| Kategorie | Produktivität (steht so in `project.yml`), zweite: Dienstprogramme |
| Support-URL de / en | https://twinpanes.com/de/support · https://twinpanes.com/support |
| Datenschutz-URL de / en | https://twinpanes.com/datenschutz · https://twinpanes.com/privacy |
| Marketing-URL | leer (die Website wirbt mit dem Kauf der direkten Version) |
| Datenschutzangaben | „Keine Daten erfasst“ |
| Copyright | 2027 Rainer Clodius |
| Altersfreigabe | alle Fragen „Nein/Keine“ |
| Anmeldung für die Prüfung | nicht nötig |

## Hinweise für die Prüfung (englisch einfügen)

`pruefhinweise.txt` – erklärt die Freigabe der Startfestplatte.

## Regeln für die Texte

- Nur Funktionen nennen, die es in der **Store-Version** gibt: keine Befehlszeile, keine Shell-Knöpfe, kein Papierkorb
  zum Durchsehen, kein Zurücklegen (`docs/APPSTORE.md`).
- Kein Preis, kein Verweis auf Website, Beta oder direkte Version, keine fremden Produktnamen in den Keywords.
- Screenshots: `screenshots.md`.

## Muss Rainer selbst erledigen

- Erledigt am 21.12.2026: Vertrag für bezahlte Apps, Bank und Steuer aktiv; Händlerstatus (DSA) eingereicht,
  in Prüfung (Anschrift, Telefon und support@twinpanes.com werden in der EU angezeigt)
- Preis (21.12.2026, Rainers Wahl, rainerc/twinpanes-issues#37): App kostenlos, freigeschaltet per In-App-Kauf
  „Freischalten“ (`de.clodius.twinfold.store.unlock`, Apple-ID 6850408856) für 29,00 € mit Basisland Deutschland,
  übrige Länder von Apple umgerechnet (z. B. USA 25 $); Test per kostenlosem In-App-Kauf „Test 30 Tage“
  (`de.clodius.twinfold.store.trial`, Apple-ID 6850408841). Beide nicht verbrauchbar, de + en, 174 Länder wie die App
  (ohne Festlandchina, ICP-Registrierung), Familienfreigabe aus. Beide als Entwurf mit Prüf-Bildschirmfoto des Kauffensters
  (22.12.2026, `build/store-bilder/kauf-pruefung.png`, 1280 × 800); in TestFlight (Build 361) Test gestartet und
  „Freischalten“ gekauft (Status „Freigeschaltet“), von Rainer bestätigt. Der Knopf zeigt in TestFlight den Preis
  des Testkontos ($25.00), Apples Kaufbestätigung 29,00 €. Sie müssen zusammen mit einer App-Version („Zur Prüfung hinzufügen“) eingereicht werden
- DAC7 abgeschlossen (21.12.2026, keine „personal services“)
- Small Business Program beantragt (21.12.2026), Zusage per Mail steht aus

## Zeitplan (Rainers Wahl, 21.12.2026)

- Anfang Januar 2027: Probe-Einreichung mit dem neuesten Build (361, enthält Versionsverlauf, Testzeitraum und Kauf; zusammen mit beiden In-App-Käufen) (rainerc/twinpanes-issues#36), vorher TestFlight-Test und DSA-Bestätigung
- Februar: endgültiger Build mit Beta-Feedback, erneut zur Prüfung
- 01.03.2027: Veröffentlichung von Hand, zusammen mit 1.0 der direkten Version
