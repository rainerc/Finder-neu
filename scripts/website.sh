#!/bin/zsh
# Baut die Website aus website/ in einen temporären Ordner und setzt dabei den
# Paddle-Client-Token ein. Der Token liegt nur in ~/.config/twinpanes/paddle-client-token
# (chmod 600), nie in Git oder in website/.
#
#   ./scripts/website.sh              baut und zeigt den Ordner an
#   ./scripts/website.sh --vorschau [pfad]
#                                     baut, startet http://localhost:8788/ und öffnet
#                                     die Seite (oder z. B. de/blog/) im Standardbrowser
#   ./scripts/website.sh --hochladen  baut, fragt nach und lädt mit wrangler hoch
#                                     (ersetzt ALLE Dateien auf twinpanes.com)
set -euo pipefail

REPO=${0:A:h:h}
SRC="$REPO/website"
TOKEN_FILE="$HOME/.config/twinpanes/paddle-client-token"
PLACEHOLDER="__PADDLE_CLIENT_TOKEN__"

[[ -r "$TOKEN_FILE" ]] || { print -u2 "Token-Datei fehlt: $TOKEN_FILE"; exit 1; }
TOKEN=$(<"$TOKEN_FILE")
[[ "$TOKEN" =~ '^(test|live)_[A-Za-z0-9]+$' ]] || { print -u2 "Token in $TOKEN_FILE hat ein unerwartetes Format"; exit 1; }

OUT=$(mktemp -d "${TMPDIR:-/tmp}/twinpanes-website.XXXXXX")
rsync -a --exclude .DS_Store --exclude .wrangler "$SRC/public" "$SRC/wrangler.toml" "$OUT/"

# Token einsetzen, ohne ihn auszugeben
TOKEN="$TOKEN" /usr/bin/python3 -I - "$OUT/public/checkout.js" "$PLACEHOLDER" <<'EOF'
import os, pathlib, sys
p = pathlib.Path(sys.argv[1]); t = p.read_text()
if t.count(sys.argv[2]) != 1:
    sys.exit("Platzhalter in checkout.js nicht genau einmal gefunden")
p.write_text(t.replace(sys.argv[2], os.environ["TOKEN"]))
EOF
if grep -rq "$PLACEHOLDER" "$OUT/public"; then print -u2 "Platzhalter noch vorhanden"; exit 1; fi

# Teaser über der Überschrift der Startseiten (Text und Enddatum in scripts/teaser.py)
/usr/bin/python3 -I "$REPO/scripts/teaser.py" "$OUT/public"

# sitemap.xml aus den gebauten Seiten (neue Blogbeiträge sind so immer dabei)
/usr/bin/python3 -I "$REPO/scripts/sitemap.py" "$OUT/public"

case "$TOKEN" in
  test_*) print "Gebaut mit SANDBOX-Token: $OUT" ;;
  live_*) print "Gebaut mit LIVE-Token: $OUT" ;;
esac

case "${1:-}" in
  --vorschau)
    PORT=8788
    URL="http://localhost:$PORT/${2:-}"
    # Eine alte Vorschau dieses Skripts wird beendet, alles andere auf dem Port nicht
    for pid in $(lsof -nP -t -iTCP:$PORT -sTCP:LISTEN 2>/dev/null); do
      if ps -o command= -p $pid | grep -q "http.server $PORT .*twinpanes-website"; then
        print "Beende alte Vorschau (PID $pid)"
        kill $pid
      fi
    done
    for i in {1..30}; do
      lsof -nP -iTCP:$PORT -sTCP:LISTEN >/dev/null 2>&1 || break
      sleep 0.1
    done
    if lsof -nP -iTCP:$PORT -sTCP:LISTEN >/dev/null 2>&1; then
      print -u2 "Port $PORT ist von einem anderen Programm belegt:"
      lsof -nP -iTCP:$PORT -sTCP:LISTEN >&2
      exit 1
    fi
    # Browser öffnen, sobald der Server antwortet (er läuft gleich im Vordergrund)
    (
      for i in {1..100}; do
        if curl -fsS -o /dev/null "http://127.0.0.1:$PORT/" 2>/dev/null; then
          open "$URL"; exit 0
        fi
        sleep 0.1
      done
      print -u2 "Server antwortet nicht, Browser nicht geöffnet"
    ) &!
    print "Vorschau: $URL (Strg-C beendet)"
    exec /usr/bin/python3 -m http.server $PORT --bind 127.0.0.1 --directory "$OUT/public" ;;
  --hochladen)
    read "antwort?Alle Dateien auf twinpanes.com durch $OUT/public ersetzen? (ja/nein) "
    [[ "$antwort" == "ja" ]] || { print "Abgebrochen."; exit 0; }
    cd "$OUT"
    WRANGLER_SEND_METRICS=false "$REPO/license-worker/node_modules/.bin/wrangler" deploy ;;
  "") ;;
  *) print -u2 "Unbekannte Option: $1"; exit 1 ;;
esac
