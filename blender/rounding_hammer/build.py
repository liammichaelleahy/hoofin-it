"""The rounding hammer (shoeing tier 0, the starter hammer), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/rounding_hammer/build.py

Writes godot/models/rounding_hammer.glb (for the game) and blender/rounding_hammer/preview.png (side,
the views from the domed and the striking face, the head from its top, close-ups of the head and a
three-quarter view), and prints each part's measured size in cm, its triangles and the gap at every
joint.

Which way it faces (Blender, Z up): the origin is the centre of the flat striking face. The head's
axis runs up +Z from there (striking face at Z 0, domed face at Z 11.0), so the striking face points
down (-Z) onto the nail. The handle runs along +Y from the head, its centre line at Z 5.4. The gold
plates face +X and -X, so the view from +X is the side-on one.
"""
import json
import math
import os
import re

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "rounding_hammer.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
FACE_SIDES = 18
FACE_R, FACE_IN_R, CHAMFER = 2.0, 1.7, 0.3        # drum radius, flat face radius, chamfer length
DRUM_END = 2.2                                    # the drum (with its chamfer) runs Z 0 to 2.2
SHOULDER, WAIST_R = 0.2, 1.45                     # rounded shoulder 0.2 long (parts.json said 0.4), down to the 2.9 waist
WAIST_END = 3.4                                   # where the block starts
FILLET = 0.4
INTO_BLOCK = 0.05                                 # the waist's fillet ends just inside the block (parts.json said 0.2)
DOME, DOME_RING_R = 0.2, 1.1                      # the domed face rises 0.2; one ring inside the edge ring
HEAD_LEN = 11.0
AXIS_Z = 5.4                                      # the handle's centre line, the middle of the head

BLOCK_Z0, BLOCK_Z1 = 3.4, 7.4
BLOCK_HY, BLOCK_HX = 2.4, 1.8                     # half tall (Y), half wide (X)
ROUND_Y, ROUND_X = 0.8, 0.4                       # the outline's corners seen from the side; the cheeks' rim
EYE_HZ, EYE_HX = 1.3, 0.6                         # the oval eye, 2.6 along the head x 1.2 across
EYE_SIDES = 12
EYE_PROUD = 0.02                                  # the shank's end stands this far out of the block's top

CORE_Y0, SHANK_Y1, CORE_Y1 = -2.4, 2.8, 33.6
CORE_HX = 0.3
CORE_H0, CORE_H1 = 1.3, 1.5                       # half deep (Z) at the head and at the butt
CORE_EDGE, BUTT_ROUND = 0.1, 0.4

PLATE_Y0, PLATE_Y1 = 2.8, 33.4
PLATE_X0, PLATE_X1 = 0.3, 1.0                     # lies on the core's face; 0.7 thick at its crown
PLATE_H0, PLATE_H1 = 1.1, 1.3                     # half deep at the head and at the butt
CROWN, PLATE_EDGE, PLATE_END = 0.1, 0.2, 0.5

RIVET_R, RIVET_TALL, RIVET_DOME, RIVET_SIDES = 0.4, 0.04, 0.08, 16
RIVET_YS = [PLATE_Y0 + d for d in PARTS["parts"][6]["size"]["from_plate_front"]]   # 4.8, 18.1, 31.4

# The slim handle (Liam asked to compare, Dec 2): the critic's measure of the side-on photo, 1.8 deep
# swelling to 2.1 instead of 2.6 to 3.0, with the eye and plates shrunk to match. Build it with
#   HANDLE=slim Blender -b --factory-startup --python blender/rounding_hammer/build.py
# which writes rounding_hammer_slim.glb and preview_slim.png next to the regular ones.
if os.environ.get("HANDLE") == "slim":
    CORE_H0, CORE_H1 = 0.9, 1.05
    PLATE_H0, PLATE_H1 = 0.7, 0.85
    EYE_HZ = 0.9
    OUT_GLB = OUT_GLB.replace(".glb", "_slim.glb")
    OUT_PNG = OUT_PNG.replace(".png", "_slim.png")

SINK = 0.05                                       # how far joints overlap, so parts touch (under the 1 mm the check allows)

