"""The electric trimmer (trimming tier 3, the top trimming tool), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/electric_trimmer/build.py

Writes godot/models/electric_trimmer.glb (for the game) and blender/electric_trimmer/preview.png (side,
top, bottom, front, close-ups of the disc's toothed face and a three-quarter view), and prints each
part's measured size in cm, the gap at every joint, and where the disc's spin centre and axis ended
up in the exported file.

Which way it faces (Blender, Z up): the origin is the point on the disc's rim straight ahead of the
head (-Y), at the middle of the disc's thickness. The disc lies flat in the X-Y plane under the grey
gear head; its toothed outer face looks down (-Z). The red and black body runs back along +Y on a
centre line at Z 4.6. The side handle sticks out to -X, the switch is on +X.

The disc spins: its object's origin is its centre, and the object is turned so that, once exported
(glTF and Godot are Y up), its own local Z axis is the disc's axle. Godot's spinner turns it about
that local Z. The teeth and the nut are their own objects, built round the same axle, so the game can
hang them on the disc and they turn with it.
"""
import json
import math
import os
import re
import struct

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "electric_trimmer.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01  # sizes below are in cm, Blender works in metres
SINK = 0.05  # how far joints overlap, so parts touch (under the 1 mm the check allows)

# ---------- the sizes (parts.json) ----------
# disc
DISC_C = Vector((0, 6.25, 0))          # its centre: its front rim point is the origin
DISC_R, DISC_T, DISC_SOFT, DISC_SIDES = 6.25, 1.0, 0.1, 32
HOLES, HOLE_R, HOLE_RING_R, HOLE_SIDES = 8, 0.65, 4.3, 6
DISC_TOP, DISC_BOT = DISC_T / 2, -DISC_T / 2
# teeth: one at the very front (-Y), the holes halfway between them
TEETH, TOOTH_LONG, TOOTH_WIDE, TOOTH_TALL, TOOTH_PAST, TOOTH_TURN = 8, 1.1, 0.4, 0.45, 0.2, 30
# nut, with the spindle's threaded tip
NUT_R, NUT_T, TIP_R, TIP_TALL, NUT_SIDES, TIP_SIDES = 1.8, 0.5, 0.7, 0.35, 16, 8
# head: the grey gear head over the disc, and its spindle neck
HEAD_Y1, HEAD_Z0, HEAD_Z1 = 10.5, 1.8, 6.8
HEAD_FRONT_R, HEAD_BACK_HALF, HEAD_ROUND = 2.6, 3.0, 0.6
HEAD_SEMI_SEGS = 10            # segments round the front half circle
NECK_R, NECK_SIDES = 1.5, 16
# lock button
LOCK_R, LOCK_PROUD, LOCK_DOME, LOCK_SIDES = 0.7, 0.45, 0.15, 12
# guard: (radius from the spin axis, height) round the back half of the disc
GUARD_IN, GUARD_T, GUARD_LIP = 7.0, 0.2, 0.3
PLATE_Z0, PLATE_Z1, SKIRT_Z0 = 0.8, 1.0, -0.7
GUARD_STEPS = 10               # 18 degrees each over its 180
COLLAR_R, COLLAR_HOLE_R, COLLAR_SIDES = 2.0, 1.5, 12
# body and back end: turned along +Y round the centre line
AXIS_Z = 4.6
BODY_SIDES = 20
BODY_PROFILE = [(10.5, 3.3), (12.5, 3.3), (16.5, 3.0), (20.0, 2.9), (23.5, 3.0)]   # (y, radius)
VENT_Y, VENT_LONG, VENT_TALL, VENT_DEEP = 27.5, 2.6, 0.75, 0.35   # 0.45 x 0.2 didn't show (round 2)
REAR_PROFILE = [(23.5, 3.0), (VENT_Y - VENT_LONG / 2, 3.0), (VENT_Y + VENT_LONG / 2, 3.0),
                (29.5, 3.0), (32.2, 2.7), (33.0, 1.8)]
