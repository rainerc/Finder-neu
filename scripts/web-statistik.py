#!/usr/bin/env python3
"""Zugriffsstatistik für twinpanes.com/.de aus der Cloudflare-Analytics-API.

Aufruf:
  python3 -I scripts/web-statistik.py            holt fehlende Tage, schreibt die Auswertung
  python3 -I scripts/web-statistik.py --alles    holt alle 31 Tage neu (nach Änderungen an den Abfragen)
  python3 -I scripts/web-statistik.py --pruefen  zeigt nur Zonen, Grenzen und verfügbare Felder

Token: Schlüsselbund, Dienst „cloudflare-statistik“ (nur lesen: Zone → Analytics → Read
und Zone → Zone → Read, für twinpanes.com und twinpanes.de). Er wird nie ausgegeben.

Cloudflare hält die Einzeldaten nur rund 31 Tage. Das Skript legt deshalb jeden Tag
als JSON in ~/Library/Application Support/twinpanes-statistik/tage/ ab, so wächst der
Verlauf über die 31 Tage hinaus. Tage zählen in UTC. Keine IP-Adressen, nur Summen.

Ausgabe: build/statistik/daten.json, verlauf.csv und ranglisten.csv (für die Statistikseite).
"""
import datetime as dt, json, os, subprocess, sys, urllib.request, urllib.error
from pathlib import Path

API = "https://api.cloudflare.com/client/v4"
ZONEN = ["twinpanes.com", "twinpanes.de"]
ABLAGE = Path.home() / "Library/Application Support/twinpanes-statistik/tage"
REPO = Path(__file__).resolve().parent.parent
AUSGABE = REPO / "build/statistik/daten.json"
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


def zonen():
    ids = {}
    for name in ZONEN:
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
    """Alle Gruppierungen eines UTC-Tags in einer Abfrage (Aliase)."""
    beginn = dt.datetime.combine(tag, dt.time(), dt.timezone.utc)
    flt = {"datetime_geq": beginn.strftime("%Y-%m-%dT%H:%M:%SZ"),
           "datetime_lt": (beginn + dt.timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%SZ"),
           "requestSource": "eyeball"}
    teile, genutzt = [], {}
    for name, dims in GRUPPEN.items():
        dims = [d for d in dims if "dimensions_" + d in felder]
        if not dims:
            continue
        genutzt[name] = dims
        teile.append(f"{name}: {DATASET}(filter: $f, limit: {seite}, orderBy: [count_DESC]) "
                     f"{{ count sum {{ visits edgeResponseBytes }} dimensions {{ {' '.join(dims)} }} }}")
    q = "query($z: string, $f: ZoneHttpRequestsAdaptiveGroupsFilter_InputObject) " \
        "{ viewer { zones(filter: {zoneTag: $z}) { %s } } }" % " ".join(teile)
    daten = gql(q, {"z": zone_id, "f": flt})["viewer"]["zones"][0]
    return {name: [{"n": g["count"], "besuche": g["sum"]["visits"], "bytes": g["sum"]["edgeResponseBytes"],
                    **g["dimensions"]} for g in daten[name]] for name in genutzt}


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
                 "appcast": 0, "bots": 0, "skripte": 0, "bytes": 0}
        for z in t.get("pfade", []):
            status, pfad, n = z.get("edgeResponseStatus"), z.get("clientRequestPath", ""), z["n"]
            bot = z.get("verifiedBotCategory") or ""
            zeile["anfragen"] += n
            zeile["bytes"] += z["bytes"]
            if bot:
                zeile["bots"] += n
                add(bots, bot, n)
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
                if not z.get("verifiedBotCategory") and (name == "browser" or
                        z.get("userAgentBrowser", "-") not in KEIN_BROWSER):
                    add(ziel, z.get(feld) or "unbekannt", z["besuche"])
        verlauf.append(zeile)
    top = lambda d, n=15: [[k, v] for k, v in sorted(d.items(), key=lambda kv: -kv[1])[:n] if v]
    return {"stand": dt.datetime.now().astimezone().isoformat(timespec="minutes"),
            "verlauf": verlauf, "seiten": top(seiten, 20), "downloads": top(downloads),
            "laender": top(laender), "systeme": top(systeme, 8), "browser": top(browser, 8),
            "bots": top(bots, 10), "fehler404": top(fehler, 10)}


def main():
    global TOKEN
    TOKEN = token()
    ids = zonen()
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
    ABLAGE.mkdir(parents=True, exist_ok=True)
    heute = dt.datetime.now(dt.timezone.utc).date()
    rueck = min(g["notOlderThan"] for g in lim.values()) // 86400 - 1
    neu = 0
    for i in range(rueck, -1, -1):
        tag = heute - dt.timedelta(days=i)
        datei = ABLAGE / f"{tag}.json"
        # Abgeschlossene Tage nur einmal holen; gestern und heute immer neu (Nachzügler)
        if datei.exists() and i > 1 and "--alles" not in sys.argv:
            continue
        teile = [tag_holen(ids[name], tag, set(lim[name]["availableFields"]),
                           min(lim[name]["maxPageSize"], 10000)) for name in ids]
        datei.write_text(json.dumps(zusammenfuehren(teile), ensure_ascii=False))
        neu += 1
    tage = {p.stem: json.loads(p.read_text()) for p in ABLAGE.glob("*.json")}
    AUSGABE.parent.mkdir(parents=True, exist_ok=True)
    erg = auswerten(tage)
    AUSGABE.write_text(json.dumps(erg, ensure_ascii=False, indent=1))
    # CSV für die Statistikseite: Verlauf je Tag und Ranglisten
    import csv
    spalten = ["datum", "seitenaufrufe", "besuche", "downloads", "appcast", "bots", "skripte", "anfragen"]
    with open(AUSGABE.parent / "verlauf.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(spalten)
        for z in erg["verlauf"]:
            w.writerow([z[k] for k in spalten])
    with open(AUSGABE.parent / "ranglisten.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["liste", "rang", "name", "wert"])
        for liste in ("seiten", "downloads", "laender", "systeme", "browser", "bots", "fehler404"):
            for i, (name, wert) in enumerate(erg[liste], 1):
                w.writerow([liste, i, name, wert])
    print(f"{dt.datetime.now():%Y-%m-%d %H:%M}: {neu} Tage geholt, {len(tage)} Tage im Verlauf → {AUSGABE}")


if __name__ == "__main__":
    main()
