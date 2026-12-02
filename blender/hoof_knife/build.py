"""The hoof knife (pick tier 2), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/hoof_knife/build.py

Writes godot/models/hoof_knife.glb (for the game) and blender/hoof_knife/preview.png (front, side,
bottom, top, three-quarter and a close-up of the blade), and prints each part's measured size in cm
and the gap at every joint.

Which way it points: the origin is the middle of the blade's curved edge (the belly). The handle runs
along +Y. The blade is a flat strip standing in the Y-Z plane: its flat faces point +X and -X (the
-X face is the flat back that lies on the sole; the +X face carries the bevel), its spine is on top
and its edge underneath. It curves down (-Z) toward the tip and the hook curls back toward the
handle, so the curve shows in profile when looked at along X.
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
OUT_GLB = os.path.join(ROOT, "godot", "models", "hoof_knife.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
STRAIGHT, SWEEP, SWEEP_DEG = 4.0, 3.2, 55      # blade: straight out of the handle, then the curve (along the edge)
TALL, TALL_HOOK = 1.3, 0.6                       # blade height along the straight part; where the hook starts
SPINE, BEVEL = 0.25, 0.5                         # spine thickness; height of the ground bevel above the edge
EDGE_W = 0.02                                    # the edge isn't a knife-thin sliver, so it shades cleanly
HOOK_TURN, HOOK_STRIP = 180, 0.5                 # the hook curls 180 degrees; the strip narrows to 0.5 tall
HOOK_R0, HOOK_R1 = 0.22, 0.18                    # the curl's inside (the edge) tightens from this radius to this, leaving an open gap
HOOK_STEPS, SWEEP_STEPS = 10, 8
INTO_HANDLE = 0.7                               # the blade carries on 0.7 cm into the wood, where the tang takes over
HANDLE, BOW = 12.0, 0.5                          # handle length; how far its middle bows up from the blade line
FRONT = (0.8, 1.1)                               # handle half-width (X) and half-height at the front
BACK = (1.0, 1.4)                                # ... and at its fattest, near the back
BUTT = 1.5                                       # the rounded butt takes the last 1.5 cm
FRONT_ROUND = 0.2                                # the front edge is rounded over this much
OVAL = 18                                        # points round the handle's oval (plus 2 for the slot)
SLOT_W, SLOT_D = 0.35, 0.3                       # the slot along the underside: wider than the tang, 0.3 deep
SLOT_START, SLOT_END = 0.5, 9.15
TANG_START, TANG = 0.55, 8.5                     # measured along the centre line; down at the tang this is 0.4 short of the (curve-square) front face
TANG_W, TANG_TALL, TANG_SUNK = 0.25, 1.6, 0.05   # thickness, height (up inside the wood), how far it sits up in the slot
RIVETS = (2.5, 5.5)                              # rivets' distance from the handle's front
RIVET_R, DOME, SINK, PIN_R = 0.35, 0.08, 0.05, 0.15
RIVET_SIDES = 16
HOOK_EDGE = []                                   # the hook's edge line, kept for the report

# ---------- helpers ----------


def srgb(hex_):
    """'#9b5b34' -> a linear colour for Blender"""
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
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-7)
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


def loft(name, path, sections, mat, tangents=None):
    """A solid along a path in the Y-Z plane. sections[i] is a loop of (x, n) points (in cm): x across,
    n in the path's plane, toward its 'up' side (+Z when the path heads toward -Y). A loop shrunk to
    nothing closes the end to a point; otherwise the ends are capped flat. Pass `tangents` to set each
    section's facing exactly (so two lofts that meet line up), otherwise it's guessed from the neighbours."""
    side = Vector((1, 0, 0))
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(path):
        if tangents:
            t = tangents[i].normalized()
        else:
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = t.cross(side).normalized()
        pts = [p + side * x + n * y for x, y in sections[i]]
        if max((q - p).length for q in pts) < 1e-6:
            rings.append([bm.verts.new(p * CM)] * len(pts))
        else:
            rings.append([bm.verts.new(q * CM) for q in pts])
    k = len(sections[0])
    for a, b in zip(rings, rings[1:]):
        for j in range(k):
            quad = [a[j], a[(j + 1) % k], b[(j + 1) % k], b[j]]
            uniq = list(dict.fromkeys(quad))
            if len(uniq) >= 3:
                bm.faces.new(uniq)
    for ring in (rings[0], rings[-1]):
        if len(set(ring)) > 1:
            c = bm.verts.new(sum((v.co for v in ring), Vector()) / k)
            for j in range(k):
                bm.faces.new([ring[j], ring[(j + 1) % k], c])
    return finish(bm, name, mat)


def lathe_into(bm, profile, base, axis, sides):
    """Add a turned shape to bm: profile [(distance along axis from base, radius), ...] in cm"""
    axis = Vector(axis).normalized()
    u = axis.orthogonal().normalized()
    w = axis.cross(u)
    rings = []
    for d, r in profile:
        if r < 1e-6:
            rings.append([bm.verts.new((base + axis * d) * CM)] * sides)
        else:
            rings.append([bm.verts.new((base + axis * d + (u * math.cos(a) + w * math.sin(a)) * r) * CM)
                          for a in (2 * math.pi * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            quad = list(dict.fromkeys([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]]))
            if len(quad) >= 3:
                bm.faces.new(quad)


def blade_section(h):
    """The blade's cross-section, measured up from the edge (n = 0) to the spine (n = h): a flat -X
    face, a square spine, and a single bevel on the +X face grinding down to the edge"""
    hw = SPINE / 2
    bev = min(BEVEL, h * 0.45)
    return [(-hw, h), (hw, h), (hw, bev), (-hw + EDGE_W, 0.0), (-hw, 0.0)]


# ---------- the handle's shape ----------


def handle_at(s):
    """The handle's centre line, s cm back from its front face: level with the blade's centre line at
    both ends, bowing up BOW cm in the middle like a banana"""
    return Vector((0, s, BOW * math.sin(math.pi * min(max(s, 0), HANDLE) / HANDLE)))


def handle_size(s):
    """Half-width (X), half-height and butt scale of the handle's oval, s cm back from its front"""
    swell_end = HANDLE - BUTT
    f = min(max(s, 0) / swell_end, 1)
    rx, rz = FRONT[0] + (BACK[0] - FRONT[0]) * f, FRONT[1] + (BACK[1] - FRONT[1]) * f
    k = 1.0
    if s > swell_end:
        k = math.sqrt(max(0.0, 1 - ((s - swell_end) / BUTT) ** 2))
    return rx, rz, k


