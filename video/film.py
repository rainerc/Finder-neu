"""Der Film, Szene für Szene. Jede Szene ist ein eigener Satz Einzelbilder.

Aufruf:  blender -b --factory-startup -P video/film.py -- [--szenen 1,3,4,5,6,7,8]
         [--bilder 10,50] [--prozent 50] [--samples 16] [--ziel build/video/roh] [--sprache en] [--weiter] [--ruhe]
Szene 1 enthält auch Szene 2 (der Übergang läuft ohne Schnitt).
Ergebnis: <ziel>/szene_<n>/bild_0001.png … ; den Film setzt video/schnitt.py zusammen.
"""
import argparse
import math
import pathlib
import shutil
import sys
import time

import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bausteine
from bausteine import *
from zeiten import RUHE, ruhebilder

p = argparse.ArgumentParser()
p.add_argument("--szenen", default="1,3,4,5,6,7,8")
p.add_argument("--bilder", default="")
p.add_argument("--prozent", type=int, default=50)
p.add_argument("--samples", type=int, default=16)
p.add_argument("--ziel", default="build/video/roh")
p.add_argument("--sprache", default="de")
p.add_argument("--weiter", action="store_true", help="vorhandene Bilder behalten")
p.add_argument("--ruhe", action="store_true", help="nur die Ruhebilder aus zeiten.py rendern")
a = p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
ZIEL = WURZEL / a.ziel
bausteine.EBENEN = EBENEN = WURZEL / "build/video/ebenen" / a.sprache
FLACH = .004
TOTALE = ((0, -.75, 0), 27.5, 22, 0)          # ganzes Fenster, unten Platz für Text
dinge = []


class Ding:
    """Platte mit Lage, Sichtbarkeit und Überblendung zur zweiten Ebene."""

    def __init__(self, bild, b, h, bild2=None, radius=.07, dicke=.07, kante=.01, seite="#dedcdb", rau=.55, an=True):
        m, self.misch = material(bild, bild, bild2, rau=rau)
        self.o = platte(bild, b / 100, h / 100, radius, dicke, kante, m, seite)
        self.ort, self.dreh, self.gross, self.mix, self.an = (0, 0, 0), (0, 0, 0), 1, 0, an
        self.war = None
        dinge.append(self)

    def merke(self, f):
        self.o.location = self.ort
        self.o.rotation_euler = [math.radians(w) for w in self.dreh]
        self.o.scale = [max(self.gross, .01)] * 3
        for k in ("location", "rotation_euler", "scale"):
            self.o.keyframe_insert(k, frame=f)
        if self.misch:
            self.misch.default_value = self.mix
            self.misch.keyframe_insert("default_value", frame=f)
        if self.an != self.war:
            self.o.hide_render = not self.an
            self.o.keyframe_insert("hide_render", frame=f)
            self.war = self.an


class Zeiger(Ding):
    def __init__(self, gross=.55):
        form = [(0, 0), (0, -1), (.23, -.79), (.38, -1.13), (.54, -1.06), (.39, -.73), (.7, -.71)]
        self.o = bpy.data.objects.new("zeiger", None)
        bausteine.szene.collection.objects.link(self.o)
        self.teile = []
        for rand, hoch, farbe in ((.07, 0, "#ffffff"), (0, .02, "#151414")):
            pkt = [(x + (x - .25) * rand * 2.6, y + (y + .6) * rand * 2.6) for x, y in form]
            n = len(pkt)
            netz = bpy.data.meshes.new("zeiger")
            netz.from_pydata([(x * gross, y * gross, z) for z in (hoch, hoch - .05) for x, y in pkt], [],
                             [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)])
            netz.materials.append(material("zeiger", farbe=farbe)[0])
            t = bpy.data.objects.new("zeiger", netz)
            t.parent = self.o
            bausteine.szene.collection.objects.link(t)
            self.teile.append(t)
        self.misch, self.ort, self.dreh, self.gross, self.an, self.war = None, (0, 0, 0), (0, 0, 0), 1, True, True
        dinge.append(self)


