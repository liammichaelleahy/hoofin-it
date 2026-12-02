"""The hoof rasp (trimming tier 2), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/hoof_rasp/build.py

Writes godot/models/hoof_rasp.glb (for the game) and blender/hoof_rasp/preview.png (side, top,
bottom, front, close-ups of the teeth and the heel, a three-quarter view, and the whole rasp at game
size, about 350 px long), and prints each part's measured size in cm, its triangles, and the gap at
every joint.

Which way it faces (Blender, Z up): the origin is the middle of the toothed field, on the flat steel
the teeth stand on (Z = 0). The handle runs along +Y from the blade's tip (-Y); the coarse, toothed
face points up (+Z); X is across the blade.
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
OUT_GLB = os.path.join(ROOT, "godot", "models", "hoof_rasp.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
SPEC = {p["name"]: p["size"] for p in PARTS["parts"]}
B = SPEC["blade"]
BLADE_L, BLADE_W, BLADE_T = B["length"], B["wide"], B["thick"]
TIP_ROUND, SHOULDER = B["tip_corner_round"], B["shoulder_length"]
TIP_Y = -16.25                        # the blade's tip
SHOULDER_Y = TIP_Y + BLADE_L          # where the shoulders end (19.75)
T = SPEC["teeth"]
TOOTH_ACROSS, TOOTH_ALONG, TOOTH_TALL = T["base_across"], T["base_along"], T["tall"]
TOOTH_LEAN = T["lean_toward_tip"]
STEP_X, STEP_Y = T["step_across"], T["step_along"]
ROWS, LONG_ROW, SHORT_ROW = T["rows"], T["teeth_in_long_rows"], T["teeth_in_short_rows"]
TANG_L, TANG_W = SPEC["tang"]["length"], SPEC["tang"]["wide"]
FER_L, FER_D, FER_ROUND = SPEC["ferrule"]["length"], SPEC["ferrule"]["across"], SPEC["ferrule"]["front_round"]
G = SPEC["grip"]
GRIP_L, GRIP_D0, GRIP_DMAX, GRIP_AT, GRIP_D1 = G["length"], G["across_front"], G["across_widest"], \
    G["widest_at_from_front"], G["across_back"]
BAND_L, BAND_D, DOME = SPEC["end_band"]["length"], SPEC["end_band"]["across"], SPEC["end_band"]["dome"]
SIDES = 20                    # the turned parts (ferrule, grip, end band)
CORNER_STEPS = 4              # segments in each rounded tip corner and each shoulder curve
SINK = 0.05                   # how far joints overlap, so parts touch (under the 1 mm the check allows)

AXIS_Z = -BLADE_T / 2         # the handle's centre line runs through the blade's mid-thickness
FER_Y0 = SHOULDER_Y + SPEC["tang"]["showing"]    # 20.75
FER_Y1 = FER_Y0 + FER_L                          # 22.25
GRIP_Y1 = FER_Y1 + GRIP_L                        # 30.25
BAND_Y1 = GRIP_Y1 + BAND_L                       # 31.75

# parts that sit inside another on purpose: (part, part) -> how deep that's allowed to go (cm), why
HIDDEN = {frozenset(("tang", "ferrule")): (0.5, "the tang's last 0.5 cm goes into the ferrule, on purpose")}

# ---------- helpers ----------


def srgb(hex_):
    """'#c8281e' -> a linear colour for Blender"""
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


def finish(bm, name, mat, smooth_deg=50, recalc=True):
    """Turn a bmesh into an object with one material: smooth-shaded, with edges sharper than
    smooth_deg kept sharp (smooth_deg None: every face flat)"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if smooth_deg is None:
        me.shade_flat()
    else:
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(smooth_deg))
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def v(x, y, z):
    return Vector((x, y, z)) * CM


def bridge(bm, rings, closed=True):
    """Join rings of vertices (all the same length) with quads"""
    for a, b in zip(rings, rings[1:]):
        n = len(a)
        for k in range(n if closed else n - 1):
            bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])