RING_START = 9.0               # the 20-sided rings have flat faces looking straight out to +X and -X
# switch
SWITCH_Y, SWITCH_R, SWITCH_HOLE_R, SWITCH_PROUD, SWITCH_SIDES = 24.6, 0.9, 0.45, 0.35, 12
# side handle: along -X from the head's side. (distance out, radius)
SH_X0, SH_Y, SH_Z, SH_SIDES = -2.6, 7.0, 4.3, 14
SH_PROFILE = [(0, 0.8), (0.6, 0.8), (0.9, 2.2), (1.3, 2.2), (1.7, 1.1), (3.0, 1.4), (8.0, 1.6),
              (11.0, 1.55), (12.0, 1.3), (12.4, 0)]
# cord stub
CORD_Y0, CORD_Y1, CORD_R0, CORD_R1, CORD_SIDES = 33.0, 36.0, 0.9, 0.5, 8

# The critic's two fixes, as a version to compare (Liam asked, Dec 2). Build it with
#   TRIM=fixes Blender -b --factory-startup --python blender/electric_trimmer/build.py
# which writes electric_trimmer_fixes.glb and preview_fixes.png next to the regular ones:
#   1. a steel rim: the disc's outer 0.6 on its top face (the side the camera sees) and its edge are
#      steel, and the teeth stand 0.35 past the rim instead of 0.2, so the cutting edge reads
#   2. a blunter back end: it rounds off into a broad flat end (radius 2.3, was 1.8) instead of a point
#   To stay under the 1,800 budget: the disc has 28 sides (was 32), the switch 6 (was 12)
FIXES = os.environ.get("TRIM") == "fixes"
RIM_WIDE = 0.6
if FIXES:
    DISC_SIDES, SWITCH_SIDES, TOOTH_PAST = 28, 6, 0.35
    REAR_PROFILE = REAR_PROFILE[:4] + [(32.0, 2.85), (33.0, 2.3)]
    OUT_GLB = OUT_GLB.replace(".glb", "_fixes.glb")
    OUT_PNG = OUT_PNG.replace(".png", "_fixes.png")

# parts that sit inside another deeper than the 0.1 the check allows, on purpose:
# (part, part) -> how deep that's allowed to go (cm), why
HIDDEN = {frozenset(("side_handle", "head")): (0.3, "its threaded end is screwed into the head's side "
          "(parts.json: sunk up to 0.3); the side slants out toward the back, so 0.07 to 0.15 in")}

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


def finish(bm, name, mat, smooth_deg=50, flat=()):
    """Turn a bmesh into a smooth-shaded object with one material. Faces in `flat` (flat caps) are
    shaded flat, so their edges stay crisp and they don't look domed."""
    flat = set(flat)
    layer = bm.faces.layers.int.new("flat")
    for f in bm.faces:
        f[layer] = 1 if f in flat else 0
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(smooth_deg))
    vals = [d.value for d in me.attributes["flat"].data]
    for p, f in zip(me.polygons, vals):
        p.use_smooth = not f
    me.attributes.remove(me.attributes["flat"])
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


def lathe(bm, profile, centre, axis, sides, start_deg=0.0, cap0=False, cap1=False):
    """Spin a profile [(along, radius), ...] (cm) around a line through centre along axis. A radius
    of 0 is a single point (a closed end). Returns the rings and the cap faces made."""
    axis = Vector(axis).normalized()
    u = Vector((1, 0, 0)) if abs(axis.x) < 0.9 else Vector((0, 1, 0))
    u = (u - axis * u.dot(axis)).normalized()
    w = axis.cross(u)
    angs = [math.radians(start_deg) + 2 * math.pi * k / sides for k in range(sides)]
    rings = []
    for along, r in profile:
        c = Vector(centre) + axis * along
        if r == 0:
            rings.append(bm.verts.new(c * CM))
            continue
        rings.append([bm.verts.new((c + (u * math.cos(a) + w * math.sin(a)) * r) * CM) for a in angs])
    for a, b in zip(rings, rings[1:]):
        if isinstance(a, list) and isinstance(b, list):
            bridge(bm, [a, b])
        else:
            ring, tip = (b, a) if not isinstance(a, list) else (a, b)
            for k in range(sides):
                bm.faces.new([ring[k], ring[(k + 1) % sides], tip])
    caps = []
    if cap0 and isinstance(rings[0], list):
        caps.append(bm.faces.new(rings[0]))
    if cap1 and isinstance(rings[-1], list):
        caps.append(bm.faces.new(rings[-1]))
    return rings, caps


