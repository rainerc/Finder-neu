#!/bin/zsh
# Startet den Blog-Editor im Hintergrund, ohne Terminal (für den Kurzbefehl „Blog-Editor“).
# Läuft er schon mit dem aktuellen Code, wird er nur im Browser geöffnet; läuft ein
# veralteter Stand (blog-editor.py oder eine der beiden blog.py seitdem geändert), wird er neu gestartet.
#
#   ./scripts/blog-editor-starten.sh            starten bzw. öffnen
#   ./scripts/blog-editor-starten.sh --beenden  Editor und seine Vorschau beenden
#
# Ausgabe: ~/Library/Logs/blog-editor.log
REPO=${0:A:h:h}
URL="http://localhost:8790/"
LOG="$HOME/Library/Logs/blog-editor.log"

beenden() {
  pkill -TERM -f "scripts/blog-editor.py" || return 1
  for i in {1..50}; do
    pgrep -f "scripts/blog-editor.py" >/dev/null || return 0
    sleep 0.1
  done
  pkill -KILL -f "scripts/blog-editor.py"
}

if [[ "${1:-}" == "--beenden" ]]; then
  beenden && print "Blog-Editor beendet." || print "Blog-Editor lief nicht."
  exit 0
fi

if /usr/bin/curl -fsS --max-time 1 "$URL" 2>/dev/null | grep -q "<title>Blog-Editor"; then
  aktuell="$(/usr/bin/stat -f %m "$REPO/scripts/blog-editor.py")-$(/usr/bin/stat -f %m "$REPO/scripts/blog.py")"
  CLODIUS="$HOME/clodius-website/blog.py"
  [[ -f "$CLODIUS" ]] && aktuell+="-$(/usr/bin/stat -f %m "$CLODIUS")"
  laufend=$(/usr/bin/curl -fsS --max-time 1 "${URL}version" 2>/dev/null)
  if [[ "$laufend" == "$aktuell" ]]; then
    /usr/bin/open "$URL"
    exit 0
  fi
  print -r -- "--- $(date '+%Y-%m-%d %H:%M:%S') veralteter Stand ($laufend statt $aktuell), Neustart" >>"$LOG"
  beenden
fi

print -r -- "--- $(date '+%Y-%m-%d %H:%M:%S') Start" >>"$LOG"
cd "$REPO" || exit 1
nohup /usr/bin/python3 -u -I "$REPO/scripts/blog-editor.py" >>"$LOG" 2>&1 </dev/null &!
