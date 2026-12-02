"""The power nailer (shoeing tier 2, the top tier), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/power_nailer/build.py

Writes godot/models/power_nailer.glb (for the game) and blender/power_nailer/preview.png (side,
front, top, bottom, two three-quarter views, the same view in a dim barn light, and a close-up of the
grip), and prints each part's measured size in cm, its triangles, and the gap at every joint.

Which way it faces (Blender, Z up): the origin is the centre of the nose's flat front face, where the
nail comes out. The nail fires along -Y; the body runs back along +Y to Y 25. The magazine, grip and
battery hang down below the body. Looking from +X shows the pistol outline, nose on the left.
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
OUT_GLB = os.path.join(ROOT, "godot", "models", "power_nailer.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
SPEC = {p["name"]: p["size"] for p in PARTS["parts"]}
CM = 0.01  # sizes below are in cm, Blender works in metres
SINK = 0.05  # how far a part pushes into the one it sits on, so they touch (under the 1 mm allowed)

# the colours (parts.json's materials)
BLACK = ("#2a2a2e", 0.5, 0.0)   # lightened from #1f1f22 / 0.6: in a dim light the black parts ran together
GOLD = ("#dcb244", 0.25, 0.35)   # the shoeing line's gold, Liam's pick (Dec 2)
STEEL = ("#c9ccd1", 0.32, 0.35)

# parts set into another on purpose, as parts.json says: (part, part) -> how deep that may go (cm), why
HIDDEN = {
    frozenset(("nose", "magazine")): (1.0, "the nose's back 1.0 is sunk into the magazine's front face"),
    frozenset(("magazine", "housing")): (1.5, "the magazine's top back runs 1.5 into the housing's front"),
    frozenset(("magazine", "frame")): (0.5, "the magazine's back edge is 0.5 into the frame's column"),
    frozenset(("frame", "housing")): (1.0, "the column's top is 1.0 up inside the housing, to carry the D-gap's rounded corner"),
    frozenset(("grip", "housing")): (0.3, "the grip's top end is 0.3 up inside the housing"),
    frozenset(("grip", "frame")): (0.3, "the grip's bottom end is 0.3 down inside the base"),
    frozenset(("trigger", "housing")): (0.2, "the trigger's root is 0.2 up inside the housing"),
}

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


def v(x, y, z):
    return Vector((x, y, z)) * CM


def finish(bm, name, mat, smooth_deg=50):
    """Turn a bmesh into a smooth-shaded, triangulated object with one material"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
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


def bridge(bm, rings, closed=True):
    """Join rings of vertices (all the same length) with quads"""
    for a, b in zip(rings, rings[1:]):
        n = len(a)
        for k in range(n if closed else n - 1):
            bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])


def area2(pts):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1])) / 2


def rounded_outline(corners, inset=0.0):
    """A flat outline (2D, cm) from its corners [(a, b, radius, segments), ...], each corner rounded,
    shrunk inward by `inset` the way a real offset does: a rounded outside corner loses `inset` off
    its radius, an inside (hollow) corner gains it. Every inset gives the same number of points, so
    outlines at several insets can be joined into a rounded-edged slab."""
    pts = [Vector((a, b)) for a, b, _, _ in corners]
    ccw = area2([(p.x, p.y) for p in pts]) > 0
    n = len(pts)
    dirs = [(pts[(i + 1) % n] - pts[i]).normalized() for i in range(n)]
    inward = [Vector((-d.y, d.x)) if ccw else Vector((d.y, -d.x)) for d in dirs]
    out = []
    for i in range(n):
        dp, dn = dirs[i - 1], dirs[i]
        np_, nn = inward[i - 1], inward[i]
        # where the two shrunk edges meet
        p0, p1 = pts[i] + np_ * inset, pts[i] + nn * inset
        den = dp.x * dn.y - dp.y * dn.x
        t = ((p1 - p0).x * dn.y - (p1 - p0).y * dn.x) / den
        c = p0 + dp * t
        r, segs = corners[i][2], corners[i][3]
        turn = den if ccw else -den                     # > 0: an outside corner
        if segs == 0:
            out.append(c)
            continue
        r_eff = max(r - inset if turn > 0 else r + inset, 0.003)
        phi = math.acos(max(-1, min(1, dp.dot(dn))))     # how far the outline turns here
        tl = r_eff * math.tan(phi / 2)
        a_pt = c - dp * tl
        centre = a_pt + (np_ if turn > 0 else -np_) * r_eff
        b_pt = c + dn * tl
        a0 = math.atan2(*(a_pt - centre).yx)
        a1 = math.atan2(*(b_pt - centre).yx)
        da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        for k in range(segs + 1):
            ang = a0 + da * k / segs
            out.append(centre + Vector((math.cos(ang), math.sin(ang))) * r_eff)
    return out