WENDE = (90 + 28) / 180          # Die Kamera schaut etwa 28° von unten: Dort steht der Block für sie hochkant.


def wende(w):
    return 180 * w if w < WENDE else 180 * w - 180


def breite(bild):
    """Breite einer Ebene in Punkten (je Sprache verschieden)."""
    return bpy.data.images.load(str(EBENEN / f"{bild}.png"), check_existing=True).size[0] / 4


def misch(a0, b0, t):
    return a0 + (b0 - a0) * t if isinstance(a0, (int, float)) else tuple(misch(x, y, t) for x, y in zip(a0, b0))


def weg(f, punkte):
    """Weicher Weg durch (Bild, Wert, …)-Stützpunkte."""
    if f <= punkte[0][0]:
        return punkte[0][1:]
    for (f0, *w0), (f1, *w1) in zip(punkte, punkte[1:]):
        if f <= f1:
            return [misch(u, v, anteil(f, f0, f1)) for u, v in zip(w0, w1)]
    return punkte[-1][1:]


def lage(x, y, z=FLACH):
    return (*ort(x, y), z)


def hops(d, f, start, dauer, von, nach, hoch=1.3, kipp=(10, 4, 0)):
    """Bogen von … nach; liefert den Fortschritt 0–1."""
    t = min(max((f - start) / dauer, 0), 1)
    s = weich(t)
    b = math.sin(math.pi * s)
    x, y, z = misch(von, nach, s)
    d.ort = (x, y, z + hoch * b)
    d.dreh = (kipp[0] * b, kipp[1] * math.sin(2 * math.pi * s), kipp[2] * b)
    return t


def auftritt(d, f, rein, raus, ortv, dauer=13, weg_dauer=9):
    """Dialog: kommt von unten heran, geht nach unten weg."""
    auf, zu = ueber((f - rein) / dauer), anteil(f, raus, raus + weg_dauer)
    d.an = rein <= f < raus + weg_dauer
    d.gross = .75 + .25 * auf - .12 * zu
    d.ort = (ortv[0], ortv[1] - 1.2 * (1 - auf), ortv[2] * auf - (ortv[2] - .15) * zu + .1)


def tastendruck(d, f, rein, druck, raus, ortv):
    auf, ab = ueber((f - rein) / 14), anteil(f, raus, raus + 14)
    tief = anteil(f, druck, druck + 4) - anteil(f, druck + 5, druck + 10)
    d.an = rein <= f < raus + 14
    d.ort = (ortv[0], ortv[1] - 5 * (1 - auf) - 6 * ab, ortv[2] - .42 * tief + .5 * ab)
    d.dreh = (14, 0, -5)


# --- Szenen: bauen Dinge und liefern (Bilderzahl, Kamerafahrt, Ablauf) ---------

