"""The starter hoof pick on the shared wooden handle (tool tier 0), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/hoof_pick_wood/build.py

Writes godot/models/hoof_pick_wood.glb (for the game) and blender/hoof_pick_wood/preview.png, and
prints each part's measured size in cm, the triangle and material counts, and the joints check.

The hook is the approved red-grip pick's hook (blender/hoof_pick/build.py), the same sizes and the
same sweep. Only the handle end changes: the red rubber grip, collar and cap become the shared
wooden handle (blender/CLAUDE.md), with the steel tang showing in a slot underneath and two brass
rivets through the side.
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
OUT_GLB = os.path.join(ROOT, "godot", "models", "hoof_pick_wood.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS_JSON = os.path.join(HERE, "parts.json")
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
# the hook: exactly the red-grip pick's numbers
ROD = 0.5            # hook and shank rod thickness
HOOK_FWD = 1.65      # how far the hook reaches forward of the shank (its radius that way)
HOOK_DOWN = 0.75     # half the hook's depth
HOOK_TURN = 200      # degrees it curls
LEAD = 0.0           # straight bit before it starts to bend
TIP_LEN = 1.0        # the last bit of the hook is flattened into a blunt chisel tip

SHANK = 3.5          # the bare rod from the hook to the handle's front face
SHANK_IN = 0.6       # how far the rod runs on inside the wood (hidden), to meet the tang

# the shared wooden handle
HANDLE = 11.0
TALL0, TALL1 = 2.2, 2.8   # front and back height
WIDE0, WIDE1 = 1.7, 2.0   # front and back width
BOW = 0.5            # the banana curve: the middle bows up this much
BUTT = 1.0           # the last cm rounds off into the butt
FRONT_R = 0.2        # the front edge is rounded over this radius
SLOT_W = 0.5         # the slot underneath is wider than the tang, so a dark gap shows each side
SLOT_D = 0.4         # and this deep, measured from the wood at the slot's edges

TANG = 7.5
TANG_W = 0.3
TANG_FROM = 0.4      # the slot and tang stop this far short of the front face
TANG_UNDER = 0.05    # the tang's outer face sits this far under the wood surface

RIVET_D = 0.7        # across
RIVET_DOME = 0.08    # how far the low dome stands off the wood
RIVET_SINK = 0.06    # how far its base sits in the wood (so its rim never lifts off the curved side)
RIVET_SIDES = 16
RIVETS_AT = (2.5, 5.5)   # from the handle's front end, 3.0 apart, like the other wooden-handled tools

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


def finish(bm, name, mat, sharp=50):
    """Turn a bmesh into a smooth-shaded object with one material"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(sharp))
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


def loft(bm, rings_cm, close_ends):
    """Join rings of (x, y, z) points (cm) with quads; close_ends: list of 'fan' / 'flat' / None"""
    rings = [[bm.verts.new(Vector(p) * CM) for p in r] for r in rings_cm]
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])
    for ring, how in zip((rings[0], rings[-1]), close_ends):
        if how == "flat":
            bm.faces.new(ring)
        elif how == "fan":
            c = bm.verts.new(sum((v.co for v in ring), Vector()) / n)
            for k in range(n):
                bm.faces.new([ring[k], ring[(k + 1) % n], c])
    return rings


# ---------- the handle's shape (y here is measured from the handle's front end) ----------


def smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def centre_z(y):
    """The banana curve: the middle of the handle bows up by BOW"""
    return BOW * math.sin(math.pi * min(max(y / HANDLE, 0.0), 1.0))


def half_sizes(y):
    """(half width, half height) of the oval at y, swelling toward the back, rounding off at the butt"""
    t = y / (HANDLE - BUTT)
    a = (WIDE0 + (WIDE1 - WIDE0) * smooth(t)) / 2
    b = (TALL0 + (TALL1 - TALL0) * smooth(t)) / 2
    s = 1.0
    if y < FRONT_R:                                   # the rounded front edge: a quarter circle
        inset = FRONT_R - math.sqrt(max(0.0, FRONT_R ** 2 - (FRONT_R - y) ** 2))
        return a - inset, b - inset
    if y > HANDLE - BUTT:                             # the rounded butt
        u = (y - (HANDLE - BUTT)) / BUTT
        s = math.sqrt(max(0.0, 1 - u * u))
    return a * s, b * s


