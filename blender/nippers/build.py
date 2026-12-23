"""The tools that bite the hoof wall: act 1's nippers, act 2's field nippers, act 3's bronze and silver shears.

  Blender -b --factory-startup --python-exit-code 1 --python blender/nippers/build.py [-- <model name>]

Writes godot/models/nippers.glb, field_nippers.glb, bronze_shears.glb and silver_shears.glb. Seen from above
(+Z toward you). The origin is where the closed jaws meet. The two halves, half_a and half_b, turn about the
bolt (their own origins): in the game half_a opens with a + turn and half_b with a - (shoes/tools.gd). The
silver shears are a filing tool, so they are built already a little open and never move.
"""
import math, os, sys
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

PY = 6.2                  # the bolt, back from the bite


def half(name, parts, s):
    """Join one half and hang it on the bolt. s: +1 for half_a, -1 for its mirror, half_b (one layer lower)"""
    ob = P.join(name, parts)
    if s < 0:
        ob.data.transform(Matrix.Diagonal((-1, 1, -1, 1)))      # a half turn's worth of mirroring: inside out, so flip
    ob.data.transform(Matrix.Translation((0, -PY * P.CM, 0)))
    ob.location = (0, PY * P.CM, 0)
    return ob


def arm(metal, end):
    """From the bolt's boss, stepping down to the middle, out along the handle"""
    pts = [(0.5, PY - 0.2, 0.62), (-0.75, PY + 1.5, 0.6), (-1.55, PY + 3.2, 0.2), (-1.95, PY + 5.0, 0), end]
    return P.sweep("arm", pts, [(1.1, 0.6), (0.98, 0.6), (0.82, 0.62), (0.74, 0.62), (0.74, 0.62)], P.paint(metal, size=0.9, base=0.34, edge=0.7), power=5)


def boss(metal):
    return P.lathe("boss", [(0.0, 1.95), (0.95, 1.95), (1.2, 1.7)], P.paint(metal, size=1.1, base=0.34), sides=10, axis="Z", centre=(0, PY, 0))


def bolt(ramp):
    return P.lathe("pivot_bolt", [(-1.45, 0.7), (-1.25, 1.05), (1.25, 1.05), (1.6, 0.95), (1.75, 0.55)], P.paint(ramp, size=0.7, base=0.52), sides=8, axis="Z", centre=(0, PY, 0))


def grip_path(n, y0=13.0, y1=30.5):
    out = []
    for k in range(n):
        t = k / (n - 1)
        out.append((-2.05 - 2.1 * t + 0.45 * math.sin(math.pi * t), y0 + (y1 - y0) * t, 0))
    return out


def rubber(ramp):
    """A fat dipped grip: a rolled rim, finger swells, a rounded end"""
    pts = grip_path(10)
    w = [1.5, 1.42, 1.2, 1.4, 1.22, 1.42, 1.25, 1.48, 1.42, 0.8]
    return P.sweep("grip", pts, [(q, q * 0.86) for q in w], P.paint(ramp, size=1.4, base=0.45, light=0.36), sides=8, power=2.4)


def jaw(metal, bright):
    """One side of the bite: a deep hooked jaw curving out round and back in, ground bright where it cuts"""
    out = [(1.45, 0.12), (2.75, 0.75), (3.65, 1.95), (3.75, 3.4), (3.0, 4.9), (1.75, 6.1), (0.55, 5.4), (0.75, 4.5), (1.75, 3.85), (2.1, 2.95), (1.85, 2.1), (1.2, 1.6)]
    j = P.prism("jaw", out, 3.0, P.paint(metal, size=1.3, base=0.34, edge=0.7), plane="XY", bevel=0.34)
    t = P.prism("tip", [(0.0, 0.0), (0.7, -0.05), (1.6, 0.12), (1.65, 1.65), (1.05, 1.62), (0.0, 0.85)], 3.2, P.paint(bright, size=0.7, base=0.74, light=0.3), plane="XY", bevel=0.18)
    return [j, t]


def nippers():
    halves = []
    for s, n in ((1, "half_a"), (-1, "half_b")):
        halves.append(half(n, jaw("steel_dark", "steel") + [boss("steel_dark"), arm("steel_dark", (-2.1, 13.6, 0)), rubber("red")], s))
    obs = halves + [bolt("brass")]
    H.done(obs, "nippers", H.LIGHT_Y, [("half_a", "pivot_bolt"), ("half_b", "pivot_bolt")], note="act 1", folder=HERE)