# ---------- helpers ----------


def srgb(hex_):
    """'#d4a93a' -> a linear colour for Blender"""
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


def finish(bm, name, mat, smooth_deg=50):
    """Turn a bmesh into a smooth-shaded object with one material"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(smooth_deg))
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def v(x, y, z):
    return Vector((x, y, z)) * CM


def loft(bm, rings, cap_ends=True):
    """Join rings of points (cm) with quads. A ring that is a single point closes that end with a
    fan; otherwise the end rings are closed with one flat face each (if cap_ends; "start" closes
    only the first, for a part whose far end is hidden inside another)."""
    vr = [bm.verts.new(v(*r)) if isinstance(r, tuple) else [bm.verts.new(v(*p)) for p in r] for r in rings]
    for a, b in zip(vr, vr[1:]):
        if isinstance(a, list) and isinstance(b, list):
            n = len(a)
            for k in range(n):
                bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])
        else:
            ring, tip = (b, a) if not isinstance(a, list) else (a, b)
            for k in range(len(ring)):
                bm.faces.new([ring[k], ring[(k + 1) % len(ring)], tip])
    if cap_ends:
        for r in ((vr[0],) if cap_ends == "start" else (vr[0], vr[-1])):
            if isinstance(r, list):
                bm.faces.new(r)
    return vr


def ring_z(z, rx, ry, sides=FACE_SIDES):
    """A ring round the head's axis (Z), rx across (X), ry along the handle (Y)"""
    return [(rx * math.cos(a), ry * math.sin(a), z) for a in (2 * math.pi * k / sides for k in range(sides))]


def eye_ring(y):
    """The eye's oval (and the shank's), in a plane across the handle at y"""
    return [(EYE_HX * math.cos(a), y, AXIS_Z + EYE_HZ * math.sin(a))
            for a in (2 * math.pi * k / EYE_SIDES for k in range(EYE_SIDES))]


# ---------- the parts ----------


def face_profile(domed):
    """(distance from the face, radius along Y, radius across X), from the face to inside the block.
    The fillet flares the waist out into the block along Y (where the block is tall); across X the
    block's cheek is only 1.4 out before its rim rounds, so there the flare is kept small."""
    shoulder_mid = (DRUM_END + SHOULDER * math.sin(math.radians(45)), WAIST_R + (FACE_R - WAIST_R) * math.cos(math.radians(45)))
    waist0 = DRUM_END + SHOULDER
    fr = WAIST_R + FILLET - 0.05      # the fillet's end, just inside the block's rounded end
    prof = []
    if domed:
        prof += [(-DOME, 0, 0),
                 (-DOME * (1 - (DOME_RING_R / FACE_IN_R) ** 2), DOME_RING_R, DOME_RING_R)]
    prof += [(0.0, FACE_IN_R, FACE_IN_R), (CHAMFER, FACE_R, FACE_R), (DRUM_END, FACE_R, FACE_R),
             (shoulder_mid[0], shoulder_mid[1], shoulder_mid[1]), (waist0, WAIST_R, WAIST_R),
             (WAIST_END - FILLET, WAIST_R, WAIST_R), (WAIST_END + INTO_BLOCK, fr, WAIST_R + 0.03)]
    return prof


def build_face(name, steel, domed):
    """A turned face: flat (face_flat, at Z 0) or slightly domed (face_round, at Z 11)"""
    bm = bmesh.new()
    rings = []
    for d, ry, rx in face_profile(domed):
        z = HEAD_LEN - DOME - d if domed else d
        rings.append((0.0, 0.0, z) if ry == 0 else ring_z(z, rx, ry))
    loft(bm, rings, cap_ends="start")         # the far end is hidden inside the block
    ob = finish(bm, name, steel)
    # the chamfer's two edges stay crisp, so the face reads flat (or gently domed) inside a bright ring
    zf = HEAD_LEN - DOME if domed else 0.0
    zc = zf - CHAMFER if domed else CHAMFER
    me = ob.data
    for e in me.edges:
        a, b = (me.vertices[i].co / CM for i in e.vertices)
        for z, r in ((zf, FACE_IN_R), (zc, FACE_R)):
            if all(abs(p.z - z) < 1e-4 and abs(math.hypot(p.x, p.y) - r) < 1e-3 for p in (a, b)):
                e.use_edge_sharp = True
    return ob