def slot_edge_z(y):
    """The wood surface at the slot's edges"""
    a, b = half_sizes(y)
    return centre_z(y) - b * math.sqrt(1 - (SLOT_W / 2 / a) ** 2)


ELLIPSE_PTS = 20     # plus the slot's two corners: 22 sides around (24 goes over the 1,200 budget)


def handle_ring(y, slot):
    """One oval cross-section; the two bottom points make the tang's slot (or close it, behind the tang)"""
    a, b = half_sizes(y)
    c = centre_z(y)
    w = SLOT_W / 2
    fw = math.asin(min(w / a, 1.0))
    pts = []
    for k in range(ELLIPSE_PTS):     # from the slot's right edge, over the top, to its left edge
        f = fw + (2 * math.pi - 2 * fw) * k / (ELLIPSE_PTS - 1)
        pts.append((a * math.sin(f), y, c - b * math.cos(f)))
    if slot:
        floor = slot_edge_z(y) + SLOT_D
        pts += [(-w, y, floor), (w, y, floor)]
    else:                            # no slot: two points on the oval's bottom
        z = c - b * math.sqrt(1 - (w / 2 / a) ** 2)
        pts += [(-w / 2, y, z), (w / 2, y, z)]
    return pts


# ---------- the parts ----------


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)
    wood = material("wood", "#9b5b34", 0.7)
    brass = material("brass", "#c8a046", 0.3, 0.35)

    # hook: the red-grip pick's code, unchanged. It starts where the shank ends (y = 0), goes
    # forward a little, then curls down and back
    path, sections = [], []
    steps = 18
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

    # shank: the bare rod, from inside the hook's start to just into the wood
    shank = lathe("shank", [(-0.05, 0), (-0.05, ROD / 2), (SHANK + SHANK_IN, ROD / 2),
                            (SHANK + SHANK_IN, 0)], steel, 8)

    # handle: oval rings along Y, the slot open underneath for the tang's length
    h0 = SHANK
    t0, t1 = TANG_FROM, TANG_FROM + TANG
    front = [FRONT_R * (1 - math.sin(math.radians(d))) for d in (0, 30, 60, 90)]
    body = [t0, 2.6, 5.2, t1]                 # the slot runs between these (the tang rides them too)
    ys = front + [t0 - 0.04] + body + [t1 + 0.04] + [
        HANDLE - BUTT, HANDLE - BUTT * 0.5, HANDLE - BUTT * 0.2, HANDLE - BUTT * 0.05]
    rings = [[(x, y + h0, z) for x, _, z in handle_ring(y, t0 - 1e-6 <= y <= t1 + 1e-6)] for y in ys]
    bm = bmesh.new()
    ring = loft(bm, rings, ("fan", None))[-1]
    # the butt's last point, on the centre line
    apex = bm.verts.new(Vector((0, (h0 + HANDLE) * CM, centre_z(HANDLE) * CM)))
    n = len(ring)
    for k in range(n):
        bm.faces.new([ring[k], ring[(k + 1) % n], apex])
    handle = finish(bm, "handle", wood, sharp=40)

    # tang: a flat steel strip standing on edge in the slot, its bottom edge flush with the wood,
    # running up inside the handle to the rod's end
    bm = bmesh.new()
    w = TANG_W / 2
    trings = []
    for y in body:            # the same stations as the handle's rings, so it follows the curve exactly
        bot = slot_edge_z(y) + TANG_UNDER
        top = centre_z(y) + 0.05
        trings.append([(w, y + h0, bot), (w, y + h0, top), (-w, y + h0, top), (-w, y + h0, bot)])
    loft(bm, trings, ("flat", "flat"))
    tang = finish(bm, "tang", steel, sharp=40)

    # rivets: two, each with a slightly domed head on both sides of the handle
    bm = bmesh.new()
    r = RIVET_D / 2
    sides = RIVET_SIDES
    for yr in RIVETS_AT:
        a, _ = half_sizes(yr)
        c = centre_z(yr)
        for sx in (1, -1):
            base = a - RIVET_SINK
            ring_pts = []
            # a low spherical cap: the rim at the wood, then a ring on the curve, then the top
            for rad, x in ((r, base), (r * 0.6, a + RIVET_DOME * 0.66)):
                ring_pts.append([(sx * x, yr + h0 + rad * math.cos(2 * math.pi * k / sides),
                                  c + rad * math.sin(2 * math.pi * k / sides)) for k in range(sides)])
            rr = loft(bm, ring_pts, (None, None))   # the base is hidden in the wood
            top = bm.verts.new(Vector((sx * (a + RIVET_DOME), yr + h0, c)) * CM)
            for k in range(sides):
                bm.faces.new([rr[-1][k], rr[-1][(k + 1) % sides], top])
    rivets = finish(bm, "rivets", brass, sharp=70)

    parts = [hook, shank, handle, tang, rivets]
    # the origin goes at the hook's tip, where the game holds the pick to the mouse
    for ob in parts:
        ob.data.transform(Matrix.Translation(-tip * CM))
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
    print("MATERIALS", len({m.name for ob in parts for m in ob.data.materials}),
          sorted({m.name for ob in parts for m in ob.data.materials}))
    return lo, hi