def miter_outline(pts, inset=0.0):
    """Shrink a free-form outline [(a, b), ...] inward by `inset` (for small insets)"""
    P = [Vector(p) for p in pts]
    ccw = area2(pts) > 0
    n = len(P)
    out = []
    for i in range(n):
        d0 = (P[i] - P[i - 1]).normalized()
        d1 = (P[(i + 1) % n] - P[i]).normalized()
        n0 = Vector((-d0.y, d0.x)) if ccw else Vector((d0.y, -d0.x))
        n1 = Vector((-d1.y, d1.x)) if ccw else Vector((d1.y, -d1.x))
        m = (n0 + n1).normalized()
        out.append(P[i] + m * inset / max(m.dot(n0), 0.3))
    return out


def slab(bm, outline, half_w, edge_r, steps, x0=0.0):
    """A side outline (in Y, Z) given thickness across X, its edges all round rounded by edge_r.
    outline(inset) gives the outline shrunk by inset."""
    rings = []
    angs = [90 * k / steps for k in range(steps + 1)] if edge_r > 0 else [0]
    for s in (-1, 1):
        for a in (reversed(angs) if s < 0 else angs):
            th = math.radians(a)
            x = x0 + s * (half_w - edge_r + edge_r * math.sin(th))
            ins = edge_r * (1 - math.cos(th))
            rings.append([bm.verts.new(v(x, p.x, p.y)) for p in outline(ins)])
    bridge(bm, rings)
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return rings


def prism(bm, pts, to3d, h0, h1):
    """A flat outline pts [(a, b)] pushed straight out from h0 to h1; to3d(a, b, h) -> cm"""
    rings = [[bm.verts.new(to3d(p[0], p[1], h) * CM) for p in pts] for h in (h0, h1)]
    bridge(bm, rings)
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return rings


def rrect(c_a, c_b, half_a, half_b, r, segs):
    """Corners of a rectangle centred on (c_a, c_b), all four rounded r, counter-clockwise"""
    return [(c_a + half_a, c_b - half_b, r, segs), (c_a + half_a, c_b + half_b, r, segs),
            (c_a - half_a, c_b + half_b, r, segs), (c_a - half_a, c_b - half_b, r, segs)]


def cut(ob, boxes):
    """Cut boxes [(x0, x1, y0, y1, z0, z1) cm] out of a part (grooves and vents)"""
    bm = bmesh.new()
    for x0, x1, y0, y1, z0, z1 in boxes:
        m = bmesh.ops.create_cube(bm, size=1.0)
        for p in m["verts"]:
            p.co = v(x0 + (p.co.x + 0.5) * (x1 - x0), y0 + (p.co.y + 0.5) * (y1 - y0), z0 + (p.co.z + 0.5) * (z1 - z0))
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
    new.materials.clear()                 # the cut's walls came in with the cutter's empty slot
    new.materials.append(mat)
    for p in new.polygons:
        p.material_index = 0
    # the cut leaves n-gons: triangulate again so the count is what the game gets
    bm = bmesh.new()
    bm.from_mesh(new)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(new)
    bm.free()
    new.shade_smooth()
    new.set_sharp_from_angle(angle=math.radians(50))
    bpy.data.objects.remove(cutter)
    bpy.data.meshes.remove(me)