def field_nippers():
    """Black iron, with red cord wound round leather for grips"""
    halves = []
    for s, n in ((1, "half_a"), (-1, "half_b")):
        parts = jaw("iron", "steel") + [boss("iron"), arm("iron", (-2.1, 13.6, 0))]
        pts = grip_path(7, 13.0, 29.0)
        parts.append(P.sweep("grip", pts, [(1.15, 1.0)] * 6 + [(0.95, 0.85)], P.paint("leather", size=1.2, base=0.5), sides=8))
        for k in range(7):
            t = 0.08 + 0.72 * k / 6
            c = Vector((-2.05 - 2.1 * t + 0.45 * math.sin(math.pi * t), 13.0 + 16.0 * t, 0))
            if k == 3:
                continue                                                    # a gap where the leather shows
            parts.append(P.loft("cord", [P.ring(c + Vector((0, d, 0)), (-0.1, 1, 0), r, r * 0.88, 6) for d, r in ((-0.72, 1.18), (-0.4, 1.46), (0.4, 1.46), (0.72, 1.18))], P.paint("red", size=0.9, base=0.5)))
        parts.append(P.lathe("knob", [(28.3, 0.9), (28.6, 1.4), (29.6, 1.4), (30.0, 0.9)], P.paint("iron", size=1.0, base=0.6), sides=8, centre=(-4.1, 0, 0)))
        halves.append(half(n, parts, s))
    H.done(halves + [bolt("steel")], "field_nippers", H.LIGHT_Y, [("half_a", "pivot_bolt"), ("half_b", "pivot_bolt")], note="act 2", folder=HERE)


def shears(name, metal, trim, open_by=0.0):
    """Leaf-bladed shears from a myth: red enamel grips between gold bands, curling to a loop at the end"""
    halves = []
    for s, n in ((1, "half_a"), (-1, "half_b")):
        leaf = P.prism("leaf", [(0.35, 0.9), (1.5, 1.9), (2.35, 3.4), (2.2, 4.9), (1.3, 6.3), (0.2, 6.3), (0.35, 3.6)], 1.1, P.paint(metal, size=1.0, base=0.42, light=0.38), plane="XY", at=(0, 0, 0.35), bevel=0.26)
        edge = P.prism("edge", [(-0.12, -0.1), (0.35, 0.6), (0.95, 1.5), (0.85, 3.6), (0.7, 5.6), (-0.12, 5.4)], 0.85, P.paint(metal, size=0.6, base=0.8, light=0.25), plane="XY", at=(0, 0, 0.42), bevel=0.16)
        parts = [leaf, edge, boss(metal), arm(metal, (-2.1, 13.6, 0))]
        pts = grip_path(7, 13.2, 23.0)
        parts.append(P.sweep("grip", pts, [(1.15, 1.0), (1.3, 1.1), (1.42, 1.2), (1.46, 1.22), (1.42, 1.2), (1.3, 1.1), (1.15, 1.0)], P.paint("red", size=1.3, base=0.5, light=0.36), sides=8))
        for y, x in ((13.0, -2.05), (22.9, -4.1)):
            parts.append(P.lathe("band", [(y - 0.5, 1.2), (y - 0.3, 1.6), (y + 0.3, 1.6), (y + 0.5, 1.2)], P.paint(trim, size=0.9, base=0.52), sides=8, centre=(x, 0, 0)))
        ring = []
        for k in range(8):                                                  # the loop at the end
            a = 2 * math.pi * k / 8
            ring.append(P.ring((-4.3 - 1.55 * math.cos(a) + 0.2, 25.2 - 1.75 * math.sin(a), 0), (math.sin(a), -math.cos(a), 0), 0.5, 0.55, 6))
        parts.append(P.loft("loop", ring, P.paint(trim, size=0.7, base=0.5, light=0.38), closed=True))
        ob = half(n, parts, s)
        if open_by:
            ob.data.transform(Matrix.Rotation(s * open_by, 4, "Z"))
        halves.append(ob)
    gem = bolt("teal")
    H.done(halves + [gem], name, H.LIGHT_Y, [("half_a", "pivot_bolt"), ("half_b", "pivot_bolt")], note="act 3", folder=HERE)


for name in H.wanted(["nippers", "field_nippers", "bronze_shears", "silver_shears"]):
    P.reset()
    if name.endswith("shears"):
        shears(name, name.split("_")[0], "gold", 0.1 if name == "silver_shears" else 0.0)
    else:
        globals()[name]()
