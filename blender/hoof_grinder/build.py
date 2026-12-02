"""The hoof grinder (pick tier 3, the top tier), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/hoof_grinder/build.py

Writes godot/models/hoof_grinder.glb (for the game) and blender/hoof_grinder/preview.png (side, top,
bottom, front, close-ups of the disc and a three-quarter view), and prints each part's measured size
in cm, the gap at every joint, and where the disc's spin centre ended up in the exported file.

Which way it faces (Blender, Z up): the origin is the point on the disc's rim straight ahead of the
head (-Y), at the middle of the disc's thickness. The disc lies flat, face up (+Z), in the X-Y plane;
the body runs back along +Y; the head is under the disc.

The disc spins: its object's origin is its centre, and the object is turned so that, once exported
(glTF and Godot are Y up), its own local Z axis is the disc's axle. Godot's spinner turns it about
that local Z. (In Blender that shows as the disc object's local -Y pointing up.)
"""
import json
import math
import os
import random
import re
import struct

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "hoof_grinder.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
DISC_R, DISC_T, HOLE_R = 2.5, 0.4, 0.5
DISC_SIDES = 32
GRIT = 0.07                  # how far the grit bumps move the disc's points (cm), either way
GRIT_SEED = 7
WASHER_R, WASHER_T, BOLT_ACROSS, BOLT_TALL = 1.2, 0.25, 0.8, 0.3   # the bolt is 0.8 across its flats
GUARD_DEG, GUARD_T, GUARD_GAP = 150, 0.2, 0.3
GUARD_BELOW, GUARD_ABOVE = 0.2, 0.6   # the strip runs from 0.2 under the disc to 0.6 over its top face
GUARD_LIP, GUARD_OVER = 0.5, 0.2      # the lip along the top edge: 0.5 wide, over the rim by 0.2
GUARD_MID = 135              # the guard's middle points back-left (+Y is back, -X is left)
GUARD_STEPS = 10
PLATE_T = 0.12               # the flat plate under the disc that carries the strip in to the head
PLATE_DEG = 110             # ... across the middle of the arc only, so the strip's ends are clean
HEAD_R, HEAD_TALL = 1.3, 2.6
HEAD_SIDES = 10             # it's mostly hidden under the disc
NOSE_Y1 = 18.8               # where the nose meets the handle (it starts at the head's back, Y 3.8)
NOSE_SIDES = 14
NOSE_FRONT = 1.0             # radius where it leaves the head
NOSE_PROFILE = [(8.0, 1.03), (13.0, 1.15), (16.2, 1.45), (18.65, 1.5)]   # (y, radius) behind the head
BUTTON_Y, BUTTON_R, BUTTON_UP = 12.0, 0.3, 0.2
VENT_Y, VENT_LEN, VENT_W, VENT_STEP = 17.3, 1.6, 0.18, 0.45   # three slots each side, along Y, stacked in Z
HANDLE_Y0, HANDLE_LEN = 18.8, 17.0
HANDLE_A, HANDLE_B = 1.5, 1.7   # half wide (X), half tall (Z)
HANDLE_SIDES = 24
FRONT_ROUND = 0.2            # the handle's front edge is rounded this much
BUTT = 1.8                   # the rounded back end takes the last 1.8 cm
BUTT_RINGS = 6               # rings along the dome (then a point at the very end)
LEVER_LEN, LEVER_W, LEVER_T, LEVER_LIFT = 12.0, 1.0, 0.4, 0.3
LEVER_END_R = 0.5            # its ends are rounded, seen from above
LEVER_BACK = 33.5            # Y of the lever's back end
LEVER_FLAT = 2.0             # the back 2 cm lie flat on the wood (the hinge); the rest tilts up to the front
SINK = 0.05                  # how far joints overlap, so parts touch (under the 1 mm the check allows)

DISC_C = Vector((0, DISC_R, 0))          # the disc's centre: its front rim point is the origin
DISC_TOP = DISC_T / 2
HEAD_TOP = -DISC_T / 2 + SINK            # the head's top pushes a hair into the disc's underside
HEAD_BOT = HEAD_TOP - HEAD_TALL
AXIS_Z = (HEAD_TOP + HEAD_BOT) / 2       # the body's centre line (nose and handle) runs through the head's middle
HANDLE_Y1 = HANDLE_Y0 + HANDLE_LEN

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


