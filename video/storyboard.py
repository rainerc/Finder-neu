"""Storyboard: ein Standbild je Szene (Szene 3 liefert szene_f5.py).

Aufruf:  blender -b --factory-startup -P video/storyboard.py -- [--nur 1,4] [--prozent 100]
Ergebnis: build/video/storyboard/szene_<n>.png
"""
import argparse
import math
import pathlib
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bausteine
from bausteine import *

p = argparse.ArgumentParser()
p.add_argument("--nur", default="1,2,4,5,6,7,8")
p.add_argument("--prozent", type=int, default=100)
p.add_argument("--samples", type=int, default=64)
a = p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
ZIEL = WURZEL / "build/video/storyboard"
ZIEL.mkdir(parents=True, exist_ok=True)


def teil(bild, b, h, ort3, dreh=(0, 0, 0), radius=.07, dicke=.07, seite="#dedcdb"):
    """Platte mit Ebene; Maße in Punkten, Drehung in Grad."""
    o = platte(bild, b / 100, h / 100, radius, dicke, .01, material(bild, bild)[0], seite)
    o.location = ort3
    o.rotation_euler = [math.radians(w) for w in dreh]
    return o


def kamera(ziel, abstand, neigung, drehung, blende=.42):
    z = bpy.data.objects.new("ziel", None)
    bausteine.szene.collection.objects.link(z)
    z.location = ziel
    d = bpy.data.cameras.new("kamera")
    k = bpy.data.objects.new("kamera", d)
    bausteine.szene.collection.objects.link(k)
    bausteine.szene.camera = k
    d.lens, d.dof.use_dof, d.dof.focus_object, d.dof.aperture_fstop = 62, True, z, blende
    n, w = math.radians(neigung), math.radians(drehung)
    k.location = Vector(ziel) + abstand * Vector((math.sin(w) * math.sin(n) * 1.2, -math.sin(n), math.cos(n)))
    c = k.constraints.new("TRACK_TO")
    c.target, c.track_axis, c.up_axis = z, "TRACK_NEGATIVE_Z", "UP_Y"


def zeiger(ort3, gross=.62):
    """Mauszeiger als schwarze Platte mit weißem Rand."""
    form = [(0, 0), (0, -1), (.23, -.79), (.38, -1.13), (.54, -1.06), (.39, -.73), (.7, -.71)]
    for rand, hoch, farbe in ((.07, 0, "#ffffff"), (0, .02, "#151414")):
        mx, my = .25, -.6
        pkt = [(x + (x - mx) * rand * 2.6, y + (y - my) * rand * 2.6) for x, y in form]
        n = len(pkt)
        netz = bpy.data.meshes.new("zeiger")
        netz.from_pydata([(x * gross, y * gross, z) for z in (hoch, hoch - .05) for x, y in pkt], [],
                         [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)])
        netz.materials.append(material("zeiger", farbe=farbe)[0])
        o = bpy.data.objects.new("zeiger", netz)
        o.location = ort3
        bausteine.szene.collection.objects.link(o)


def s1():
    """Finder bisher: lose Fenster verdecken sich, die Datei muss zwischen ihnen durch."""
    teil("los_d", 560, 400, (3.6, 1.9, .1), (0, 0, -3), .12, .12)
    teil("los_a", 560, 400, (-2.7, 1.15, .5), (0, 0, 2.5), .12, .12)
    teil("los_b", 560, 400, (2.1, -.45, 1.1), (0, 0, -2), .12, .12)
    teil("los_c", 560, 400, (-.9, -2.3, 1.8), (0, 0, 3), .12, .12)
    teil("stueck_foto", 190, 44, (-.45, 1.0, 2.7), (8, -5, -7))
    zeiger((.15, .97, 2.95))
    kamera((.2, -.1, .8), 19.8, 27, -6, .6)


def s2():
    """Die beiden richtigen Fenster rücken zusammen und werden eins."""
    teil("halb_links", 735, 760, (-3.0, 0, .25), (0, 7, 0), .14, .16)
    teil("halb_rechts", 545, 760, (3.95, 0, .25), (0, -9, 0), .14, .16)
    kamera((.1, -.2, 0), 28.5, 24, 0, .6)