def block_outline(x, d):
    """The block's outline seen from the side (Y, Z), shrunk in by d, as points at x. Rounded
    corners of ROUND_Y (less d), three points each."""
    hy, hz, r = BLOCK_HY - d, (BLOCK_Z1 - BLOCK_Z0) / 2 - d, max(ROUND_Y - d, 0.0)
    zc = (BLOCK_Z0 + BLOCK_Z1) / 2
    pts = []
    for cy, cz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(3):
            a = math.radians(a0 + 45 * k)
            pts.append((x, cy * (hy - r) + r * math.cos(a), zc + cz * (hz - r) + r * math.sin(a)))
    return pts


def build_block(steel):
    """The eye block: the side outline swept across X, its cheeks' rims rounded. The eye isn't cut
    as a real hole (that cost about 70 triangles): the core's shank runs through the solid block and
    its oval end stands EYE_PROUD out of the top face, so it shows the same way."""
    bm = bmesh.new()
    rings = []
    for s in (-1, 1):
        for th in ((90, 45, 0) if s < 0 else (0, 45, 90)):
            t = math.radians(th)
            x = s * (BLOCK_HX - ROUND_X + ROUND_X * math.sin(t))
            rings.append(block_outline(x, ROUND_X * (1 - math.cos(t))))
    loft(bm, rings)
    ob = finish(bm, "eye_block", steel)
    # the flat cheeks keep their own flat shading, so the big faces don't shade in wedges
    me = ob.data
    for e in me.edges:
        if all(abs(abs(me.vertices[i].co.x) / CM - BLOCK_HX) < 1e-4 for i in e.vertices):
            e.use_edge_sharp = True
    return ob


def core_h(y):
    return CORE_H0 + (CORE_H1 - CORE_H0) * (y - SHANK_Y1) / (CORE_Y1 - SHANK_Y1)


def plate_h(y):
    return PLATE_H0 + (PLATE_H1 - PLATE_H0) * (y - PLATE_Y0) / (PLATE_Y1 - PLATE_Y0)


def rounded_end(y, y0, y1, r):
    """How much a slab's outline is pulled in at y by round corners of radius r at both ends"""
    d = max(y0 + r - y, y - (y1 - r), 0.0)
    return r - math.sqrt(max(r * r - d * d, 0.0))


def build_core(black):
    """The black core: the oval shank through the eye, then the flat bar to the butt"""
    bm = bmesh.new()
    # the shank. Its flat top end stands EYE_PROUD out of the block's top face; that face is only
    # flat from Z 4.2 to 6.6 (its 0.8 corners curve away beyond), so the end's oval is drawn 0.2
    # shorter (2.4 long) to stay on the flat, and widens to the full 2.6 eye inside the block
    flat = min((BLOCK_Z1 - BLOCK_Z0) / 2 - ROUND_Y, EYE_HZ)
    end = [(x, CORE_Y0 - EYE_PROUD, AXIS_Z + (z - AXIS_Z) * flat / EYE_HZ) for x, _, z in eye_ring(0.0)]
    loft(bm, [end, eye_ring(SHANK_Y1)])
    e = CORE_EDGE
    ys = [SHANK_Y1 - SINK, CORE_Y1 - BUTT_ROUND,
          CORE_Y1 - BUTT_ROUND + BUTT_ROUND * math.sin(math.radians(45)), CORE_Y1]
    rings = []
    for y in ys:
        h = core_h(y) - rounded_end(y, -1e9, CORE_Y1, BUTT_ROUND)
        x = CORE_HX
        sect = [(x, h - e), (x - e, h), (-x + e, h), (-x, h - e), (-x, -h + e), (-x + e, -h), (x - e, -h), (x, -h + e)]
        rings.append([(a, y, AXIS_Z + b) for a, b in sect])
    loft(bm, rings)
    return finish(bm, "core", black)


