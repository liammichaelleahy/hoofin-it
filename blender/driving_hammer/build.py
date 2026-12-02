"""The driving hammer (shoeing tier 1), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/driving_hammer/build.py

Writes godot/models/driving_hammer.glb (for the game) and blender/driving_hammer/preview.png (side,
top, bottom, front, close-ups of the claw and head, and a three-quarter view), and prints each
part's measured size in cm, its triangles, and the gap at every joint.

Which way it faces (Blender, Z up): the origin is the centre of the square striking face. The head
rises along +Z from the face to the claw tip; the handle runs along +Y, its centre line at Z 5.5;
the gold plates face +X and -X, so looking from +X is the side-on view of the Estwing photo.

How the head is made: the head and claw are flat steel pieces 1.4 thick (X). Each is an outline
drawn in the side view (Y, Z), pushed out to 1.4 thick, with its long edges rounded (a 45 degree
cut, smooth shaded). Where the head and the claw meet, their rounding goes to nothing, so the two
pieces sit flush with no groove; the pocket and the claw's split are cut out afterwards.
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

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "driving_hammer.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
FACE_HALF, FACE_TALL, FACE_CHAMFER, FACE_BEVEL, SHOULDER = 0.9, 1.4, 0.35, 0.1, 0.2
HALF = 0.7                    # half the head's and claw's thickness (X)
EDGE_R = 0.2                  # the head's rounded edges
NECK_Y = 0.75                 # half the neck's depth (Y) where it meets the face
FRONT = -1.4                  # the neck's front-most Y
THROAT_END, THROAT_TOP, THROAT_BOT = 1.5, 6.8, 4.2
FILLET_CLAW, FILLET_FACE = 0.7, 0.9   # the two inside corners
POCKET = [(-0.6, 3.0), (-0.9, 6.3), (0.3, 6.0)]
POCKET_DEEP, POCKET_ROUND = 0.3, 0.1
CLAW_SWEEP, CLAW_LENGTH = 40, 4.9   # was 30 and 4.3: the photo sweeps about 45 (the fresh critic); 40 is as far
                                    # as it goes before the 0.7 inside corner runs off the end of the throat
CLAW_ROOT = Vector((-0.5, 7.1))      # (Y, Z) of its centre line
CLAW_TIP = CLAW_ROOT + CLAW_LENGTH * Vector((math.sin(math.radians(CLAW_SWEEP)), math.cos(math.radians(CLAW_SWEEP))))
CLAW_DEEP0, CLAW_DEEP1 = 1.3, 0.7
CLAW_R0, CLAW_R1 = 0.2, 0.1   # its edge rounding: the head's 0.2 at the root, 0.1 at the tip
SPLIT_W, SPLIT_FROM_TIP, TIP_BEVEL = 0.4, 2.6, 0.15
HANDLE_Z = 5.5
SHANK_Y0, SHANK_Y1, SHANK_HALF, SHANK_R = 1.5, 1.9, 0.6, 0.1
CORE_Y1, CORE_HD0, CORE_HD1, CORE_HALF, CORE_R, BUTT_R = 31.6, 1.3, 1.5, 0.3, 0.1, 0.4
PLATE_Y0, PLATE_Y1, PLATE_INSET = 1.9, 31.4, 0.2
PLATE_X0, PLATE_X1, PLATE_CROWN, PLATE_R, PLATE_END_R = 0.3, 1.0, 0.1, 0.2, 0.5
RIVET_YS, RIVET_R, RIVET_TALL, RIVET_DOME, RIVET_SIDES = (3.9, 16.65, 29.4), 0.4, 0.04, 0.08, 16
# The slim handle (Liam asked to compare, Dec 2): the critic's measure of the side-on photo, 1.8 deep
# swelling to 2.1 instead of 2.6 to 3.0, with the head's throat (where the handle goes in) shrunk to
# match. Build it with
#   HANDLE=slim Blender -b --factory-startup --python blender/driving_hammer/build.py
# which writes driving_hammer_slim.glb and preview_slim.png next to the regular ones.
if os.environ.get("HANDLE") == "slim":
    CORE_HD0, CORE_HD1 = 0.9, 1.05
    THROAT_TOP, THROAT_BOT = HANDLE_Z + 0.9, HANDLE_Z - 0.9
    OUT_GLB = OUT_GLB.replace(".glb", "_slim.glb")
    OUT_PNG = OUT_PNG.replace(".png", "_slim.png")

SINK = 0.03                   # how far joints overlap, so parts touch (under the 1 mm the check allows)
TINY = 0.005                  # "no rounding" (a real 0 would make zero-width faces)

D = (CLAW_TIP - CLAW_ROOT).normalized()          # along the claw, root to tip
N = Vector((-D.y, D.x))                          # across the claw, toward its top (front) edge
CLAW_LEN = (CLAW_TIP - CLAW_ROOT).length


def core_hd(y):
    """half the core's depth (Z) at y: 1.3 at the head swelling to 1.5 at the butt"""
    return CORE_HD0 + (CORE_HD1 - CORE_HD0) * (y - PLATE_Y0) / (CORE_Y1 - PLATE_Y0)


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