def polar(c, r, deg, z):
    a = math.radians(deg)
    return v(c.x + r * math.cos(a), c.y + r * math.sin(a), z)


# ---------- the parts ----------


def build_disc(black, steel=None):
    """A flat plate with a softened rim and a ring of round holes, built round its own centre.
    The rim point straight ahead (-Y) is a vertex: it's the origin."""
    soft_r = DISC_R - DISC_SOFT
    angs = [-90 + 360 * k / DISC_SIDES for k in range(DISC_SIDES)]
    bm = bmesh.new()
    o = Vector()
    top = [bm.verts.new(polar(o, soft_r, a, DISC_TOP)) for a in angs]
    mid = [bm.verts.new(polar(o, DISC_R, a, 0.0)) for a in angs]
    bot = [bm.verts.new(polar(o, soft_r, a, DISC_BOT)) for a in angs]
    bridge(bm, [top, mid, bot])
    if FIXES:
        # the steel rim: a ring RIM_WIDE in from the edge on the top face; the band out to the edge
        # and the edge itself are steel (material 1)
        for f in bm.faces:
            f.material_index = 1
        rim_in = [bm.verts.new(polar(o, DISC_R - RIM_WIDE, a, DISC_TOP)) for a in angs]
        n0 = len(bm.faces)
        bridge(bm, [rim_in, top])
        bm.faces.ensure_lookup_table()
        for f in bm.faces[n0:]:
            f.material_index = 1
        top = rim_in
    holes2d = []
    tops, bots = list(top), list(bot)
    for j in range(HOLES):
        hc_deg = -90 + 180 / HOLES + 360 * j / HOLES          # halfway between two teeth
        hc = Vector((HOLE_RING_R * math.cos(math.radians(hc_deg)), HOLE_RING_R * math.sin(math.radians(hc_deg)), 0))
        ha = [hc_deg + 360 * k / HOLE_SIDES for k in range(HOLE_SIDES)]
        ht = [bm.verts.new(polar(hc, HOLE_R, a, DISC_TOP)) for a in ha]
        hb = [bm.verts.new(polar(hc, HOLE_R, a, DISC_BOT)) for a in ha]
        bridge(bm, [ht, hb])                                   # the hole's wall
        holes2d.append([p.co.to_2d() for p in ht])
        tops += ht
        bots += hb
    # the two flat faces, with the holes left open
    tris = tessellate_polygon([[p.co.to_2d() for p in top]] + holes2d)
    for t in tris:
        bm.faces.new([tops[i] for i in t])
    tris = tessellate_polygon([[p.co.to_2d() for p in bots[:DISC_SIDES]]] + holes2d)
    for t in tris:
        bm.faces.new([bots[i] for i in t])
    ob = finish(bm, "disc", black, smooth_deg=65)
    if FIXES:
        ob.data.materials.append(steel)
    # turn it so its local Z (once exported, Y up) is its axle, and put its origin at its centre
    turn = Matrix.Rotation(math.radians(-90), 4, "X")
    ob.data.transform(turn.inverted())
    ob.matrix_world = Matrix.Translation(DISC_C * CM) @ turn
    return ob


