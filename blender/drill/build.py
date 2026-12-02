"""The power drill with a wire wheel (pick tier 3, the top tier), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/drill/build.py

Writes godot/models/drill.glb (for the game) and blender/drill/preview.png (four labelled views),
and prints each part's measured size in cm, the gap at every joint, and the wheel's spin centre
as it was exported, to check against parts.json.

Axes (Blender, Z up): the drill lies on its right side. The origin is the wire wheel's lowest rim
point. The barrel runs along +Y (wheel at the front, motor at the back), the grip and battery hang
toward +X, and the drill's left side faces up (+Z). The wire_wheel object's own origin is its centre,
(0, 0, 3.75) cm, and it spins about Y.
"""
import json
import math
import os
import struct

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "drill.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS_JSON = os.path.join(HERE, "parts.json")
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
WHEEL_R, FACE = 3.75, 1.6           # wire wheel radius and face width
TUFTS = 24
HUB_R, HUB_W = 1.5, 1.2
SHANK_R = 0.37                      # a 0.64 cm hex measured across its flats
CHUCK_Y0, CHUCK_Y1 = 3.5, 7.8
CHUCK_R0, CHUCK_R1, RIBS = 1.5, 2.15, 12
BODY_Y0, BODY_Y1 = 7.8, 20.0
GRIP_TOP_X, GRIP_TOP_Y = 2.0, 14.5  # where the grip's centre line starts (inside the body; trimmed)
GRIP_LEAN = 15
GRIP_DEEP, GRIP_WIDE = 4.5, 3.6
BAT_X0, BAT_X1 = 12.8, 18.8         # battery: tall along X
BAT_Y0, BAT_Y1 = 10.5, 21.5
BAT_W = 7.0
TRIG_LEN, TRIG_OUT, TRIG_W = 2.4, 1.0, 1.2
AXIS_Z = WHEEL_R                    # the barrel line: X = 0, Z = 3.75
SINK = 0.05                         # how far parts push into what they're fixed to (0.5 mm)

# the body: (y, radius) along the barrel, a narrow gearbox widening to the motor, rounded at the back
BODY_PROFILE = [(7.8, 2.2), (10.6, 2.2), (11.2, 2.35), (12.3, 2.8), (18.9, 2.8), (19.3, 2.7),
                (19.6, 2.45), (19.85, 1.95), (20.0, 1.0)]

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


def lathe_verts(bm, profile, sides, ripple=None, at=Vector()):
    """Spin a profile [(y, radius), ...] (cm) around a line along Y through `at`, like turning wood on
    a lathe; ripple(i, k) can bump ring i's radius at side k (for grip ribs). Returns the faces' verts."""
    rings = []
    for i, (y, r) in enumerate(profile):
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            rr = r + (ripple(i, k) if ripple else 0.0)
            ring.append(bm.verts.new(((at.x + rr * math.cos(a)) * CM, (at.y + y) * CM, (at.z + rr * math.sin(a)) * CM)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            quad = [a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]]
            if len({v.co.to_tuple(7) for v in quad}) >= 3:
                bm.faces.new(quad)
    return rings


def lathe(name, profile, mat, sides=12, ripple=None, at=Vector()):
    bm = bmesh.new()
    lathe_verts(bm, profile, sides, ripple, at)
    return finish(bm, name, mat)


def sweep(name, path, sections, mat, side, sides=8, fix_ends=None):
    """A tube along a path (cm); sections[i] = (half width along `side`, half depth across it).
    fix_ends(end, point) can move the first (end 0) or last (end 1) ring's points, to trim a tube's
    end against the surface it's fixed to."""
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = t.cross(side).normalized()
        rx, rn = sections[i]
        pts = [p + side * rx * math.cos(a) + n * rn * math.sin(a) for a in (2 * math.pi * k / sides for k in range(sides))]
        if fix_ends and i in (0, len(path) - 1):
            pts = [fix_ends(0 if i == 0 else 1, q) for q in pts]
        rings.append([bm.verts.new(q * CM) for q in pts])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]])
    for e, (ring, end) in enumerate(((rings[0], path[0]), (rings[-1], path[-1]))):   # close both ends
        c = fix_ends(e, end) if fix_ends else end
        cv = bm.verts.new(c * CM)
        for k in range(sides):
            bm.faces.new([ring[k], ring[(k + 1) % sides], cv])
    return finish(bm, name, mat)