def lathe_into(bm, profile, centre, axis, sides):
    """Spin a profile [(along, radius), ...] (cm) around a line through centre along axis. A radius
    of 0 is a single point (a closed end)."""
    axis = Vector(axis).normalized()
    u = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((0, 1, 0))
    u = (u - axis * u.dot(axis)).normalized()
    w = axis.cross(u)
    rings = []
    for along, r in profile:
        c = Vector(centre) + axis * along
        if r == 0:
            rings.append(bm.verts.new(c * CM))
            continue
        rings.append([bm.verts.new((c + (u * math.cos(a) + w * math.sin(a)) * r) * CM)
                      for a in (2 * math.pi * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        if isinstance(a, list) and isinstance(b, list):
            bridge(bm, [a, b])
        else:
            ring, tip = (b, a) if not isinstance(a, list) else (a, b)
            for k in range(sides):
                bm.faces.new([ring[k], ring[(k + 1) % sides], tip])


def rings_into(bm, rings, cap_ends=True):
    """Rings of (x, y, z) points (cm), all the same length: joined with quads, ends closed flat"""
    vs = [[bm.verts.new(v(*p)) for p in ring] for ring in rings]
    bridge(bm, vs)
    if cap_ends:
        bm.faces.new(vs[0])
        bm.faces.new(vs[-1])


# ---------- outlines in the side view (Y, Z) ----------


def ccw(pts, extra):
    """Put an outline anticlockwise (Y right, Z up), keeping its per-point values in step"""
    area = sum(p.x * q.y - q.x * p.y for p, q in zip(pts, pts[1:] + pts[:1]))
    return (pts, extra) if area > 0 else (pts[::-1], extra[::-1])


def miters(pts):
    """For each corner of an anticlockwise outline: the step that moves it 1 cm in from both its edges"""
    out = []
    for i in range(len(pts)):
        a, b, c = pts[i - 1], pts[i], pts[(i + 1) % len(pts)]
        e1, e2 = (b - a).normalized(), (c - b).normalized()
        n1, n2 = Vector((-e1.y, e1.x)), Vector((-e2.y, e2.x))
        out.append((n1 + n2) / max(1 + n1.dot(n2), 0.25))
    return out


def slab_rings(outline, rads, half, x0=None):
    """A flat piece from a side outline: 'half' thick each side of X 0 (or from x0 to half), its
    long edges cut off at 45 degrees by each point's rounding radius (smooth shading rounds them)"""
    pts, rads = ccw([Vector(p) for p in outline], list(rads))
    ms = miters(pts)
    rows = [(-half, 0, 1), (-half, 1, 0), (half, -1, 0), (half, 0, 1)]   # (x, x per radius, inset per radius)
    if x0 is not None:
        rows = [(x0, 0, 0)] + rows[2:]
    return [[(xb + xr * r, *(p + m * (im * r))) for p, m, r in zip(pts, ms, rads)] for xb, xr, im in rows]


def arc(c, r, a0, a1, n, short=False):
    """n points on a circle, from angle a0 to a1 (degrees), ends included (the short way round
    if short)"""
    if short:
        a1 = a0 + ((a1 - a0 + 180) % 360 - 180)
    return [Vector((c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * k / (n - 1))),
                    c[1] + r * math.sin(math.radians(a0 + (a1 - a0) * k / (n - 1))))) for k in range(n)]


def fillet(corner, d_in, d_out, r):
    """The round inside corner between a line arriving along d_in and leaving along d_out: its
    centre and its two touching points"""
    d_in, d_out = d_in.normalized(), d_out.normalized()
    half = math.acos(max(-1, min(1, (-d_in).dot(d_out)))) / 2
    t = r / math.tan(half)
    p_in, p_out = corner - d_in * t, corner + d_out * t
    bis = ((-d_in) + d_out).normalized()
    return corner + bis * (r / math.sin(half)), p_in, p_out


def bezier(p0, p1, p2, p3, n):
    return [p0 * (1 - t) ** 3 + p1 * 3 * t * (1 - t) ** 2 + p2 * 3 * t * t * (1 - t) + p3 * t ** 3
            for t in (k / (n - 1) for k in range(n))]


def claw_lines():
    """The claw's top (front) edge and underside, as (start, end) points: straight, tapering"""
    top = (CLAW_ROOT + N * CLAW_DEEP0 / 2, CLAW_TIP + N * CLAW_DEEP1 / 2)
    under = (CLAW_ROOT - N * CLAW_DEEP0 / 2, CLAW_TIP - N * CLAW_DEEP1 / 2)
    return top, under


def under_fillet():
    """Where the claw's underside curves into the throat's top (the 0.7 inside corner)"""
    _, (u0, u1) = claw_lines()
    du = (u1 - u0).normalized()
    s = (THROAT_TOP - u0.y) / du.y
    corner = u0 + du * s
    # coming down the claw's underside (-du), leaving along the throat's top (+Y)
    return fillet(corner, -du, Vector((1, 0)), FILLET_CLAW)


def head_outline():
    """The head's side outline (Y, Z) and each point's edge rounding"""
    (t0, t1), (u0, u1) = claw_lines()
    pts, rads = [], []

    def add(p, r=EDGE_R):
        pts.append(Vector(p))
        rads.append(r)
    add((-NECK_Y, 1.6))                                   # the neck's front, on the face's shoulder
    add((FRONT, 4.5))                                     # leaning forward 12 degrees
    add((FRONT, 6.0))
    top = bezier(Vector((FRONT, 6.0)), Vector((FRONT, 6.5)), t0 - D * 0.5, t0, 6)
    for p in top[1:]:                                     # over the top into the claw's top edge
        add(p)
    add(u0, TINY)                                         # across the claw's root (hidden: the claw is there)
    c, p_claw, p_throat = under_fillet()
    add(p_claw, TINY)                                     # up the claw's underside (hidden) to where the curve starts
    a0 = math.degrees(math.atan2(p_claw.y - c.y, p_claw.x - c.x))
    ring = arc(c, FILLET_CLAW, a0, -90, 6, short=True)               # the inside curve down to the throat's top
    for k, p in enumerate(ring[1:], 1):
        add(p, max(TINY, EDGE_R * k / (len(ring) - 1)))   # its rounding grows from nothing at the claw
    add((THROAT_END, THROAT_TOP))
    add((THROAT_END, THROAT_BOT))                         # the throat's end face (the core is there)
    back_top = Vector((0.2, THROAT_BOT))
    back_bot = Vector((NECK_Y, 1.6))
    c2, p_th, p_neck = fillet(back_top, Vector((-1, 0)), back_bot - back_top, FILLET_FACE)
    a1 = math.degrees(math.atan2(p_neck.y - c2.y, p_neck.x - c2.x))
    for p in arc(c2, FILLET_FACE, 90, a1, 5, short=True):
        add(p)
    add(back_bot)
    return pts, rads


def claw_outline():
    """The claw's side outline and each point's rounding (0.2 at the root, 0.1 at the tip; none
    along the stretch of its underside where the head's inside curve joins it)"""
    (t0, t1), (u0, u1) = claw_lines()
    _, p_claw, _ = under_fillet()

    def r_at(p):
        return CLAW_R0 + (CLAW_R1 - CLAW_R0) * max(0, (p - CLAW_ROOT).dot(D)) / CLAW_LEN
    dt, du = (t1 - t0).normalized(), (u1 - u0).normalized()
    pts = [u0, t0, t1 - dt * TIP_BEVEL, t1 - N * TIP_BEVEL, u1 + N * TIP_BEVEL, u1 - du * TIP_BEVEL, p_claw]
    rads = [TINY, CLAW_R0] + [r_at(p) for p in pts[2:6]] + [TINY]
    return pts, rads


def rrect(y0, y1, hd, r0, r1, inset, zc=HANDLE_Z):
    """A long rounded outline (Y, Z) from y0 to y1, half depth hd(y), corners rounded r0 (front end)
    and r1 (back end), moved in by 'inset'; 3 points per corner, anticlockwise"""
    y0, y1 = y0 + inset, y1 - inset
    pts = []
    for (yc, sy, r), sz in (((y1, -1, r1), -1), ((y1, -1, r1), 1), ((y0, 1, r0), 1), ((y0, 1, r0), -1)):
        rr = max(r - inset, 0.02)
        cy = yc + sy * rr
        cz = zc + sz * (hd(cy) - inset - rr)
        # the arc's angles, anticlockwise: back-bottom -90..0, back-top 0..90, front-top 90..180, front-bottom 180..270
        a0 = {(-1, -1): -90, (-1, 1): 0, (1, 1): 90, (1, -1): 180}[(sy, sz)]
        pts += arc((cy, cz), rr, a0, a0 + 90, 3)
    return pts


def tri_offset(tri, d):
    """A triangle with each side moved in by d (exactly: the sides' lines, moved, then crossed)"""
    pts = [Vector(p) for p in tri]
    if sum(p.x * q.y - q.x * p.y for p, q in zip(pts, pts[1:] + pts[:1])) < 0:
        pts = pts[::-1]
    lines = []
    for a, b in zip(pts, pts[1:] + pts[:1]):
        e = (b - a).normalized()
        n = Vector((-e.y, e.x))
        lines.append((a + n * d, e))
    out = []
    for (p1, e1), (p2, e2) in zip(lines[-1:] + lines[:-1], lines):
        s = ((p2 - p1).x * e2.y - (p2 - p1).y * e2.x) / (e1.x * e2.y - e1.y * e2.x)
        out.append(p1 + e1 * s)
    return out


def rounded_tri(tri, inset, r):
    """The pocket's outline 'inset' in from the triangle, its corners rounded r (3 points each)"""
    core = tri_offset(tri, inset + r)
    out = []
    for i in range(3):
        a, b, c = core[i - 1], core[i], core[(i + 1) % 3]
        e1, e2 = (b - a).normalized(), (c - b).normalized()
        a0 = math.degrees(math.atan2(-e1.x, e1.y))      # outward normal of the side before
        a1 = math.degrees(math.atan2(-e2.x, e2.y))      # ... and after
        if a1 < a0:
            a1 += 360
        out += arc(b, r, a0, a1, 3)
    return out


# ---------- the parts ----------


def rect_ring(hx, hy, c, z, yc=0.0):
    """12 points round a rectangle with its corners cut off at 45 degrees by c (the face's eight
    sides, or the neck's rounded section), anticlockwise from above"""
    pts = []
    for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        a, m, b = (sx * hx, sy * (hy - c)), (sx * (hx - c / 2), sy * (hy - c / 2)), (sx * (hx - c), sy * hy)
        pts += [a, m, b] if sx * sy > 0 else [b, m, a]
    return [(x, y + yc, z) for x, y in pts]


def cut(ob, cutter_rings_list):
    """Cut closed shapes (lists of rings) out of a part, keeping its one material"""
    bm = bmesh.new()
    for rings in cutter_rings_list:
        rings_into(bm, rings)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("cutter")
    bm.to_mesh(me)
    bm.free()
    cutter = bpy.data.objects.new("cutter", me)
    bpy.context.collection.objects.link(cutter)
    mod = ob.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.object = cutter
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = new
    mat = old.materials[0]
    name = old.name
    bpy.data.meshes.remove(old)
    new.name = name
    new.materials.clear()
    new.materials.append(mat)
    for p in new.polygons:
        p.material_index = 0
    new.shade_smooth()
    new.set_sharp_from_angle(angle=math.radians(50))
    bpy.data.objects.remove(cutter)
    bpy.data.meshes.remove(me)


def paint_pocket(ob, mat):
    """The pocket's floor and walls in the black, so it reads as a dark recess like the photo's
    (the game draws no shadows to darken it)"""
    tri = [Vector(p) for p in tri_offset(POCKET, -0.08)]
    ob.data.materials.append(mat)
    for f in ob.data.polygons:
        c = f.center / CM
        if abs(c.x) > HALF - 0.01:
            continue
        p = Vector((c.y, c.z))
        if all((b - a).x * (p - a).y - (b - a).y * (p - a).x > 0 for a, b in zip(tri, tri[1:] + tri[:1])):
            f.material_index = 1


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)
    gold = material("gold", "#dcb244", 0.25, 0.35)   # the shoeing line's gold, Liam's pick (Dec 2)
    black = material("black", "#1f1f22", 0.6)

    # face: the eight-sided striking block, a small bevel round the striking face, and a sloped
    # shoulder stepping in to the neck's rounded section (which it then carries 0.03 into the head)
    bm = bmesh.new()
    c_small = FACE_CHAMFER - FACE_BEVEL * (math.sqrt(2) - 1)
    rings = [rect_ring(FACE_HALF - FACE_BEVEL, FACE_HALF - FACE_BEVEL, c_small, 0.0),
             rect_ring(FACE_HALF, FACE_HALF, FACE_CHAMFER, FACE_BEVEL),
             rect_ring(FACE_HALF, FACE_HALF, FACE_CHAMFER, FACE_TALL),
             rect_ring(HALF, NECK_Y, EDGE_R, FACE_TALL + SHOULDER),
             rect_ring(HALF, NECK_Y, EDGE_R, FACE_TALL + SHOULDER + SINK)]
    rings_into(bm, rings)
    face = finish(bm, "face", steel, smooth_deg=40)       # 40: the chamfers stay crisp, like the photo

    # head: the neck, the bend and the throat, one flat piece with rounded edges; then the pocket
    bm = bmesh.new()
    pts, rads = head_outline()
    rings_into(bm, slab_rings(pts, rads, HALF))
    head = finish(bm, "head", steel)
    pocket = []
    for s in (1, -1):
        rows = [(HALF - POCKET_DEEP, 0.12), (0.62, 0.07), (HALF + 0.03, -0.02), (HALF + 0.2, -0.02)]
        pocket.append([[(s * x, *p) for p in rounded_tri(POCKET, d, POCKET_ROUND)] for x, d in rows])
    cut(head, pocket)
    paint_pocket(head, black)

    # claw: the swept-back claw, tapering, then split down its middle from the tip
    bm = bmesh.new()
    pts, rads = claw_outline()
    rings_into(bm, slab_rings(pts, rads, HALF))
    claw = finish(bm, "claw", steel)
    start = CLAW_LEN - SPLIT_FROM_TIP + SPLIT_W / 2      # the centre of the slot's rounded end
    slot2d = [(start + SPLIT_W / 2 * math.cos(math.radians(a)), SPLIT_W / 2 * math.sin(math.radians(a)))
              for a in range(90, 271, 30)] + [(CLAW_LEN + 1, -SPLIT_W / 2), (CLAW_LEN + 1, SPLIT_W / 2)]
    slot = [[(x, *(CLAW_ROOT + D * t + N * a)) for t, x in slot2d] for a in (-1.2, 1.2)]
    cut(claw, [slot])

    # core: the black shank against the throat's end (0.03 into it), and the flat bar to the butt
    bm = bmesh.new()
    shank = [Vector((SHANK_Y0 - SINK, THROAT_BOT)), Vector((SHANK_Y1, THROAT_BOT)),
             Vector((SHANK_Y1, THROAT_TOP)), Vector((SHANK_Y0 - SINK, THROAT_TOP))]
    rings_into(bm, slab_rings(shank, [SHANK_R] * 4, SHANK_HALF))
    bar = rrect(SHANK_Y1 - SINK, CORE_Y1, core_hd, 0.05, BUTT_R, 0)
    rings_into(bm, slab_rings(bar, [CORE_R] * len(bar), CORE_HALF))
    core = finish(bm, "core", black)

    # plates: gold slabs on the core's two faces, 0.2 in from its edges, edges rounded, face crowned
    def plate_hd(y):
        return core_hd(y) - PLATE_INSET
    plates = []
    for name, s in (("plate_right", 1), ("plate_left", -1)):
        rows = [(PLATE_X0 - SINK, 0), (PLATE_X1 - PLATE_CROWN - PLATE_R, 0),
                (PLATE_X1 - PLATE_CROWN, PLATE_R), (PLATE_X1, 0.6)]
        rings = [[(s * x, *p) for p in rrect(PLATE_Y0, PLATE_Y1, plate_hd, PLATE_END_R, PLATE_END_R, d)]
                 for x, d in rows]
        bm = bmesh.new()
        rings_into(bm, rings)
        plates.append(finish(bm, name, gold))

    # rivets: six low domed heads, three each side, on the plates' centre line
    bm = bmesh.new()
    for s in (1, -1):
        for y in RIVET_YS:
            b = PLATE_X1 - SINK
            lathe_into(bm, [(b, 0), (b, RIVET_R), (PLATE_X1 + RIVET_TALL, RIVET_R),
                            (PLATE_X1 + RIVET_TALL + RIVET_DOME, 0)], (0, y, HANDLE_Z), (s, 0, 0), RIVET_SIDES)
    rivets = finish(bm, "rivets", black, smooth_deg=60)

    # the flat sides shade flat: each corner's normal leans to its biggest face (applied on export)
    for ob in (head, claw, core, *plates):
        wn = ob.modifiers.new("flat sides", "WEIGHTED_NORMAL")
        wn.mode = "FACE_AREA"
        wn.weight = 100
        wn.keep_sharp = True
    return [face, head, claw, core] + plates + [rivets]


