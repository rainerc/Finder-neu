"""Gemeinsame Bausteine der 3D-Szenen: Platten, Material, Licht, Ausgabe."""
import math
import pathlib

import bpy
from mathutils import Vector

WURZEL = pathlib.Path(__file__).resolve().parent.parent
EBENEN = WURZEL / "build/video/ebenen/de"      # setzt die Szene je nach Sprache

# Maße wie in oberflaeche.py, 100 Punkte = 1 Einheit
B, H, SEITE, SPALTE, ZEILE0, ZEILE = 1280, 760, 190, 545, 158, 32
szene = None


def neu():
    """Leere Szene anlegen."""
    global szene
    bpy.ops.wm.read_factory_settings(use_empty=True)
    szene = bpy.context.scene
    return szene


def ort(x, y):
    """Punkt in der Oberfläche (links oben = 0,0) → Ort in der Szene."""
    return (x - B / 2) / 100, (H / 2 - y) / 100


def linear(hexwert):
    w = [int(hexwert[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [*(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in w), 1]


def material(name, bild=None, bild2=None, farbe="#f3f2f2", rau=.55, leucht=.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, v = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    b.inputs["Roughness"].default_value = rau
    b.inputs["Base Color"].default_value = linear(farbe)
    b.inputs["Specular IOR Level"].default_value = .18
    misch = None
    if bild:
        def textur(datei):
            t = n.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(str(EBENEN / f"{datei}.png"), check_existing=True)
            t.interpolation = "Cubic"
            t.extension = "EXTEND"
            return t.outputs["Color"]
        quelle = textur(bild)
        if bild2:
            mix = n.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            misch = mix.inputs[0]
            misch.default_value = 0
            v.new(quelle, mix.inputs[6])
            v.new(textur(bild2), mix.inputs[7])
            quelle = mix.outputs[2]
        v.new(quelle, b.inputs["Base Color"])
        if leucht:
            v.new(quelle, b.inputs["Emission Color"])
            b.inputs["Emission Strength"].default_value = leucht
    return m, misch


def platte(name, b, h, radius, dicke, kante, mat, seite="#dedcdb"):
    """Abgerundete Platte mit gebrochener Kante, Oberseite bei z = 0."""
    def umriss(einzug, z):
        r = max(radius - einzug, .001)
        x, y = b / 2 - einzug - r, h / 2 - einzug - r
        pkt = []
        for mx, my, w0 in ((x, y, 0), (-x, y, 90), (-x, -y, 180), (x, -y, 270)):
            for i in range(13):
                w = math.radians(w0 + 90 * i / 12)
                pkt.append((mx + r * math.cos(w), my + r * math.sin(w), z))
        return pkt
    ringe = [umriss(kante, 0), umriss(kante * .3, -kante * .3), umriss(0, -kante), umriss(0, -dicke)]
    n = len(ringe[0])
    flaechen = [tuple(range(n)), tuple(reversed(range(3 * n, 4 * n)))]
    for k in range(3):
        flaechen += [(k * n + i, (k + 1) * n + i, (k + 1) * n + (i + 1) % n, k * n + (i + 1) % n) for i in range(n)]
    netz = bpy.data.meshes.new(name)
    netz.from_pydata([q for r in ringe for q in r], [], flaechen)
    uv = netz.uv_layers.new()
    for s in netz.loops:
        q = netz.vertices[s.vertex_index].co
        uv.data[s.index].uv = (q.x / b + .5, q.y / h + .5)
    netz.materials.append(mat)
    netz.materials.append(material(name + "-kante", farbe=seite)[0])
    for i, f in enumerate(netz.polygons):
        f.material_index = 0 if i == 0 else 1
        f.use_smooth = i > 1
    o = bpy.data.objects.new(name, netz)
    szene.collection.objects.link(o)
    return o


def weich(t):
    t = min(max(t, 0), 1)
    return t * t * t * (t * (6 * t - 15) + 10)


def anteil(f, von, bis):
    return weich((f - von) / (bis - von))


def ueber(t):
    """Weich ankommen mit leichtem Überschwingen."""
    t = min(max(t, 0), 1) - 1
    return 1 + 2.2 * t ** 3 + 1.2 * t ** 2


def sichtbar(o, von, bis=None):
    """Objekt nur in den Bildern von … bis (ausschließlich) zeigen."""
    for f, versteckt in ((0, True), (von, False), (bis, True)):
        if f is not None:
            o.hide_render = versteckt
            o.keyframe_insert("hide_render", frame=f)


def flaeche(name, ortv, groesse, watt, farbe=(1, 1, 1)):
    l = bpy.data.lights.new(name, "AREA")
    l.shape, l.size, l.energy, l.color = "DISK", groesse, watt, farbe
    o = bpy.data.objects.new(name, l)
    szene.collection.objects.link(o)
    o.location = ortv
    o.rotation_euler = (-Vector(ortv)).to_track_quat("-Z", "Y").to_euler()


def umgebung():
    boden = platte("boden", 160, 160, .1, .1, .01, material("boden", farbe="#f3f2f2", rau=.9)[0])
    boden.location.z = -1.1


    flaeche("haupt", (-9, 7, 13), 7, 1480, (1, .985, .965))
    flaeche("kante", (11, 9, 5), 4, 260, (.94, .97, 1))
    welt = bpy.data.worlds.new("welt")
    szene.world = welt
    welt.use_nodes = True
    hg = welt.node_tree.nodes.get("Background") or welt.node_tree.nodes.new("ShaderNodeBackground")
    hg.inputs[0].default_value = (1, 1, 1, 1)
    hg.inputs[1].default_value = .56


def ausgabe(prozent=100, samples=64):
    szene.render.engine = "CYCLES"
    vor = bpy.context.preferences.addons["cycles"].preferences
    vor.compute_device_type = "METAL"
    vor.get_devices()
    for g in vor.devices:
        g.use = g.type == "METAL"
    c = szene.cycles
    c.device = "GPU"
    c.samples = samples
    c.use_adaptive_sampling = True
    c.use_denoising = True
    c.denoiser = "OPENIMAGEDENOISE"
    c.max_bounces = 5
    r = szene.render
    r.resolution_x, r.resolution_y, r.resolution_percentage = 1920, 1080, prozent
    r.fps = 30
    r.use_motion_blur = True
    r.motion_blur_shutter = .25
    r.use_persistent_data = True
    r.image_settings.file_format = "PNG"
    szene.view_settings.view_transform = "Standard"