def lathe_into(bm, profile, y0, sides=SIDES):
    """Spin a profile [(along, radius), ...] (cm, along from y0) round the handle's axis (+Y through
    Z = AXIS_Z). A radius of 0 is a single point (a closed tip); an open first or last ring is closed
    with one flat face."""
    rings = []
    for along, r in profile:
        y = y0 + along
        if r == 0:
            rings.append(bm.verts.new(v(0, y, AXIS_Z)))
            continue
        rings.append([bm.verts.new(v(r * math.cos(a), y, AXIS_Z + r * math.sin(a)))
                      for a in (2 * math.pi * k / sides for k in range(sides))])   # points at the sides, top and bottom
    for a, b in zip(rings, rings[1:]):
        if isinstance(a, list) and isinstance(b, list):
            bridge(bm, [a, b])
        else:
            ring, tip = (b, a) if not isinstance(a, list) else (a, b)
            for k in range(sides):
                bm.faces.new([ring[k], ring[(k + 1) % sides], tip])
    for end in (rings[0], rings[-1]):
        if isinstance(end, list):
            bm.faces.new(end)
    return rings


# ---------- the parts ----------


def blade_outline():
    """The blade seen from above, counter-clockwise: the tip's two rounded corners, then the two
    concave shoulders narrowing to the tang's width"""
    pts = []
    hw, r = BLADE_W / 2, TIP_ROUND
    for cx, a0 in ((-hw + r, 180), (hw - r, 270)):          # tip corners: left, then right
        for k in range(CORNER_STEPS + 1):
            a = math.radians(a0 + 90 * k / CORNER_STEPS)
            pts.append((cx + r * math.cos(a), TIP_Y + r + r * math.sin(a)))
    dx = hw - TANG_W / 2
    sh = []                                                  # the right shoulder, front to back
    for k in range(CORNER_STEPS + 1):
        t = math.radians(90 * k / CORNER_STEPS)
        sh.append((hw - dx * math.sin(t), SHOULDER_Y - SHOULDER * math.cos(t)))
    pts += sh + [(-x, y) for x, y in reversed(sh)]
    return pts


def pyramid(bm, x, y):
    """One tooth: four sloping faces on a base_across x base_along footprint, its point leaning
    toward the tip; no bottom (it stands on the blade). Wound so the faces point outward."""
    a, b = TOOTH_ACROSS / 2, TOOTH_ALONG / 2
    base = [bm.verts.new(v(x + px, y + py, 0)) for px, py in ((-a, -b), (a, -b), (a, b), (-a, b))]
    tip = bm.verts.new(v(x, y - TOOTH_LEAN, TOOTH_TALL))
    for k in range(4):
        bm.faces.new([base[k], base[(k + 1) % 4], tip])


