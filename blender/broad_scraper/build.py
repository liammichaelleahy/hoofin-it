"""The broad scraper (pick tier 2), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/broad_scraper/build.py

Writes godot/models/broad_scraper.glb (for the game) and blender/broad_scraper/preview.png (front,
side, top and three-quarter views), and prints each part's measured size in cm to check against
parts.json.

Which way it faces: the origin is the middle of the cutting edge. The blade is a flat plate in the
X-Z plane (width along X, hanging down to the edge at Z = 0); its front face looks toward -Y, and the
shank and handle come off its back face and run along +Y, 1.4 cm above the edge.
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "broad_scraper.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
WIDTH = 5.9          # blade and edge, across X
THICK = 0.2          # blade thickness (along Y)
EDGE_H = 0.3         # the ground strip along the bottom
BLADE_H = 2.0        # the plate above it
CORNER = 0.4         # rounded top corners
EDGE_LINE = 0.04     # how thick the very edge is left (a hair, so it isn't a knife)
AXIS_Z = 1.4         # the shank and handle's centre line, above the edge
ROD = 0.64           # shank thickness
SHANK = 3.4           # from the blade's back face to the ferrule
FOOT_W, FOOT_H, FOOT_T = 1.2, 1.0, 0.15   # the flattened end welded to the blade
FERRULE, FERRULE_R, LIP = 1.0, 1.1, 0.1   # LIP: how far the rolled lip stands out from the sleeve
HANDLE = 9.0
HANDLE_R0, HANDLE_R1 = 1.0, 1.2           # front (in the ferrule) and back radius
END = 0.6                                 # the rounded back end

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


def lathe_into(bm, profile, sides=12, z=0.0):
    """Spin a profile [(y, radius), ...] (in cm) around a line along Y at height z, like a wood lathe"""
    rings = []
    for y, r in profile:
        rings.append([bm.verts.new((r * CM * math.cos(a), y * CM, (z + r * math.sin(a)) * CM))
                      for a in (2 * math.pi * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            quad = [a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]]
            if len({v.co.to_tuple(7) for v in quad}) >= 3:
                bm.faces.new(quad)


def lathe(name, profile, mat, sides=12, z=0.0):
    bm = bmesh.new()
    lathe_into(bm, profile, sides, z)
    return finish(bm, name, mat)


def slab_into(bm, outline, y0, y1):
    """A flat plate: an outline [(x, z), ...] (in cm, going round) given thickness from y0 to y1"""
    front = [bm.verts.new((x * CM, y0 * CM, z * CM)) for x, z in outline]
    back = [bm.verts.new((x * CM, y1 * CM, z * CM)) for x, z in outline]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(outline)
    for k in range(n):
        bm.faces.new([front[k], front[(k + 1) % n], back[(k + 1) % n], back[k]])


def rounded_rect(x0, x1, z0, z1, r, top_only=False, steps=4):
    """Outline of a rectangle with rounded corners (just the top two when top_only)"""
    pts = []
    corners = [((x1 - r, z1 - r), 0), ((x0 + r, z1 - r), 90), ((x0 + r, z0 + r), 180), ((x1 - r, z0 + r), 270)]
    for (cx, cz), start in corners:
        bottom = start >= 180
        if top_only and bottom:
            pts.append((x0 if start == 180 else x1, z0))
            continue
        for s in range(steps + 1):
            a = math.radians(start + 90 * s / steps)
            pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return pts


# ---------- the parts ----------


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", "#b8bec6", 0.32, 0.35)  # the game's steel (shapes.gd): full metal shows black in the dim barn
    wood = material("wood", "#c9a070", 0.9)
    brass = material("brass", "#c8a046", 0.3, 0.5)

    # blade: the plate above the edge strip, front face at y = 0, back face at y = THICK
    half = WIDTH / 2
    blade = bmesh.new()
    slab_into(blade, rounded_rect(-half, half, EDGE_H, EDGE_H + BLADE_H, CORNER, top_only=True), 0, THICK)
    blade = finish(blade, "blade", steel)

    # edge: a strip along the bottom, its back face ground on a slant down to a thin edge line
    edge = bmesh.new()
    section = [(0.0, EDGE_H), (0.0, 0.0), (EDGE_LINE, 0.0), (THICK, EDGE_H)]   # (y, z), going round
    ends = []
    for x in (-half, half):
        ends.append([edge.verts.new((x * CM, y * CM, z * CM)) for y, z in section])
    edge.faces.new(ends[0])
    edge.faces.new(list(reversed(ends[1])))
    for k in range(4):
        edge.faces.new([ends[0][k], ends[1][k], ends[1][(k + 1) % 4], ends[0][(k + 1) % 4]])
    edge = finish(edge, "edge", steel)

    # shank: a round rod from the blade's back into the ferrule, with a flat foot welded to the blade
    y0 = THICK
    y1 = THICK + SHANK                         # meets the ferrule's front, 3.6 cm from the edge
    shank = bmesh.new()
    lathe_into(shank, [(y0, 0), (y0, ROD / 2), (y1, ROD / 2), (y1, 0)], 8, AXIS_Z)
    slab_into(shank, rounded_rect(-FOOT_W / 2, FOOT_W / 2, AXIS_Z - FOOT_H / 2, AXIS_Z + FOOT_H / 2, 0.25),
              y0, y0 + FOOT_T)
    shank = finish(shank, "shank", steel)

    # ferrule: a brass sleeve with a rolled lip at the front
    f0 = THICK + SHANK                # 3.6 cm from the edge
    f1 = f0 + FERRULE
    body = FERRULE_R - LIP / 2
    ferrule = lathe("ferrule", [(f0, 0), (f0, FERRULE_R - 0.12), (f0 + 0.03, FERRULE_R - 0.03),
                                (f0 + 0.1, FERRULE_R), (f0 + 0.17, FERRULE_R - 0.03), (f0 + 0.22, body),
                                (f1, body), (f1, 0)], brass, 16, AXIS_Z)

    # handle: swells gently from the ferrule to the back, then a rounded end
    h0, h1 = f1, f1 + HANDLE
    prof = [(h0, 0)]
    body_len = HANDLE - END
    for k in range(6):
        t = k / 5
        prof.append((h0 + body_len * t, HANDLE_R0 + (HANDLE_R1 - HANDLE_R0) * math.sin(t * math.pi / 2)))
    for k in range(1, 6):
        a = math.radians(90 * k / 5)
        prof.append((h1 - END + END * math.sin(a), HANDLE_R1 * math.cos(a)))
    handle = lathe("handle", prof, wood, 16, AXIS_Z)

    parts = [blade, edge, shank, ferrule, handle]
    # the origin goes at the middle of the cutting edge, where the game holds the scraper to the mouse
    shift = Matrix.Translation(Vector((0, -EDGE_LINE / 2, 0)) * CM)
    for ob in parts:
        ob.data.transform(shift)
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
        print(f"{ob.name:10s}  {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {n:6d}   y {a.y / CM:6.2f} .. {b.y / CM:6.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE       {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {tris:6d}  (budget 1200)")
    print(f"BOUNDS cm   min {tuple(round(v / CM, 2) for v in lo)}  max {tuple(round(v / CM, 2) for v in hi)}")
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