def s4():
    """Suche: Chips schweben über dem Feld, Unpassendes fällt weg."""
    teil("suche", B, H, (0, 0, 0), radius=.14, dicke=.16)
    y = ort(0, 160)[1]
    for n, b, x, z, d in (("chip1", 168, 212, .05, 0), ("chip2", 92, 388, .05, 0), ("chip3", 216, 488, .55, 5)):
        teil(n, b, 32, (ort(x + b / 2, 0)[0], y + z * .1, z), (d, -d, d * .6), .15, .05, "#a9c4ef")
    for i, (x, yy, z, d) in enumerate(((2.3, -1.2, 1.5, (14, 10, -9)), (1.7, -2.35, 1.0, (18, -8, 6)), (2.9, -3.2, .5, (12, 14, -14)))):
        teil(f"weg{i}", 545, 32, (x, yy, z), d, .05, .05)
    kamera((-.9, .35, 0), 15.2, 30, -8)


def s5():
    """Sammelablage: zwei Dateien liegen, die dritte kommt an."""
    teil("ablage", B, H, (0, 0, 0), radius=.14, dicke=.16)
    y = ort(0, 662)[1]
    teil("st0", 170, 42, (ort(410, 0)[0], y, .06), radius=.08, dicke=.06)
    teil("st1", 170, 42, (ort(592, 0)[0], y, .06), radius=.08, dicke=.06)
    teil("st2", 170, 42, (ort(800, 0)[0], y + 1.15, 1.3), (12, -8, -8), .08, .06)
    zeiger((ort(850, 0)[0], y + 1.12, 1.5), .5)
    kamera((-.1, -1.6, 0), 16.2, 32, 7)


def s6():
    """Umbenennen: Das Datum wandert nach vorn."""
    teil("umbenennen", 780, 460, (0, 0, 0), radius=.14, dicke=.16)
    for i in range(4):
        y = 2.3 - (190 + 62 * i + 22) / 100
        x = -3.9 + 4.0
        if i < 2:
            teil(f"dat{i}", 120, 44, (x + .6, y, .07), radius=.06, dicke=.07, seite="#9c1c08")
            teil(f"rest{i}", 130, 44, (x + 1.88, y, .07), radius=.06)
        else:
            # Zeile 3: Datum im Flug, Zeile 4: hebt gerade am alten Platz hinten ab
            teil(f"dat{i}", 120, 44, (x + (1.15 if i == 2 else 2.25), y - .1, .5 if i == 2 else .3), (6, 12 if i == 2 else -10, -4), .06, .07, "#9c1c08")
            teil(f"rest{i}", 130, 44, (x + (1.75 if i == 2 else .85), y, .07), radius=.06)
    kamera((.1, -.15, 0), 13.6, 29, -7)


def s7():
    """Vergleichen: Unterschiede heben sich ab und wandern zur neueren Seite."""
    teil("vergleich", 900, 560, (0, 0, 0), radius=.14, dicke=.16)
    oben = 2.8 - 1.91
    for i, dx, z in ((1, .95, .34), (2, .45, .22)):
        teil(f"vz{i}", 838, 44, (dx, oben - .44 * i - z * .45, z), (0, 0, 0), .05, .05)
    kamera((.25, -.1, 0), 16.6, 28, 7)


def s8():
    """Schluss: das App-Icon."""
    teil("icon", 320, 320, (0, .95, .9), (0, 0, 0), .712, .28, "#d9d3d1")
    kamera((0, -.35, .4), 17.5, 24, 0, 1)


for n in map(int, a.nur.split(",")):
    bausteine.neu()
    globals()[f"s{n}"]()
    umgebung()
    ausgabe(a.prozent, a.samples)
    r = bausteine.szene.render
    r.use_motion_blur = False
    r.filepath = str(ZIEL / f"szene_{n}")
    bpy.ops.render.render(write_still=True)
    print(f"SZENE {n} fertig", flush=True)