def tooth_rows(n_across, x0, n_rows, y0):
    """n_rows rows of n_across teeth, the first tooth at (x0, y0), rows two steps apart (the other
    kind of row fills between): one tooth repeated with two Array modifiers, then applied"""
    bm = bmesh.new()
    pyramid(bm, x0, y0)
    me = bpy.data.meshes.new("tooth")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("tooth", me)
    bpy.context.collection.objects.link(ob)
    for count, step in ((n_across, (STEP_X, 0, 0)), (n_rows, (0, 2 * STEP_Y, 0))):
        mod = ob.modifiers.new("array", "ARRAY")
        mod.count = count
        mod.use_relative_offset = False
        mod.use_constant_offset = True
        mod.constant_offset_displace = Vector(step) * CM
        mod.use_merge_vertices = False
    dg = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return done


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = PARTS["materials"]
    steel = material("steel", "#c9ccd1", 0.32, 0.35)
    red = material("red_rubber", "#c8281e", 0.75)
    black = material("black_rubber", "#1e1e20", 0.8)
    assert all(n in mats for n in ("steel", "red_rubber", "black_rubber"))

    # blade: the outline pushed down from Z 0 (the coarse face) to the blade's thickness
    bm = bmesh.new()
    pts = blade_outline()
    top = [bm.verts.new(v(x, y, 0)) for x, y in pts]
    bot = [bm.verts.new(v(x, y, -BLADE_T)) for x, y in pts]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    bridge(bm, [bot, top])
    blade = finish(bm, "blade", steel)

    # teeth: long rows (5) and short rows (4) take turns, each shifted half a step sideways; the
    # first and last rows are long. Applied arrays, joined into one object, flat-shaded so every
    # face catches the light on its own
    half = (ROWS - 1) / 2 * STEP_Y
    n_long, n_short = (ROWS + 1) // 2, ROWS // 2
    bm = bmesh.new()
    for me in (tooth_rows(LONG_ROW, -(LONG_ROW - 1) / 2 * STEP_X, n_long, -half),
               tooth_rows(SHORT_ROW, -(SHORT_ROW - 1) / 2 * STEP_X, n_short, -half + STEP_Y)):
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    teeth = finish(bm, "teeth", steel, smooth_deg=None, recalc=False)

    # tang: a flat strip from the shoulders (pushed SINK into the blade) back into the ferrule
    bm = bmesh.new()
    box = bmesh.ops.create_cube(bm, size=1.0)
    y0, y1 = SHOULDER_Y - SINK, SHOULDER_Y + TANG_L
    for p in box["verts"]:
        p.co = v(p.co.x * TANG_W, (y0 + y1) / 2 + p.co.y * (y1 - y0), AXIS_Z + p.co.z * BLADE_T)
    tang = finish(bm, "tang", steel)

    # ferrule: a steel ring, its front edge rounded, closed at the front where the tang goes in
    R = FER_D / 2
    prof = [(FER_ROUND * (1 - math.cos(math.radians(a))), R - FER_ROUND + FER_ROUND * math.sin(math.radians(a)))
            for a in (0, 45, 90)]
    bm = bmesh.new()
    lathe_into(bm, prof + [(FER_L, R)], FER_Y0)
    ferrule = finish(bm, "ferrule", steel)

    # grip: pear-shaped, slim at the ferrule, widest two-thirds back, easing in to the end band
    bm = bmesh.new()
    lathe_into(bm, [(y, grip_r(y)) for y in (0, 1.5, 3.0, 4.3, GRIP_AT, 6.8, GRIP_L)], FER_Y1)
    grip = finish(bm, "grip", red)

    # end band: straight, then a low dome (3 rings) to a point on the axis
    r = BAND_D / 2
    straight = BAND_L - DOME
    prof = [(0, r)] + [(straight + DOME * math.sin(math.radians(a)), r * math.cos(math.radians(a)))
                       for a in (0, 35, 65)] + [(BAND_L, 0)]
    bm = bmesh.new()
    lathe_into(bm, prof, GRIP_Y1)
    band = finish(bm, "end_band", black)

    return [blade, teeth, tang, ferrule, grip, band]


def grip_r(y):
    """The grip's radius y cm behind the ferrule"""
    r0, rm, r1 = GRIP_D0 / 2, GRIP_DMAX / 2, GRIP_D1 / 2
    if y <= GRIP_AT:
        return r0 + (rm - r0) * (1 - math.cos(math.pi * y / GRIP_AT)) / 2
    return r1 + (rm - r1) * math.cos(math.pi / 2 * (y - GRIP_AT) / (GRIP_L - GRIP_AT))


# ---------- checks ----------