def build_plate(name, gold, side):
    """A gold plate on the core's +X (side 1) or -X (side -1) face: flat inside, crowned outside,
    its long edges rounded, its ends rounded seen from the side"""
    bm = bmesh.new()
    r = PLATE_END
    ys = [PLATE_Y0, PLATE_Y0 + r * (1 - math.cos(math.radians(45))), PLATE_Y0 + r,
          PLATE_Y1 - r, PLATE_Y1 - r * (1 - math.cos(math.radians(45))), PLATE_Y1]
    x0, x1, e = PLATE_X0 - 0.02, PLATE_X1, PLATE_EDGE        # the inside sits a hair into the core
    rings = []
    for y in ys:
        h = plate_h(y) - rounded_end(y, PLATE_Y0, PLATE_Y1, r)
        sect = [(x0, -h), (x0, h), (x1 - CROWN - e, h), (x1 - CROWN, h - e), (x1, 0.0),
                (x1 - CROWN, -h + e), (x1 - CROWN - e, -h)]
        rings.append([(side * a, y, AXIS_Z + b) for a, b in sect])
    loft(bm, rings)
    return finish(bm, name, gold)


def plate_surface_x(z_off, y):
    """How far out (X) the plate's crowned face is, z_off from the centre line"""
    h = plate_h(y) - PLATE_EDGE
    return PLATE_X1 - CROWN * min(abs(z_off) / h, 1.0)


def build_rivets(black):
    """Six low domed heads, three each side, standing on the plates' crowns. Each head is open
    underneath: its bottom ring is sunk inside the gold, where it never shows."""
    bm = bmesh.new()
    for y in RIVET_YS:
        for s in (1, -1):
            top = plate_surface_x(0, y)
            base = plate_surface_x(RIVET_R, y) - 0.02
            rim, apex = top + RIVET_TALL, top + RIVET_TALL + RIVET_DOME
            def ring(x):
                return [(s * x, y + RIVET_R * math.cos(a), AXIS_Z + RIVET_R * math.sin(a))
                        for a in (2 * math.pi * k / RIVET_SIDES for k in range(RIVET_SIDES))]
            loft(bm, [ring(base), ring(rim), (s * apex, y, AXIS_Z)], cap_ends=False)
    return finish(bm, "rivets", black)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)
    gold = material("gold", "#dcb244", 0.25, 0.35)   # the shoeing line's gold, Liam's pick (Dec 2)
    black = material("black", "#1f1f22", 0.6)
    return [build_face("face_flat", steel, False), build_face("face_round", steel, True),
            build_block(steel), build_core(black),
            build_plate("plate_right", gold, 1), build_plate("plate_left", gold, -1),
            build_rivets(black)]


# ---------- checks ----------


