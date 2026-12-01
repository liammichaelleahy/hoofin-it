"""The wide pick (tool tier 1), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/wide_pick/build.py

Writes godot/models/wide_pick.glb (for the game) and blender/wide_pick/preview.png (front, side,
top and three-quarter views), and prints each part's measured size in cm to check against parts.json.

Which way it points: the handle runs along +Y. The spade bends down (-Z) toward the tip, and the origin
is the middle of its front cutting edge. The spade's flat face is the X-Y plane tilted 30 degrees about
X: its edge runs along X, and its top face points up (+Z), leaning 30 degrees toward the tip (-Y),
i.e. along (0, -0.5, 0.87). Its underside points the opposite way, (0, 0.5, -0.87).
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "wide_pick.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
SPADE_W, SPADE_L, SPADE_T = 2.8, 1.2, 0.25   # across, length, thickness
BEND = 30            # degrees the spade bends down from the shank
CORNER = 0.3         # radius of the spade's rounded front corners
BEVEL = 0.15         # how far back the top of the front edge is cut, so the edge is a bevel
NECK = 0.8           # where the rod flattens and fans out into the spade (measured along its curve)
ROD = 0.6            # shank thickness
SHANK = 2.6
COLLAR = 0.6
COLLAR_R = 0.65
GRIP = 9.5
GRIP_R0, GRIP_R1 = 1.15, 1.35  # front and back radius
CAP, CAP_R = 1.1, 1.45
ROUND = 20           # sides on the round handle parts

# ---------- helpers ----------


def srgb(hex_):
    """'#2f5f9e' -> a linear colour for Blender"""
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
    """A tube along a path in the Y-Z plane; sections[i] = (half width across X, half thickness, squareness).
    Squareness 2 is a round tube; higher numbers flatten it toward a rounded rectangle."""
    bm = bmesh.new()
    rings = []
    side = Vector((1, 0, 0))
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = t.cross(side).normalized()
        rx, rn, sq = sections[i]
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            c, s = math.cos(a), math.sin(a)
            c = math.copysign(abs(c) ** (2 / sq), c)
            s = math.copysign(abs(s) ** (2 / sq), s)
            ring.append(bm.verts.new((p + side * rx * c + n * rn * s) * CM))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]])
    for ring, end in ((rings[0], path[0]), (rings[-1], path[-1])):   # close both ends
        c = bm.verts.new(end * CM)
        for k in range(sides):
            bm.faces.new([ring[k], ring[(k + 1) % sides], c])
    return finish(bm, name, mat)


def plate(name, start, fwd, up, mat):
    """The spade: a flat plate starting at `start` and running `fwd` for SPADE_L, with `up` its top
    face's direction. Square back corners (they meet the neck), rounded front corners, and the top
    of the front edge cut back by BEVEL so the edge is bevelled underneath-sharp."""
    side = Vector((1, 0, 0))
    hw, L, r = SPADE_W / 2, SPADE_L, CORNER
    outline = [(-hw, 0.0), (hw, 0.0)]                         # (across, along), going round
    for k in range(5):                                        # front right corner
        a = math.radians(90 * k / 4)
        outline.append((hw - r + r * math.cos(a), L - r + r * math.sin(a)))
    for k in range(5):                                        # front left corner
        a = math.radians(90 + 90 * k / 4)
        outline.append((-hw + r + r * math.cos(a), L - r + r * math.sin(a)))
    bm = bmesh.new()
    bottom = [bm.verts.new((start + side * u + fwd * v - up * SPADE_T / 2) * CM) for u, v in outline]
    top = [bm.verts.new((start + side * u + fwd * (v - BEVEL * v / L) + up * SPADE_T / 2) * CM) for u, v in outline]
    bm.faces.new(bottom)
    bm.faces.new(list(reversed(top)))
    n = len(outline)
    for k in range(n):
        bm.faces.new([bottom[k], bottom[(k + 1) % n], top[(k + 1) % n], top[k]])
    return finish(bm, name, mat)


# ---------- the parts ----------


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)  # the game's steel (shapes.gd): full metal shows black in the dim barn
    grip_m = material("grip", "#2f5f9e", 0.4)
    cap_m = material("cap", "#1f3f6a", 0.5)

    # built with the shank's front end at y = 0 on the Y axis; moved so the spade's edge is the origin at the end
    # neck: from the shank's front end, curving down BEND degrees over NECK cm while the round rod
    # flattens and fans out into the spade's width
    bend = math.radians(BEND)
    R = NECK / bend
    steps = 6
    path, sections = [], []
    for i in range(steps + 1):
        t = i / steps
        ph = bend * t
        path.append(Vector((0, -R * math.sin(ph), -R * (1 - math.cos(ph)))))
        sections.append((ROD / 2 + (SPADE_W / 2 - ROD / 2) * t,
                         ROD / 2 + (SPADE_T / 2 - ROD / 2) * t,
                         2 + 6 * t))
    neck = sweep("neck", path, sections, steel, 16)

    fwd = Vector((0, -math.cos(bend), -math.sin(bend)))     # toward the tip, along the spade
    up = fwd.cross(Vector((1, 0, 0))).normalized()           # the spade's top face
    spade = plate("spade", path[-1], fwd, up, steel)
    edge = path[-1] + fwd * SPADE_L - up * SPADE_T / 2       # middle of the front cutting edge

    shank = lathe("shank", [(-0.05, 0), (-0.05, ROD / 2), (SHANK + 0.1, ROD / 2), (SHANK + 0.1, 0)], steel, 12)

    y0 = SHANK
    collar = lathe("collar", [(y0, 0), (y0, COLLAR_R - 0.08), (y0 + 0.08, COLLAR_R),
                              (y0 + COLLAR, COLLAR_R), (y0 + COLLAR, 0)], steel, ROUND)

    g0, g1 = y0 + COLLAR, y0 + COLLAR + GRIP
    grip = lathe("grip", [(g0, 0), (g0, GRIP_R0 - 0.1), (g0 + 0.12, GRIP_R0),
                          (g1 - 0.12, GRIP_R1), (g1, GRIP_R1 - 0.05), (g1, 0)], grip_m, ROUND)

    c0 = g1
    cap = lathe("cap", [(c0, 0), (c0, GRIP_R1), (c0 + 0.08, CAP_R), (c0 + CAP * 0.35, CAP_R * 0.97),
                        (c0 + CAP * 0.7, CAP_R * 0.75), (c0 + CAP * 0.92, CAP_R * 0.4), (c0 + CAP, 0)], cap_m, ROUND)

    parts = [spade, neck, shank, collar, grip, cap]
    # the origin goes at the spade's edge, where the game holds the pick to the mouse
    for ob in parts:
        ob.data.transform(Matrix.Translation(-edge * CM))
    return parts, fwd, up


# ---------- checks ----------


def report(parts, fwd, up):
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
    # the spade measured along its own tilted axes (the box above is skewed by the bend)
    vs = [v.co / CM for v in parts[0].data.vertices]
    along = [v.dot(fwd) for v in vs]
    thick = [v.dot(up) for v in vs]
    print(f"SPADE own axes: length {max(along) - min(along):.2f}  across {max(v.x for v in vs) - min(v.x for v in vs):.2f}"
          f"  thick {max(thick) - min(thick):.2f}   bend {math.degrees(math.atan2(-fwd.z, -fwd.y)):.1f} deg")
    print(f"ORIGIN check: front-most point y = {lo.y / CM:.3f} cm, spade's lowest z = "
          f"{min(v.z for v in vs):.3f} cm (both should be 0; the grip hangs lower than the edge, that's fine)")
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


parts, fwd, up = build()
lo, hi = report(parts, fwd, up)
export(parts)
render(lo, hi)