def world_verts(ob, idx=None):
    mw = ob.matrix_world
    vs = ob.data.vertices
    return [mw @ vs[i].co for i in (range(len(vs)) if idx is None else idx)]


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    est = PARTS.get("triangle_estimate", {})
    print("PART        X size  Y size  Z size (cm)  tris (est)   X from..to      Y from..to      Z from..to")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector([min(p[i] for p in vs) for i in range(3)])
        b = Vector([max(p[i] for p in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s, a, b = (b - a) / CM, a / CM, b / CM
        print(f"{ob.name:10s}  {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {n:5d} ({est.get(ob.name, '?'):>4})"
              f"   {a.x:6.2f}..{b.x:6.2f}  {a.y:6.2f}..{b.y:6.2f}  {a.z:6.2f}..{b.z:6.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE       {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {tris:5d}   (budget {PARTS['budget']['triangles']})")
    print(f"BOUNDS cm   min {tuple(round(x / CM, 3) for x in lo)}  max {tuple(round(x / CM, 3) for x in hi)}")
    print("MATERIALS", len({m.name for ob in parts for m in ob.data.materials}),
          sorted({m.name for ob in parts for m in ob.data.materials}))
    teeth = next(ob for ob in parts if ob.name == "teeth")
    print("TEETH", len(islands(teeth)), "teeth, expected", T["total_teeth"])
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


def gap(ta, va, tb, vb):
    """(gap, deepest overlap) between two meshes, in cm. Gap 0 means they touch or cross."""
    g = 0.0 if ta.overlap(tb) else min(min(tb.find_nearest(x)[3] for x in va),
                                       min(ta.find_nearest(x)[3] for x in vb))
    deep = 0.0
    for t, pts in ((tb, va), (ta, vb)):
        for x in pts:
            if inside(t, x):
                deep = max(deep, t.find_nearest(x)[3])
    return g / CM, deep / CM


def joints(parts):
    """Every part against every part its attaches_to names. A part in several pieces (the teeth)
    must have every piece touching a part it attaches to."""
    by = {ob.name: ob for ob in parts}
    trees = {n: tree(ob) for n, ob in by.items()}
    ok = True
    print("JOINTS      part -> attaches to: gap cm, deepest overlap cm (gap must be 0, overlap under 0.1)")
    for spec in PARTS["parts"]:
        ob = by[spec["name"]]
        targets = [n for n in by if n != ob.name and re.search(rf"\b{n}\b", spec["attaches_to"])]
        for n in targets:
            g, d = gap(*trees[ob.name], *trees[n])
            allowed, why = HIDDEN.get(frozenset((ob.name, n)), (0.1, ""))
            good = g < 0.005 and d < allowed + 0.005
            ok &= good
            note = f"  (hidden inside on purpose: {why})" if why else ""
            print(f"  {ob.name:8s} -> {n:8s}  gap {g:6.3f}  overlap {d:5.3f}  {'OK' if good else 'FIX'}{note}")
        pieces = islands(ob)
        if len(pieces) > 1:
            worst, floating = 0.0, 0
            for polys in pieces:
                best = min(gap(*tree(ob, polys), *trees[n])[0] for n in targets)
                worst = max(worst, best)
                floating += best >= 0.005
            ok &= floating == 0
            print(f"  {ob.name:8s} {len(pieces)} pieces: largest gap {worst:6.3f}, "
                  f"{floating} floating  {'OK' if floating == 0 else 'FIX'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def check_glb():
    with open(OUT_GLB, "rb") as f:
        data = f.read()
    n = struct_len = int.from_bytes(data[12:16], "little")
    gl = json.loads(data[20:20 + struct_len])
    print("GLB NODES", [nd.get("name") for nd in gl["nodes"]], " MATERIALS",
          [m["name"] for m in gl.get("materials", [])], " SIZE", len(data), "bytes")
    del n


# ---------- the preview ----------


GAME_D = Vector((0.3863, 0.6695, 0.6345)).normalized()    # where the game's camera sees it from
GAME_UP = Vector((-0.317, -0.5496, 0.773)).normalized()   # (worked out from picks.gd's 'blade' turn)
GAME_PX = 350                                             # the whole rasp's length on screen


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
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.34, 0.4, 1)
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

    def boxed(a, b):
        a, b = Vector(a) * CM, Vector(b) * CM
        return [Vector((x, y, z)) for x in (a.x, b.x) for y in (a.y, b.y) for z in (a.z, b.z)]
    whole = [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
    tip_box = boxed((-2.6, -16.6, -0.6), (2.6, -11.0, 0.3))
    heel_box = boxed((-2.6, 14.0, -1.8), (2.6, 23.5, 1.3))
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    W, H = 1536, 320
    views = [   # name, camera direction from what it looks at, up on screen, what it fits, pixels, label
        ("side", X, Z, whole, (W, H), "SIDE, from +X. Up +Z, right +Y"),
        ("top", Z, -X, whole, (W, H), "TOP (coarse face), from +Z. Up -X, right +Y"),
        ("bottom", -Z, X, whole, (W, H), "BOTTOM, from -Z. Up +X, right +Y"),
        ("front", -Y, Z, whole, (384, 384), "FRONT, from -Y (tip)"),
        ("teeth", Vector((0.45, -0.55, 0.7)).normalized(), Z, tip_box, (384, 384), "teeth close-up"),
        ("teeth_top", Z, Y, tip_box, (384, 384), "teeth from above"),
        ("heel", Vector((1, 0.35, 0.9)).normalized(), Z, heel_box, (384, 384), "heel, tang, ferrule"),
        ("threeq", Vector((1, -0.8, 0.7)).normalized(), Z, whole, (W, 512), "three-quarter, from +X -Y +Z"),
    ]
    tiles = {}

    def shoot(name, d, up, box, rx, ry, text, span=None, centre=None, samples=None):
        scene.render.resolution_x, scene.render.resolution_y = rx, ry
        if samples:
            scene.eevee.taa_render_samples = samples
        zc = d
        xc = up.cross(zc).normalized()
        yc = zc.cross(xc)
        if centre is None:
            centre = sum(box, Vector()) / len(box)
        cam.matrix_world = Matrix.Translation(centre + d * 1.0) @ Matrix((xc, yc, zc)).transposed().to_4x4()
        if span is None:
            half_w = max(abs((p - centre).dot(xc)) for p in box)
            half_h = max(abs((p - centre).dot(yc)) for p in box)
            span = max(half_w * 2, half_h * 2 * rx / ry) * 1.1      # ortho_scale is the wider side
        cam.data.ortho_scale = span
        cam.data.clip_end = 5
        label.hide_render = not text
        label.data.body = text or " "
        label.data.size = span * 0.035 * (512 / rx) * (1.6 if rx > 512 else 1.25)
        label.location = (-span * 0.48, span * ry / rx * 0.5 - label.data.size * 1.3, -0.3)
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles[name] = np.array(img.pixels[:]).reshape(ry, rx, 4)

    full = scene.eevee.taa_render_samples
    for name, d, up, box, (rx, ry), text in views:
        shoot(name, d, up, box, rx, ry, text, samples=full)

    # game size: the whole rasp about 350 px long, seen the way picks.gd's 'blade' turn shows it.
    # The game has no anti-aliasing switched on, so "raw" is one sample a pixel (what the game
    # shows); "smoothed" is Eevee's usual many samples; "moved" is raw again with the rasp swung 2
    # degrees and nudged a third of a pixel, to see whether the teeth flicker as it moves.
    xc = GAME_UP.cross(GAME_D).normalized()
    length_on_screen = (Vector((0, BAND_Y1 - TIP_Y, 0)) - GAME_D * GAME_D.y * (BAND_Y1 - TIP_Y)).length * CM
    gx, gy = 512, 384
    span = length_on_screen / GAME_PX * gx
    mid = Vector((0, (TIP_Y + BAND_Y1) / 2, -0.2)) * CM
    swung = Matrix.Rotation(math.radians(2), 3, GAME_D)
    nudge = (xc + GAME_UP) * span / gx / 3
    for name, d, up, centre, samples in (("game_smooth", GAME_D, GAME_UP, mid, full),
                                         ("game_raw", GAME_D, GAME_UP, mid, 1),
                                         ("game_moved", GAME_D, swung @ GAME_UP, mid + nudge, 1)):
        shoot(name, d, up, None, gx, gy, None, span=span, centre=centre, samples=samples)
    scene.eevee.taa_render_samples = full

    aim = Vector((0, 0, 0)) - mid                     # the middle of the toothed field, on screen
    aim_px = (int(gx / 2 + aim.dot(xc) / span * gx), int(gy / 2 + aim.dot(GAME_UP) / span * gx))

    def blow_up(img, k=3, w=256, h=160):
        """the middle of the toothed field, each pixel made k x k (no smoothing)"""
        cx, cy = aim_px
        cx, cy = min(max(cx, w // 2), gx - w // 2), min(max(cy, h // 2), gy - h // 2)
        crop = img[cy - h // 2:cy + h // 2, cx - w // 2:cx + w // 2]
        return np.repeat(np.repeat(crop, k, 0), k, 1)

    rows = [[tiles["side"]], [tiles["top"]], [tiles["bottom"]],
            [tiles["front"], tiles["teeth"], tiles["teeth_top"], tiles["heel"]], [tiles["threeq"]],
            [tiles["game_smooth"], tiles["game_raw"], tiles["game_moved"]],
            [blow_up(tiles["game_raw"]), blow_up(tiles["game_moved"])]]
    sheet = np.concatenate([np.concatenate(r, 1) for r in reversed(rows)], 0)   # Blender's rows go bottom up
    out = bpy.data.images.new("preview", sheet.shape[1], sheet.shape[0])
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = OUT_PNG
    out.file_format = "PNG"
    out.save()
    print("PREVIEW", OUT_PNG, sheet.shape[1], "x", sheet.shape[0])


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
