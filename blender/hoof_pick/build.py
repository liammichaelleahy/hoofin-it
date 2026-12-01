"""The starter hoof pick (tool tier 0), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/hoof_pick/build.py

Writes godot/models/hoof_pick.glb (for the game) and blender/hoof_pick/preview.png (front, side,
top and three-quarter views), and prints each part's measured size in cm to check against parts.json.
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "hoof_pick.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
ROD = 0.5            # hook and shank rod thickness
HOOK_FWD = 1.65      # how far the hook reaches forward of the shank (its radius that way)
HOOK_DOWN = 0.75     # half the hook's depth
HOOK_TURN = 200      # degrees it curls
LEAD = 0.0           # straight bit before it starts to bend
TIP_LEN = 1.0        # the last bit of the hook is flattened into a blunt chisel tip
SHANK = 4.0
COLLAR = 0.6
COLLAR_R = 0.6
GRIP = 9.5
GRIP_R0, GRIP_R1 = 1.1, 1.3  # front and back radius
RINGS, RING_H, RING_W = 6, 0.15, 0.45
CAP, CAP_R = 1.2, 1.4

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


def sweep(name, path, sections, mat, sides=8):
    """A tube along a path in the Y-Z plane; sections[i] = (half width across X, half thickness)"""
    bm = bmesh.new()
    rings = []
    side = Vector((1, 0, 0))
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = t.cross(side).normalized()
        rx, rn = sections[i]
        rings.append([bm.verts.new((p + side * rx * math.cos(a) + n * rn * math.sin(a)) * CM)
                      for a in (2 * math.pi * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]])
    for ring, end in ((rings[0], path[0]), (rings[-1], path[-1])):   # close both ends
        c = bm.verts.new(end * CM)
        for k in range(sides):
            bm.faces.new([ring[k], ring[(k + 1) % sides], c])
    return finish(bm, name, mat)


# ---------- the parts ----------


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", "#c9ccd1", 0.32, 1.0)
    rubber = material("rubber", "#b3261e", 0.75)
    cap_m = material("cap", "#6f1c16", 0.6)

    # hook: starts where the shank ends (y = 0), goes forward a little, then curls down and back
    path, sections = [], []
    steps = 18
    total = LEAD + math.radians(HOOK_TURN) * (HOOK_FWD + HOOK_DOWN) / 2   # roughly how long it is
    for i in range(steps + 1):
        th = math.radians(HOOK_TURN) * i / steps
        p = Vector((0, -LEAD - HOOK_FWD * math.sin(th), -HOOK_DOWN + HOOK_DOWN * math.cos(th)))
        path.append(p)
    path.insert(0, Vector((0, 0, 0)))
    # how far each point is from the far end, to flatten the last TIP_LEN into a chisel tip
    dist_left = [0.0] * len(path)
    for i in range(len(path) - 2, -1, -1):
        dist_left[i] = dist_left[i + 1] + (path[i + 1] - path[i]).length
    for d in dist_left:
        k = max(0.0, 1.0 - d / TIP_LEN)            # 0 along the rod, 1 at the very tip
        sections.append((ROD / 2 * (1 + 0.4 * k), ROD / 2 * (1 - 0.7 * k)))
    hook = sweep("hook", path, sections, steel)
    tip = path[-1].copy()

    shank = lathe("shank", [(-0.05, 0), (-0.05, ROD / 2), (SHANK + 0.1, ROD / 2), (SHANK + 0.1, 0)], steel, 8)

    y0 = SHANK
    collar = lathe("collar", [(y0, 0), (y0, COLLAR_R - 0.08), (y0 + 0.08, COLLAR_R),
                              (y0 + COLLAR, COLLAR_R), (y0 + COLLAR, 0)], steel)

    g0, g1 = y0 + COLLAR, y0 + COLLAR + GRIP
    def base_r(y):
        return GRIP_R0 + (GRIP_R1 - GRIP_R0) * (y - g0) / GRIP
    prof = [(g0, 0), (g0, base_r(g0))]
    gap = (GRIP - RINGS * RING_W) / (RINGS + 1)
    for k in range(RINGS):
        a = g0 + gap * (k + 1) + RING_W * k
        b = a + RING_W
        prof += [(a, base_r(a)), (a + 0.08, base_r(a) + RING_H), (b - 0.08, base_r(b) + RING_H), (b, base_r(b))]
    prof += [(g1, base_r(g1)), (g1, 0)]
    grip = lathe("grip", prof, rubber)

    c0 = g1
    cap = lathe("cap", [(c0, 0), (c0, GRIP_R1), (c0 + 0.08, CAP_R), (c0 + CAP * 0.35, CAP_R * 0.97),
                        (c0 + CAP * 0.7, CAP_R * 0.75), (c0 + CAP * 0.92, CAP_R * 0.4), (c0 + CAP, 0)], cap_m)

    parts = [hook, shank, collar, grip, cap]
    # the origin goes at the hook's tip, where the game holds the pick to the mouse
    for ob in parts:
        ob.data.transform(__import__("mathutils").Matrix.Translation(-tip * CM))
    return parts


# ---------- checks ----------


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART        length(Y)  across(X)  height(Z)   cm   triangles")
    for ob in parts:
        vs = [v.co for v in ob.data.vertices]
        a = Vector([min(v[i] for v in vs) for i in range(3)])
        b = Vector([max(v[i] for v in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s = (b - a) / CM
        print(f"{ob.name:10s}  {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {n:6d}")
    s = (hi - lo) / CM
    print(f"WHOLE       {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {tris:6d}  (budget 1200)")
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
        up = Vector((0, 1, 0)) if name == "top" else Vector((0, 0, 1))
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
