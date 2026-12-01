"""The hoof plow (pick tier 3, the top tier), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/hoof_plow/build.py

Writes godot/models/hoof_plow.glb (for the game) and blender/hoof_plow/preview.png (front, side,
top and three-quarter views), and prints each part's measured size in cm to check against parts.json.

Axes: the cutting edge runs along X through the origin, the shaft runs along +Y, and the red
mouldboard rises (+Z) from the cutting bar and curls forward (toward -Y) over the edge.
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "hoof_plow.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
WIDTH = 12.3                   # the blade and cutting bar, across X
BAR_D, BAR_H = 0.55, 0.36      # cutting bar: depth (Y) and height (Z)
BAR_BEVEL = 0.2                # how far back the sloped front face reaches at the bar's top
BEND_R, BEND_DEG = 2.7, 108    # mouldboard bend radius and how far round it goes
SHEET = 0.25                   # mouldboard thickness
SOCKET, SOCKET_R = 2.0, 0.7
HANDLE_Z = 1.2                 # height of the shaft's and crossbar's centre line
SHAFT_Y0, SHAFT_Y1, SHAFT_R = 1.4, 10.5, 0.55
BAR_Y, CROSS, CROSS_R = 10.7, 6.4, 0.55

# the mouldboard's middle starts in the middle of the bar's top, so its bend centre sits forward of that
BEND_C = Vector((0, BAR_D / 2 - BEND_R, BAR_H))     # (x, y, z) in cm

# ---------- helpers ----------


def srgb(hex_):
    """'#b3261e' -> a linear colour for Blender"""
    h = hex_.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c] + [1.0]


def material(name, hex_, rough, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = srgb(hex_)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    return m


def finish(bm, name, mat):
    """Turn a bmesh into a smooth-shaded object with one material"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(50))
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def lathe(name, profile, mat, sides=12):
    """Spin a profile [(y, radius), ...] (in cm) around the Y axis, like turning wood on a lathe"""
    bm = bmesh.new()
    rings = []
    for y, r in profile:
        rings.append([bm.verts.new((r * CM * math.cos(a), y * CM, r * CM * math.sin(a)))
                      for a in (2 * math.pi * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            quad = [a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]]
            if len({v.co.to_tuple(7) for v in quad}) >= 3:
                bm.faces.new(quad)
    return finish(bm, name, mat)


def strip(name, front, back, half_w, mat):
    """A shape pushed straight across X (like a length of moulding): `front` and `back` are matching
    lists of (y, z) points in cm, the two faces of the strip's cross-section; it runs from -half_w to
    +half_w. Every quad is built explicitly, so curved sections stay clean (no long thin n-gons)."""
    bm = bmesh.new()
    loop = [Vector(p) for p in front] + [Vector(p) for p in reversed(back)]   # round the section
    n = len(loop)
    sides = [[bm.verts.new((x * CM, p.x * CM, p.y * CM)) for p in loop] for x in (-half_w, half_w)]
    for k in range(n):                                       # the long faces, all the way round
        a, b = sides[0], sides[1]
        bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])
    m = len(front)
    for s in sides:                                          # each end, as quads from front to back
        for i in range(m - 1):
            bm.faces.new([s[i], s[i + 1], s[n - 2 - i], s[n - 1 - i]])
    return finish(bm, name, mat)


def blade_back_y(z):
    """Where the back (outside) of the mouldboard is, front to back, at height z (cm)"""
    r = BEND_R + SHEET / 2
    dz = z - BEND_C.z
    return BEND_C.y + math.sqrt(max(r * r - dz * dz, 0.0))