def world_verts(ob, idx=None):
    mw = ob.matrix_world
    vs = ob.data.vertices
    return [mw @ vs[i].co for i in (range(len(vs)) if idx is None else idx)]


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART          X size  Y size  Z size (cm)  tris    X from..to      Y from..to      Z from..to")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector([min(p[i] for p in vs) for i in range(3)])
        b = Vector([max(p[i] for p in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s, a, b = (b - a) / CM, a / CM, b / CM
        print(f"{ob.name:12s}  {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {n:5d}   {a.x:6.2f}..{b.x:6.2f}"
              f"  {a.y:6.2f}..{b.y:6.2f}  {a.z:6.2f}..{b.z:6.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE         {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {tris:5d}   (budget {PARTS['budget']['triangles']})")
    print(f"BOUNDS cm   min {tuple(round(x / CM, 2) for x in lo)}  max {tuple(round(x / CM, 2) for x in hi)}")
    print("MATERIALS", len({m.name for ob in parts for m in ob.data.materials}),
          sorted({m.name for ob in parts for m in ob.data.materials}))
    return lo, hi


def islands(ob):
    """The separate pieces of a part, as lists of polygons"""
    parent = list(range(len(ob.data.vertices)))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for p in ob.data.polygons:
        for a, b in zip(p.vertices, p.vertices[1:]):
            parent[root(a)] = root(b)
    groups = {}
    for p in ob.data.polygons:
        groups.setdefault(root(p.vertices[0]), []).append(p.vertices[:])
    return list(groups.values())


def tree(ob, polys=None):
    vs = world_verts(ob)
    polys = polys or [p.vertices[:] for p in ob.data.polygons]
    return BVHTree.FromPolygons(vs, polys), [vs[i] for i in {i for p in polys for i in p}]


def inside(t, x):
    """Is point x inside the closed mesh t? Count how many times a ray from it crosses the surface."""
    d = Vector((0.31, 0.17, 0.93)).normalized()     # an odd direction, so it doesn't run along edges
    hits, p = 0, x.copy()
    for _ in range(64):
        loc, _, _, _ = t.ray_cast(p, d)
        if loc is None:
            break
        hits += 1
        p = loc + d * 1e-7
    return hits % 2 == 1


OPEN = {"rivets", "face_flat", "face_round"}    # open on their hidden sunk side, so nothing can be "inside" them


def gap(ta, va, tb, vb, a_open=False, b_open=False):
    """(gap, deepest overlap) between two meshes, in cm. Gap 0 means they touch or cross."""
    g = 0.0 if ta.overlap(tb) else min(min(tb.find_nearest(x)[3] for x in va),
                                       min(ta.find_nearest(x)[3] for x in vb))
    deep = 0.0
    for t, pts, is_open in ((tb, va, b_open), (ta, vb, a_open)):
        if is_open:
            continue
        for x in pts:
            if inside(t, x):
                deep = max(deep, t.find_nearest(x)[3])
    return g / CM, deep / CM


# joints sunk deeper than 1 mm on purpose: the sunk part never shows
INTO = "the face runs into the block so there's no seam; that end is hidden inside the steel"
EYE = "the shank fills the eye: it runs right through the block, only its ends show"
HIDDEN_ON_PURPOSE = {("face_flat", "eye_block"): INTO, ("eye_block", "face_flat"): INTO,
                     ("face_round", "eye_block"): INTO, ("eye_block", "face_round"): INTO,
                     ("core", "eye_block"): EYE, ("eye_block", "core"): EYE}


def joints(parts):
    """Every part against every part its attaches_to names. A part in several pieces (the rivet
    heads, the core's shank and bar) must have every piece joined, through its other pieces or
    straight to a part it attaches to."""
    by = {ob.name: ob for ob in parts}
    ok = True
    print("JOINTS      part -> attaches to: gap cm, deepest overlap cm (gap must be 0, overlap under 0.1)")
    for spec in PARTS["parts"]:
        ob = by[spec["name"]]
        targets = [n for n in by if n != ob.name and re.search(rf"\b{n}\b", spec["attaches_to"])]
        ta, va = tree(ob)
        for n in targets:
            g, d = gap(ta, va, *tree(by[n]), ob.name in OPEN, n in OPEN)
            why = HIDDEN_ON_PURPOSE.get((ob.name, n))
            good = g < 0.005 and (d < 0.1 or why is not None)
            ok &= good
            note = f"  (hidden on purpose: {why})" if why and d >= 0.1 else ""
            print(f"  {ob.name:11s} -> {n:11s}  gap {g:6.3f}  overlap {d:5.3f}  {'OK' if good else 'FIX'}{note}")
        pieces = [tree(ob, polys) for polys in islands(ob)]
        if len(pieces) > 1:
            joined = {i for i, p in enumerate(pieces) if min(gap(*p, *tree(by[n]), True, True)[0] for n in targets) < 0.005}
            grew = True
            while grew:
                grew = False
                for i, p in enumerate(pieces):
                    if i not in joined and any(gap(*p, *pieces[j], True, True)[0] < 0.005 for j in joined):
                        joined.add(i)
                        grew = True
            for i in range(len(pieces)):
                good = i in joined
                ok &= good
                print(f"  {ob.name:11s} piece {i + 1} of {len(pieces)}: {'joined' if good else 'FLOATING'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def check_glb():
    with open(OUT_GLB, "rb") as f:
        data = f.read()
    n = struct_unpack("<I", data, 12)
    gl = json.loads(data[20:20 + n])
    print("GLB NODES", [nd.get("name") for nd in gl["nodes"]], " MATERIALS", [m["name"] for m in gl.get("materials", [])],
          " SIZE", len(data), "bytes")


def struct_unpack(fmt, data, off):
    import struct
    return struct.unpack_from(fmt, data, off)[0]


def render(lo, hi):
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    print("RENDER ENGINE", scene.render.engine)
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.34, 0.4, 1)   # dark blue-grey: steel, black and gold all stand out
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scene.world = world
    for rot, energy in (((50, 10, 35), 3.0), ((-120, 0, -30), 1.2)):   # a key light and a fill from below
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = energy
        sun.data.use_shadow = False
        sun.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(sun)

    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    label = bpy.data.objects.new("label", bpy.data.curves.new("label", "FONT"))
    label.data.materials.append(material("label", "#f2f2f2", 1.0))
    label.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1, 1, 1, 1)
    label.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.6
    scene.collection.objects.link(label)
    label.parent = cam
    label.visible_shadow = False

    def box(a, b):
        return [Vector((x, y, z)) for x in (a.x, b.x) for y in (a.y, b.y) for z in (a.z, b.z)]
    whole = box(lo, hi)
    head_box = box(Vector((-2.2, -3.0, -0.3)) * CM, Vector((2.2, 4.5, 11.3)) * CM)
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    W, H = 1536, 512
    S = 384
    views = [   # name, camera direction from what it looks at, up on screen, what it fits, pixels, label
        ("side", X, Z, whole, (W, H), "SIDE, from +X (gold plate). Up +Z, right +Y"),
        ("top", Z, -X, whole, (W, 320), "from +Z (domed face). Up -X, right +Y"),
        ("bottom", -Z, X, whole, (W, 320), "from -Z (striking face). Up +X, right +Y"),
        ("front", -Y, Z, head_box, (S, S), "FRONT, head top from -Y"),
        ("head_side", X, Z, head_box, (S, S), "head, from +X"),
        ("head_threeq", Vector((1, -0.7, 0.5)).normalized(), Z, head_box, (S, S), "head close-up"),
        ("face", -Z, Y, head_box, (S, S), "striking face, from -Z"),
        ("threeq", Vector((1, -0.8, 0.7)).normalized(), Z, whole, (W, H), "three-quarter, from +X -Y +Z"),
    ]
    tiles = {}
    for name, d, up, bx, (rx, ry), text in views:
        scene.render.resolution_x, scene.render.resolution_y = rx, ry
        zc = d
        xc = up.cross(zc).normalized()
        yc = zc.cross(xc)
        centre = sum(bx, Vector()) / len(bx)
        cam.matrix_world = Matrix.Translation(centre + d * 1.0) @ Matrix((xc, yc, zc)).transposed().to_4x4()
        half_w = max(abs((p - centre).dot(xc)) for p in bx)
        half_h = max(abs((p - centre).dot(yc)) for p in bx)
        span = max(half_w * 2, half_h * 2 * rx / ry) * 1.1      # ortho_scale is the wider side
        cam.data.ortho_scale = span
        cam.data.clip_end = 5
        label.data.body = text
        label.data.size = span * 0.035 * (512 / rx) * (1.6 if rx > 512 else 1.25)
        label.location = (-span * 0.48, span * ry / rx * 0.5 - label.data.size * 1.3, -0.3)
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles[name] = np.array(img.pixels[:]).reshape(ry, rx, 4)
    rows = [[tiles["side"]], [tiles["top"]], [tiles["bottom"]],
            [tiles["front"], tiles["head_side"], tiles["head_threeq"], tiles["face"]], [tiles["threeq"]]]
    sheet = np.concatenate([np.concatenate(r, 1) for r in reversed(rows)], 0)   # Blender's rows go bottom up
    out = bpy.data.images.new("preview", sheet.shape[1], sheet.shape[0])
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
bpy.context.view_layer.update()
lo, hi = report(parts)
joints(parts)
export(parts)
check_glb()
render(lo, hi)