def szene_1():
    """Lose Fenster verdecken sich, dann rücken die richtigen beiden zusammen."""
    A, C, DD = ((-2.7, 1.15, .5), (0, 0, 2.5)), ((-.9, -2.3, 1.8), (0, 0, 3)), ((3.6, 1.9, .1), (0, 0, -3))
    los = {n: Ding(f"los_{n}", 560, 400, radius=.12, dicke=.12) for n in "dabc"}
    halb = [Ding("halb_links", 735, 760, radius=.14, dicke=.16, an=False), Ding("halb_rechts", 545, 760, radius=.14, dicke=.16, an=False)]
    foto, z = Ding("stueck_foto", 190, 44), Zeiger(.62)

    def ablauf(f):
        los["a"].ort, los["a"].dreh = A
        los["b"].ort, los["b"].dreh = (2.1, -.45, 1.1), (0, 0, -2)
        # „Dokumente“ rutscht später über das Ziel, „Downloads“ fällt davor
        los["d"].ort, los["d"].dreh = weg(f, [(1, (4.6, 5.5, .1), (0, 0, -9)), (24, *DD), (104, *DD), (124, (2.5, .75, 2.1), (0, 0, 2)), (168, (2.5, .75, 2.1), (0, 0, 2)), (200, (11, 6, 2.4), (0, 0, -14))])
        los["c"].ort, los["c"].dreh = weg(f, [(46, (1.5, -9, 3.2), (0, 0, 12)), (66, (1.7, -.9, 1.8), (0, 0, 4)), (84, (1.7, -.9, 1.8), (0, 0, 4)), (106, *C), (168, *C), (200, (-9, -8, 2.4), (0, 0, 16))])
        fo = weg(f, [(22, (-3.6, 1.5, .62)), (30, (-3.6, 1.5, 2.2)), (58, (1.1, .35, 2.6)), (70, (-.2, 1.6, 2.9)), (90, (-.3, 1.5, 2.9)), (108, (1.0, .3, 2.7)), (122, (-.7, 1.0, 3.0)), (160, (-.5, 1.0, 3.0)), (186, (-3.6, 1.5, .62))])[0]
        foto.ort, foto.dreh, foto.an = fo, (8, -5, -7), 22 <= f < 186
        z.ort = weg(f, [(1, (-1.5, -1.5, 2.2)), (20, (-3.0, 1.48, 1.0)), (22, (fo[0] + .6, fo[1] - .03, fo[2] + .25))])[0] if f < 22 else (fo[0] + .6, fo[1] - .03, fo[2] + .25)
        z.gross = 1 - anteil(f, 180, 194)
        # Umklappen: aus den losen Fenstern werden die beiden Hälften
        for n, h, seite, x in (("a", halb[0], 1, -2.725), ("b", halb[1], -1, 3.675)):
            zu, auf = anteil(f, 196, 214), anteil(f, 214, 236)
            los[n].dreh = (0, 90 * seite * zu, los[n].dreh[2] * (1 - zu))
            los[n].an, h.an = f < 214, f >= 214
            naeher = anteil(f, 240, 258)
            h.dreh = (0, seite * misch(-90, 8, auf) * (1 - naeher) if auf < 1 else seite * 8 * (1 - naeher), 0)
            h.ort = (x - seite * .75 * (1 - naeher), 0, .6 * (1 - naeher))
    fahrt = [(1, (.2, .2, .8), 18.5, 27, -8), (150, (.3, -.5, .8), 21.5, 26, -3), (236, (.1, -.3, 0), 28.5, 23, 0), (285, *TOTALE)]
    return 300, fahrt, ablauf


