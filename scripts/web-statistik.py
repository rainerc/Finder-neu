#!/usr/bin/env python3
"""Zugriffsstatistik für twinpanes.com/.de und clodius.de aus der Cloudflare-Analytics-API.

Aufruf:
  python3 -I scripts/web-statistik.py            holt fehlende Tage, schreibt die Auswertung
  python3 -I scripts/web-statistik.py --alles    holt alle 31 Tage neu (nach Änderungen an den Abfragen)
  python3 -I scripts/web-statistik.py --pruefen  zeigt nur Zonen, Grenzen und verfügbare Felder
  python3 -I scripts/web-statistik.py --seite    erzeugt nur die Statistikseiten aus den abgelegten Tagen
  … --nur twinpanes|clodius                      beschränkt jeden Aufruf auf eine Website

Token: Schlüsselbund, Dienst „cloudflare-statistik“ (nur lesen: Zone → Analytics → Read
und Zone → Zone → Read, für alle Zonen in WEBSITES). Er wird nie ausgegeben.

Cloudflare hält die Einzeldaten nur rund 31 Tage. Das Skript legt deshalb jeden Tag
als JSON in ~/Library/Application Support/<website>-statistik/tage/ ab, so wächst der
Verlauf über die 31 Tage hinaus. Tage zählen in UTC. Abgelegt werden nur Summen,
keine IP-Adressen. Bei Websites mit Scannerfilter (clodius.de) gruppiert das Skript die Anfragen
beim Abruf nach IP und Browserkennung, um Scanner zu erkennen (siehe scanner_markieren).

Ausgabe je Website (WEBSITES): daten.json, verlauf.csv und ranglisten.csv in build/statistik/
(clodius.de in build/statistik/clodius/), dazu die Statistikseite statistik.html neben der
Ablage und in iCloud Drive (TwinPanes-Statistik/ bzw. clodius-Statistik/, fürs iPhone).
"""
import csv, datetime as dt, json, os, re, subprocess, sys, urllib.request, urllib.error
from pathlib import Path

API = "https://api.cloudflare.com/client/v4"
REPO = Path(__file__).resolve().parent.parent
SUPPORT = Path.home() / "Library/Application Support"
ICLOUD = Path.home() / "Library/Mobile Documents/com~apple~CloudDocs"
# ohne: Kennzahlen und Ranglisten, die es auf dieser Website nicht gibt
WEBSITES = {
    "twinpanes": {"titel": "TwinPanes Website-Statistik", "zonen": ["twinpanes.com", "twinpanes.de"],
                  "ordner": SUPPORT / "twinpanes-statistik", "icloud": ICLOUD / "TwinPanes-Statistik",
                  "ausgabe": REPO / "build/statistik", "ohne": {"scanner"}, "scannerfilter": False},
    "clodius": {"titel": "clodius.de Website-Statistik", "zonen": ["clodius.de"],
                "ordner": SUPPORT / "clodius-statistik", "icloud": ICLOUD / "clodius-Statistik",
                "ausgabe": REPO / "build/statistik/clodius", "ohne": {"downloads", "appcast", "skripte"},
                "scannerfilter": True},
}
DATASET = "httpRequestsAdaptiveGroups"
# Gruppierungen je Tag: Name → Dimensionen (nur die, die Cloudflare anbietet, werden abgefragt)
GRUPPEN = {
    # verifiedBotCategory: leer = kein bekannter Bot (Suchmaschinen, KI-Crawler usw. sind gesetzt)
    "pfade": ["clientRequestPath", "edgeResponseStatus", "verifiedBotCategory", "userAgentBrowser"],
    "laender": ["clientCountryName", "verifiedBotCategory", "userAgentBrowser"],
    "systeme": ["userAgentOS", "verifiedBotCategory"],
    "browser": ["userAgentBrowser", "verifiedBotCategory"],
    "hosts": ["clientRequestHTTPHost"],
}


