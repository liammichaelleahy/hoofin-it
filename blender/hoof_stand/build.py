"""The farrier's hoof stand that holds the hoof up in the barn (holder.gd version F, Dec 23, 2026).

    Blender -b --factory-startup --python blender/hoof_stand/build.py

After Liam's photo blender/horse_leg/ref/clyde_held_up_shod.png: a worn, green-painted cast-iron column, a
steel post held at its height by a wing screw, and a flat steel cradle round the toe, here with leather pads
riveted in where it grips. Three parts, so the game can fit any hoof (holder.gd _build_stand_painted):
  cradle   in the hoof's own space (cm: +Y toward the toe, +Z out of the sole); the game scales it to the hoof
  column   origin at its top, running along +Y; the game stands it straight down under the cradle
  foot     the base, origin on the floor, up is -Y
"""
import math
import os
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "legs"))
sys.argv = sys.argv[:1] + ["--"]        # so importing the legs' script builds nothing
import paint as P  # noqa: E402
import build as legs  # noqa: E402  (only for the hoof's outline)

P.reset()
LIGHT = (0.45, -0.5, 0.75)
Z = 1.8                                # the middle of the strap, back from the sole's face (4.4)
hull = legs.hull(legs.outlines("horse")[0])
TOE = max(p.y for p in hull)

steel = P.paint("steel_dark", kind="steel", size=2.0, base=0.50, edge=0.22, grain=0.3, light=0.3)
bright = P.paint("steel", size=2.0, base=0.36, edge=0.2)
hide = P.paint("leather", size=2.0, base=0.38, edge=0.18, grain=0.34)
green = P.paint("green", kind="stone", size=4.0, base=0.36, edge=0.35, grain=0.42, crease=0.6, light=0.3,
                ramp_colors=["#101c24", "#1b3530", "#2a5242", "#3f7456", "#6b9a74", "#c9cdb2"])
brass = P.paint("brass", size=0.8, base=0.4, edge=0.15)


def around(deg, off):
    """A point off cm outside the hoof's outline; 90 degrees is the toe, 0 is +X"""
    p = legs.polar(hull, 360)[int(deg) % 360]
    q = legs.polar(hull, 360)[int(deg + 3) % 360]; r = legs.polar(hull, 360)[int(deg - 3) % 360]
    n = Vector((q.y - r.y, -(q.x - r.x))).normalized()
    if n.dot(p) < 0:
        n = -n
    p = p + n * (off + 0.12)
    return Vector((p.x, p.y, 0)), Vector((n.x, n.y, 0))


def band(name, a0, a1, off, thick, wide, mat, n, bevel=0.16, ends=1.0):
    """A strip bent round the hoof from angle a0 to a1, its inside off cm from the wall"""
    rings = []
    for i in range(n + 1):
        c, d = around(a0 + (a1 - a0) * i / n, off + thick / 2)
        k = ends if i in (0, n) else 1.0
        h, w, b = thick / 2 * k, wide / 2 * k, bevel
        rings.append([tuple(c + d * u + Vector((0, 0, Z + v))) for u, v in
                      ((-h, -w + b), (-h, w - b), (-h + b, w), (h - b, w), (h, w - b), (h, -w + b), (h - b, -w), (-h + b, -w))])
    return P.loft(name, rings, mat, caps=("flat", "flat"), sharp=28)


parts = []
parts.append(band("strap", -14, 194, 0.55, 0.62, 2.7, steel, 26))
for a0, a1, side in ((-12, 28, 1), (152, 192, -1)):                   # the grips: thick leather, a stitched-down edge
    parts.append(band("pad%d" % side, a0, a1, -0.05, 0.75, 3.5, hide, 8, bevel=0.3, ends=0.8))
    for a in (-6, 8, 22):
        aa = a if side > 0 else 180 - a
        c, d = around(aa, 1.17)
        for z in (-0.75, 0.75):
            parts.append(P.lathe("rivet", [(-0.1, 0.34), (0.1, 0.34), (0.24, 0.2)], brass, sides=7, axis="Z", centre=(0, 0, 0)))
            o = parts[-1]
            o.rotation_mode = "QUATERNION"
            o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
            o.location = (c + Vector((0, 0, Z + z))) * P.CM
