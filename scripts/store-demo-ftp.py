#!/usr/bin/env python3
"""FTP-Testserver für Store-Screenshot 5 (docs/store/screenshots.md), nur auf 127.0.0.1.

Zeigt eine erfundene Dateiliste, nimmt jeden Benutzer an, liefert keine Dateien aus und schreibt nichts.
  python3 -I scripts/store-demo-ftp.py de|en      (Port 2121, beenden mit Strg-C)
"""
import posixpath, socket, socketserver, sys

DE = sys.argv[1:] != ["en"]
KONTAKT = "kontakt.html" if DE else "contact.html"
# Pfad → [(Name, Ordner?, Größe, Datum)]
BAUM = {
    "/": [("website", True, 0, "Dec 04 21:25")],
    "/website": [("assets", True, 0, "Nov 28 09:12"), ("blog", True, 0, "Nov 30 16:40"), ("downloads", True, 0, "Oct 12 11:05"),
                 ("index.html", False, 8412, "Nov 28 09:14"), (KONTAKT, False, 3120, "Oct 12 11:02"),
                 ("robots.txt", False, 68, "Sep 02 08:30"), ("sitemap.xml", False, 1204, "Nov 30 16:41"),
                 ("style.css", False, 5210, "Nov 28 09:13")],
    "/website/assets": [("logo.png", False, 70120, "Sep 02 08:31")],
    "/website/blog": [], "/website/downloads": [],
}


class Sitzung(socketserver.StreamRequestHandler):
    def antwort(self, text):
        self.wfile.write((text + "\r\n").encode())

    def handle(self):
        ordner, daten = "/", None
        self.antwort("220 Demo")
        while zeile := self.rfile.readline(4096):
            befehl, _, wert = zeile.decode("utf-8", "replace").strip().partition(" ")
            befehl = befehl.upper()
            if befehl == "USER": self.antwort("331 Passwort")
            elif befehl == "PASS": self.antwort("230 Angemeldet")
            elif befehl == "PWD": self.antwort(f'257 "{ordner}"')
            elif befehl == "CWD":
                ziel = posixpath.normpath(posixpath.join(ordner, wert))
                if ziel in BAUM:
                    ordner = ziel
                    self.antwort("250 OK")
                else: self.antwort("550 Nicht gefunden")
            elif befehl in ("EPSV", "PASV"):
                if daten: daten.close()
                daten = socket.create_server(("127.0.0.1", 0))
                daten.settimeout(10)
                port = daten.getsockname()[1]
                self.antwort(f"229 Passiv (|||{port}|)" if befehl == "EPSV" else f"227 Passiv (127,0,0,1,{port >> 8},{port & 255})")
            elif befehl in ("LIST", "NLST") and daten:
                self.antwort("150 Liste")
                verbindung, _ = daten.accept()
                for name, istordner, groesse, datum in BAUM[ordner]:
                    recht = "drwxr-xr-x" if istordner else "-rw-r--r--"
                    verbindung.sendall(f"{recht} 1 web web {groesse:>10} {datum} {name}\r\n".encode())
                verbindung.close(); daten.close(); daten = None
                self.antwort("226 Fertig")
            elif befehl in ("TYPE", "OPTS", "NOOP"): self.antwort("200 OK")
            elif befehl == "QUIT":
                self.antwort("221 Ende")
                return
            else: self.antwort("502 Nur Anzeige")


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = daemon_threads = True


Server(("127.0.0.1", 2121), Sitzung).serve_forever()