def slot_edge(s):
    """Height (below the centre line, in the handle's own up direction) of the underside at the slot's edge"""
    rx, rz, _ = handle_size(s)
    return -rz * math.sqrt(1 - (SLOT_W / 2 / rx) ** 2)


# ---------- the parts ----------


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    wood = material("wood", "#9b5b34", 0.7)
    steel = material("steel", "#b8bec6", 0.32, 0.35)
    brass = material("brass", "#c8a046", 0.35, 0.35)

    # ---- blade, built along its edge: straight along -Y, then the edge itself curves down ----
    sweep_r = SWEEP / math.radians(SWEEP_DEG)

    def edge_at(u):
        if u <= STRAIGHT:
            return Vector((0, -u, -TALL / 2)), math.radians(0)
        th = (u - STRAIGHT) / sweep_r
        return Vector((0, -STRAIGHT - sweep_r * math.sin(th), -TALL / 2 - sweep_r * (1 - math.cos(th)))), th

    def blade_h(u):   # full height along the straight; the spine comes down only inside the sweep
        if u <= STRAIGHT:
            return TALL
        return TALL + (TALL_HOOK - TALL) * (u - STRAIGHT) / SWEEP

    us = [-INTO_HANDLE, 0.0, STRAIGHT] + [STRAIGHT + SWEEP * i / SWEEP_STEPS for i in range(1, SWEEP_STEPS + 1)]
    def facing(th):
        return Vector((0, -math.cos(th), -math.sin(th)))

    blade = loft("blade", [edge_at(u)[0] for u in us], [blade_section(blade_h(u)) for u in us], steel,
                 [facing(edge_at(u)[1]) for u in us])
    belly = edge_at(STRAIGHT + SWEEP / 2)[0]          # the origin

    # ---- hook: the edge keeps curling, tighter and tighter, until the tip points back at the handle ----
    p, th = edge_at(STRAIGHT + SWEEP)
    hp, hs, ht = [p.copy()], [blade_section(TALL_HOOK)], [facing(th)]   # starts exactly where the blade ends
    dth = math.radians(HOOK_TURN) / HOOK_STEPS
    for i in range(1, HOOK_STEPS + 1):
        f = i / HOOK_STEPS
        r = HOOK_R0 + (HOOK_R1 - HOOK_R0) * f
        th += dth
        t = Vector((0, -math.cos(th), -math.sin(th)))
        p = p + t * r * dth
        hp.append(p.copy())
        ht.append(facing(th + dth / 2) if i < HOOK_STEPS else facing(th))
        hs.append(blade_section(TALL_HOOK + (HOOK_STRIP - TALL_HOOK) * min(1.0, f * 2)))
    # the tip ends in a short flat-cut end, like a real hoof knife's hook
    HOOK_EDGE[:] = [q - belly for q in hp]
    hook = loft("hook", hp, hs, steel, ht)

    # ---- handle: oval sections with a slot notched into the underside; built butt-first so 'up' is +Z ----
    rings = [(FRONT_ROUND * (1 - math.cos(math.radians(f))), FRONT_ROUND * (1 - math.sin(math.radians(f))))
             for f in (0, 45)]                                         # (s, inset): the rounded front edge
    rings += [(s, 0.0) for s in (FRONT_ROUND, SLOT_START - 0.02, SLOT_START, 3.0, 6.0, SLOT_END, SLOT_END + 0.02,
                                  HANDLE - BUTT)]
    rings += [(HANDLE - BUTT + BUTT * math.sin(math.radians(a)), 0.0) for a in (40, 70, 90)]
    hpath, hsec = [], []
    for s, inset in reversed(rings):
        rx, rz, k = handle_size(s)
        rx, rz = rx * k - inset, rz * k - inset
        sw = SLOT_W / 2 * k
        open_ = SLOT_START - 1e-4 <= s <= SLOT_END + 1e-4
        d = SLOT_D if open_ else 0.004 * k
        a0 = -math.acos(min(sw / rx, 1)) if rx > 1e-6 else 0
        a1 = math.pi - a0
        pts = [(rx * math.cos(a), rz * math.sin(a)) for a in (a0 + (a1 - a0) * j / (OVAL - 1) for j in range(OVAL))]
        zb = -rz * math.sqrt(max(0.0, 1 - (sw / rx) ** 2)) if rx > 1e-6 else 0.0
        pts += [(-sw, zb + d), (sw, zb + d)]
        hpath.append(handle_at(s))
        hsec.append(pts)
    handle = loft("handle", hpath, hsec, wood)

    # ---- tang: the steel strip up in the slot, following the handle's curve ----
    ts = [TANG_START + TANG, 6.0, 3.0, TANG_START]
    tsec = []
    for s in ts:
        lo = slot_edge(s) + TANG_SUNK
        tsec.append([(-TANG_W / 2, lo), (TANG_W / 2, lo), (TANG_W / 2, lo + TANG_TALL), (-TANG_W / 2, lo + TANG_TALL)])
    tang = loft("tang", [handle_at(s) for s in ts], tsec, steel)

    # ---- rivets: a low domed head on each side, sunk a hair into the wood, and a pin through the tang ----
    rivets = []
    for name, s in zip(("rivet_front", "rivet_back"), RIVETS):
        c = handle_at(s)
        w = handle_size(s)[0]
        bm = bmesh.new()
        for sx in (1, -1):
            base = c + Vector((sx * (w - SINK), 0, 0))
            lathe_into(bm, [(0, RIVET_R), (SINK + 0.02, RIVET_R * 0.93), (SINK + 0.06, RIVET_R * 0.55),
                            (SINK + DOME, 0)], base, (sx, 0, 0), RIVET_SIDES)
        lathe_into(bm, [(0, 0), (0, PIN_R), (2 * (w - SINK), PIN_R), (2 * (w - SINK), 0)],
                   c - Vector((w - SINK, 0, 0)), (1, 0, 0), 6)
        rivets.append(finish(bm, name, brass))

    parts = [blade, hook, tang, handle] + rivets
    for ob in parts:
        ob.data.transform(Matrix.Translation(-belly * CM))
    return parts, belly