def build_teeth(steel):
    """Eight small steel blocks on the disc's bottom face, each lying along the rim but turned 30
    degrees in, its outer corner 0.2 past the rim"""
    bm = bmesh.new()
    t = math.radians(TOOTH_TURN)
    # how far out the tooth's middle sits, so its outermost corner is at DISC_R + TOOTH_PAST
    out_n = TOOTH_LONG / 2 * math.sin(t) + TOOTH_WIDE / 2 * math.cos(t)     # outward reach
    out_t = TOOTH_LONG / 2 * math.cos(t) - TOOTH_WIDE / 2 * math.sin(t)     # sideways at that corner
    cr = math.sqrt((DISC_R + TOOTH_PAST) ** 2 - out_t ** 2) - out_n
    z_top, z_bot = DISC_BOT + SINK, DISC_BOT - TOOTH_TALL
    for j in range(TEETH):
        phi = math.radians(-90 + 360 * j / TEETH)
        n = Vector((math.cos(phi), math.sin(phi), 0))
        tg = Vector((-math.sin(phi), math.cos(phi), 0))
        a = tg * math.cos(t) - n * math.sin(t)                # the tooth's long way
        b = n * math.cos(t) + tg * math.sin(t)                # across it
        c = DISC_C + n * cr
        m = bmesh.ops.create_cube(bm, size=1.0)
        for p in m["verts"]:
            q = c + a * (p.co.x * TOOTH_LONG) + b * (p.co.y * TOOTH_WIDE)
            p.co = v(q.x, q.y, (z_top + z_bot) / 2 + p.co.z * (z_top - z_bot))
    return finish(bm, "teeth", steel, smooth_deg=30)


def build_nut(steel):
    """The flange nut on the disc's bottom face, with the spindle's tip below it. Its top is
    pushed into the disc (so it's left open: nobody sees it)"""
    bm = bmesh.new()
    c = Vector((DISC_C.x, DISC_C.y, 0))
    z0, z1, z2 = DISC_BOT + SINK, DISC_BOT - NUT_T, DISC_BOT - NUT_T - TIP_TALL
    outer, _ = lathe(bm, [(z0, NUT_R), (z1, NUT_R)], c, (0, 0, 1), NUT_SIDES)
    tip, caps = lathe(bm, [(z1, TIP_R), (z2, TIP_R)], c, (0, 0, 1), TIP_SIDES, cap1=True)
    o, i = outer[1], tip[0]
    for k in range(TIP_SIDES):                                # the flat underside, 16 round to 8
        bm.faces.new([o[2 * k], o[2 * k + 1], i[k]])
        bm.faces.new([o[2 * k + 1], o[(2 * k + 2) % NUT_SIDES], i[(k + 1) % TIP_SIDES], i[k]])
    return finish(bm, "nut", steel, flat=caps)


def head_outline(inset):
    """The head seen from above, moved in by `inset` (cm): a half circle round the spin axis at the
    front, straight sides widening to the back. The back edge stays put (it's against the body)."""
    c = DISC_C
    r = HEAD_FRONT_R - inset
    pts = [(c.x + r * math.cos(math.radians(a)), c.y + r * math.sin(math.radians(a)))
           for a in (180 + 180 * i / HEAD_SEMI_SEGS for i in range(HEAD_SEMI_SEGS + 1))]
    side = math.atan2(HEAD_BACK_HALF - HEAD_FRONT_R, HEAD_Y1 - c.y)   # how much the sides splay out
    xb = HEAD_BACK_HALF - inset / math.cos(side)
    pts += [(xb, HEAD_Y1 + SINK), (-xb, HEAD_Y1 + SINK)]
    return pts


def build_head(steel):
    """The grey gear head: its outline swept up, the top edges rounded; under it the spindle neck"""
    bm = bmesh.new()
    levels = [(HEAD_Z0, 0.0), (HEAD_Z1 - HEAD_ROUND, 0.0)]
    for deg in (45, 90):
        a = math.radians(deg)
        levels.append((HEAD_Z1 - HEAD_ROUND + HEAD_ROUND * math.sin(a), HEAD_ROUND * (1 - math.cos(a))))
    rings = [[bm.verts.new(v(x, y, z)) for x, y in head_outline(ins)] for z, ins in levels]
    bridge(bm, rings)
    caps = [bm.faces.new(rings[0]), bm.faces.new(rings[-1])]
    # the neck is a plain tube: its ends are pushed into the disc and the head, so nobody sees them
    lathe(bm, [(DISC_TOP - SINK, NECK_R), (HEAD_Z0 + SINK, NECK_R)], Vector((DISC_C.x, DISC_C.y, 0)), (0, 0, 1), NECK_SIDES)
    return finish(bm, "head", steel, flat=caps)