def szene_3():
    """F5 kopiert drei Fotos, F6 verschiebt eine Datei."""
    Ding("fenster", B, H, radius=.14, dicke=.16, kante=.02)
    flach = lambda n, b=SPALTE, h=ZEILE, **k: Ding(n, b, h, radius=.001, dicke=.003, kante=.0005, **k)
    y = lambda i: ZEILE0 + ZEILE * i + ZEILE / 2
    xl, xr = SEITE + SPALTE / 2, SEITE + SPALTE * 1.5
    blau = [flach(f"blau{i}") for i in range(3)]
    sl, sr = [flach(n, h=28) for n in ("status_links", "status_l1", "status_l8")], [flach(n, h=28) for n in ("status_rechts", "status_r7")]
    leer, notiz = flach("leer678", h=96), flach("notizen_blau")
    rest = [flach("z7a", bild2="z7b"), flach("z8a", bild2="z8b")]
    kopie = [Ding(f"blau{i}", SPALTE, ZEILE, f"weiss{i}", .002, .05, .001, "#d5dbe6") for i in range(3)]
    stueck = Ding("notizen_blau", SPALTE, ZEILE, "notizen_weiss", .002, .05, .001, "#d5dbe6")
    t5, t6 = (Ding(n, 115, 115, radius=.22, dicke=.5, kante=.07, seite="#e9e5e3", rau=.5) for n in ("taste", "taste6"))
    d5, d6 = Ding("dialog", 520, 160, "dialog_klick", .14, .1, .02), Ding("dialog6", 520, 200, "dialog6_klick", .14, .1, .02)

    def ablauf(f):
        for i in range(3):
            blau[i].ort, blau[i].an = lage(xl, y(3 + i)), 28 + 6 * i <= f < 170
            kopie[i].an = f >= 104 + 6 * i
            t = hops(kopie[i], f, 104 + 6 * i, 40, lage(xl, y(3 + i), .005), lage(xr, y(3 + i), .005), 1.5, (12, 4, 0))
            kopie[i].mix = weich((t - .62) / .38)
        for s, von, bis in ((sl[0], 34, 170), (sl[1], 170, 236), (sl[2], 236, 999)):
            s.ort, s.an = lage(xl, 694), von <= f < bis
        for s, von, bis in ((sr[0], 156, 270), (sr[1], 270, 999)):
            s.ort, s.an = lage(xr, 694), von <= f < bis
        tastendruck(t5, f, 36, 54, 60, (-1.9, -1.25, 1.25))
        auftritt(d5, f, 72, 98, (-1.1, .35, 1.25))
        d5.mix = float(f >= 92)
        notiz.ort, notiz.an = lage(xl, y(6)), 170 <= f < 236
        tastendruck(t6, f, 172, 188, 194, (-1.9, -2.0, 1.25))
        auftritt(d6, f, 204, 228, (-1.1, .1, 1.25))
        d6.mix = float(f >= 222)
        leer.ort, leer.an = lage(xl, y(7), .003), f >= 236
        stueck.an = f >= 236
        stueck.mix = weich((hops(stueck, f, 236, 36, lage(xl, y(6), .006), lage(xr, y(6), .005), 1.4, (12, 4, 0)) - .62) / .38)
        for i, r in enumerate(rest):
            s = anteil(f, 246 + 3 * i, 264 + 3 * i)
            r.ort, r.mix, r.an = lage(xl, y(7 + i - s), .005), s, f >= 236
    fahrt = [(1, *TOTALE), (28, (-1.9, .6, 0), 14, 33, -12), (102, (-1.1, .3, 0), 15.2, 30, -8), (150, (.7, .5, 0), 17, 30, 6),
             (184, (-1.0, 0, 0), 15.8, 31, -6), (232, (-.9, 0, 0), 16, 30, -5), (274, (.5, 0, 0), 18.5, 28, 4), (306, *TOTALE)]
    return 312, fahrt, ablauf


def szene_4():
    """Suche: Mit jedem Chip fallen unpassende Dateien aus der Liste."""
    Ding("suche_leer", B, H, radius=.14, dicke=.16, kante=.02)
    reihen = [Ding(f"sr{i}", 540, ZEILE, radius=.002, dicke=.04, kante=.001) for i in range(9)]
    breiten = [breite(f"chip{i}") for i in (1, 2, 3)]
    chips = [Ding(f"chip{i + 1}", b, 32, radius=.15, dicke=.05, seite="#a9c4ef") for i, b in enumerate(breiten)]
    faellt = {0: 0, 1: 0, 8: 0, 7: 1, 6: 2}              # Zeile → Chip, der sie aussortiert
    ankunft = (50, 98, 146)
    platzx = [212 + sum(breiten[:i]) + 10 * i + b / 2 for i, b in enumerate(breiten)]
    yz = lambda i: 244 + 32 + ZEILE * i + ZEILE / 2

    def ablauf(f):
        for i, c in enumerate(chips):
            t = anteil(f, ankunft[i] - 20, ankunft[i])
            ziel = lage(platzx[i], 160, .06)
            c.an = f >= ankunft[i] - 20
            c.ort = misch((ziel[0] + 1.2, ziel[1] + .8, 4.5), ziel, t)
            c.dreh = tuple(w * (1 - t) for w in (25, -20, 14))
        for i, r in enumerate(reihen):
            start = ankunft[faellt[i]] + 4 + 3 * (i % 4) if i in faellt else 9999
            zeile = i - sum(anteil(f, ankunft[c] + 16, ankunft[c] + 32) for j, c in faellt.items() if j < i and faellt.get(i, 9) > c)
            t = max((f - start) / 34, 0)
            r.an = t < 1
            x, yy, _ = lage(461, yz(zeile))
            r.ort = (x + 2.6 * t, yy - 7.5 * t * t, .003 + 4.2 * t * (1 - t) + .5 * t)
            r.dreh = (40 * t, 25 * t, (-26 if i % 2 else 18) * t)
    fahrt = [(1, *TOTALE), (28, (-1.3, .5, 0), 14.4, 31, -9), (180, (-1.0, .5, 0), 14.8, 29, -3), (222, *TOTALE)]
    return 232, fahrt, ablauf


