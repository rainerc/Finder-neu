#!/bin/bash
# Meldet alle 10 % den Stand eines laufenden Renderns.  Aufruf: video/fortschritt.sh de [ruhe]
cd "$(dirname "$0")/.." || exit 1
s=${1:-de}; log=build/video/film-$s.log; ziel=build/video/end/$s; gesamt=1600; art=bild; zeile='^SZENE'; bloecke=7
[ "$2" = ruhe ] && { gesamt=454; art=ruhe; zeile='^RUHE'; bloecke=6; log=build/video/film-$s-ruhe.log; }
zahl() { find "$ziel" -name "${art}_*.png" | wc -l | tr -d ' '; }
alt=$(( $(zahl) * 10 / gesamt )); n0=$(zahl); t0=$(date +%s)
while true; do
  n=$(zahl); z=$(( n * 10 / gesamt ))
  if [ "$z" -gt "$alt" ] && [ "$n" -gt "$n0" ]; then
    alt=$z; rest=$(( ($(date +%s) - t0) * (gesamt - n) / (n - n0) / 60 ))
    echo "$((n * 100 / gesamt)) % ($n von $gesamt), fertige Szenenblöcke: $(grep -c "$zeile" "$log") von $bloecke, Rest etwa $rest min"
  fi
  if grep -qE 'Traceback|^Error|out of memory' "$log"; then echo "FEHLER: $(grep -E 'Traceback|^Error|out of memory' "$log" | head -2)"; exit 1; fi
  pgrep -f "video/film.py -- --sprache $s" >/dev/null || { echo "Rendern beendet bei $n von $gesamt"; exit 0; }
  sleep 15
done