# ---------- the parts ----------


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    paint = material("red_paint", "#b3261e", 0.5)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)  # the game's steel (shapes.gd): full metal shows black in the dim barn
    wood = material("wood", "#c9a070", 0.85)

    # cutting bar: a flat strip with its front face sloped back, so the front bottom edge is sharp
    bar = strip("cutting_bar", [(0, 0), (BAR_D, 0)], [(BAR_BEVEL, BAR_H), (BAR_D, BAR_H)], WIDTH / 2, steel)

    # mouldboard: a bent sheet, from the bar's top round BEND_DEG degrees, curling forward (-Y)
    steps = 24
    inner, outer = [], []
    for i in range(steps + 1):
        a = math.radians(BEND_DEG) * i / steps
        d = Vector((math.cos(a), math.sin(a)))
        c = Vector((BEND_C.y, BEND_C.z))
        inner.append(tuple(c + d * (BEND_R - SHEET / 2)))    # the front (hollow) face
        outer.append(tuple(c + d * (BEND_R + SHEET / 2)))    # the back face
    mould = strip("mouldboard", inner, outer, WIDTH / 2, paint)

    # socket: a steel tube on the back of the blade; its front end is trimmed to follow the curve
    y_front = min(blade_back_y(HANDLE_Z + SOCKET_R * s) for s in (-1, 1)) - 0.05
    socket = lathe("socket", [(0, 0), (0, SOCKET_R), (SOCKET - 0.06, SOCKET_R),
                              (SOCKET, SOCKET_R - 0.06), (SOCKET, 0)], steel, 12)
    socket.data.transform(Matrix.Translation(Vector((0, y_front, HANDLE_Z)) * CM))
    for v in socket.data.vertices:
        if abs(v.co.y / CM - y_front) < 1e-4:                # front ring: push into the blade's back
            v.co.y = (blade_back_y(v.co.z / CM) - 0.08) * CM

    shaft = lathe("shaft", [(SHAFT_Y0, 0), (SHAFT_Y0, SHAFT_R), (SHAFT_Y1, SHAFT_R), (SHAFT_Y1, 0)], wood, 12)
    shaft.data.transform(Matrix.Translation(Vector((0, 0, HANDLE_Z)) * CM))

    # crossbar: turned along Y with rounded ends, then laid across X at the end of the shaft
    h, r = CROSS / 2, CROSS_R
    prof = [(-h, 0), (-h + 0.05, r * 0.45), (-h + 0.15, r * 0.8), (-h + 0.35, r)]
    prof += [(h - 0.35, r), (h - 0.15, r * 0.8), (h - 0.05, r * 0.45), (h, 0)]
    cross = lathe("crossbar", prof, wood, 12)
    cross.data.transform(Matrix.Translation(Vector((0, BAR_Y, HANDLE_Z)) * CM) @ Matrix.Rotation(math.pi / 2, 4, "Z"))

    # the origin is already at the middle of the cutting bar's front bottom edge
    return [mould, bar, socket, shaft, cross]


# ---------- checks ----------


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART         length(Y)  across(X)  height(Z)   cm   triangles   Y from..to   Z from..to")
    for ob in parts:
        vs = [v.co for v in ob.data.vertices]
        a = Vector([min(v[i] for v in vs) for i in range(3)])
        b = Vector([max(v[i] for v in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s = (b - a) / CM
        print(f"{ob.name:11s}  {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {n:6d}"
              f"   {a.y / CM:5.2f}..{b.y / CM:5.2f}  {a.z / CM:5.2f}..{b.z / CM:5.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE        {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {tris:6d}  (budget 1500)"
          f"   {lo.y / CM:5.2f}..{hi.y / CM:5.2f}  {lo.z / CM:5.2f}..{hi.z / CM:5.2f}")
    print("MATERIALS", len({m.name for ob in parts for m in ob.data.materials}))
    return lo, hi


def render(lo, hi):
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    print("RENDER ENGINE", scene.render.engine)
    scene.render.resolution_x = scene.render.resolution_y = 512
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.6, 0.57, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    scene.world = world
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
    scene.collection.objects.link(sun)

    center = (lo + hi) / 2
    size = (hi - lo)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    views = {   # where the camera sits (direction from the centre), and how much it must fit
        "front": (Vector((0, -1, 0)), max(size.x, size.z)),
        "side": (Vector((1, 0, 0)), max(size.y, size.z)),
        "top": (Vector((0, 0, 1)), max(size.x, size.y)),
        "threeq": (Vector((1, -0.8, 0.7)).normalized(), size.length * 0.85),
    }
    tiles = []
    for name, (d, fit) in views.items():
        cam.location = center + d * 1.0
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y" if name == "top" else "Z").to_euler()
        cam.data.ortho_scale = fit * 1.2
        cam.data.clip_end = 5
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles.append(np.array(img.pixels[:]).reshape(512, 512, 4))
    # a 2x2 sheet: front, side on top; top, three-quarter below (Blender's rows go bottom up)
    sheet = np.concatenate([np.concatenate([tiles[2], tiles[3]], 1), np.concatenate([tiles[0], tiles[1]], 1)], 0)
    out = bpy.data.images.new("preview", 1024, 1024)
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = OUT_PNG
    out.file_format = "PNG"
    out.save()
    print("PREVIEW", OUT_PNG)


def export(parts):
    for ob in bpy.data.objects:
        ob.select_set(ob in parts)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True, export_apply=True)
    print("EXPORTED", OUT_GLB)


parts = build()
lo, hi = report(parts)
export(parts)
render(lo, hi)
