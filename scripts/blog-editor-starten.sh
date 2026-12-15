#!/bin/zsh
# Startet den Blog-Editor im Hintergrund, ohne Terminal (für den Kurzbefehl „Blog-Editor“).
# Läuft er schon, wird er nur im Browser geöffnet.
#
#   ./scripts/blog-editor-starten.sh            starten bzw. öffnen
#   ./scripts/blog-editor-starten.sh --beenden  Editor und seine Vorschau beenden
#
# Ausgabe: ~/Library/Logs/blog-editor.log
REPO=${0:A:h:h}
URL="http://localhost:8790/"
LOG="$HOME/Library/Logs/blog-editor.log"

if [[ "${1:-}" == "--beenden" ]]; then
  pkill -TERM -f "scripts/blog-editor.py" && print "Blog-Editor beendet." || print "Blog-Editor lief nicht."
  exit 0
fi

if /usr/bin/curl -fsS --max-time 1 "$URL" 2>/dev/null | grep -q "<title>Blog-Editor"; then
  /usr/bin/open "$URL"
  exit 0
fi

print "--- $(date '+%Y-%m-%d %H:%M:%S') Start" >>"$LOG"
cd "$REPO" || exit 1
nohup /usr/bin/python3 -u -I "$REPO/scripts/blog-editor.py" >>"$LOG" 2>&1 </dev/null &!