# ---------- the parts ----------

S_NOSE, S_MAG, S_RAIL, S_HOUS = SPEC["nose"], SPEC["magazine"], SPEC["magazine_rail"], SPEC["housing"]
S_FRAME, S_GRIP, S_PLATE, S_RIV = SPEC["frame"], SPEC["grip"], SPEC["grip_plates"], SPEC["grip_rivets"]
S_TRIG, S_BATT, S_BSTR, S_HSTR = SPEC["trigger"], SPEC["battery"], SPEC["battery_stripe"], SPEC["housing_stripes"]

MAG_Y0, MAG_Y1, MAG_TOP, MAG_BOT = 3.0, 8.0, 2.4, -19.5
HEEL_TOP, HEEL_BACK = -15.0, S_MAG["heel_reaches_back_to_Y"] + SINK   # pushed a hair into the battery's front
HEEL_SLOPE_END = -18.6       # the heel's back slopes from (Y 8.0, Z -15.0) to here, then stands upright
HOUS_Y0, HOUS_Y1, HOUS_Z0, HOUS_Z1 = 6.5, 25.0, -3.2, 3.2
COL_Y0, COL_Y1, COL_TOP = 7.5, 13.0, -2.2
BASE_Y1, BASE_Z0, BASE_Z1 = 23.5, -15.0, -12.5
GRIP_Z0, GRIP_Z1 = -2.9, -12.8                          # the grip's top and bottom
GRIP_BACK, GRIP_FRONT0, GRIP_FRONT1 = 23.5, 17.1, 19.5  # back edge upright; front edge at the top, at the bottom
BATT_Y0, BATT_Y1, BATT_Z0, BATT_Z1 = 10.5, 24.0, -19.5, -15.3   # the pack; a 0.3 neck joins it to the base
SEAM_HX, SEAM_Y0, SEAM_Y1 = 1.9, 11.0, 22.7             # the neck (the dark seam under the base)


def grip_front(z):
    """the grip's front edge: its Y at height z"""
    return GRIP_FRONT0 + (GRIP_FRONT1 - GRIP_FRONT0) * (z - GRIP_Z0) / (GRIP_Z1 - GRIP_Z0)