def build_lock_button(black):
    bm = bmesh.new()
    z = HEAD_Z1 - SINK
    lathe(bm, [(0, LOCK_R), (SINK + LOCK_PROUD - LOCK_DOME, LOCK_R), (SINK + LOCK_PROUD, 0)],
          Vector((DISC_C.x, DISC_C.y, z)), (0, 0, 1), LOCK_SIDES)
    return finish(bm, "lock_button", black)


def build_guard(black):
    """A half-round cover over the back half of the disc: a plate above it, a skirt round its rim to
    below it with a lip turned out, and a collar round the head's neck holding it on"""
    c = DISC_C
    r_out = GUARD_IN + GUARD_T
    plate_in = COLLAR_R - 0.15                    # the plate runs a little way into the collar
    sect = [(plate_in, PLATE_Z0), (GUARD_IN, PLATE_Z0), (GUARD_IN, SKIRT_Z0), (r_out + GUARD_LIP, SKIRT_Z0),
            (r_out + GUARD_LIP, SKIRT_Z0 + GUARD_T), (r_out, SKIRT_Z0 + GUARD_T), (r_out, PLATE_Z1), (plate_in, PLATE_Z1)]
    bm = bmesh.new()
    rings = []
    for i in range(GUARD_STEPS + 1):
        a = 180 * i / GUARD_STEPS                 # from +X round the back (+Y) to -X
        rings.append([bm.verts.new(polar(c, r, a, z)) for r, z in sect])
    bridge(bm, rings)
    for p in (rings[0], rings[-1]):               # the two ends, in three convex pieces
        bm.faces.new([p[7], p[0], p[1], p[6]])
        bm.faces.new([p[1], p[2], p[5], p[6]])
        bm.faces.new([p[2], p[3], p[4], p[5]])
    # the collar: its underside and its outside. Its inside hugs the neck and its top is pushed into
    # the head, so those two faces are left off (nobody sees them)
    lathe(bm, [(PLATE_Z0, COLLAR_HOLE_R), (PLATE_Z0, COLLAR_R), (HEAD_Z0 + SINK, COLLAR_R)],
          Vector((c.x, c.y, 0)), (0, 0, 1), COLLAR_SIDES)
    return finish(bm, "guard", black)


def build_body(red):
    """The red motor body, turned along +Y. Its back end is open: the black back end's front ring
    is the same ring, so together they're closed"""
    bm = bmesh.new()
    _, caps = lathe(bm, [(y, r) for y, r in BODY_PROFILE], Vector((0, 0, AXIS_Z)), (0, 1, 0), BODY_SIDES,
                    RING_START, cap0=True)
    return finish(bm, "body", red, flat=caps)


def ring_angle(k):
    """Where vertex k of a 20-sided ring sits, in degrees round the centre line (0 is +X, 90 is -Z:
    that's how lathe() turns along +Y)"""
    return RING_START + 360 * k / BODY_SIDES