# ---------- checks ----------


def world_verts(ob, idx=None):
    mw = ob.matrix_world
    vs = ob.data.vertices
    return [mw @ vs[i].co for i in (range(len(vs)) if idx is None else idx)]


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART         X size  Y size  Z size (cm)  tris    X from..to      Y from..to      Z from..to")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector([min(p[i] for p in vs) for i in range(3)])
        b = Vector([max(p[i] for p in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s, a, b = (b - a) / CM, a / CM, b / CM
        print(f"{ob.name:11s}  {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {n:5d}   {a.x:6.2f}..{b.x:6.2f}"
              f"  {a.y:6.2f}..{b.y:6.2f}  {a.z:6.2f}..{b.z:6.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE        {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {tris:5d}   (budget {PARTS['budget']['triangles']})")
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


def targets_of(spec, names):
    """The parts named in attaches_to, leaving out the words in brackets (they say where, and may
    use 'face' as an ordinary word)"""
    text = re.sub(r"\([^)]*\)", "", spec["attaches_to"])
    return [n for n in names if n != spec["name"] and re.search(rf"\b{n}\b", text)]


def joints(parts):
    """Every part against every part its attaches_to names. A part in several pieces (the rivets,
    the core's shank and bar) must have every piece joined, through its other pieces or straight
    to a part it attaches to."""
    by = {ob.name: ob for ob in parts}
    ok = True
    print("JOINTS      part -> attaches to: gap cm, deepest overlap cm (gap must be 0, overlap under 0.1)")
    for spec in PARTS["parts"]:
        ob = by[spec["name"]]
        targets = targets_of(spec, by)
        ta, va = tree(ob)
        for n in targets:
            g, d = gap(ta, va, *tree(by[n]))
            good = g < 0.005 and d < 0.1
            ok &= good
            print(f"  {ob.name:11s} -> {n:11s}  gap {g:6.3f}  overlap {d:5.3f}  {'OK' if good else 'FIX'}")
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
            bad = [i + 1 for i in range(len(pieces)) if i not in joined]
            ok &= not bad
            print(f"  {ob.name:11s} {len(pieces)} pieces: {'all joined' if not bad else f'FLOATING {bad}'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def check_glb():
    """Read the exported file back: one named node per part, and the materials"""
    with open(OUT_GLB, "rb") as f:
        data = f.read()
    n = struct.unpack_from("<I", data, 12)[0]
    gl = json.loads(data[20:20 + n])
    print("GLB NODES", [node.get("name") for node in gl["nodes"]])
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
        a, b = Vector(a) * CM, Vector(b) * CM
        return [Vector((x, y, z)) for x in (a.x, b.x) for y in (a.y, b.y) for z in (a.z, b.z)]
    whole = box(lo / CM, hi / CM)
    claw_box = box((-1, -0.6, 7.4), (1, 3.4, 11.4))
    head_box = box((-1.2, -2.0, -0.2), (1.2, 4.2, 11.4))
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    W = 1536
    views = [   # name, camera direction from what it looks at, up on screen, what it fits, pixels, label
        ("side", X, Z, whole, (W, 520), "SIDE, from +X. Up +Z, right +Y"),
        ("top", Z, -X, whole, (W, 200), "TOP, from +Z. Up -X, right +Y"),
        ("bottom", -Z, X, whole, (W, 200), "BOTTOM, from -Z. Up +X, right +Y"),
        ("front", -Y, Z, whole, (384, 384), "FRONT, from -Y"),
        ("claw", Vector((0, -1, 0.25)).normalized(), Z, claw_box, (384, 384), "claw from the front"),
        ("head_side", X, Z, head_box, (384, 384), "head, from +X"),
        ("head_back", Vector((-1, 0.5, 0.35)).normalized(), Z, head_box, (384, 384), "head from -X"),
        ("threeq", Vector((1, -0.8, 0.7)).normalized(), Z, whole, (W, 560), "three-quarter, from +X -Y +Z"),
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
            [tiles["front"], tiles["claw"], tiles["head_side"], tiles["head_back"]], [tiles["threeq"]]]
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