def grip_mid(z):
    return (grip_front(z) + GRIP_BACK) / 2


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    black = material("black", *BLACK)
    gold = material("gold", *GOLD)
    steel = material("steel", *STEEL)
    parts = []

    # nose: a tapered steel block along Y, rounded-square in section, its front edge rounded too
    n = S_NOSE

    def nose_ring(y, inset):
        f = y / n["length"]
        hw = (n["tip_wide"] + (n["back_wide"] - n["tip_wide"]) * f) / 2
        ht = (n["tip_tall"] + (n["back_tall"] - n["tip_tall"]) * f) / 2
        return [bm.verts.new(v(p.x, y, p.y)) for p in
                rounded_outline(rrect(0, 0, hw, ht, n["edge_round"], 3), inset)]
    bm = bmesh.new()
    er = n["edge_round"]
    rings = [nose_ring(0.0, er), nose_ring(er, 0), nose_ring(n["length"], 0)]
    bridge(bm, rings)
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    parts.append(finish(bm, "nose", steel))

    # magazine: an upright slab (side outline: the tall box and its heel reaching back under the
    # frame, the heel's back sloping so a wedge of shadow parts it from the battery), edges rounded
    m = S_MAG
    bm = bmesh.new()
    corners = [(MAG_Y0, MAG_BOT, m["edge_round"], 3), (HEEL_BACK, MAG_BOT, 0.2, 2),
               (HEEL_BACK, HEEL_SLOPE_END, 0, 0), (MAG_Y1, HEEL_TOP, 0, 0),
               (MAG_Y1, MAG_TOP, 0, 0), (MAG_Y0, MAG_TOP, m["edge_round"], 3)]
    slab(bm, lambda i: rounded_outline(corners, i), m["wide"] / 2, m["edge_round"], 2)
    parts.append(finish(bm, "magazine", black))

    # magazine rail: a thin steel U-channel down the magazine's front, seen from above
    r = S_RAIL
    bm = bmesh.new()
    fy, back = MAG_Y0 - r["thick"], MAG_Y0 + r["wraps_back_each_side"]
    xo, xi = r["front_wide"] / 2, m["wide"] / 2 - SINK
    sect = [(fy, -xo), (fy, xo), (back, xo), (back, xi), (MAG_Y0 + SINK, xi),
            (MAG_Y0 + SINK, -xi), (back, -xi), (back, -xo)]
    z1 = -1.4
    prism(bm, sect, lambda a, b, h: Vector((b, a, h)), z1 - r["long"], z1)
    parts.append(finish(bm, "magazine_rail", steel))

    # housing: the long body, a slab with big rounded back corners and soft long edges
    h = S_HOUS
    bm = bmesh.new()
    corners = [(HOUS_Y0, HOUS_Z0, 0, 0), (HOUS_Y1, HOUS_Z0, h["back_bottom_round"], 3),
               (HOUS_Y1, HOUS_Z1, h["back_top_round"], 5), (HOUS_Y0, HOUS_Z1, h["front_top_round"], 3)]
    slab(bm, lambda i: rounded_outline(corners, i), h["wide"] / 2, h["edge_round"], 3)
    parts.append(finish(bm, "housing", black))

    # frame: the upside-down L (column and base) under the housing, with three vents each side
    f = S_FRAME
    bm = bmesh.new()
    # the D-gap's corners are rounded: 1.0 at the bottom front, 1.5 at the top front, where a thin
    # tail of the frame runs back along the housing's underside (hidden inside it) to carry the curve
    tail_z, tail_y = HOUS_Z0 + 0.1, 15.2
    corners = [(COL_Y0, BASE_Z0, 0.4, 2), (BASE_Y1, BASE_Z0, f["base_back_bottom_round"], 2),
               (BASE_Y1, BASE_Z1, f["base_back_top_round"], 1), (COL_Y1, BASE_Z1, f["gap_bottom_front_round"], 3),
               (COL_Y1, tail_z, f["gap_top_front_round"], 3), (tail_y, tail_z, 0, 0),
               (tail_y, COL_TOP, 0, 0), (COL_Y0, COL_TOP, 0, 0)]
    slab(bm, lambda i: rounded_outline(corners, i), f["wide"] / 2, f["edge_round"], 2)
    frame = finish(bm, "frame", black)
    hw, vz = f["wide"] / 2, -7.5
    slot_y1 = MAG_Y1 + f["slot_wide"]           # the slot runs from the magazine's back to here
    slot_x = S_MAG["wide"] / 2 - f["slot_deep"]       # the slot's floor: 0.5 in behind the magazine's side
    boxes = [(slot_x, hw + 1, COL_Y0 - 0.5, slot_y1, BASE_Z0 - 0.5, -2.9),
             (-hw - 1, -slot_x, COL_Y0 - 0.5, slot_y1, BASE_Z0 - 0.5, -2.9)]
    vy = (slot_y1 + COL_Y1 - f["edge_round"]) / 2     # the vents sit in the middle of the column's flat side
    for s in (1, -1):
        for k in (-1, 0, 1):
            yc = vy + k * (f["vent_long"] + 0.25)
            x0, x1 = (hw - f["vent_deep"], hw + 1) if s > 0 else (-hw - 1, -hw + f["vent_deep"])
            boxes.append((x0, x1, yc - f["vent_long"] / 2, yc + f["vent_long"] / 2, vz - f["vent_tall"] / 2, vz + f["vent_tall"] / 2))
    cut(frame, boxes)
    parts.append(frame)

    # grip: a flat-sided rounded bar, its back upright and its front leaning back, so it tapers
    # toward the bottom; its rings are level, so its ends sit flat in the housing and the base. Where
    # its front meets the base it curves forward into it (the D-gap's rounded bottom back corner).
    g = S_GRIP
    rf = g["bottom_front_round"]
    up = Vector((grip_front(BASE_Z1 + 1) - grip_front(BASE_Z1), 1)).normalized()   # up the front edge, (Y, Z)
    k_pt = Vector((grip_front(BASE_Z1), BASE_Z1))                                  # the sharp corner
    alpha = math.acos(Vector((-1, 0)).dot(up))
    tl = rf / math.tan(alpha / 2)
    foot, tang = k_pt + Vector((-tl, 0)), k_pt + up * tl
    centre = foot + Vector((0, rf))
    midp = centre + (k_pt - centre).normalized() * rf
    levels = [(GRIP_Z0, grip_front(GRIP_Z0)), (tang.y, tang.x), (midp.y, midp.x), (BASE_Z1, foot.x), (GRIP_Z1, foot.x)]
    bm = bmesh.new()
    rings = []
    for z, fy in levels:
        sect = rounded_outline(rrect((fy + GRIP_BACK) / 2, 0, (GRIP_BACK - fy) / 2, g["wide"] / 2, g["corner_round"], 3))
        rings.append([bm.verts.new(v(p.y, p.x, z)) for p in sect])
    bridge(bm, rings)
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    parts.append(finish(bm, "grip", black))

    # grip plates: a flat rounded gold plate on each side, following the grip's lean
    pl = S_PLATE
    pz0 = (GRIP_Z0 + GRIP_Z1) / 2 + pl["long"] / 2          # the plate's top, centred on the grip's height
    pz1 = pz0 - pl["long"]
    wt, wb = pl["wide_top"] / 2, pl["wide_bottom"] / 2
    corners = [(grip_mid(pz1) - wb, pz1, pl["corner_round"], 3), (grip_mid(pz1) + wb, pz1, pl["corner_round"], 3),
               (grip_mid(pz0) + wt, pz0, pl["corner_round"], 3), (grip_mid(pz0) - wt, pz0, pl["corner_round"], 3)]
    bev = 0.06                    # the outer face's edge is bevelled, so it catches a bright line of light
    x_in, x_out = g["wide"] / 2 - SINK, g["wide"] / 2 + pl["thick"]
    bm = bmesh.new()
    for s in (1, -1):
        rings = []
        for x, ins in ((x_in, 0.0), (x_out - bev, 0.0), (x_out, bev)):
            rings.append([bm.verts.new(v(s * x, p.x, p.y)) for p in rounded_outline(corners, ins)])
        bridge(bm, rings)
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    parts.append(finish(bm, "grip_plates", gold))

    # grip rivets: low domes on each plate, on its centre line
    rv = S_RIV
    bm = bmesh.new()
    face = g["wide"] / 2 + pl["thick"]
    for s in (1, -1):
        for d in rv["from_plate_top"]:
            c = Vector((grip_mid(pz0 - d), pz0 - d))
            rr = rv["across"] / 2
            prof = [(face - SINK, rr), (face + rv["dome"] * 0.6, rr * 0.75)]
            rings = []
            for x, rad in prof:
                rings.append([bm.verts.new(v(s * x, c.x + rad * math.cos(a), c.y + rad * math.sin(a)))
                              for a in (2 * math.pi * k / rv["sides"] for k in range(rv["sides"]))])
            bridge(bm, rings)
            bm.faces.new(list(reversed(rings[0])))
            top = bm.verts.new(v(s * (face + rv["dome"]), c.x, c.y))
            ring = rings[-1]
            for k in range(len(ring)):
                bm.faces.new([ring[k], ring[(k + 1) % len(ring)], top])
    parts.append(finish(bm, "grip_rivets", black, smooth_deg=70))

    # trigger: a finger paddle hanging under the housing, its front face hollow, its tip rounded
    t = S_TRIG
    root_z = HOUS_Z0 + t["sunk_into_housing"]
    tip_z = HOUS_Z0 - t["tall"]                     # Z -6.6: it hangs 3.4 below the housing's underside
    front_root, back_root = 14.8, 14.8 + t["deep_at_root"]
    tip_front = 15.1
    tip_back = tip_front + t["deep_at_tip"]
    rt = t["deep_at_tip"] / 2
    zc = tip_z + rt
    pts = []
    for k in range(4):                     # down the front edge, bowed back (hollow) for the finger
        u = k / 3
        pts.append((front_root + (tip_front - front_root) * u + t["curve_back"] * math.sin(math.pi * u),
                    root_z + (zc - root_z) * u))
    for a in (210, 270, 330):              # round the tip
        pts.append((tip_front + rt + rt * math.cos(math.radians(a)), zc + rt * math.sin(math.radians(a))))
    for k in range(3, -1, -1):             # up the back edge
        u = k / 3
        pts.append((back_root + (tip_back - back_root) * u + 0.08 * math.sin(math.pi * u),
                    root_z + (zc - root_z) * u))
    clear = min(grip_front(min(z, HOUS_Z0)) - y for y, z in pts)   # the root is measured where it leaves the housing
    print(f"TRIGGER clear of the grip's front by at least {clear:.2f} cm")
    bm = bmesh.new()
    slab(bm, lambda i: miter_outline(pts, i), t["wide"] / 2, 0.12, 1)
    parts.append(finish(bm, "trigger", black))

    # battery: a rounded box under the base, wider than the tool
    b = S_BATT
    bm = bmesh.new()
    br = b["edge_round"]
    corners = rrect((BATT_Y0 + BATT_Y1) / 2, (BATT_Z0 + BATT_Z1) / 2, b["long"] / 2, (BATT_Z1 - BATT_Z0) / 2, br, 2)
    slab(bm, lambda i: rounded_outline(corners, i), b["wide"] / 2, br, 2)
    # the neck: narrower than both the base and the pack, so a dark seam runs round between them
    neck = [(SEAM_Y0, BATT_Z1 - SINK), (SEAM_Y1, BATT_Z1 - SINK), (SEAM_Y1, BASE_Z0 + SINK), (SEAM_Y0, BASE_Z0 + SINK)]
    prism(bm, neck, lambda a, bb, x: Vector((x, a, bb)), -SEAM_HX, SEAM_HX)
    parts.append(finish(bm, "battery", black))

    # battery stripe: a thin gold band round the battery's sides and back
    bs = S_BSTR
    zc = BASE_Z0 - 1.2                 # 1.2 below the battery's top (where it meets the base)
    hx = b["wide"] / 2
    path = [(Vector((-hx, BATT_Y0 + br)), Vector((-1, 0)))]        # (point on the battery, outward)
    for sx in (-1, 1):
        cy, cx = BATT_Y1 - br, sx * (hx - br)
        angs = (180, 90) if sx < 0 else (90, 0)
        for a in angs:
            d = Vector((math.cos(math.radians(a)), math.sin(math.radians(a))))
            path.append((Vector((cx + br * d.x, cy + br * d.y)), d))
    path.append((Vector((hx, BATT_Y0 + br)), Vector((1, 0))))
    bm = bmesh.new()
    rings = []
    for p, d in path:
        # chords of the battery's faceted corner sit inside its circle: push the corner rows out a bit
        rings.append([bm.verts.new(v(p.x + d.x * o, p.y + d.y * o, zc + dz))
                      for o, dz in ((-SINK, -bs["tall"] / 2), (bs["proud"], -bs["tall"] / 2),
                                    (bs["proud"], bs["tall"] / 2), (-SINK, bs["tall"] / 2))])
    bridge(bm, rings)
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    parts.append(finish(bm, "battery_stripe", gold))

    # housing stripes: one thin straight gold strip along each flat side of the body
    hs = S_HSTR
    bm = bmesh.new()
    hx = h["wide"] / 2
    for s in (1, -1):
        rect = [(9.0, 1.6 - hs["tall"] / 2), (9.0 + hs["long"], 1.6 - hs["tall"] / 2),
                (9.0 + hs["long"], 1.6 + hs["tall"] / 2), (9.0, 1.6 + hs["tall"] / 2)]
        prism(bm, rect, lambda a, bb, x, s=s: Vector((s * x, a, bb)), hx - SINK, hx + hs["proud"])
    parts.append(finish(bm, "housing_stripes", gold))

    for ob in parts:
        weighted_normals(ob)
    return parts