parts.append(band("rest", 58, 122, -0.05, 0.7, 3.3, hide, 8, bevel=0.3, ends=0.8))
for a in (-14, 194):                                                    # the strap's ends, rolled outward
    c, d = around(a, 0.55 + 0.62 / 2 + 0.42)
    parts.append(P.sweep("roll", [c + Vector((0, 0, Z - 1.45)), c + Vector((0, 0, Z + 1.45))], (0.62, 0.62), steel, sides=8))
# the yoke under the toe: a forged block and the socket the post fits in
y0 = TOE + 0.12 + 0.55 + 0.5
parts.append(P.box("yoke", (4.6, 1.1, 2.9), steel, at=(0, y0 + 0.4, Z), bevel=0.3))
parts.append(P.lathe("socket", [(0, 1.55), (0.3, 1.75), (1.5, 1.75), (1.8, 1.5)], steel, sides=10, centre=(0, y0 + 0.8, Z)))
import bpy  # noqa: E402
bpy.context.view_layer.update()
for o in parts:
    if o.rotation_mode == "QUATERNION":
        o.data.transform(o.matrix_world); o.matrix_world.identity()
cradle = P.join("cradle", parts)
print("YOKE BOTTOM y %.2f z %.2f" % (y0 + 2.6, Z))

# the column hangs from its top: steel post, then the green casting with its collar, rings and wing screw
col = [P.lathe("post", [(-1.0, 1.15), (16.0, 1.15)], bright, sides=10),
       P.lathe("cast", [(1.15, 1.7), (1.4, 2.35), (1.75, 2.6), (3.6, 2.6), (3.95, 2.3), (4.3, 2.05), (8.0, 2.35), (12.5, 3.0), (16.0, 3.4)], green, sides=12, sharp=24)]
boss_c = Vector((2.3, 2.7, 0.9))
turn = Vector((0.93, 0, 0.36)).normalized()
col.append(P.sweep("boss", [boss_c - turn * 1.2, boss_c + turn * 0.75], (0.95, 0.95), green, sides=8))
col.append(P.sweep("screw", [boss_c, boss_c + turn * 2.3], (0.42, 0.42), bright, sides=7))
tip = boss_c + turn * 2.3
for s in (1, -1):                                                       # the wing screw's two ears
    ear = Vector((-0.12, 0.85 * s, 0.3 * s))
    col.append(P.sweep("ear", [tip - ear * 0.2, tip + ear * 0.9 + turn * 0.25, tip + ear * 1.75 + turn * 0.6], [(0.36, 0.42), (0.46, 0.7), (0.3, 0.5)], bright, sides=7, up=turn))
column = P.join("column", col)

# the foot: a cast dome and three stubby legs
ft = [P.lathe("dome", [(0.0, 5.0), (-0.9, 4.7), (-1.6, 3.7), (-3.4, 2.9)], green, sides=12)]
for k in range(3):
    a = 2 * math.pi * k / 3 + math.pi / 2
    d = Vector((math.cos(a), 0, math.sin(a)))
    ft.append(P.sweep("leg%d" % k, [d * 3.0 + Vector((0, -1.5, 0)), d * 7.5 + Vector((0, -0.9, 0)), d * 10.5 + Vector((0, -0.35, 0))],
                      [(1.5, 1.1), (1.1, 0.8), (1.3, 0.35)], green, sides=8, up=(0, -1, 0)))
foot = P.join("foot", ft)

P.report([cradle, column, foot])
for o in (cradle, column, foot):        # each is painted on its own: they don't shade each other
    for q in (cradle, column, foot):
        q.hide_render = q is not o
    o["pic"] = 1
m = {}
for o, px in ((cradle, 512), (column, 256), (foot, 256)):
    for q in (cradle, column, foot):
        q.hide_render = q is not o
    m[o.name] = P.paint_group([o], "hoof_stand", px, LIGHT, samples=16, tag=o.name)
for o in (cradle, column, foot):
    o.hide_render = False
    P.use_paint([o], m[o.name])
P.export([cradle, column, foot], "hoof_stand")