def token():
    t = os.environ.get("CF_API_TOKEN")
    if t:
        return t
    r = subprocess.run(["security", "find-generic-password", "-s", "cloudflare-statistik", "-w"],
                       capture_output=True, text=True)
    if r.returncode:
        sys.exit("Kein Token im Schlüsselbund (Dienst „cloudflare-statistik“). Anlegen mit:\n"
                 "  security add-generic-password -s cloudflare-statistik -a twinpanes -w")
    t = r.stdout.strip()
    if not t or not all(c.isalnum() or c in "-_" for c in t):
        sys.exit(f"Der Token im Schlüsselbund sieht nicht wie ein Cloudflare-Token aus "
                 f"({len(t)} Zeichen, erwartet etwa 40, nur Buchstaben, Ziffern, - und _). Neu eintragen mit:\n"
                 "  security add-generic-password -U -s cloudflare-statistik -a twinpanes -w")
    return t


def anfrage(pfad, body=None):
    req = urllib.request.Request(API + pfad, data=json.dumps(body).encode() if body else None,
                                 method="POST" if body else "GET")
    req.add_header("Authorization", "Bearer " + TOKEN)
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"Cloudflare antwortet HTTP {e.code} auf {pfad}: {e.read()[:500].decode(errors='replace')}")


def gql(query, variables):
    antwort = anfrage("/graphql", {"query": query, "variables": variables})
    if antwort.get("errors"):
        sys.exit("GraphQL-Fehler: " + json.dumps(antwort["errors"], ensure_ascii=False)[:800])
    return antwort["data"]


def zonen(namen):
    ids = {}
    for name in namen:
        r = anfrage(f"/zones?name={name}")
        if not r.get("success") or not r["result"]:
            sys.exit(f"Zone {name} nicht gefunden – darf der Token „Zone → Zone → Read“?")
        ids[name] = r["result"][0]["id"]
    return ids


def grenzen(zone_id):
    q = """query($z: string) { viewer { zones(filter: {zoneTag: $z}) { settings {
      %s { enabled maxDuration notOlderThan maxPageSize availableFields } } } } }""" % DATASET
    return gql(q, {"z": zone_id})["viewer"]["zones"][0]["settings"][DATASET]


def tag_holen(zone_id, tag, felder, seite):
    """Alle Gruppierungen eines UTC-Tags."""
    gruppen = {name: [d for d in dims if "dimensions_" + d in felder] for name, dims in GRUPPEN.items()}
    return abfragen(zone_id, tag, {name: dims for name, dims in gruppen.items() if dims}, seite)