def weighted_normals(ob):
    """Shade each part with its big flat faces flat and its rounded edges smooth (the bigger a
    face, the more it decides the shading at its corners), so the flat sides don't show streaks"""
    mod = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    mod.mode = "FACE_AREA"
    mod.keep_sharp = True
    mod.weight = 100
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    ob.modifiers.clear()
    old = ob.data
    ob.data = new
    new.name = old.name
    bpy.data.meshes.remove(old)


# ---------- checks ----------


def world_verts(ob, idx=None):
    mw = ob.matrix_world
    vs = ob.data.vertices
    return [mw @ vs[i].co for i in (range(len(vs)) if idx is None else idx)]


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    budget = PARTS["budget"]["rough_split"]
    print("PART             X size  Y size  Z size (cm)  tris (rough)   X from..to      Y from..to      Z from..to")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector([min(p[i] for p in vs) for i in range(3)])
        b = Vector([max(p[i] for p in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = tri_count(ob)
        tris += n
        s, a, b = (b - a) / CM, a / CM, b / CM
        print(f"{ob.name:15s}  {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {n:5d} ({budget.get(ob.name, 0):4d})"
              f"  {a.x:6.2f}..{b.x:6.2f}  {a.y:6.2f}..{b.y:6.2f}  {a.z:6.2f}..{b.z:6.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE            {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {tris:5d}   (budget {PARTS['budget']['triangles']})")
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
    """Is point x inside the closed mesh t? Count how many times a ray from it crosses the surface.
    Three rays in odd directions vote, so one that grazes an edge exactly can't fool it."""
    votes = 0
    for d in ((0.31, 0.17, 0.93), (-0.57, 0.41, -0.29), (0.13, -0.83, 0.47)):
        d = Vector(d).normalized()
        hits, p = 0, x.copy()
        for _ in range(64):
            loc, _, _, _ = t.ray_cast(p, d)
            if loc is None:
                break
            hits += 1
            p = loc + d * 1e-7
        votes += hits % 2
    return votes >= 2


def gap(ta, va, tb, vb):
    """(gap, deepest overlap) between two meshes, in cm. Gap 0 means they touch or cross."""
    g = 0.0 if ta.overlap(tb) else min(min(tb.find_nearest(x)[3] for x in va),
                                       min(ta.find_nearest(x)[3] for x in vb))
    deep, where = 0.0, None
    for t, pts in ((tb, va), (ta, vb)):
        for x in pts:
            if inside(t, x):
                dd = t.find_nearest(x)[3]
                if dd > deep:
                    deep, where = dd, x / CM
    gap.where = where
    return g / CM, deep / CM


def joints(parts):
    """Every part against every part its attaches_to names. A part in several pieces (the plates,
    rivets and stripes) must have every piece touching a part it attaches to."""
    by = {ob.name: ob for ob in parts}
    trees = {n: tree(ob) for n, ob in by.items()}
    ok = True
    print("JOINTS      part -> attaches to: gap cm, deepest overlap cm (gap must be 0, overlap under 0.1 unless set in on purpose)")
    for spec in PARTS["parts"]:
        ob = by[spec["name"]]
        targets = [n for n in by if n != ob.name and re.search(rf"(?<![\w_]){n}(?![\w_])", spec["attaches_to"])]
        for n in targets:
            g, d = gap(*trees[ob.name], *trees[n])
            allowed, why = HIDDEN.get(frozenset((ob.name, n)), (0.1, ""))
            good = g < 0.005 and d < allowed + 0.005
            ok &= good
            note = f"  (set in on purpose: {why})" if why else ""
            if not good and gap.where is not None:
                note += f"  (deepest at {tuple(round(c, 2) for c in gap.where)})"
            print(f"  {ob.name:15s} -> {n:15s}  gap {g:6.3f}  overlap {d:5.3f}  {'OK' if good else 'FIX'}{note}")
        pieces = islands(ob)
        if len(pieces) > 1:
            worst, floating = 0.0, 0
            for polys in pieces:
                best = min(gap(*tree(ob, polys), *trees[n])[0] for n in targets)
                worst = max(worst, best)
                floating += best >= 0.005
            ok &= floating == 0
            print(f"  {ob.name:15s} {len(pieces)} pieces: largest gap {worst:6.3f}, "
                  f"{floating} floating  {'OK' if floating == 0 else 'FIX'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def check_glb():
    with open(OUT_GLB, "rb") as f:
        data = f.read()
    n = struct.unpack_from("<I", data, 12)[0]
    gl = json.loads(data[20:20 + n])
    print("GLB NODES", [nd.get("name") for nd in gl["nodes"]], " MATERIALS",
          [m["name"] for m in gl.get("materials", [])], " SIZE", len(data), "bytes")


# ---------- the preview ----------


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
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.3, 0.34, 0.4, 1)    # dark blue-grey: black, steel and gold all stand out
    bg.inputs[1].default_value = 0.9
    scene.world = world
    suns = []
    for rot, energy in (((50, 10, 35), 3.0), ((-120, 0, -30), 1.2)):   # a key light and a fill from below
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = energy
        sun.data.use_shadow = False
        sun.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(sun)
        suns.append((sun, energy))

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
    grip_box = boxed((-3, 12.0, -14.0), (3, 25.5, -1.5))
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    Q = Vector((1, -0.8, 0.7)).normalized()
    R = 480
    views = [   # name, camera direction from what it looks at, up on screen, what it fits, label, dim
        ("side", X, Z, whole, "SIDE, from +X. Up +Z, right +Y", False),
        ("front", -Y, Z, whole, "FRONT, from -Y (nose)", False),
        ("top", Z, -X, whole, "TOP, from +Z. Up -X, right +Y", False),
        ("bottom", -Z, X, whole, "BOTTOM, from -Z. Up +X, right +Y", False),
        ("threeq", Q, Z, whole, "three-quarter, from +X -Y +Z", False),
        ("threeq_back", Vector((-1, 0.9, 0.6)).normalized(), Z, whole, "three-quarter, from -X +Y +Z", False),
        ("dim", Q, Z, whole, "the same, in a dim barn light", True),
        ("grip", Vector((1, 0.25, 0.15)).normalized(), Z, grip_box, "grip close-up, from +X", False),
    ]
    tiles = {}
    for name, d, up, box, text, dim in views:
        scene.render.resolution_x, scene.render.resolution_y = R, R
        bg.inputs[1].default_value = 0.25 if dim else 0.9
        for sun, energy in suns:
            sun.data.energy = energy * (0.35 if dim else 1.0)
        zc = d
        xc = up.cross(zc).normalized()
        yc = zc.cross(xc)
        centre = sum(box, Vector()) / len(box)
        cam.matrix_world = Matrix.Translation(centre + d * 1.0) @ Matrix((xc, yc, zc)).transposed().to_4x4()
        half_w = max(abs((p - centre).dot(xc)) for p in box)
        half_h = max(abs((p - centre).dot(yc)) for p in box)
        span = max(half_w, half_h) * 2 * 1.12
        cam.data.ortho_scale = span
        cam.data.clip_end = 5
        label.data.body = text
        label.data.size = span * 0.035 * (512 / R) * 1.1
        label.location = (-span * 0.48, span * 0.5 - label.data.size * 1.3, -0.3)
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles[name] = np.array(img.pixels[:]).reshape(R, R, 4)
    rows = [[tiles[k] for k in ("side", "front", "top", "bottom")],
            [tiles[k] for k in ("threeq", "threeq_back", "dim", "grip")]]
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