# ---------- checks ----------


def verts(ob):
    return [v.co / CM for v in ob.data.vertices]


def report(parts, belly):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART          length(Y)  across(X)  height(Z)   cm   triangles")
    for ob in parts:
        vs = [v.co for v in ob.data.vertices]
        a = Vector([min(v[i] for v in vs) for i in range(3)])
        b = Vector([max(v[i] for v in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s = (b - a) / CM
        print(f"{ob.name:12s}  {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {n:6d}")
    s = (hi - lo) / CM
    print(f"WHOLE         {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {tris:6d}  (budget 1200)")
    print("MATERIALS", len({m.name for ob in parts for m in ob.data.materials}))

    by = {ob.name: ob for ob in parts}
    front = -belly.y                                  # the handle's front face, in origin coordinates
    straight_edge = -TALL / 2 - belly.z               # the straight part's edge line
    hook, blade = verts(by["hook"]), verts(by["blade"])
    out = blade + hook
    print(f"BLADE tall {TALL:.2f} along the straight, {TALL_HOOK:.2f} at the hook; reaches "
          f"{front - min(v.y for v in out):.2f} out of the handle; the hook's bottom is "
          f"{straight_edge - min(v.z for v in out):.2f} below the straight edge line")
    print(f"HOOK across: {max(v.y for v in hook) - min(v.y for v in hook):.2f} (Y)  "
          f"{max(v.z for v in hook) - min(v.z for v in hook):.2f} (Z); strip {HOOK_STRIP:.2f}; "
          f"curls {SWEEP_DEG + HOOK_TURN} degrees from straight in all; its tip is "
          f"{straight_edge - hook[-1].z:.2f} below the straight edge line, {front - hook[-1].y:.2f} out from the handle")
    z0, z1, zm = handle_at(0).z, handle_at(HANDLE).z, handle_at(HANDLE / 2).z
    print(f"HANDLE ends {z0:.2f} and {z1:.2f} from the blade line (within 0.3), middle bows {zm:.2f}; "
          f"front {2 * FRONT[0]:.1f} wide x {2 * FRONT[1]:.1f} tall, back {2 * BACK[0]:.1f} x {2 * BACK[1]:.1f}; "
          f"{OVAL + 2} points round; front edge rounded {FRONT_ROUND:.2f}")
    # the gap inside the hook: from the tip's edge to the nearest point of the edge on the other side of the curl
    tip = HOOK_EDGE[-1]
    far = [q for q in HOOK_EDGE if (q - tip).length > 0 and HOOK_EDGE.index(q) <= len(HOOK_EDGE) // 2]
    print(f"HOOK inside gap: {min((q - tip).length for q in far):.2f} cm across the opening, "
          f"inside radius {HOOK_R0:.2f} to {HOOK_R1:.2f}; tip cut flat")
    tg = verts(by["tang"])
    hv = verts(by["handle"])
    zlow = min(v.z for v in tg)
    face = min(v.y for v in hv if v.z < zlow + 0.3)  # the front face is square to the curved handle, so measure it down at the tang
    print(f"TANG {max(v.y for v in tg) - min(v.y for v in tg):.2f} long, starts {min(v.y for v in tg) - face:.2f} "
          f"back from the front face, sits {TANG_SUNK:.2f} up in a {SLOT_W:.2f} slot ({(SLOT_W - TANG_W) / 2:.3f} gap each side), "
          f"{TANG_TALL:.2f} tall")
    for name, s in zip(("rivet_front", "rivet_back"), RIVETS):
        rv = verts(by[name])
        print(f"{name}: {max(v.y for v in rv) - min(v.y for v in rv):.2f} across, {s:.1f} from the handle's front, "
              f"{RIVET_SIDES} sides, dome {DOME:.2f} proud")
    near = min(v.yz.length for v in blade)
    print(f"ORIGIN check: nearest blade point in the Y-Z plane is {near:.3f} cm from the origin (should be 0); "
          f"front of the hook at y = {lo.y / CM:.2f}, butt at y = {hi.y / CM:.2f}")
    return lo, hi


def joints(parts):
    """For every part, the gap to each part named in its attaches_to (0 = touching or overlapping)"""
    by = {ob.name: ob for ob in parts}
    trees = {}
    for ob in parts:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        trees[ob.name] = (BVHTree.FromBMesh(bm), [v.co.copy() for v in bm.verts])
        bm.free()
    worst = 0.0
    print("JOINTS (gap in cm; 0 = touching or overlapping)")
    for p in PARTS["parts"]:
        for other in by:
            if other == p["name"] or not re.search(r"\b" + other + r"\b", p["attaches_to"]):
                continue
            (ta, va), (tb, vb) = trees[p["name"]], trees[other]
            if ta.overlap(tb):
                gap = 0.0
            else:
                gap = min(min(tb.find_nearest(v)[3] for v in va), min(ta.find_nearest(v)[3] for v in vb)) / CM
                gap = 0.0 if gap < 0.005 else gap
            worst = max(worst, gap)
            print(f"  {p['name']:12s} -> {other:12s} {gap:6.3f}  {'OK' if gap == 0 else 'GAP'}")
    print("JOINTS", "ALL OK" if worst == 0 else f"WORST GAP {worst:.3f} cm")


def render(lo, hi, parts):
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
    steel = [v.co for ob in parts if ob.name in ("blade", "hook") for v in ob.data.vertices]
    b_lo = Vector([min(v[i] for v in steel) for i in range(3)])
    b_hi = Vector([max(v[i] for v in steel) for i in range(3)])
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    views = [   # name, where the camera sits (direction from what it looks at), what it looks at, how much it must fit
        ("front", Vector((0, -1, 0)), center, max(size.x, size.z)),
        ("side", Vector((1, 0, 0)), center, max(size.y, size.z)),
        ("bottom", Vector((0, 0, -1)), center, max(size.x, size.y)),
        ("top", Vector((0, 0, 1)), center, max(size.x, size.y)),
        ("threeq", Vector((1, -0.8, 0.7)).normalized(), center, size.length * 0.85),
        ("blade", Vector((1, 0, 0)), (b_lo + b_hi) / 2, max((b_hi - b_lo).y, (b_hi - b_lo).z) * 1.1),
    ]
    tiles = {}
    for name, d, at, fit in views:
        cam.location = at + d * 1.0
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y" if name in ("top", "bottom") else "Z").to_euler()
        cam.data.ortho_scale = fit * 1.2
        cam.data.clip_end = 5
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles[name] = np.array(img.pixels[:]).reshape(512, 512, 4)
    # a 3x2 sheet: front, side, bottom on top; top, three-quarter, blade close-up below
    # (Blender's image rows go bottom up, so the lower row comes first)
    rows = [["front", "side", "bottom"], ["top", "threeq", "blade"]]
    sheet = np.concatenate([np.concatenate([tiles[n] for n in row], 1) for row in reversed(rows)], 0)
    out = bpy.data.images.new("preview", 1536, 1024)
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = OUT_PNG
    out.file_format = "PNG"
    out.save()
    print("PREVIEW", OUT_PNG, "(top row: front, side, bottom; lower row: top, three-quarter, blade close-up from +X)")


def export(parts):
    for ob in bpy.data.objects:
        ob.select_set(ob in parts)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True, export_apply=True)
    print("EXPORTED", OUT_GLB)


parts, belly = build()
lo, hi = report(parts, belly)
joints(parts)
export(parts)
render(lo, hi, parts)
