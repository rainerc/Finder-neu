"""Testszene „F5 kopiert“ (6 Sekunden, 30 Bilder/s) für Blender 5.

Aufruf:
  blender -b --factory-startup -P video/szene_f5.py -- [--sprache de] [--bilder 1,60,120]
          [--prozent 100] [--samples 64]
Ohne --bilder werden alle 180 Bilder gerendert. 100 % = 1920 × 1080, 200 % = 4K.
Ergebnis: build/video/f5/<sprache>/
"""
import argparse
import math
import pathlib
import sys
import time

import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bausteine
from bausteine import *

p = argparse.ArgumentParser()
p.add_argument("--sprache", default="de")
p.add_argument("--bilder", default="")
p.add_argument("--prozent", type=int, default=100)
p.add_argument("--samples", type=int, default=64)
p.add_argument("--ziel", default="")
a = p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
bausteine.EBENEN = WURZEL / "build/video/ebenen" / a.sprache
szene = bausteine.neu()
ZIEL = pathlib.Path(a.ziel) if a.ziel else WURZEL / "build/video/f5" / a.sprache
ZIEL.mkdir(parents=True, exist_ok=True)

LETZTES = 180


# --- Fenster und Überlagerungen ------------------------------------------------
HOCH = .004                                   # Abstand flacher Überlagerungen
platte("fenster", B / 100, H / 100, .14, .16, .02, material("fenster", "fenster")[0])


def flach(name, x, y, b, h, von):
    o = platte(name, b / 100, h / 100, .001, .003, .0005, material(name, name)[0])
    mx, my = ort(x + b / 2, y + h / 2)
    o.location = (mx, my, HOCH)
    sichtbar(o, von)
    return o


AUSWAHL = (10, 16, 22)
zeilen_y = [ZEILE0 + ZEILE * (3 + i) for i in range(3)]
for i in range(3):
    flach(f"blau{i}", SEITE, zeilen_y[i], SPALTE, ZEILE, AUSWAHL[i])
flach("status_links", SEITE, 680, SPALTE, 28, AUSWAHL[1])
START = [86, 93, 100]
DAUER = 44
flach("status_rechts", SEITE + SPALTE, 680, SPALTE, 28, START[2] + DAUER)

# Die drei Kopien: lösen sich blau, landen weiß
kopien = []
for i in range(3):
    m, misch = material(f"kopie{i}", f"blau{i}", f"weiss{i}")
    o = platte(f"kopie{i}", SPALTE / 100, ZEILE / 100, .05, .05, .006, m, "#d5dbe6")
    sichtbar(o, START[i])
    kopien.append((o, misch))

dialog = platte("dialog", 5.2, 1.6, .14, .10, .02, material("dialog", "dialog", "dialog_klick")[0])
dialog_misch = dialog.data.materials[0].node_tree.nodes["Mix"].inputs[0]
sichtbar(dialog, 46, 86)
taste = platte("taste", 1.15, 1.15, .22, .5, .07, material("taste", "taste", rau=.5)[0], "#e9e5e3")
sichtbar(taste, 18, 74)

# --- Bewegung, Bild für Bild ---------------------------------------------------
ziel = bpy.data.objects.new("ziel", None)
szene.collection.objects.link(ziel)
kdaten = bpy.data.cameras.new("kamera")
kamera = bpy.data.objects.new("kamera", kdaten)
szene.collection.objects.link(kamera)
szene.camera = kamera
kdaten.lens = 62
kdaten.dof.use_dof = True
kdaten.dof.focus_object = ziel
kdaten.dof.aperture_fstop = .42
folge = kamera.constraints.new("TRACK_TO")
folge.target, folge.track_axis, folge.up_axis = ziel, "TRACK_NEGATIVE_Z", "UP_Y"

# Bild, Blickpunkt (x, y), Abstand, Neigung, Drehung
FAHRT = [(1, (-2.0, .6), 13.6, 33, -13), (84, (-1.1, .3), 15.2, 30, -8), (138, (.9, .6), 17.0, 30, 7), (176, (0, -.75), 27.5, 22, 0), (180, (0, -.75), 27.5, 22, 0)]


def stand(f):
    for (f0, z0, *w0), (f1, z1, *w1) in zip(FAHRT, FAHRT[1:]):
        if f <= f1:
            t = anteil(f, f0, f1)
            return [u + (v - u) * t for u, v in zip((*z0, *w0), (*z1, *w1))]


for f in range(1, LETZTES + 1):
    x, y, abstand, neigung, drehung = stand(f)
    n, d = math.radians(neigung), math.radians(drehung)
    ziel.location = (x, y, 0)
    kamera.location = Vector((x, y, 0)) + abstand * Vector((math.sin(d) * math.sin(n) * 1.2, -math.sin(n), math.cos(n)))
    for o in (ziel, kamera):
        o.keyframe_insert("location", frame=f)

    for i, (o, misch) in enumerate(kopien):
        t = (f - START[i]) / DAUER
        fort = weich(t)
        von, nach = ort(SEITE + SPALTE / 2, zeilen_y[i] + ZEILE / 2), ort(SEITE + SPALTE * 1.5, zeilen_y[i] + ZEILE / 2)
        bogen = math.sin(math.pi * fort)
        o.location = (von[0] + (nach[0] - von[0]) * fort, von[1], .005 + 1.5 * bogen)
        o.rotation_euler = (math.radians(12) * bogen, math.radians(4) * math.sin(2 * math.pi * fort), 0)
        misch.default_value = weich((t - .62) / .38)
        o.keyframe_insert("location", frame=f)
        o.keyframe_insert("rotation_euler", frame=f)
        misch.keyframe_insert("default_value", frame=f)

    auf, zu = ueber((f - 46) / 14), anteil(f, 76, 86)
    g = max(.02, .75 + .25 * auf - .12 * zu)
    dialog.scale = (g, g, g)
    dialog.location = (-1.1, .35 - 1.2 * (1 - auf), 1.25 * auf - 1.1 * zu + .12)
    dialog.keyframe_insert("scale", frame=f)
    dialog.keyframe_insert("location", frame=f)
    dialog_misch.default_value = 1 if f >= 71 else 0
    dialog_misch.keyframe_insert("default_value", frame=f)

    rein, raus = ueber((f - 18) / 16), anteil(f, 52, 74)
    druck = anteil(f, 37, 41) - anteil(f, 43, 49)
    taste.location = (-1.9 - .3 * raus, -1.25 - 5.0 * (1 - rein) - 5.5 * raus, 1.25 - .42 * druck + .5 * raus)
    taste.rotation_euler = (math.radians(14), 0, math.radians(-5))
    taste.keyframe_insert("location", frame=f)

# --- Umgebung ------------------------------------------------------------------
umgebung()

# --- Ausgabe -------------------------------------------------------------------
ausgabe(a.prozent, a.samples)
r = szene.render
szene.frame_start, szene.frame_end = 1, LETZTES

if a.bilder:
    for f in map(int, a.bilder.split(",")):
        szene.frame_set(f)
        r.filepath = str(ZIEL / f"probe_{f:04d}")
        t0 = time.time()
        bpy.ops.render.render(write_still=True)
        print(f"BILD {f}: {time.time() - t0:.1f} s", flush=True)
else:
    r.filepath = str(ZIEL / "bild_")
    t0 = time.time()
    bpy.ops.render.render(animation=True)
    print(f"GESAMT {LETZTES} Bilder: {time.time() - t0:.1f} s", flush=True)
