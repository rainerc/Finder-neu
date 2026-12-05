#!/usr/bin/env python3
"""Kleiner Helfer für die Paddle-Sandbox-API.
Aufruf: paddle.py METHODE PFAD [JSON-DATEI]
Der API-Schlüssel kommt aus dem Schlüsselbund (Dienst paddle-sandbox-api)
und wird nie ausgegeben."""
import json, subprocess, sys, urllib.request, urllib.error

BASE = "https://sandbox-api.paddle.com"

def key():
    return subprocess.run(
        ["security", "find-generic-password", "-s", "paddle-sandbox-api", "-w"],
        check=True, capture_output=True, text=True).stdout.strip()

def main():
    method, path = sys.argv[1], sys.argv[2]
    body = None
    if len(sys.argv) > 3:
        with open(sys.argv[3], "rb") as f:
            body = f.read()
    req = urllib.request.Request(BASE + path, data=body, method=method)
    req.add_header("Authorization", "Bearer " + key())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as r:
            status, data = r.status, r.read()
    except urllib.error.HTTPError as e:
        status, data = e.code, e.read()
    print("HTTP", status)
    try:
        print(json.dumps(json.loads(data), indent=2, ensure_ascii=False))
    except Exception:
        print(data.decode(errors="replace"))

main()