def grit_material():
    """The gold abrasive: #c8902a with a speckle of darker and lighter grains baked into a small
    picture (the game keeps a material's colour picture, but not bump maps)"""
    m = material("grit", "#c8902a", 0.9)
    n = 128
    rng = np.random.default_rng(GRIT_SEED)
    noise = rng.random((n, n))
    soft = sum(np.roll(np.roll(noise, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9  # grains 2-3 px
    soft = (soft - soft.mean()) / soft.std()
    shade = 1.0 + 0.11 * soft
    specks = rng.random((n, n))
    shade[specks < 0.05] *= 0.6          # dark grains
    shade[specks > 0.96] *= 1.22         # bright grains catching the light
    base = np.array([0xc8, 0x90, 0x2a]) / 255
    rgb = np.clip(base[None, None, :] * shade[:, :, None], 0, 1)
    img = bpy.data.images.new("grit", n, n)
    img.pixels = np.concatenate([rgb, np.ones((n, n, 1))], 2).ravel().tolist()
    img.pack()
    nodes = m.node_tree.nodes
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    m.node_tree.links.new(tex.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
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


def bridge(bm, rings, closed=True):
    """Join rings of vertices (all the same length) with quads"""
    for a, b in zip(rings, rings[1:]):
        n = len(a)
        for k in range(n if closed else n - 1):
            bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])


def cap(bm, ring, centre=None):
    """Close a ring: a fan of triangles to a centre point (cm), or one flat face"""
    if centre is None:
        bm.faces.new(ring)
        return
    c = bm.verts.new(v(*centre))
    for k in range(len(ring)):
        bm.faces.new([ring[k], ring[(k + 1) % len(ring)], c])


def lathe_into(bm, profile, centre, axis, sides, start=0.0):
    """Spin a profile [(along, radius), ...] (cm) around a line through centre along axis. A radius
    of 0 is a single point (a closed end)."""
    axis = Vector(axis).normalized()
    u = Vector((1, 0, 0)) if abs(axis.x) < 0.9 else Vector((0, 1, 0))
    u = (u - axis * u.dot(axis)).normalized()
    w = axis.cross(u)
    rings = []
    for along, r in profile:
        c = Vector(centre) + axis * along
        if r == 0:
            rings.append(bm.verts.new(c * CM))
            continue
        rings.append([bm.verts.new((c + (u * math.cos(a) + w * math.sin(a)) * r) * CM)
                      for a in (start + 2 * math.pi * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        if isinstance(a, list) and isinstance(b, list):
            bridge(bm, [a, b])
        else:
            ring, tip = (b, a) if not isinstance(a, list) else (a, b)
            for k in range(sides):
                bm.faces.new([ring[k], ring[(k + 1) % sides], tip])
    return rings


# ---------- the parts ----------


def build_disc(grit):
    """A flat ring with a rounded rim, built round its own centre, its grit bumps nudged at random
    (a fixed seed, so every run is the same). The front rim point (-Y) stays put: it's the origin."""
    rnd = random.Random(GRIT_SEED)
    t = DISC_TOP
    # the cross-section, going round: up the hole's wall, out across the top, round the rim, back
    # under the bottom. (radius, height, how far it may bump in radius, ... in height)
    # the face stays flat out to 1.25, just past the washer, so the washer sits flat on it
    prof = [(HOLE_R, -t, 0, 0), (HOLE_R, t, 0, 0), (WASHER_R + 0.05, t, 0, 0),
            (2.3, t, GRIT * 0.4, GRIT), (DISC_R, 0.0, GRIT * 0.5, GRIT * 0.35), (2.35, -t, GRIT * 0.4, GRIT * 0.3)]
    # (the rim's bumps are kept small, so from above its outline still reads as round)
    RIM = 4
    bm = bmesh.new()
    rings = []
    for i, (r, z, dr, dz) in enumerate(prof):
        ring = []
        for k in range(DISC_SIDES):
            a = -math.pi / 2 + 2 * math.pi * k / DISC_SIDES      # k = 0 points straight ahead (-Y)
            rr, zz = r, z
            if not (k == 0 and i == RIM):                          # keep the origin on the rim
                rr += rnd.uniform(-dr, dr)
                zz += rnd.uniform(-dz, dz)
            ring.append(bm.verts.new(v(rr * math.cos(a), rr * math.sin(a), zz)))
        rings.append(ring)
    bridge(bm, rings + rings[:1])
    bm.normal_update()
    uv = bm.loops.layers.uv.new("UVMap")
    scale = 2.5                       # the grit picture repeats every 2.5 cm
    for f in bm.faces:
        flat = abs(f.normal.z) > 0.7
        for l in f.loops:
            p = l.vert.co / CM
            if flat:
                l[uv].uv = (p.x / scale, p.y / scale)
            else:                     # the rim and the hole's wall: unrolled round the disc
                a = math.atan2(p.y, p.x)
                l[uv].uv = (a * DISC_R / scale, p.z / scale)
        # don't let the unrolled picture jump all the way round at the seam
        us = [l[uv].uv.x for l in f.loops]
        if not flat and max(us) - min(us) > math.pi * DISC_R / scale:
            for l in f.loops:
                if l[uv].uv.x < 0:
                    l[uv].uv.x += 2 * math.pi * DISC_R / scale
    ob = finish(bm, "disc", grit, smooth_deg=60)
    # turn it so its local Z (once exported, Y up) is its axle, and put its origin at its centre
    turn = Matrix.Rotation(math.radians(-90), 4, "X")
    ob.data.transform(turn.inverted())
    ob.matrix_world = Matrix.Translation(DISC_C * CM) @ turn
    return ob


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)
    wood = material("wood", "#9b5b34", 0.7)
    grit = grit_material()
    c = DISC_C

    disc = build_disc(grit)

    # washer: a round steel washer on the disc's top face, with a hex bolt head in the middle
    bm = bmesh.new()
    w0 = DISC_TOP - SINK
    lathe_into(bm, [(w0, 0), (w0, WASHER_R), (w0 + WASHER_T - 0.06, WASHER_R),
                    (w0 + WASHER_T, WASHER_R - 0.06), (w0 + WASHER_T, 0)], c, (0, 0, 1), 14)
    rc = BOLT_ACROSS / 2 / math.cos(math.pi / 6)              # its corners, from 0.8 across the flats
    lathe_into(bm, [(w0 + WASHER_T - SINK, 0), (w0 + WASHER_T - SINK, rc), (w0 + WASHER_T + BOLT_TALL, rc),
                    (w0 + WASHER_T + BOLT_TALL, 0)], c, (0, 0, 1), 6)
    washer = finish(bm, "washer", steel)

    # head: a short round housing under the disc, with the spindle rising through the disc's hole
    bm = bmesh.new()
    lathe_into(bm, [(HEAD_BOT, 0), (HEAD_BOT, HEAD_R), (HEAD_TOP, HEAD_R),
                    (HEAD_TOP, HOLE_R), (w0 + SINK, HOLE_R), (w0 + SINK, 0)], c, (0, 0, 1), HEAD_SIDES)
    head = finish(bm, "head", steel)

    # guard: a steel strip round the back-left of the rim, one height all the way round, with a lip
    # along its top bent in over the rim; and a flat plate under the disc, along the strip's bottom
    # edge across the middle of the arc, that carries it in to the head
    r_in, r_out = DISC_R + GUARD_GAP, DISC_R + GUARD_GAP + GUARD_T
    r_lip = r_in - GUARD_LIP
    z_lo = -DISC_T / 2 - GUARD_BELOW
    z_hi = DISC_T / 2 + GUARD_ABOVE
    strip_sect = [(r_out, z_lo), (r_out, z_hi), (r_lip, z_hi), (r_lip, z_hi - GUARD_T), (r_in, z_hi - GUARD_T), (r_in, z_lo)]
    plate_sect = [(HEAD_R - SINK, z_lo), (r_in + SINK, z_lo), (r_in + SINK, z_lo + PLATE_T), (HEAD_R - SINK, z_lo + PLATE_T)]
    bm = bmesh.new()
    for sect, deg, steps in ((strip_sect, GUARD_DEG, GUARD_STEPS), (plate_sect, PLATE_DEG, 5)):
        rings = []
        for i in range(steps + 1):
            a = math.radians(GUARD_MID - deg / 2 + deg * i / steps)
            rings.append([bm.verts.new(v(c.x + r * math.cos(a), c.y + r * math.sin(a), z)) for r, z in sect])
        bridge(bm, rings)
        for ring in (rings[0], rings[-1]):      # the two ends
            if len(ring) == 6:                  # strip and lip
                bm.faces.new([ring[0], ring[1], ring[4], ring[5]])
                bm.faces.new([ring[1], ring[2], ring[3], ring[4]])
            else:
                bm.faces.new(ring)
    guard = finish(bm, "guard", steel)

    # nose: turned along the body line, its front end trimmed to the head's round side so it
    # meets the head flush; a round button on top and three vent slots each side near the back
    bm = bmesh.new()
    axis = Vector((0, 0, AXIS_Z))
    prof = [(None, NOSE_FRONT)] + NOSE_PROFILE + [(NOSE_Y1 + SINK, NOSE_PROFILE[-1][1] - 0.2)]
    rings = []
    for y, r in prof:
        ring = []
        for k in range(NOSE_SIDES):
            a = 2 * math.pi * k / NOSE_SIDES
            x, z = r * math.cos(a), AXIS_Z + r * math.sin(a)
            yy = y if y is not None else c.y + math.sqrt(HEAD_R ** 2 - x * x) - SINK
            ring.append(bm.verts.new(v(x, yy, z)))
        rings.append(ring)
    bridge(bm, rings)
    cap(bm, list(reversed(rings[0])), (0, c.y + HEAD_R - SINK, AXIS_Z))
    cap(bm, rings[-1])
    nose = finish(bm, "nose", steel)
    cut_vents(nose)
    # the button goes on after the vents are cut (the cut would swallow a separate piece)
    bm = bmesh.new()
    bm.from_mesh(nose.data)
    top = AXIS_Z + nose_r(BUTTON_Y)
    lathe_into(bm, [(top - 0.1, 0), (top - 0.1, BUTTON_R), (top + BUTTON_UP - 0.07, BUTTON_R * 0.92),
                    (top + BUTTON_UP, 0)], (0, BUTTON_Y, 0), (0, 0, 1), 8)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(nose.data)
    bm.free()

    # handle: the wooden grip, an oval section along Y with a rounded front edge and a rounded back end
    # (the front face is mostly hidden by the nose, so its rounding is one step; the dome gets BUTT_RINGS)
    front = [(HANDLE_Y0, FRONT_ROUND)]
    ys = [(HANDLE_Y0 + FRONT_ROUND, 0.0)]
    ys += [(HANDLE_Y1 - BUTT + BUTT * math.sin(math.radians(90 * k / BUTT_RINGS)), 0.0) for k in range(BUTT_RINGS)]
    bm = bmesh.new()
    rings = []
    for y, inset in front + ys:
        s = handle_scale(y)
        a, b = HANDLE_A * s - inset, HANDLE_B * s - inset
        rings.append([bm.verts.new(v(a * math.cos(th), y, AXIS_Z + b * math.sin(th)))
                      for th in (2 * math.pi * k / HANDLE_SIDES for k in range(HANDLE_SIDES))])
    bridge(bm, rings)
    cap(bm, list(reversed(rings[0])))
    cap(bm, rings[-1], (0, HANDLE_Y1, AXIS_Z))
    handle = finish(bm, "handle", wood)

    # lever: a slim steel paddle with rounded ends, its underside curved to the handle's top. The
    # back LEVER_FLAT cm lie on the wood (pushed SINK in, so no gap); in front of that it tilts up
    # to LEVER_LIFT at the front end. Rows across it go from the front tip to the back tip.
    front_y = LEVER_BACK - LEVER_LEN
    flat_y = LEVER_BACK - LEVER_FLAT
    rows = []                                   # (y, half width)
    for deg in (0, 35, 65, 90):                 # the rounded front end
        rows.append((front_y + LEVER_END_R * (1 - math.cos(math.radians(deg))), LEVER_END_R * math.sin(math.radians(deg))))
    rows += [(flat_y, LEVER_W / 2)]
    for deg in (90, 65, 35, 0):                 # the rounded back end
        rows.append((LEVER_BACK - LEVER_END_R * (1 - math.cos(math.radians(deg))), LEVER_END_R * math.sin(math.radians(deg))))
    across = 3
    bm = bmesh.new()
    tops, bots = [], []
    for y, hw in rows:
        lift = LEVER_LIFT * min(max((flat_y - y) / (flat_y - front_y), 0), 1)
        n = 1 if hw < 1e-6 else across
        t_row, b_row = [], []
        for j in range(n):
            x = 0.0 if n == 1 else hw * (-1 + 2 * j / (across - 1))
            surf = AXIS_Z + HANDLE_B * math.sqrt(1 - (x / HANDLE_A) ** 2)
            b_row.append(bm.verts.new(v(x, y, surf + lift - SINK)))
            t_row.append(bm.verts.new(v(x, y, surf + lift - SINK + LEVER_T)))
        tops.append(t_row)
        bots.append(b_row)

    def strip(a, b, flip):
        """faces between two rows (either may be a single tip point)"""
        if len(a) == 1 or len(b) == 1:
            tip, row = (a[0], b) if len(a) == 1 else (b[0], a)
            first = len(a) == 1
            for j in range(len(row) - 1):
                f = [tip, row[j + 1], row[j]] if first else [tip, row[j], row[j + 1]]
                bm.faces.new(f[::-1] if flip else f)
        else:
            for j in range(len(a) - 1):
                f = [a[j], a[j + 1], b[j + 1], b[j]]
                bm.faces.new(f[::-1] if flip else f)
    for i in range(len(rows) - 1):
        strip(tops[i], tops[i + 1], False)
        strip(bots[i], bots[i + 1], True)
        for side in (0, -1):                    # the two long edges
            f = [tops[i][side], tops[i + 1][side], bots[i + 1][side], bots[i][side]]
            bm.faces.new(f if side == 0 else f[::-1])
    lever = finish(bm, "lever", steel)

    return [disc, washer, guard, head, nose, handle, lever]


def nose_r(y):
    pts = [(DISC_C.y + HEAD_R, NOSE_FRONT)] + NOSE_PROFILE
    for (y0, r0), (y1, r1) in zip(pts, pts[1:]):
        if y0 <= y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return pts[-1][1]


def handle_scale(y):
    """1 along the grip, shrinking to 0 over the rounded back end"""
    if y <= HANDLE_Y1 - BUTT:
        return 1.0
    s = min((y - (HANDLE_Y1 - BUTT)) / BUTT, 1)
    return math.cos(math.asin(s))


def cut_vents(nose):
    """Three slots each side of the nose near its back, cut about 0.2 cm into the steel"""
    bm = bmesh.new()
    for sx in (1, -1):
        for k in (-1, 0, 1):
            z = AXIS_Z + k * VENT_STEP
            m = bmesh.ops.create_cube(bm, size=1.0)
            for p in m["verts"]:
                p.co = v(sx * (1.2 + (p.co.x + 0.5) * 1.0), VENT_Y + p.co.y * VENT_LEN, z + p.co.z * VENT_W)
    me = bpy.data.meshes.new("vents")
    bm.to_mesh(me)
    bm.free()
    cutter = bpy.data.objects.new("vents", me)
    bpy.context.collection.objects.link(cutter)
    mod = nose.modifiers.new("vents", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.object = cutter
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(nose.evaluated_get(dg))
    nose.modifiers.clear()
    old = nose.data
    nose.data = new
    mat = old.materials[0]
    bpy.data.meshes.remove(old)
    new.name = "nose"
    new.materials.clear()                 # the cut's walls came in with the cutter's empty slot
    new.materials.append(mat)
    for p in new.polygons:
        p.material_index = 0
    bpy.data.objects.remove(cutter)
    bpy.data.meshes.remove(me)


# ---------- checks ----------


def world_verts(ob, idx=None):
    mw = ob.matrix_world
    vs = ob.data.vertices
    return [mw @ vs[i].co for i in (range(len(vs)) if idx is None else idx)]


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART        X size  Y size  Z size (cm)  tris    X from..to      Y from..to      Z from..to")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector([min(p[i] for p in vs) for i in range(3)])
        b = Vector([max(p[i] for p in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s, a, b = (b - a) / CM, a / CM, b / CM
        print(f"{ob.name:10s}  {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {n:5d}   {a.x:6.2f}..{b.x:6.2f}"
              f"  {a.y:6.2f}..{b.y:6.2f}  {a.z:6.2f}..{b.z:6.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE       {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {tris:5d}   (budget {PARTS['budget']['triangles']})")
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
    """Every part against every part its attaches_to names. A part in several pieces (the nose and
    its button, the washer and its bolt) must have every piece joined, through its other pieces or
    straight to a part it attaches to."""
    by = {ob.name: ob for ob in parts}
    ok = True
    print("JOINTS      part -> attaches to: gap cm, deepest overlap cm (gap must be 0, overlap under 0.1)")
    for spec in PARTS["parts"]:
        ob = by[spec["name"]]
        targets = [n for n in by if n != ob.name and re.search(rf"\b{n}\b", spec["attaches_to"])]
        ta, va = tree(ob)
        for n in targets:
            g, d = gap(ta, va, *tree(by[n]))
            good = g < 0.005 and d < 0.1
            ok &= good
            print(f"  {ob.name:7s} -> {n:7s}  gap {g:6.3f}  overlap {d:5.3f}  {'OK' if good else 'FIX'}")
        pieces = [tree(ob, polys) for polys in islands(ob)]
        if len(pieces) > 1:
            joined = {i for i, p in enumerate(pieces) if min(gap(*p, *tree(by[n]))[0] for n in targets) < 0.005}
            grew = True
            while grew:
                grew = False
                for i, p in enumerate(pieces):
                    if i not in joined and any(gap(*p, *pieces[j])[0] < 0.005 for j in joined):
                        joined.add(i)
                        grew = True
            for i in range(len(pieces)):
                good = i in joined
                ok &= good
                print(f"  {ob.name:7s} piece {i + 1} of {len(pieces)}: {'joined' if good else 'FLOATING'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def check_glb():
    """Read the exported file back: the disc's node must sit at its centre, its local Z the axle"""
    with open(OUT_GLB, "rb") as f:
        data = f.read()
    n = struct.unpack_from("<I", data, 12)[0]
    gl = json.loads(data[20:20 + n])
    for node in gl["nodes"]:
        t = node.get("translation", [0, 0, 0])
        q = node.get("rotation", [0, 0, 0, 1])
        x, y, z, w = q
        local_z = (2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y))   # q applied to (0, 0, 1)
        print(f"GLB NODE {node.get('name'):8s} at (m, glTF Y up) {tuple(round(a, 4) for a in t)}"
              f"   local Z -> {tuple(round(a, 3) for a in local_z)}")
    print("GLB MESHES", len(gl["meshes"]), " MATERIALS", [m["name"] for m in gl.get("materials", [])],
          " IMAGES", len(gl.get("images", [])), " SIZE", len(data), "bytes")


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
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.34, 0.4, 1)   # dark blue-grey: steel, wood and gold all stand out
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scene.world = world
    for rot, energy in (((50, 10, 35), 3.0), ((-120, 0, -30), 1.2)):   # a key light and a fill from below
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = energy
        sun.data.use_shadow = False   # Eevee's shadows come out jagged at this small size (and tools cast none in the game)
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

    whole = [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
    dl, dh = (DISC_C - Vector((3.3, 3.3, 3.3))) * CM, (DISC_C + Vector((3.3, 3.3, 1.5))) * CM
    disc_box = [Vector((x, y, z)) for x in (dl.x, dh.x) for y in (dl.y, dh.y) for z in (dl.z, dh.z)]
    hl, hh = Vector((-3, -0.5, -4.2)) * CM, Vector((3, 8.5, 1.2)) * CM
    head_box = [Vector((x, y, z)) for x in (hl.x, hh.x) for y in (hl.y, hh.y) for z in (hl.z, hh.z)]
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    W, H = 1536, 320
    views = [   # name, camera direction from what it looks at, up on screen, what it fits, pixels, label
        ("side", X, Z, whole, (W, H), "SIDE, from +X. Up +Z, right +Y"),
        ("top", Z, -X, whole, (W, H), "TOP, from +Z. Up -X (left), right +Y"),
        ("bottom", -Z, X, whole, (W, H), "BOTTOM, from -Z. Up +X (right), right +Y"),
        ("front", -Y, Z, whole, (384, 384), "FRONT, from -Y"),
        ("disc", Vector((0.55, -0.75, 0.9)).normalized(), Z, disc_box, (384, 384), "disc close-up"),
        ("head_side", X, Z, head_box, (384, 384), "head, from +X"),
        ("disc_below", Vector((-0.8, -0.6, -0.45)).normalized(), Z, disc_box, (384, 384), "head from below-left"),
        ("threeq", Vector((1, -0.8, 0.7)).normalized(), Z, whole, (W, 512), "three-quarter, from +X -Y +Z"),
    ]
    tiles = {}
    for name, d, up, box, (rx, ry), text in views:
        scene.render.resolution_x, scene.render.resolution_y = rx, ry
        zc = d
        xc = up.cross(zc).normalized()
        yc = zc.cross(xc)
        centre = sum(box, Vector()) / len(box)
        cam.matrix_world = Matrix.Translation(centre + d * 1.0) @ Matrix((xc, yc, zc)).transposed().to_4x4()
        half_w = max(abs((p - centre).dot(xc)) for p in box)
        half_h = max(abs((p - centre).dot(yc)) for p in box)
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
            [tiles["front"], tiles["disc"], tiles["head_side"], tiles["disc_below"]], [tiles["threeq"]]]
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