def build_rear_cap(black):
    """The black back end, turned along +Y, rounding off into a flat end, with three vent slots
    sunk into each side. Each slot sits in one flat face of the 20-sided ring."""
    bm = bmesh.new()
    rings, caps = lathe(bm, REAR_PROFILE, Vector((0, 0, AXIS_Z)), (0, 1, 0), BODY_SIDES, RING_START, cap1=True)
    ra, rb = rings[1], rings[2]                     # the vents run from ring 1 to ring 2
    chord = 2 * REAR_PROFILE[1][1] * math.sin(math.pi / BODY_SIDES)
    s = (1 - VENT_TALL / chord) / 2
    for k in (BODY_SIDES - 1, 0, BODY_SIDES - 2, BODY_SIDES // 2 - 1, BODY_SIDES // 2, BODY_SIDES // 2 - 2):
        a0, a1, b0, b1 = ra[k], ra[(k + 1) % BODY_SIDES], rb[k], rb[(k + 1) % BODY_SIDES]
        face = [f for f in a0.link_faces if b1 in f.verts][0]
        mid = math.radians(ring_angle(k) + 180 / BODY_SIDES)
        inward = Vector((-math.cos(mid), 0, math.sin(mid))) * VENT_DEEP * CM
        pa = [a0.co.lerp(a1.co, s), a0.co.lerp(a1.co, 1 - s)]
        pb = [b0.co.lerp(b1.co, s), b0.co.lerp(b1.co, 1 - s)]
        bmesh.ops.delete(bm, geom=[face], context="FACES_ONLY")
        # put the slot's corners into the ring edges, so the faces either side share them
        p1, p2 = [bm.verts.new(p) for p in pa]
        q1, q2 = [bm.verts.new(p) for p in pb]
        for e_ends, mids in (((a0, a1), (p1, p2)), ((b0, b1), (q1, q2))):
            e = bm.edges.get(e_ends)
            nb = [f for f in e.link_faces][0]       # the face next door along the body
            verts = list(nb.verts)
            i = verts.index(e_ends[0])
            j = verts.index(e_ends[1])
            # rebuild the neighbour with the two new points between e_ends[0] and e_ends[1]
            if (i + 1) % len(verts) == j:
                new = verts[:i + 1] + [mids[0], mids[1]] + verts[i + 1:]
            else:
                new = verts[:j + 1] + [mids[1], mids[0]] + verts[j + 1:]
            bmesh.ops.delete(bm, geom=[nb], context="FACES_ONLY")
            bm.faces.new(new)
            bm.edges.remove(e)                      # the old edge, now loose
        p1i, p2i, q1i, q2i = [bm.verts.new(p.co + inward) for p in (p1, p2, q1, q2)]
        for f in ([a0, p1, q1, b0], [p2, a1, b1, q2],                  # the strips above and below
                  [p1, p2, p2i, p1i], [q2, q1, q1i, q2i],              # the slot's ends
                  [p1, p1i, q1i, q1], [p2, q2, q2i, p2i],              # its sides
                  [p1i, p2i, q2i, q1i]):                               # its floor
            bm.faces.new(f)
    return finish(bm, "rear_cap", black, flat=caps)


def rear_surface_x(dz):
    """How far out (+X) the back end's 20-sided ring is at height dz above the centre line"""
    r = REAR_PROFILE[0][1]
    for k in range(BODY_SIDES):
        a0, a1 = math.radians(ring_angle(k)), math.radians(ring_angle(k + 1))
        x0, z0 = r * math.cos(a0), -r * math.sin(a0)
        x1, z1 = r * math.cos(a1), -r * math.sin(a1)
        if x0 > 0 and x1 > 0 and min(z0, z1) - 1e-9 <= dz <= max(z0, z1) + 1e-9:
            return x0 + (x1 - x0) * (dz - z0) / (z1 - z0)
    raise ValueError(dz)


def build_switch(red):
    """A red ring on the +X side of the back end. Its base follows the curved surface (pushed SINK
    in), so it sits snug all round; its middle is open, so the black shows through"""
    bm = bmesh.new()
    face_x = REAR_PROFILE[0][1] * math.cos(math.pi / BODY_SIDES)     # the flat face's middle
    top_x = face_x + SWITCH_PROUD
    rings = []
    for r, top in ((SWITCH_R, False), (SWITCH_R, True), (SWITCH_HOLE_R, True), (SWITCH_HOLE_R, False)):
        ring = []
        for k in range(SWITCH_SIDES):
            a = 2 * math.pi * k / SWITCH_SIDES
            dy, dz = r * math.cos(a), r * math.sin(a)
            x = top_x if top else rear_surface_x(dz) - SINK
            ring.append(bm.verts.new(v(x, SWITCH_Y + dy, AXIS_Z + dz)))
        rings.append(ring)
    bridge(bm, rings)
    return finish(bm, "switch", red)


def build_side_handle(black):
    bm = bmesh.new()
    lathe(bm, SH_PROFILE, Vector((SH_X0, SH_Y, SH_Z)), (-1, 0, 0), SH_SIDES)
    return finish(bm, "side_handle", black)


def build_cord_stub(black):
    bm = bmesh.new()
    _, caps = lathe(bm, [(0, CORD_R0), (CORD_Y1 - CORD_Y0 + SINK, CORD_R1)], Vector((0, CORD_Y0 - SINK, AXIS_Z)),
                    (0, 1, 0), CORD_SIDES, 0, cap1=True)   # its front end is inside the back end
    return finish(bm, "cord_stub", black, flat=caps)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    red = material("red", "#c8281e", 0.4)
    black = material("black", "#232323", 0.75)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)
    parts = [build_disc(black, steel), build_teeth(steel), build_nut(steel), build_head(steel),
             build_lock_button(black), build_guard(black), build_body(red), build_rear_cap(black),
             build_switch(red), build_side_handle(black), build_cord_stub(black)]
    assert [p.name for p in parts] == [p["name"] for p in PARTS["parts"]], [p.name for p in parts]
    return parts


