#!/usr/bin/env python3
"""Prüft die Längen der Store-Texte (Aufruf: python3 -I docs/store/pruefen.py)."""
import pathlib, sys

HIER = pathlib.Path(__file__).resolve().parent
GRENZEN = {"untertitel": (30, False), "werbetext": (170, False), "beschreibung": (4000, False), "keywords": (100, True)}
fehler = 0
for sprache in ("de", "en"):
    for feld, (grenze, bytes_) in GRENZEN.items():
        text = (HIER / sprache / f"{feld}.txt").read_text(encoding="utf-8").strip()
        n = len(text.encode()) if bytes_ else len(text)
        ok = 0 < n <= grenze
        fehler += not ok
        print(f"{'ok ' if ok else 'ZU LANG'} {sprache}/{feld}: {n}/{grenze}")
sys.exit(bool(fehler))