def abfragen(zone_id, tag, gruppen, seite):
    """Mehrere Gruppierungen eines UTC-Tags in einer Abfrage (Aliase)."""
    beginn = dt.datetime.combine(tag, dt.time(), dt.timezone.utc)
    flt = {"datetime_geq": beginn.strftime("%Y-%m-%dT%H:%M:%SZ"),
           "datetime_lt": (beginn + dt.timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%SZ"),
           "requestSource": "eyeball"}
    teile = []
    for name, dims in gruppen.items():
        teile.append(f"{name}: {DATASET}(filter: $f, limit: {seite}, orderBy: [count_DESC]) "
                     f"{{ count sum {{ visits edgeResponseBytes }} dimensions {{ {' '.join(dims)} }} }}")
    q = "query($z: string, $f: ZoneHttpRequestsAdaptiveGroupsFilter_InputObject) " \
        "{ viewer { zones(filter: {zoneTag: $z}) { %s } } }" % " ".join(teile)
    daten = gql(q, {"z": zone_id, "f": flt})["viewer"]["zones"][0]
    return {name: [{"n": g["count"], "besuche": g["sum"]["visits"], "bytes": g["sum"]["edgeResponseBytes"],
                    **g["dimensions"]} for g in daten[name]] for name in gruppen}


# Pfade, die nur Scanner abfragen: versteckte Dateien, PHP/WordPress, Zugangsdaten, Verwaltungsseiten
SCANNER_PFAD = re.compile(r"/\.(?!well-known/)|\.(php|asp|aspx|jsp|env|sql|bak|ya?ml|ini|log)$|/wp-|/cgi-bin|"
                          r"/(wordpress|phpmyadmin|actuator|_proxy|___proxy|ecp|owa|@vite|META-INF)|"
                          r"/(config|credentials|secrets)\.json$", re.I)
# Browserkennungen, die sich selbst als Programm ausweisen („(?<!cu)“: Cubot ist eine Handymarke)
PROGRAMM = re.compile(r"(?<!cu)bot\b|crawl|spider|scan|headless|compatible;|https?://|kestrel|lightspeed", re.I)
# 404, die Browser von sich aus erzeugen
HARMLOS_404 = re.compile(r"^/(favicon\.ico|apple-touch-icon.*|robots\.txt|\.well-known/.*)$")


def scanner_markieren(zeilen):
    """Setzt „scanner“ an jeder Zeile und entfernt IP und Browserkennung.

    Als Mensch gilt ein Besucher (IP + Browserkennung, ein Tag) nur, wenn er sich als Browser meldet,
    zur Seite auch das Stylesheet lädt (die Website verlangt immer eine Nachfrage, auch bei
    Zwischengespeichertem), höchstens drei verschiedene fehlende Seiten abruft und niemand unter
    seiner IP typische Scannerpfade oder Adressen mit Portangabe abgefragt hat."""
    stylesheet, sondiert, fehlend = set(), set(), {}
    for z in zeilen:
        if z.get("verifiedBotCategory"):
            continue
        ip, pfad, status = z["clientIP"], z["clientRequestPath"], z["edgeResponseStatus"]
        if pfad.endswith(".css") and status in (200, 304):
            stylesheet.add((ip, z["userAgent"]))
        if SCANNER_PFAD.search(pfad) or ":" in z["clientRequestHTTPHost"]:
            sondiert.add(ip)
        if status == 404 and not HARMLOS_404.match(pfad):
            fehlend.setdefault((ip, z["userAgent"]), set()).add(pfad)
    sucher = {wer for wer, pfade in fehlend.items() if len(pfade) > 3}
    ergebnis = []
    for z in zeilen:
        ip, ua = z["clientIP"], z["userAgent"]
        mensch = (ua.startswith("Mozilla/") and not PROGRAMM.search(ua)
                  and z["userAgentBrowser"] not in KEIN_BROWSER
                  and (ip, ua) in stylesheet and (ip, ua) not in sucher and ip not in sondiert)
        ergebnis.append({**{k: v for k, v in z.items() if k not in ("clientIP", "userAgent")},
                         "scanner": not mensch and not z.get("verifiedBotCategory")})
    return ergebnis


def tag_holen_gefiltert(zone_id, tag, felder, seite):
    """Wie tag_holen, aber mit „scanner“ in jeder Gruppierung."""
    dims = ["clientIP", "userAgent"] + sorted({d for g in GRUPPEN.values() for d in g})
    fehlt = [d for d in dims if "dimensions_" + d not in felder]
    if fehlt:
        sys.exit(f"Scannerfilter: Cloudflare bietet {', '.join(fehlt)} nicht mehr an")
    zeilen = abfragen(zone_id, tag, {"klienten": dims}, seite)["klienten"]
    if len(zeilen) >= seite:
        print(f"Achtung: {tag} hat mehr als {seite} Gruppen, der Tag ist unvollständig", file=sys.stderr)
    zeilen = scanner_markieren(zeilen)
    return zusammenfuehren([{name: [{k: z[k] for k in ("n", "besuche", "bytes", "scanner", *g)} for z in zeilen]
                             for name, g in GRUPPEN.items()}])


def zusammenfuehren(teile):
    """Ergebnisse mehrerer Zonen eines Tages addieren."""
    gesamt = {}
    for teil in teile:
        for name, zeilen in teil.items():
            ziel = gesamt.setdefault(name, {})
            for z in zeilen:
                schluessel = tuple((k, v) for k, v in z.items() if k not in ("n", "besuche", "bytes"))
                s = ziel.setdefault(schluessel, {"n": 0, "besuche": 0, "bytes": 0})
                for k in ("n", "besuche", "bytes"):
                    s[k] += z[k] or 0
    return {name: [dict(k, **v) for k, v in ziel.items()] for name, ziel in gesamt.items()}


# ---------- Auswertung ----------

# Browser, die keine Menschen sind (Skripte, Scanner). Gilt nur für Seitenaufrufe:
# Sparkle (Updates in der App) meldet sich ebenfalls nicht als Browser.
# Eigene Prüfabrufe (curl/wget nach einem Upload) zählen nicht als Download oder Update-Abfrage.
PRUEFWERKZEUG = {"Curl", "Wget"}
KEIN_BROWSER = {"", "Unknown", "Curl", "Wget", "Go", "Python", "Java", "Ruby", "Perl", "PHP", "Okhttp"}

def art(pfad):
    p = pfad.lower()
    if p.endswith(".dmg"):
        return "download"
    if p.endswith(".xml") and "appcast" in p:
        return "appcast"
    if p.endswith(".html") or p.endswith("/") or "." not in p.rsplit("/", 1)[-1]:
        return "seite"
    return "datei"


def auswerten(tage):
    """tage: {datum: daten} → Zusammenfassung für die Seite. Bekannte Bots zählen getrennt."""
    verlauf, seiten, downloads, laender, systeme, browser, bots, fehler = ({} for _ in range(8))
    verlauf = []
    def add(d, k, v):
        d[k] = d.get(k, 0) + v
    for datum in sorted(tage):
        t = tage[datum]
        zeile = {"datum": datum, "anfragen": 0, "seitenaufrufe": 0, "besuche": 0, "downloads": 0,
                 "appcast": 0, "bots": 0, "skripte": 0, "scanner": 0, "bytes": 0}
        for z in t.get("pfade", []):
            status, pfad, n = z.get("edgeResponseStatus"), z.get("clientRequestPath", ""), z["n"]
            bot = z.get("verifiedBotCategory") or ""
            zeile["anfragen"] += n
            zeile["bytes"] += z["bytes"]
            if bot:
                zeile["bots"] += n
                add(bots, bot, n)
                continue
            if z.get("scanner"):
                zeile["scanner"] += n
                continue
            a = art(pfad)
            if status == 404:
                add(fehler, pfad, n)
            if a == "seite" and status == 200:
                if (z.get("userAgentBrowser") or "") in KEIN_BROWSER:
                    zeile["skripte"] += n
                    continue
                zeile["seitenaufrufe"] += n
                zeile["besuche"] += z["besuche"]
                add(seiten, pfad, n)
            elif a in ("download", "appcast") and (z.get("userAgentBrowser") or "") in PRUEFWERKZEUG:
                continue
            elif a == "download" and status == 200:
                # nur vollständige Abrufe; 206 = Teilstück eines fortgesetzten Downloads
                zeile["downloads"] += n
                add(downloads, pfad, n)
            elif a == "appcast" and status in (200, 304):
                zeile["appcast"] += n
        for name, ziel, feld in (("laender", laender, "clientCountryName"),
                                 ("systeme", systeme, "userAgentOS"),
                                 ("browser", browser, "userAgentBrowser")):
            for z in t.get(name, []):
                if not z.get("verifiedBotCategory") and not z.get("scanner") and (name == "browser" or
                        z.get("userAgentBrowser", "-") not in KEIN_BROWSER):
                    add(ziel, z.get(feld) or "unbekannt", z["besuche"])
        verlauf.append(zeile)
    top = lambda d, n=15: [[k, v] for k, v in sorted(d.items(), key=lambda kv: -kv[1])[:n] if v]
    return {"stand": dt.datetime.now().astimezone().isoformat(timespec="minutes"),
            "verlauf": verlauf, "seiten": top(seiten, 20), "downloads": top(downloads),
            "laender": top(laender), "systeme": top(systeme, 8), "browser": top(browser, 8),
            "bots": top(bots, 10), "fehler404": top(fehler, 10)}


# ---------- Statistikseite (HTML) ----------

# Eigenständige Seite ohne JavaScript und ohne externe Dateien: läuft im Browser und in der
# Vorschau der Dateien-App auf iPhone/iPad (die führt kein JavaScript aus).
DIAGRAMM_TAGE = 60

KENNZAHLEN = [  # Feld, Titel, Erklärung, Farbe
    ("seitenaufrufe", "Seitenaufrufe", "Seiten, von Browsern abgerufen, ohne Bots", "var(--s1)"),
    ("besuche", "Besuche", "Laut Cloudflare: Aufrufe von außerhalb der Seite", "var(--s1)"),
    ("downloads", "Downloads", "Vollständige DMG-Abrufe, ohne eigene Prüfungen", "var(--s2)"),
    ("appcast", "Update-Abfragen", "Sparkle fragt den Appcast ab (App läuft bei Testern)", "var(--s2)"),
    ("bots", "Bots", "Bekannte Crawler (Suchmaschinen, KI, SEO)", "var(--grau)"),
    ("skripte", "Skripte", "Seitenabrufe ohne Browserkennung", "var(--grau)"),
    ("scanner", "Scanner und Skripte", "Anfragen, die nicht von einem Browser mit Besucher stammen; oben nicht mitgezählt",
     "var(--grau)"),
]
RANGLISTEN = [
    ("seiten", "Seiten", "Aufrufe"), ("downloads", "Downloads", "Abrufe"),
    ("laender", "Länder", "Besuche"), ("systeme", "Systeme", "Besuche"),
    ("browser", "Browser", "Besuche"), ("bots", "Bots", "Anfragen"),
    ("fehler404", "Nicht gefunden (404)", "Anfragen"),
]


def _esc(s):
    return str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


def _zahl(n):
    return f"{n:,}".replace(",", ".")


def _datum(iso, jahr=False):
    d = dt.date.fromisoformat(iso)
    return f"{d.day}.{d.month}.{d.year}" if jahr else f"{d.day}.{d.month}."


def _skala(maximum):
    """Obergrenze und Schritt für 2–4 Hilfslinien mit runden Werten."""
    if maximum <= 0:
        return 1, 1
    for schritt in (1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000, 2000, 5000, 10000, 20000, 50000):
        if maximum / schritt <= 4:
            break
    obergrenze = -(-maximum // schritt) * schritt
    return obergrenze, schritt


def _diagramm(tage, feld, titel, erklaerung, farbe):
    werte = [z[feld] for z in tage]
    obergrenze, schritt = _skala(max(werte, default=0))
    linien = "".join(f'<div class="linie" style="bottom:{w / obergrenze * 100:.2f}%"><span>{_zahl(w)}</span></div>'
                     for w in range(0, obergrenze + 1, schritt))
    balken = "".join(
        f'<div class="spalte" title="{_datum(z["datum"])}: {_zahl(z[feld])}">'
        f'<div class="balken" style="height:{z[feld] / obergrenze * 100:.2f}%;background:{farbe}"></div></div>'
        for z in tage)
    n = len(tage)
    marken = sorted({0, n - 1, *range(n - 1, -1, -7)}) if n else []
    achse = "".join(f'<span style="left:{(i + 0.5) / n * 100:.2f}%">{_datum(tage[i]["datum"])}</span>'
                    for i in marken if i == 0 or i == n - 1 or (i >= 3 and n - 1 - i >= 3))
    letzte7, vorige7 = sum(werte[-7:]), sum(werte[-14:-7])
    if vorige7:
        diff = (letzte7 - vorige7) / vorige7 * 100
        trend = f'{"+" if diff >= 0 else "−"}{abs(diff):.0f} % gegenüber den 7 Tagen davor'
    else:
        trend = "keine Vergleichswerte"
    return f"""<section class="karte">
<h3>{titel}</h3>
<p class="gross">{_zahl(letzte7)} <small>in 7 Tagen</small></p>
<p class="klein">{trend} · {_zahl(sum(werte))} in {n} Tagen</p>
<div class="plot" role="img" aria-label="{titel} je Tag, höchstens {_zahl(max(werte, default=0))}">{linien}<div class="balkenreihe">{balken}</div></div>
<div class="achse">{achse}</div>
<p class="klein">{erklaerung}</p>
</section>"""


def _rangliste(eintraege, titel, einheit):
    if not eintraege:
        return f'<section class="karte"><h3>{titel}</h3><p class="klein">Noch keine Einträge.</p></section>'
    hoechst = eintraege[0][1] or 1
    zeilen = "".join(
        f'<tr><td class="name" title="{_esc(name)}">{_esc(name)}</td>'
        f'<td class="mass"><div style="width:{wert / hoechst * 100:.1f}%"></div></td>'
        f'<td class="zahl">{_zahl(wert)}</td></tr>' for name, wert in eintraege)
    return f"""<section class="karte">
<h3>{titel}</h3>
<table class="rang"><thead><tr><th>Name</th><th></th><th class="zahl">{einheit}</th></tr></thead>
<tbody>{zeilen}</tbody></table>
</section>"""


def seite_html(erg, web):
    kennzahlen = [k for k in KENNZAHLEN if k[0] not in web["ohne"]]
    listen = [k for k in RANGLISTEN if k[0] not in web["ohne"]]
    verlauf = erg["verlauf"]
    # Leere Tage am Anfang (vor dem Start der Website) weglassen
    beginn = next((i for i, z in enumerate(verlauf) if z["anfragen"]), len(verlauf))
    tage = verlauf[beginn:]
    diagrammtage = tage[-DIAGRAMM_TAGE:]
    stand = dt.datetime.fromisoformat(erg["stand"])
    if tage:
        zeitraum = f"{_datum(tage[0]['datum'], True)} bis {_datum(tage[-1]['datum'], True)}"
        hinweis = (f"Diagramme: die letzten {len(diagrammtage)} Tage. " if len(tage) > len(diagrammtage) else "")
    else:
        zeitraum, hinweis = "noch keine Daten", ""
    diagramme = "".join(_diagramm(diagrammtage, *k) for k in kennzahlen)
    ranglisten = "".join(_rangliste(erg[k], t, e) for k, t, e in listen)
    spalten = [("datum", "Tag")] + [(k[0], k[1]) for k in kennzahlen] + [("anfragen", "Anfragen")]
    tabelle = "".join(
        "<tr>" + "".join(f'<td{"" if k == "datum" else " class=zahl"}>'
                         f'{_datum(z[k], True) if k == "datum" else _zahl(z[k])}</td>' for k, _ in spalten) + "</tr>"
        for z in reversed(tage))
    kopf = "".join(f'<th{"" if k == "datum" else " class=zahl"}>{t}</th>' for k, t in spalten)
    return f"""<!DOCTYPE html>
<html lang="de"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>{_esc(web["titel"])}</title>
<style>
:root {{ color-scheme: light dark; --flaeche:#fff; --hinter:#f5f5f4; --text:#191919; --text2:#666;
  --raster:#e4e4e2; --s1:#257de0; --s2:#f47230; --grau:#9a9a96; --rand:#e4e4e2; }}
@media (prefers-color-scheme: dark) {{ :root {{ --flaeche:#1f1f1f; --hinter:#141414; --text:#efefef; --text2:#9c9c9c;
  --raster:#333; --s1:#338ced; --s2:#e76624; --grau:#77776f; --rand:#333; }} }}
* {{ box-sizing:border-box }}
body {{ margin:0; padding:16px; background:var(--hinter); color:var(--text);
  font:15px/1.4 -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif; }}
main {{ max-width:1100px; margin:0 auto }}
h1 {{ font-size:22px; margin:4px 0 2px }} h2 {{ font-size:17px; margin:28px 0 10px }}
h3 {{ font-size:14px; margin:0 0 4px; color:var(--text2); font-weight:600 }}
.unter {{ color:var(--text2); margin:0 0 8px; font-size:13px }}
.raster {{ display:grid; grid-template-columns:repeat(auto-fill, minmax(320px, 1fr)); gap:12px }}
.karte {{ background:var(--flaeche); border:1px solid var(--rand); border-radius:12px; padding:14px 16px; min-width:0 }}
.gross {{ font-size:26px; font-weight:650; margin:0; font-variant-numeric:tabular-nums }}
.gross small {{ font-size:13px; font-weight:400; color:var(--text2) }}
.klein {{ font-size:12px; color:var(--text2); margin:2px 0 0 }}
.plot {{ position:relative; height:130px; margin:14px 0 0 34px }}
.linie {{ position:absolute; left:0; right:0; border-top:1px solid var(--raster) }}
.linie span {{ position:absolute; right:100%; margin-right:6px; transform:translateY(-50%);
  font-size:11px; color:var(--text2); font-variant-numeric:tabular-nums }}
.balkenreihe {{ position:absolute; inset:0; display:flex; align-items:flex-end; gap:2px }}
.spalte {{ flex:1; height:100%; display:flex; align-items:flex-end; min-width:0 }}
.spalte:hover {{ background:var(--raster) }}
.balken {{ width:100%; border-radius:3px 3px 0 0; min-height:0 }}
.achse {{ position:relative; height:18px; margin:4px 0 0 34px; font-size:11px; color:var(--text2) }}
.achse span {{ position:absolute; transform:translateX(-50%); white-space:nowrap }}
.achse span:first-child {{ transform:none }} .achse span:last-child {{ transform:translateX(-100%) }}
table {{ width:100%; border-collapse:collapse; font-size:13px }}
th {{ text-align:left; font-weight:600; color:var(--text2); font-size:12px; padding:4px 6px; border-bottom:1px solid var(--rand) }}
td {{ padding:4px 6px; border-bottom:1px solid var(--raster) }}
.zahl {{ text-align:right; font-variant-numeric:tabular-nums; white-space:nowrap }}
.rang .name {{ max-width:0; width:45%; overflow:hidden; text-overflow:ellipsis; white-space:nowrap }}
.rang .mass {{ width:40% }} .rang .mass div {{ height:8px; border-radius:4px; background:var(--s1) }}
.tagtabelle {{ overflow-x:auto }}
details summary {{ cursor:pointer; font-weight:600; margin:28px 0 10px; font-size:17px }}
footer {{ color:var(--text2); font-size:12px; margin:28px 0 8px }}
@media (max-width:500px) {{ body {{ padding:10px }} .raster {{ grid-template-columns:1fr }} }}
</style></head>
<body><main>
<h1>{_esc(web["titel"])}</h1>
<p class="unter">{" und ".join(web["zonen"])} · {zeitraum} · Stand {stand:%d.%m.%Y, %H:%M} Uhr</p>
<p class="unter">Tage zählen in UTC, der heutige Tag ist noch unvollständig. {hinweis}</p>
<h2>Verlauf</h2>
<div class="raster">{diagramme}</div>
<h2>Ranglisten (ganzer Zeitraum)</h2>
<div class="raster">{ranglisten}</div>
<details><summary>Alle Tage als Tabelle</summary>
<div class="karte tagtabelle"><table><thead><tr>{kopf}</tr></thead><tbody>{tabelle}</tbody></table></div>
</details>
<footer>Quelle: Cloudflare Analytics, täglich abgerufen von scripts/web-statistik.py (launchd, 10:30). Keine IP-Adressen, nur Summen.</footer>
</main></body></html>
"""


def seite_schreiben(erg, web):
    html = seite_html(erg, web)
    ziele = [web["ordner"] / "statistik.html"]
    if ICLOUD.is_dir():  # iCloud Drive vorhanden
        ziele.append(web["icloud"] / "statistik.html")
    geschrieben = []
    for ziel in ziele:
        try:
            ziel.parent.mkdir(parents=True, exist_ok=True)
            tmp = ziel.with_name(".statistik.tmp.html")
            tmp.write_text(html, encoding="utf-8")
            os.replace(tmp, ziel)
            geschrieben.append(str(ziel))
        except OSError as e:
            print(f"Statistikseite nicht geschrieben nach {ziel}: {e}", file=sys.stderr)
    return geschrieben


def tage_lesen(web):
    return {p.stem: json.loads(p.read_text()) for p in (web["ordner"] / "tage").glob("*.json")}


def website_holen(kurz, web):
    ids = zonen(web["zonen"])
    lim = {name: grenzen(z) for name, z in ids.items()}
    if "--pruefen" in sys.argv:
        for name, g in lim.items():
            print(f"{name}: Zone {ids[name][:8]}…, aktiv={g['enabled']}, "
                  f"höchstens {g['maxDuration']//3600} h je Abfrage, "
                  f"{g['notOlderThan']//86400} Tage zurück, Seitengröße {g['maxPageSize']}")
            fehlend = {d for dims in GRUPPEN.values() for d in dims
                       if "dimensions_" + d not in g["availableFields"]}
            print("  nicht verfügbar:", ", ".join(sorted(fehlend)) or "–")
        return
    ablage, ausgabe = web["ordner"] / "tage", web["ausgabe"]
    ablage.mkdir(parents=True, exist_ok=True)
    heute = dt.datetime.now(dt.timezone.utc).date()
    rueck = min(g["notOlderThan"] for g in lim.values()) // 86400 - 1
    neu = 0
    for i in range(rueck, -1, -1):
        tag = heute - dt.timedelta(days=i)
        datei = ablage / f"{tag}.json"
        # Abgeschlossene Tage nur einmal holen; gestern und heute immer neu (Nachzügler)
        if datei.exists() and i > 1 and "--alles" not in sys.argv:
            continue
        holen = tag_holen_gefiltert if web["scannerfilter"] else tag_holen
        teile = [holen(ids[name], tag, set(lim[name]["availableFields"]),
                       min(lim[name]["maxPageSize"], 10000)) for name in ids]
        datei.write_text(json.dumps(zusammenfuehren(teile), ensure_ascii=False))
        neu += 1
    tage = tage_lesen(web)
    ausgabe.mkdir(parents=True, exist_ok=True)
    erg = auswerten(tage)
    (ausgabe / "daten.json").write_text(json.dumps(erg, ensure_ascii=False, indent=1))
    # CSV: Verlauf je Tag und Ranglisten
    spalten = [k for k in ("datum", "seitenaufrufe", "besuche", "downloads", "appcast", "bots", "skripte", "scanner",
                            "anfragen")
               if k not in web["ohne"]]
    with open(ausgabe / "verlauf.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(spalten)
        for z in erg["verlauf"]:
            w.writerow([z[k] for k in spalten])
    with open(ausgabe / "ranglisten.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["liste", "rang", "name", "wert"])
        for liste, _, _ in RANGLISTEN:
            if liste in web["ohne"]:
                continue
            for i, (name, wert) in enumerate(erg[liste], 1):
                w.writerow([liste, i, name, wert])
    seiten = seite_schreiben(erg, web)
    print(f"{dt.datetime.now():%Y-%m-%d %H:%M} {kurz}: {neu} Tage geholt, {len(tage)} Tage im Verlauf → "
          f"{ausgabe}; Seite → {', '.join(seiten) or 'nicht geschrieben'}")


def main():
    global TOKEN
    websites = WEBSITES
    if "--nur" in sys.argv:
        kurz = (sys.argv[sys.argv.index("--nur") + 1:] or [""])[0]
        if kurz not in WEBSITES:
            sys.exit(f"--nur braucht eine Website: {', '.join(WEBSITES)}")
        websites = {kurz: WEBSITES[kurz]}
    if "--seite" in sys.argv:  # nur die Seiten aus den abgelegten Tagen neu erzeugen, ohne Cloudflare
        for web in websites.values():
            print("Statistikseite →", ", ".join(seite_schreiben(auswerten(tage_lesen(web)), web)))
        return
    TOKEN = token()
    gescheitert = False
    for kurz, web in websites.items():
        try:
            website_holen(kurz, web)
        except (SystemExit, Exception) as e:  # eine gestörte Website hält die andere nicht auf
            gescheitert = True
            print(f"{dt.datetime.now():%Y-%m-%d %H:%M} {kurz}: FEHLER – {e!s}", file=sys.stderr)
    if gescheitert:
        sys.exit(1)


if __name__ == "__main__":
    main()