def szene_5():
    """Sammelablage: aus drei Ordnern sammeln, gemeinsam ablegen."""
    ganz = [Ding(f"ab{i}", B, H, radius=.14, dicke=.16, kante=.02) for i in (1, 2, 3, 4)]
    wechsel = (0, 78, 124, 168, 999)
    quelle = (3, 2, 2)                                    # Listenzeile im jeweiligen Ordner
    start = (40, 86, 132)
    platzx = (410, 592, 774)
    ablage = [Ding(f"samm{i}", 170, 42, radius=.08, dicke=.06) for i in range(3)]
    kopien = [Ding(f"samm{i}", 170, 42, radius=.08, dicke=.06) for i in range(3)]
    zeilen = [Ding(f"rr{i}", 540, ZEILE, radius=.001, dicke=.003, kante=.0005) for i in range(3)]
    reihe = (0, 2, 1)                                     # Foto_02, Plan_B, Grafik_A nach Namen sortiert
    kop = Ding("kop", 140, 36, "kop_klick", radius=.07, dicke=.03, kante=.006, seite="#0a55c4")
    z = Zeiger(.5)
    y = lambda i: ZEILE0 + ZEILE * i + ZEILE / 2
    knopf = lage(1026, 662, .035)

    def ablauf(f):
        for i, g in enumerate(ganz):
            g.an = wechsel[i] <= f < wechsel[i + 1]
        hand = None
        for i in range(3):
            von, nach = lage(310, y(quelle[i]), .05), lage(platzx[i], 662, .06)
            hops(ablage[i], f, start[i], 28, von, nach, 1.3, (10, -6, -6))
            ablage[i].an = f >= start[i]
            if start[i] <= f <= start[i] + 28:
                hand = ablage[i].ort
            s = 190 + 7 * i
            ziel = lage(840, y(3 + reihe[i]), .05)
            hops(kopien[i], f, s, 34, nach, ziel, 1.6, (12, 5, 5))
            kopien[i].an = s <= f < s + 34
            zeilen[reihe[i]].ort, zeilen[reihe[i]].an = lage(SEITE + SPALTE + 270, y(3 + reihe[i])), f >= s + 34
        kop.ort, kop.mix = (knopf[0], knopf[1], knopf[2] - .02 * (anteil(f, 180, 183) - anteil(f, 186, 190))), float(181 <= f < 189)
        frei = [(1, (1.5, -3, 1.2)), (38, (-2.9, 1.0, .5))]
        for i in range(3):
            unten = lage(platzx[i] + 40, 662, .4)
            frei.append((start[i] + 28, unten))
            frei.append((start[i + 1] - 2, lage(350, y(quelle[i + 1]), .5)) if i < 2 else (164, lage(900, 420, .6)))
        frei += [(170, lage(900, 420, .6)), (180, (knopf[0] + .1, knopf[1], .25)), (190, (knopf[0] + .1, knopf[1], .25)), (214, (knopf[0] + 1.2, knopf[1] - 2.6, .8))]
        z.ort = (hand[0] + .4, hand[1], hand[2] + .25) if hand else weg(f, frei)[0]
    fahrt = [(1, *TOTALE), (30, (-1.7, -.4, 0), 17.2, 31, -6), (150, (-.9, -.6, 0), 17.6, 30, 0), (184, (1.5, -.7, 0), 17.4, 30, 7), (214, (1.2, -.3, 0), 18.5, 29, 5), (246, *TOTALE)]
    return 254, fahrt, ablauf