def body_r(y):
    """The body's radius at y (cm), read off BODY_PROFILE"""
    for (y0, r0), (y1, r1) in zip(BODY_PROFILE, BODY_PROFILE[1:]):
        if y0 <= y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return 0.0


# ---------- the parts ----------


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    yellow = material("body_yellow", "#f2b51f", 0.4)
    black = material("black_plastic", "#232323", 0.8)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)
    axis = Vector((0, 0, AXIS_Z))

    # wire wheel: built round its own centre (its object origin), then moved up onto the barrel line
    bm = bmesh.new()
    lathe_verts(bm, [(-HUB_W / 2, 0), (-HUB_W / 2, HUB_R - 0.2), (-HUB_W / 2 + 0.15, HUB_R),
                     (HUB_W / 2 - 0.15, HUB_R), (HUB_W / 2, HUB_R - 0.2), (HUB_W / 2, 0)], 16)
    lathe_verts(bm, [(0.0, 0), (0.0, SHANK_R), (CHUCK_Y0 + SINK, SHANK_R), (CHUCK_Y0 + SINK, 0)], 6)
    half = math.radians(360 / TUFTS) * 0.36           # each tuft fills 72% of its slice; gaps show the spin
    r_in = HUB_R - 0.15
    for t in range(TUFTS):
        c = -math.pi / 2 + 2 * math.pi * t / TUFTS     # tuft 0 points straight down (-Z), at the origin
        # every other tuft is a little shorter, so the rim looks bristly rather than like a gear;
        # the long ones' flat ends are pushed out so the middle of each end is at WHEEL_R
        r_out = (WHEEL_R if t % 2 == 0 else WHEEL_R - 0.25) / math.cos(half)
        vs = []
        for r, ang, w in ((r_in, half * 0.45, 0.5), (r_out, half, FACE / 2)):   # tufts fan out to the rim
            for da in (-ang, ang):
                for y in (-w, w):
                    vs.append(bm.verts.new((r * math.cos(c + da) * CM, y * CM, r * math.sin(c + da) * CM)))
        # vs: inner (a-,y-),(a-,y+),(a+,y-),(a+,y+), then the same outer
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            bm.faces.new([vs[i] for i in f])
    wheel = finish(bm, "wire_wheel", steel)
    wheel.location = axis * CM

    # chuck: a turned black sleeve, 12 ribs on its back part, a narrower nose at the front
    prof = [(CHUCK_Y0, 0), (CHUCK_Y0, 0.9), (CHUCK_Y0 + 0.25, CHUCK_R0), (CHUCK_Y0 + 1.0, 1.65),
            (CHUCK_Y0 + 1.5, CHUCK_R1 - 0.1), (CHUCK_Y0 + 1.7, CHUCK_R1), (CHUCK_Y1 - 0.25, CHUCK_R1),
            (CHUCK_Y1 + SINK, CHUCK_R1), (CHUCK_Y1 + SINK, 0)]
    ribbed = {5, 6}
    chuck = lathe("chuck", prof, black, 24, ripple=lambda i, k: (0.12 if k % 2 == 0 else -0.04) if i in ribbed else 0.0,
                  at=axis)

    # body: turned along the barrel line
    body = lathe("body", [(BODY_Y0, 0)] + BODY_PROFILE + [(BODY_Y1, 0)], yellow, 16, at=axis)

    # grip: an oval post leaning back GRIP_LEAN degrees, its top trimmed to the body's underside and
    # its bottom cut flat on the battery's top, each pushed SINK into what it's fixed to
    lean = math.radians(GRIP_LEAN)
    u = Vector((math.cos(lean), math.sin(lean), 0))             # down the grip (+X), leaning back (+Y)
    top = Vector((GRIP_TOP_X, GRIP_TOP_Y, AXIS_Z))
    length = (BAT_X0 - GRIP_TOP_X) / u.x
    stops = (0, 0.12, 0.3, 0.7, 1.0)                           # an extra ring near the top keeps the trimmed end short
    path = [top + u * length * f for f in stops]
    swell = [1.0, 1.015, 1.04, 1.0, 1.02]                       # a little fuller where the palm goes

    def grip_ends(end, q):
        if end == 0:
            dz = q.z - AXIS_Z
            return Vector((math.sqrt(max(body_r(q.y) ** 2 - dz * dz, 0)) - SINK, q.y, q.z))
        return Vector((BAT_X0 + SINK, q.y, q.z))
    grip = sweep("grip", path, [(GRIP_WIDE / 2 * s, GRIP_DEEP / 2 * s) for s in swell], black,
                 Vector((0, 0, 1)), 12, grip_ends)

    # trigger: a rounded bar along the front of the grip, just under the body
    front = Vector((u.y, -u.x, 0))                              # the grip's front, toward -Y
    s0 = 0.75

    def grip_half_deep(s):                                      # the grip's front, s cm down its centre line
        f = s / length
        for (f0, w0), (f1, w1) in zip(zip(stops, swell), zip(stops[1:], swell[1:])):
            if f0 <= f <= f1:
                return GRIP_DEEP / 2 * (w0 + (w1 - w0) * (f - f0) / (f1 - f0))
    tpath = []
    for f in (0, 0.1, 0.5, 0.9, 1.0):
        s = s0 + TRIG_LEN * f
        tpath.append(top + u * s + front * (grip_half_deep(s) + TRIG_OUT / 2 - SINK))
    tsec = [(TRIG_W / 2 * 0.6, TRIG_OUT / 2 * 0.6), (TRIG_W / 2 * 0.95, TRIG_OUT / 2), (TRIG_W / 2, TRIG_OUT / 2),
            (TRIG_W / 2 * 0.95, TRIG_OUT / 2), (TRIG_W / 2 * 0.6, TRIG_OUT / 2 * 0.6)]
    trigger = sweep("trigger", tpath, tsec, yellow, Vector((0, 0, 1)), 8)

    # battery: a box with rounded edges
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    size = Vector((BAT_X1 - BAT_X0, BAT_Y1 - BAT_Y0, BAT_W))
    centre = Vector(((BAT_X0 + BAT_X1) / 2, (BAT_Y0 + BAT_Y1) / 2, AXIS_Z))
    for v in bm.verts:
        v.co = Vector((v.co.x * size.x + centre.x, v.co.y * size.y + centre.y, v.co.z * size.z + centre.z)) * CM
    bmesh.ops.bevel(bm, geom=list(bm.verts) + list(bm.edges), offset=0.6 * CM, offset_type="OFFSET",
                    profile_type="SUPERELLIPSE", segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
    battery = finish(bm, "battery", black)

    return [wheel, chuck, body, grip, trigger, battery]


# ---------- checks ----------


def world_verts(ob):
    return [ob.matrix_world @ v.co for v in ob.data.vertices]


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART          X size  Y size  Z size  (cm)  tris    X from..to     Y from..to     Z from..to")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector([min(v[i] for v in vs) for i in range(3)])
        b = Vector([max(v[i] for v in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s, a, b = (b - a) / CM, a / CM, b / CM
        print(f"{ob.name:12s}  {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}        {n:4d}   {a.x:6.2f}..{b.x:6.2f}"
              f"  {a.y:6.2f}..{b.y:6.2f}  {a.z:6.2f}..{b.z:6.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE         {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}        {tris:4d}   (budget 1800)"
          f"   lowest point Z = {lo.z / CM:.3f}")
    print("MATERIALS", len({m.name for ob in parts for m in ob.data.materials}))
    return lo, hi


def bvh(ob):
    return BVHTree.FromPolygons(world_verts(ob), [list(p.vertices) for p in ob.data.polygons])


def inside(tree, v):
    """Is point v inside the closed part `tree`? Count how many times a ray from it crosses the
    surface: odd means inside (the nearest face's normal can't tell at sharp edges)"""
    d = Vector((0.5717, 0.6213, 0.5358)).normalized()     # an odd direction, so it doesn't graze edges
    hits, o = 0, v.copy()
    for _ in range(50):
        p, _, _, _ = tree.ray_cast(o, d)
        if p is None:
            break
        hits += 1
        o = p + d * 1e-6
    return hits % 2 == 1


def joint(a, b):
    """The gap between two parts (cm): 0 if they touch or cross. Also how deep one sinks into the
    other (the furthest any corner of one lies inside the other)."""
    ta, tb = bvh(a), bvh(b)
    gap, depth, worst = 1e9, 0.0, None
    crossing = bool(ta.overlap(tb))
    for verts, tree in ((world_verts(a), tb), (world_verts(b), ta)):
        for v in verts:
            p, n, _, d = tree.find_nearest(v)
            if p is None:
                continue
            if inside(tree, v):                    # this corner is inside the other part
                if d > depth:
                    depth, worst = d, v / CM
                gap = 0.0
            else:
                gap = min(gap, d)
    if crossing:
        gap = 0.0
    return gap / CM, depth / CM, worst


def joints(parts):
    by_name = {ob.name: ob for ob in parts}
    with open(PARTS_JSON) as f:
        spec = json.load(f)
    pairs = set()
    for p in spec["parts"]:
        for other in by_name:
            if other != p["name"] and other in p["attaches_to"]:
                pairs.add(tuple(sorted((p["name"], other))))
    ok = True
    print("JOINT                       gap(cm)  sinks in(cm)")
    for a, b in sorted(pairs):
        gap, depth, worst = joint(by_name[a], by_name[b])
        good = gap <= 0.005 and depth < 0.1
        ok &= good
        print(f"{a + ' - ' + b:26s}  {gap:7.3f}  {depth:9.3f}   {'OK' if good else 'FIX'}"
              + ("" if good or worst is None else f"   deepest at {tuple(round(c, 2) for c in worst)}"))
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def check_glb():
    """Read the exported file back: the wire wheel's node must sit at its centre (glTF is Y up)"""
    with open(OUT_GLB, "rb") as f:
        data = f.read()
    n = struct.unpack_from("<I", data, 12)[0]
    gl = json.loads(data[20:20 + n])
    for node in gl["nodes"]:
        t = [round(x / CM, 3) for x in node.get("translation", [0, 0, 0])]
        print(f"GLB NODE {node.get('name'):12s} translation (cm, glTF Y-up) {t}  rotation {node.get('rotation', 'none')}")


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
    # a label in each view's top-left corner, so a reader knows what they're looking at
    label = bpy.data.objects.new("label", bpy.data.curves.new("label", "FONT"))
    label.data.materials.append(material("label", "#151515", 1.0))
    scene.collection.objects.link(label)
    label.parent = cam
    label.visible_shadow = False                         # or its shadow lands on the model
    views = {   # where the camera sits (direction from the centre), how much it must fit, the label
        "front": (Vector((0, -1, 0)), Vector((0, 0, 1)), max(size.x, size.z),
                  "FRONT, from -Y: the wheel's face. Up +Z, right +X"),
        "side": (Vector((1, 0, 0)), Vector((0, 0, 1)), max(size.y, size.z),
                 "from +X: the battery end. Up +Z, right +Y"),
        "top": (Vector((0, 0, 1)), Vector((-1, 0, 0)), max(size.x, size.y),
                "TOP, from +Z: the drill's outline. Up -X, right +Y"),
        "threeq": (Vector((1, -0.8, 0.7)).normalized(), Vector((0, 0, 1)), size.length * 0.85,
                   "three-quarter, from +X -Y +Z"),
    }
    tiles = []
    for name, (d, up, fit, text) in views.items():
        cam.location = center + d * 1.0
        y = (up - d * up.dot(d)).normalized()            # the camera looks along -d with `up` at the top
        cam.rotation_euler = Matrix((y.cross(d), y, d)).transposed().to_euler()
        scale = fit * 1.2
        cam.data.ortho_scale = scale
        cam.data.clip_end = 5
        label.data.body = text
        label.data.size = scale * 0.045
        label.location = (-scale * 0.47, scale * 0.43, -0.3)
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
bpy.context.view_layer.update()     # so the wheel's move up to its centre shows in matrix_world
lo, hi = report(parts)
joints(parts)
export(parts)
check_glb()
render(lo, hi)