def handle_section_report(parts):
    """The handle's height and width measured at its front, its widest, and the rivets"""
    me = next(o for o in parts if o.name == "handle").data
    ys = sorted({round(v.co.y / CM, 3) for v in me.vertices})
    print("HANDLE SECTIONS (y from the tip, cm): tall x wide")
    for y in ys:
        vs = [v.co / CM for v in me.vertices if abs(v.co.y / CM - y) < 1e-3]
        if len(vs) < 5:
            continue
        print(f"   y={y:6.2f}  tall {max(v.z for v in vs) - min(v.z for v in vs):.2f}"
              f"  wide {max(v.x for v in vs) - min(v.x for v in vs):.2f}"
              f"  centre z {(max(v.z for v in vs) + min(v.z for v in vs)) / 2:+.2f}")


def islands(me):
    """Split a mesh's polygons into connected pieces (each rivet head is its own piece)"""
    parent = list(range(len(me.vertices)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for e in me.edges:
        a, b = find(e.vertices[0]), find(e.vertices[1])
        parent[a] = b
    groups = {}
    for p in me.polygons:
        groups.setdefault(find(p.vertices[0]), []).append(p.index)
    return list(groups.values())


def bvh_of(me, polys=None):
    polys = polys if polys is not None else range(len(me.polygons))
    used = sorted({v for i in polys for v in me.polygons[i].vertices})
    remap = {v: k for k, v in enumerate(used)}
    verts = [me.vertices[v].co.copy() for v in used]
    faces = [[remap[v] for v in me.polygons[i].vertices] for i in polys]
    return BVHTree.FromPolygons(verts, faces), verts


def inside(bvh, p):
    """Is point p inside the closed mesh? Count crossings along a ray"""
    hits, o, d = 0, p.copy(), Vector((0.31, 0.93, 0.17)).normalized()
    for _ in range(50):
        loc, nrm, idx, dist = bvh.ray_cast(o, d)
        if loc is None:
            break
        hits += 1
        o = loc + d * 1e-6
    return hits % 2 == 1


def gap_and_depth(a, b):
    """(gap, depth) in cm: gap is 0 when the surfaces touch or cross; depth is how far a's points sink into b"""
    ta, va = a
    tb, vb = b
    crosses = bool(ta.overlap(tb))
    gap = 1e9
    depth = 0.0
    for p in va:
        q = tb.find_nearest(p)
        d = (q[0] - p).length
        if inside(tb, p):
            depth = max(depth, d)
            gap = 0.0
        else:
            gap = min(gap, d)
    for p in vb:
        q = ta.find_nearest(p)
        if not inside(ta, p):
            gap = min(gap, (q[0] - p).length)
        else:
            gap = 0.0
    if crosses:
        gap = 0.0
    return gap / CM, depth / CM


# parts set into the wood on purpose: the hidden part of them doesn't show, so its depth is fine
INSIDE = "inside the wood, where the rod meets the tang"
HIDDEN_ON_PURPOSE = {("tang", "handle"): "the tang runs up inside the wood; only its bottom edge shows",
                     ("shank", "handle"): "the rod runs 0.6 into the wood to meet the tang",
                     ("handle", "shank"): "the rod runs 0.6 into the wood to meet the tang",
                     ("shank", "tang"): INSIDE, ("tang", "shank"): INSIDE}


def joints(parts):
    spec = json.load(open(PARTS_JSON))
    names = [p["name"] for p in spec["parts"]]
    by_name = {o.name: o for o in parts}
    print("JOINTS CHECK (gap must be 0 cm; 'sinks' = how deep the part goes into the other)")
    ok = True
    for p in spec["parts"]:
        targets = [n for n in names if n != p["name"] and re.search(r"\b%s\b" % n, p["attaches_to"])]
        me = by_name[p["name"]].data
        pieces = islands(me) if p["name"] == "rivets" else [None]
        for t in targets:
            tb = bvh_of(by_name[t].data)
            for i, piece in enumerate(pieces):
                ga, da = gap_and_depth(bvh_of(me, piece), tb)
                label = p["name"] + (f"[{i + 1}]" if piece is not None else "")
                note = ""
                if ga > 0.0:
                    ok, note = False, "  <-- GAP"
                elif da > 0.1:
                    why = HIDDEN_ON_PURPOSE.get((p["name"], t))
                    if why:
                        note = f"  (hidden on purpose: {why})"
                    else:
                        ok, note = False, "  <-- sinks more than 1 mm"
                print(f"   {label:10s} -> {t:8s} gap {ga:6.3f}   sinks {da:6.3f}{note}")
    print("JOINTS", "OK" if ok else "PROBLEM")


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
    Z, X = Vector((0, 0, 1)), Vector((1, 0, 0))
    views = {   # where the camera sits (direction from the centre), which way is up, how much to fit
        "front": (Vector((0, -1, 0)), Z, max(size.x, size.z)),
        "side": (Vector((1, 0, 0)), Z, max(size.y, size.z)),
        "below": (Vector((0, 0, -1)), -X, max(size.x, size.y)),
        "top": (Vector((0, 0, 1)), X, max(size.x, size.y)),
        "threeq": (Vector((1, -0.8, 0.7)).normalized(), Z, size.length * 0.85),
        "threeq_below": (Vector((1, -0.8, -0.7)).normalized(), Z, size.length * 0.85),
    }
    tiles = []
    for name, (d, up, fit) in views.items():
        cam.location = center + d * 1.0
        # the camera looks down its own -Z, with its own +Y up the picture
        right = up.cross(d).normalized()
        cam.rotation_euler = Matrix((right, d.cross(right), d)).transposed().to_euler()
        cam.data.ortho_scale = fit * 1.2
        cam.data.clip_end = 5
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles.append(np.array(img.pixels[:]).reshape(512, 512, 4))
    # a 3x2 sheet: front, side, below on top; top, three-quarter, three-quarter from below
    # underneath (Blender's rows go bottom up)
    sheet = np.concatenate([np.concatenate(tiles[3:6], 1), np.concatenate(tiles[0:3], 1)], 0)
    out = bpy.data.images.new("preview", 1536, 1024)
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = OUT_PNG
    out.file_format = "PNG"
    out.save()
    print("PREVIEW", OUT_PNG, "(top row: front, side, below; bottom row: top, three-quarter, three-quarter from below)")


def export(parts):
    for ob in bpy.data.objects:
        ob.select_set(ob in parts)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True, export_apply=True)
    print("EXPORTED", OUT_GLB)


parts = build()
lo, hi = report(parts)
handle_section_report(parts)
joints(parts)
export(parts)
render(lo, hi)