def szene_6():
    """Umbenennen: Das Datum dreht sich um und rastet vorn ein."""
    Ding("umb", 780, 520, radius=.14, dicke=.16, kante=.02)
    dat = [Ding(f"dat_a{i}", 150, 44, f"dat_b{i}", .06, .07, seite="#9c1c08") for i in range(4)]
    rest = [Ding(f"rest_a{i}", 130, 44, f"rest_b{i}", .06, .07) for i in range(4)]
    ok = Ding("umb_ok", 130, 36, "umb_ok_klick", .07, .03, .006, "#0a55c4")

    def ablauf(f):
        for i in range(4):
            y = 2.6 - (190 + 62 * i + 22) / 100
            s = 44 + 17 * i
            t = hops(dat[i], f, s, 38, (2.17, y, .07), (.85, y, .07), .95, (0, 0, 0))
            w = weich(t)
            dat[i].dreh = (wende(w), 0, 0)
            dat[i].mix = float(w >= WENDE)
            rest[i].ort, rest[i].mix = (misch(.75, 2.27, weich((t - .1) / .8)), y, .07), weich((t - .35) / .3)
        druck = anteil(f, 146, 149) - anteil(f, 152, 156)
        ok.ort, ok.mix = (2.95, 2.6 - 4.78, .035 - .02 * druck), float(147 <= f < 155)
    nah, weit = ((.2, -.1, 0), 13.4, 29, -8), ((0, -.55, 0), 18.5, 23, 0)
    fahrt = [(1, *weit), (34, *nah), (138, (.5, -.2, 0), 13.6, 28, 4), (176, *weit)]
    return 186, fahrt, ablauf


def szene_7():
    """Vergleichen: Nach dem Synchronisieren sind alle Zeilen gleich."""
    Ding("ver", 900, 560, radius=.14, dicke=.16, kante=.02)
    reihen = [Ding(f"vz{i}", 838, 44, f"vn{i}", .002, .04, .001) for i in range(4)]
    summe = Ding("summe2", 838, 30, radius=.001, dicke=.003, kante=.0005)
    syn = Ding("syn", 160, 36, "syn_klick", .07, .03, .006, "#0a55c4")
    frage = Ding("frage", 520, 160, "frage_klick", .14, .1, .02)

    def ablauf(f):
        druck = anteil(f, 40, 43) - anteil(f, 46, 50)
        syn.ort, syn.mix = (3.4, 2.8 - 5.18, .035 - .02 * druck), float(41 <= f < 49)
        auftritt(frage, f, 50, 80, (.4, -.5, 1.25))
        frage.mix = float(f >= 74)
        for i, r in enumerate(reihen):
            y = 2.8 - 1.91 - .44 * i
            t = min(max((f - 90 - 9 * i) / 36, 0), 1)
            w = weich(t)
            b = math.sin(math.pi * w)
            # Richtung zeigt, wohin kopiert wird: drei nach rechts, Notizen nach links
            r.ort = ((-.7 if i == 3 else .7) * b, y, .003 + .62 * b)
            r.dreh = (wende(w), 0, 0)
            r.mix = float(w >= WENDE)
        summe.ort, summe.an = (0, 2.8 - .99, FLACH), f >= 146
    weit = ((0, -.6, 0), 20, 23, 0)
    fahrt = [(1, *weit), (34, (.3, -.2, 0), 15.8, 28, 7), (140, (0, 0, 0), 15.8, 28, -4), (176, *weit)]
    return 186, fahrt, ablauf