# ---------- checks ----------


def world_verts(ob, idx=None):
    mw = ob.matrix_world
    vs = ob.data.vertices
    return [mw @ vs[i].co for i in (range(len(vs)) if idx is None else idx)]


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    targets = PARTS["budget"]["per_part_targets"]
    print("PART          X size  Y size  Z size (cm)  tris (target)   X from..to      Y from..to      Z from..to")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector([min(p[i] for p in vs) for i in range(3)])
        b = Vector([max(p[i] for p in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s, a, b = (b - a) / CM, a / CM, b / CM
        print(f"{ob.name:12s}  {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {n:5d} ({targets.get(ob.name, 0):4d})"
              f"   {a.x:6.2f}..{b.x:6.2f}  {a.y:6.2f}..{b.y:6.2f}  {a.z:6.2f}..{b.z:6.2f}")
        # faces pointing out: the sum of (face - centre) . normal * area is 3 x the volume for a closed shape
        mw = ob.matrix_world
        cen = sum(vs, Vector()) / len(vs)
        out = sum(((mw @ p.center) - cen).dot((mw.to_3x3() @ p.normal).normalized()) * p.area
                  for p in ob.data.polygons)
        if out <= 0:
            print(f"  WARNING {ob.name}: its faces point inward")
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


RAYS = [Vector(d).normalized() for d in ((0.31, 0.17, 0.93), (-0.62, 0.71, -0.33), (0.45, -0.83, 0.32))]


def inside(t, x):
    """Is point x inside mesh t? Count how many times a ray from it crosses the surface: an odd
    count means inside. Some parts leave off faces nobody sees (an end pushed into another part), so
    a ray could slip in through that opening: it only counts as inside if three rays, in three
    different directions, all say so."""
    for d in RAYS:                                   # odd directions, so they don't run along edges
        hits, p = 0, x.copy()
        for _ in range(64):
            loc, _, _, _ = t.ray_cast(p, d)
            if loc is None:
                break
            hits += 1
            p = loc + d * 1e-7
        if hits % 2 == 0:
            return False
    return True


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
    """Every part against every part its attaches_to names. A part in several pieces (the teeth, the
    head and its neck, the guard and its collar) must have every piece joined, through its other
    pieces or straight to a part it attaches to."""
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
            good = g < 0.005 and d < allowed
            ok &= good
            note = f"  (hidden inside on purpose: {why})" if why else ""
            print(f"  {ob.name:11s} -> {n:9s}  gap {g:6.3f}  overlap {d:5.3f}  {'OK' if good else 'FIX'}{note}")
        pieces = [tree(ob, polys) for polys in islands(ob)]
        if len(pieces) > 1:
            joined = {i for i, p in enumerate(pieces) if min(gap(*p, *trees[n])[0] for n in targets) < 0.005}
            grew = True
            while grew:
                grew = False
                for i, p in enumerate(pieces):
                    if i not in joined and any(gap(*p, *pieces[j])[0] < 0.005 for j in joined):
                        joined.add(i)
                        grew = True
            floating = len(pieces) - len(joined)
            ok &= floating == 0
            print(f"  {ob.name:11s} {len(pieces)} pieces: {floating} floating  {'OK' if floating == 0 else 'FIX'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def check_glb():
    """Read the exported file back: the disc's node must sit at its centre with its local Z along the
    axle, and the teeth and nut must be centred on that axle"""
    with open(OUT_GLB, "rb") as f:
        data = f.read()
    n = struct.unpack_from("<I", data, 12)[0]
    gl = json.loads(data[20:20 + n])
    nodes = {}
    for node in gl["nodes"]:
        t = Vector(node.get("translation", [0, 0, 0]))
        x, y, z, w = node.get("rotation", [0, 0, 0, 1])
        local_z = Vector((2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y)))   # q applied to (0, 0, 1)
        rot = Matrix(((1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)),
                      (2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)),
                      (2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y))))
        acc = gl["accessors"][gl["meshes"][node["mesh"]]["primitives"][0]["attributes"]["POSITION"]]
        box_c = rot @ ((Vector(acc["min"]) + Vector(acc["max"])) / 2) + t
        nodes[node["name"]] = (t, local_z, box_c)
        print(f"GLB NODE {node.get('name'):12s} at (m, glTF Y up) {tuple(round(a, 4) for a in t)}"
              f"   local Z -> {tuple(round(a, 3) for a in local_z)}")
    dc, axis, _ = nodes["disc"]
    print(f"DISC centre (glTF m) {tuple(round(a, 4) for a in dc)}, spin axis (its local Z) {tuple(round(a, 3) for a in axis)}")
    for name in ("disc", "teeth", "nut"):
        off = nodes[name][2] - dc
        off_axis = off - axis * off.dot(axis)
        print(f"  {name:6s} box centre off the spin axis by {off_axis.length / CM:.4f} cm"
              f" (and {off.dot(axis) / CM:+.3f} cm along it)")
    print("GLB MESHES", len(gl["meshes"]), " MATERIALS", [m["name"] for m in gl.get("materials", [])],
          " SIZE", len(data), "bytes")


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
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.34, 0.4, 1)   # dark blue-grey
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
    disc_box = box((DISC_C - Vector((6.8, 6.8, 1.4))) * CM, (DISC_C + Vector((6.8, 6.8, 1.0))) * CM)
    rim_box = box(Vector((-2.5, -0.8, -1.5)) * CM, Vector((2.5, 2.5, 0.6)) * CM)
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    W = 1536
    views = [   # name, camera direction from what it looks at, up on screen, what it fits, pixels, label
        ("side", X, Z, whole, (W, 420), "SIDE, from +X. Up +Z, right +Y"),
        ("top", Z, -X, whole, (W // 2, 520), "TOP, from +Z. Up -X, right +Y"),
        ("bottom", -Z, X, whole, (W // 2, 520), "BOTTOM, from -Z. Up +X, right +Y"),
        ("front", -Y, Z, whole, (384, 384), "FRONT, from -Y"),
        ("disc_face", Vector((0.15, -0.35, -1)).normalized(), Y, disc_box, (384, 384), "disc's toothed face"),
        ("rim", Vector((0.35, -1, -0.45)).normalized(), Z, rim_box, (384, 384), "front tooth, from below"),
        ("photo2", Vector((0.55, 0.8, -0.75)).normalized(), -Z, whole, (384, 384), "upside down, like photo 2"),
        ("threeq", Vector((0.75, -0.55, 0.75)).normalized(), Z, whole, (W, 620), "three-quarter, from +X -Y +Z"),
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
    rows = [[tiles["side"]], [tiles["top"], tiles["bottom"]],
            [tiles["front"], tiles["disc_face"], tiles["rim"], tiles["photo2"]], [tiles["threeq"]]]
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
