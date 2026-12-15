#!/usr/bin/env python3
"""Erzeugt sitemap.xml für die gebaute Website.

Aufruf: python3 -I scripts/sitemap.py <gebauter public-Ordner>
(website.sh ruft das nach dem Kopieren auf, so sind neue Blogbeiträge immer dabei.)

- Aufgenommen wird jede HTML-Seite ohne <meta name="robots" content="noindex">.
- Adresse ist die kanonische Adresse der Seite (<link rel="canonical">), sonst die
  Adresse ohne .html, wie Cloudflare sie ausliefert (index.html → Ordner mit /).
  Kanonische Adressen auf twinpanes.de sind erlaubt, weil robots.txt auf beiden
  Domains auf diese Sitemap verweist.
- lastmod ist das Datum des letzten Commits der Quelldatei in website/public,
  bei nicht committeten Dateien heute.
"""
import datetime as dt, re, subprocess, sys
from pathlib import Path
from xml.sax.saxutils import escape

SITE = "https://twinpanes.com"
REPO = Path(__file__).resolve().parent.parent
QUELLE = REPO / "website/public"


def zuletzt_geaendert(rel):
    r = subprocess.run(["git", "-C", str(REPO), "log", "-1", "--format=%cs", "--", str(QUELLE / rel)],
                       capture_output=True, text=True)
    datum = r.stdout.strip()
    dirty = subprocess.run(["git", "-C", str(REPO), "status", "--porcelain", "--", str(QUELLE / rel)],
                           capture_output=True, text=True).stdout.strip()
    return dt.date.today().isoformat() if (dirty or not datum) else datum


def main():
    ziel = Path(sys.argv[1])
    eintraege = []
    for datei in sorted(ziel.rglob("*.html")):
        rel = datei.relative_to(ziel)
        text = datei.read_text(encoding="utf8", errors="replace")
        kopf = text[: text.lower().find("</head>")] if "</head>" in text.lower() else text[:5000]
        if re.search(r'<meta\s+name="robots"\s+content="[^"]*noindex', kopf, re.I):
            continue
        m = re.search(r'<link\s+rel="canonical"\s+href="([^"]+)"', kopf, re.I)
        if m:
            adresse = m.group(1)
        else:
            pfad = rel.as_posix()
            pfad = pfad[: -len("index.html")] if pfad.endswith("index.html") else pfad[: -len(".html")]
            adresse = f"{SITE}/{pfad}"
        eintraege.append((adresse, zuletzt_geaendert(rel)))
    xml = ['<?xml version="1.0" encoding="UTF-8"?>',
           '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">']
    for adresse, datum in sorted(set(eintraege)):
        xml.append(f"  <url><loc>{escape(adresse)}</loc><lastmod>{datum}</lastmod></url>")
    xml.append("</urlset>")
    (ziel / "sitemap.xml").write_text("\n".join(xml) + "\n", encoding="utf8")
    print(f"sitemap.xml mit {len(eintraege)} Seiten")


if __name__ == "__main__":
    main()