def szene_8():
    """Schluss: Das Fenster klappt zum App-Icon zusammen."""
    halb = [Ding("halb_links", 735, 760, radius=.14, dicke=.16), Ding("halb_rechts", 545, 760, radius=.14, dicke=.16)]
    icon = Ding("icon", 320, 320, radius=.712, dicke=.28, kante=.02, seite="#d9d3d1")

    def ablauf(f):
        t = anteil(f, 8, 40)
        g = misch(1, .2, t)
        kante = misch((.95, 0, 0), (0, .95, .9), t)
        for h, breite, seite in ((halb[0], 3.675, 1), (halb[1], 2.725, -1)):
            w = 90 * t
            h.gross, h.dreh, h.an = g, (0, seite * w, 0), f < 38
            h.ort = (kante[0] - seite * g * breite * math.cos(math.radians(w)), kante[1], kante[2] + g * breite * math.sin(math.radians(w)))
        auf = ueber((f - 38) / 24)
        icon.an, icon.gross = f >= 38, .45 + .55 * auf
        icon.ort, icon.dreh = (0, .95, .9), (0, -90 * (1 - auf), 0)
    return 130, [(1, *TOTALE), (58, (0, 0, .4), 17.5, 24, 0)], ablauf


def baue(nummer, zeiten=None):
    dinge.clear()
    s = bausteine.neu()
    anzahl, fahrt, ablauf = globals()[f"szene_{nummer}"]()
    ziel = bpy.data.objects.new("ziel", None)
    d = bpy.data.cameras.new("kamera")
    k = bpy.data.objects.new("kamera", d)
    s.collection.objects.link(ziel)
    s.collection.objects.link(k)
    s.camera = k
    d.lens, d.dof.use_dof, d.dof.focus_object, d.dof.aperture_fstop = 62, True, ziel, .5
    c = k.constraints.new("TRACK_TO")
    c.target, c.track_axis, c.up_axis = ziel, "TRACK_NEGATIVE_Z", "UP_Y"
    for bild, f in enumerate(zeiten or range(1, anzahl + 1), 1):
        punkt, abstand, neigung, drehung = weg(f, fahrt)
        n, w = math.radians(neigung), math.radians(drehung)
        ziel.location = punkt
        k.location = Vector(punkt) + abstand * Vector((math.sin(w) * math.sin(n) * 1.2, -math.sin(n), math.cos(n)))
        for o in (ziel, k):
            o.keyframe_insert("location", frame=bild)
        ablauf(f)
        for o in dinge:
            o.merke(bild)
    umgebung()
    ausgabe(a.prozent, a.samples)
    # Bei Ruhephasen sind das erste und letzte Bild schon da und dienen nur der Bewegungsunschärfe
    s.frame_start, s.frame_end = (2, len(zeiten) - 1) if zeiten else (1, anzahl)
    return s, anzahl


for n in map(int, a.szenen.split(",")):
    if a.ruhe:
        for i, phase in enumerate(RUHE.get(n, []), 1):
            s, _ = baue(n, ruhebilder(phase))
            ordner = ZIEL / f"szene_{n}/ruhe_{i}"
            if not a.weiter:
                shutil.rmtree(ordner, ignore_errors=True)
            ordner.mkdir(parents=True, exist_ok=True)
            s.render.use_overwrite = not a.weiter
            s.render.filepath = str(ordner / "ruhe_")
            bpy.ops.render.render(animation=True)
            print(f"RUHE {n}.{i}", flush=True)
        continue
    s, anzahl = baue(n)
    ordner = ZIEL / f"szene_{n}"
    t0 = time.time()
    if a.bilder:
        ordner.mkdir(parents=True, exist_ok=True)
        for f in map(int, a.bilder.split(",")):
            if f <= anzahl:
                s.frame_set(f)
                s.render.filepath = str(ordner / f"probe_{f:04d}")
                bpy.ops.render.render(write_still=True)
    else:
        if not a.weiter:
            shutil.rmtree(ordner, ignore_errors=True)
        ordner.mkdir(parents=True, exist_ok=True)
        s.render.use_overwrite = not a.weiter
        s.render.filepath = str(ordner / "bild_")
        bpy.ops.render.render(animation=True)
    print(f"SZENE {n}: {anzahl} Bilder, {time.time() - t0:.0f} s", flush=True)
