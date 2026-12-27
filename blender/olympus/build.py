"""The Olympus ending's temple, anvil, golden shoe, hammer and clouds, in the painted-pixel style (Dec 23, 2026).

    ONLY=<group> Blender -b --factory-startup --python blender/olympus/build.py      (groups: temple anvil clouds table sky)

Writes godot/models/olympus_<group>.glb. Game units are metres here (the temple is 6 m across), so everything
is in cm; Blender's -Y faces the camera. The places are scripts/ending/olympus.gd's own: the floor at 60, the
top of the anvil at 108. shoe, hammer, column, cloud_* and islet are built round their own origins.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paint as P  # noqa: E402

P.reset()
random.seed(3)
ONLY = os.environ.get("ONLY", "temple")
MARBLE = ["#6a5f94", "#9a8cb4", "#c8b6c6", "#ead6cc", "#fbeedb", "#fffaf0"]
marble = P.paint("marble", ramp_colors=MARBLE, size=14, base=0.56, edge=0.22, crease=0.75, light=0.16, grain=0.16, scale=0.12)
marble2 = P.paint("marble", ramp_colors=MARBLE, size=12, base=0.46, edge=0.25, crease=0.8, light=0.16, grain=0.22, scale=0.10)
gold = P.paint("gold", size=6, base=0.38, edge=0.22, light=0.2, grain=0.14)
blue = P.paint("teal", kind="plain", ramp_colors=["#16224e", "#22407c", "#3a68a8", "#5c93c8", "#94c2de", "#d6ecf0"], size=8, base=0.42, crease=0.7, light=0.1)
roof = P.paint("rust", kind="plain", ramp_colors=["#4a2440", "#7c3a48", "#b05a50", "#d8845c", "#f0b27c", "#fcdcaa"], size=9, base=0.5, edge=0.25, crease=0.8, light=0.24, grain=0.2)
leaf = P.paint("green", kind="plain", size=4, base=0.55, light=0.3)


def L(name, prof, mat, sides, c=(0, 0, 0), **kw):
    return P.lathe(name, prof, mat, sides=sides, axis="Z", centre=c, **kw)


def column(x=0, y=0, h=250, r=17):
    """A fluted column on a round foot, with a scrolled gold-necked top"""
    o = []
    n = 12
    rings = []
    for t, k in ((0, 1.06), (0.04, 1.0), (0.35, 1.0), (0.7, 0.94), (0.97, 0.85), (1.0, 0.9)):
        ring = []
        for i in range(n * 2):
            a = math.pi * i / n
            rr = r * k * (1.0 if i % 2 else 0.875)
            ring.append((x + math.cos(a) * rr, y + math.sin(a) * rr, 72 + t * (h - 24)))
        rings.append(ring)
    o.append(P.loft("shaft", rings, marble, sharp=20))
    o.append(P.box("plinth", (46, 46, 8), marble, at=(x, y, 64), bevel=1.2))
    o.append(L("torus", [(67, 21), (69, 23), (72, 22.6), (74, 18.5)], marble, 14, (x, y, 0)))
    top = 72 + h - 24
    o.append(L("neck", [(top - 3, 16), (top - 1, 17.6), (top + 1.5, 17.6), (top + 3, 16.5)], gold, 14, (x, y, 0)))
    o.append(L("bell", [(top + 2, 16), (top + 7, 20), (top + 9, 21)], marble, 14, (x, y, 0)))
    a = math.atan2(y, x)
    d = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-d.y, d.x, 0))
    for k in (-1, 1):                                              # the scrolls
        c = Vector((x, y, top + 7)) + s * (17 * k)
        o.append(P.sweep("scroll", [c - d * 19, c + d * 19], (6.5, 6.5), marble, sides=10))
        o.append(P.sweep("eye", [c + d * 18, c + d * 20.5], (2.6, 2.6), gold, sides=8))
    o.append(P.box("abacus", (44, 44, 6), marble, at=(x, y, top + 15), rot=(0, 0, math.degrees(a)), bevel=1.0))
    return o


def temple():
    """The temple repeats ten times round, so only one tenth is built and painted (sector: one column and what's
    either side of it, facing -Y); the game sets ten of them in a ring. Then the middle: floor, cap and flame."""
    o = []
    T = math.pi / 5                                                # a tenth of the way round
    mid = -math.pi / 2
    P3 = lambda r, a, z: (math.cos(a) * r, math.sin(a) * r, z)
    for s in range(3):                                             # three steps, two blocks each
        R, z = 330 - s * 25, s * 20
        for i in range(2):
            a0 = mid - T / 2 + T / 2 * i + (T / 4 if s % 2 else 0)
            a1 = a0 + T / 2
            g = 0.005
            pts = [P3(r, a, 0)[:2] for r, a in ((R - 36, a0 + g), (R, a0 + g), (R + 1.6, (a0 + a1) / 2), (R, a1 - g), (R - 36, a1 - g))]
            o.append(P.prism("step", pts, 20, marble if (i + s) % 2 else marble2, plane="XY", at=(0, 0, z + 10), bevel=1.4))
    o += column(0, -245)

    def band(prof, m, n=4):                                        # a tenth of a ring of stone
        return P.loft("ring", [[P3(r, mid - T / 2 + T * k / n, z) for r, z in prof] for k in range(n + 1)], m, caps=(None, None), sharp=25)
    o.append(band([(216, 318), (270, 318), (270, 324), (273, 324), (273, 330), (216, 330)], marble))
    o.append(band([(218, 330), (268, 330), (268, 349), (218, 349)], blue))
    o.append(band([(218, 349), (276, 349), (276, 354), (218, 354)], marble))
    o.append(band([(218, 360), (292, 360), (298, 364), (298, 370), (218, 370)], marble))
    o.append(band([(290, 369), (302, 369), (303, 373), (300, 376), (290, 376)], gold))
    o.append(band([(218, 354), (274, 354), (274, 360), (218, 360)], marble2))
    for i in range(2):
        a = mid + T * (i - 0.5) / 2 + T * 0.0
        o.append(P.box("trig", (4, 15, 19), marble, at=P3(269, a, 339.5), rot=(0, 0, math.degrees(a)), bevel=0.8))
        b = mid + T * i / 2
        o.append(P.sweep("stud", [P3(266, b, 339.5), P3(272, b, 339.5)], (5, 5), gold, sides=8))
    for i in range(5):
        a = mid + T * (i - 2) / 5
        o.append(P.box("tooth", (9, 15, 6.4), marble, at=P3(279, a, 357), rot=(0, 0, math.degrees(a))))
    for i in range(2):                                             # the roof: tiles, ribs and gold leaves
        a0 = mid + T * (i - 1) / 2; a1 = a0 + T / 2
        for k in range(4):
            r0, r1 = 296 * (1 - k / 4.4), 296 * (1 - (k + 1.12) / 4.4)
            z0, z1 = 377 + k * 19, 374 + (k + 1.12) * 19
            sh = 0 if (i + k) % 2 else -0.8
            o.append(P.loft("tile", [[P3(r0, a0, z0 - 4 + sh), P3(r0, a1, z0 - 4 + sh), P3(r0, a1, z0 + sh), P3(r0, a0, z0 + sh)],
                                     [P3(r1, a0, z1 - 4 + sh), P3(r1, a1, z1 - 4 + sh), P3(r1, a1, z1 + sh), P3(r1, a0, z1 + sh)]], roof, caps=("flat", None), sharp=20))
        o.append(P.sweep("rib", [P3(298, a0, 377), P3(30, a0, 459)], [(4.5, 4), (3, 3)], roof, sides=6))
        o.append(P.sweep("leaf", [P3(298, a0, 374), P3(301, a0, 384), P3(297, a0, 396)], [(7, 2.5), (8, 2.5), (1.5, 1)], gold, sides=6))
    pts = []                                                       # a laurel swag to the next column
    for t in range(10):
        u = t / 9
        pts.append(Vector(P3(258, mid + T * (0.09 + 0.82 * u), 314 - 27 * math.sin(math.pi * u))))
    for k in range(1, 9):
        d = (pts[k + 1] - pts[k - 1]) * 0.36
        o.append(P.sweep("sw", [pts[k] - d, pts[k], pts[k] + d], [(1.5, 1.5), (6, 5), (1.5, 1.5)], leaf, sides=6))
        if k % 3 == 1:
            o.append(P.sweep("berry", [pts[k] + Vector((0, -5, 1)), pts[k] + Vector((0, -8, 1))], (2.4, 2.4), gold, sides=6))
    sector = P.join("sector", o)

    # the middle: the floor and its pattern (a gold ring, a blue one, a star of rays round the anvil), the cap and the flame
    o = [L("floor", [(40, 262), (59.2, 262)], marble2, 36, caps=(None, "flat"))]
    for r0, r1, m, z in ((196, 204, gold, 60.0), (150, 196, blue, 59.7), (142, 150, gold, 60.0)):
        o.append(P.loft("band", [[P3(r, 2 * math.pi * i / 36, zz) for i in range(36)] for r, zz in ((r1, 59.0), (r1, z), (r0, z), (r0, 59.0))], m, caps=(None, None)))
    for i in range(12):
        a = 2 * math.pi * (i + 0.5) / 12
        d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        q = [d * 48 - s * 9, d * 138, d * 48 + s * 9]
        o.append(P.prism("ray", [(v.x, v.y) for v in q], 1.4, gold if i % 2 else blue, plane="XY", at=(0, 0, 59.4)))
    o.append(L("cap", [(452, 42), (458, 44), (464, 40), (470, 20), (474, 12)], gold, 16))
    o.append(L("flame", [(474 + u * 48, 1 + 13 * math.sin(math.pi * u ** 0.6) * (1 - u * 0.35)) for u in [t / 8 for t in range(9)]], gold, 10))
    return [sector, P.join("middle", o)], 2048


def anvil():
    o = [L("base", [(58, 46), (66, 46), (68, 42), (72.4, 42), (72.6, 40)], marble, 16),
         L("bg", [(68.5, 42.4), (69.5, 43.4), (71.5, 43.4), (72.2, 42.2)], gold, 16, caps=(None, None))]
    o.append(P.box("foot", (40, 32, 8), marble, at=(0, 0, 76), bevel=2, taper=(0.86, 0.86)))
    o.append(P.box("waist", (24, 20, 16), marble, at=(0, 0, 87), bevel=2.5))
    o.append(P.box("wb", (25.5, 21.5, 2.4), gold, at=(0, 0, 87), bevel=0.7))
    o.append(P.loft("body", [[(x * sx, y * 14.5, z) for x, y in ((-1, -0.9), (-0.9, -1), (0.9, -1), (1, -0.9), (1, 0.9), (0.9, 1), (-0.9, 1), (-1, 0.9))] for z, sx in ((93, 14), (98, 27), (104, 31), (107.3, 31), (108, 30))], marble, caps=("flat", "flat"), sharp=25))
    o.append(P.sweep("horn", [(-29, 0, 102.4), (-38, 0, 103.0), (-48, 0, 104.4), (-56, 0, 106.4)], [(12, 5.4), (9, 4.4), (5, 3), (1.2, 1.0)], marble, sides=12))
    o.append(P.box("inlay", (55, 30.6, 1.6), gold, at=(0, 0, 103.6), bevel=0.4))
    sun = [(math.cos(math.pi * i / 10) * (4.6 if i % 2 else 2.6), 98.6 + math.sin(math.pi * i / 10) * (4.6 if i % 2 else 2.6)) for i in range(20)]
    o.append(P.prism("sunburst", sun, 1.4, gold, plane="XZ", at=(0, -14.0, 0)))
    o.append(P.lathe("boss", [(-13.6, 2.2), (-15.3, 2.0), (-15.8, 1.0), (-15.9, 0.1)], blue, sides=10, axis="Y", centre=(0, 0, 98.6)))
    body = P.join("anvil", o)
    # the golden shoe, lying flat, its open end toward you (-Y): a fullered bar with eight nail holes
    sg = P.paint("gold", size=2.2, base=0.40, edge=0.25, light=0.18)
    hole = P.paint("wood_dark", kind="plain", size=1, base=0.2)
    pts = [math.radians(-90 + 36 + 288 * i / 28) for i in range(29)]
    prof = [(-2.3, -1.2), (2.2, -1.2), (2.5, 0.7), (2.1, 1.3), (0.9, 1.4), (0.6, 0.8), (-0.3, 0.8), (-0.6, 1.4), (-2.0, 1.3), (-2.4, 0.6)]
    rings = []
    for a in pts:
        d = Vector((math.cos(a), math.sin(a) * 1.15, 0))
        rings.append([tuple(d * 13 + Vector((math.cos(a), math.sin(a), 0)) * u + Vector((0, 0, v))) for u, v in prof])
    so = [P.loft("bar", rings, sg, caps=("flat", "flat"), sharp=25)]
    for a in (-26, 2, 30, 56, 124, 150, 178, 206):
        q = math.radians(a)
        so.append(P.box("hole", (1.1, 1.6, 0.5), hole, at=(math.cos(q) * 13.15, math.sin(q) * 13.15 * 1.15, 0.75), rot=(0, 0, a)))
    shoe = P.join("shoe", so)
    w = P.paint("wood", axis="X", size=1.6, base=0.5)
    ho = [P.sweep("handle", [(1, 0, 0), (-3, 0, 0), (-10, 0, 0.2), (-22, 0, 0), (-37, 0, 0)], [(1.6, 2.2), (1.9, 2.5), (1.4, 1.9), (1.2, 1.7), (1.3, 1.8)], w, sides=8, up=(0, 0, 1)),
          P.box("head", (7, 7, 11), gold, at=(-34, 0, 0), bevel=1.1),
          L("face", [(-9.4, 3.6), (-8.8, 4.1), (-6.2, 4.1), (-5.2, 3.2)], gold, 10, (-34, 0, 0)),
          L("peen", [(5.2, 3.2), (6.4, 4.0), (8.2, 3.6), (9.6, 1.6)], gold, 10, (-34, 0, 0)),
          P.box("hb", (7.5, 7.5, 1.8), blue, at=(-34, 0, 0), bevel=0.4),
          P.sweep("collar", [(-28.8, 0, 0), (-30.8, 0, 0)], (2.3, 2.6), gold, sides=10)]
    return [body, shoe, P.join("hammer", ho)], 1024


def table():
    """The marble table the divine tools wait on (the new Olympus, Dec 27): a long slab on two scrolled legs, a gold
    edge, and a blue cloth with gold hems down the middle. Its top is at 100."""
    cloth = P.paint("teal", kind="cloth", ramp_colors=["#141c4a", "#1f3474", "#31559c", "#4a7cc0", "#7fb0dc", "#c8e6f2"], size=6, base=0.5, light=0.14)
    o = [P.box("slab", (150, 62, 7), marble, at=(0, 0, 95.5), bevel=1.6),
         P.box("edge", (146, 58, 3.4), gold, at=(0, 0, 90.6), bevel=0.8),
         P.box("apron", (136, 50, 9), marble2, at=(0, 0, 84.6), bevel=1.0)]
    for x in (-52, 52):
        o.append(P.box("plinth", (30, 48, 7), marble, at=(x, 0, 63), bevel=1.4))
        o.append(P.box("leg", (18, 38, 16), marble, at=(x, 0, 73.4), bevel=1.6))
        for y in (-20, 20):
            o.append(P.sweep("scroll", [(x - 11, y, 77), (x + 11, y, 77)], (5, 5), marble, sides=10, up=(0, 0, 1)))
            for sx in (-1, 1):
                o.append(P.sweep("eye", [(x + sx * 10.6, y, 77), (x + sx * 12, y, 77)], (2, 2), gold, sides=8, up=(0, 0, 1)))
    sun = [(math.cos(math.pi * i / 10) * (7 if i % 2 else 4), 84.8 + math.sin(math.pi * i / 10) * (4.2 if i % 2 else 2.4)) for i in range(20)]
    o.append(P.prism("sunburst", sun, 1.4, gold, plane="XZ", at=(0, -25.4, 0)))
    # the cloth: over the top and down the front, with a gold hem and tassels
    top = [(-61, 31.8, 88), (-61, 31.8, 99.0), (-61, 30.5, 100), (-61, 0, 100), (-61, -30.5, 100), (-61, -31.9, 99.0), (-61, -32.2, 88), (-61, -32.6, 80)]
    ring = lambda x, d: [(x, y, z) for _, y, z in top] + [(x, y * (1 + d / 33), z + (d if i in (2, 3, 4) else 0)) for i, (_, y, z) in reversed(list(enumerate(top)))]
    o.append(P.loft("cloth", [ring(x, 0.5) for x in (-61, -20, 20, 61)], cloth, caps=("flat", "flat"), sharp=30))
    for x in (-58.5, 58.5):
        o.append(P.loft("hem", [ring(x + q, 0.75) for q in (-1.1, 1.1)], gold, caps=("flat", "flat"), sharp=30))
    o.append(P.box("fringe", (122, 1.0, 2.2), gold, at=(0, -33.1, 80), bevel=0.3))
    for i in range(16):
        x = -58 + 116 * i / 15
        o.append(P.lathe("tassel", [(75.2, 0.9), (76.0, 1.1), (78.4, 0.7), (79.4, 0.9)], gold, sides=6, axis="Z", centre=(x, -33.1, 0)))
    return [P.join("table", o)], 1024


def star(name, r, r2, deep, mat, n=5, back=0.4):
    """A faceted star facing -Y... built facing +Z: a peak in the middle, a sharp edge all round, a flatter back"""
    bm = bmesh.new()
    rim = [bm.verts.new((math.sin(math.pi * i / n) * (r2 if i % 2 else r), math.cos(math.pi * i / n) * (r2 if i % 2 else r), 0)) for i in range(2 * n)]
    a, b = bm.verts.new((0, 0, deep)), bm.verts.new((0, 0, -deep * back))
    for i in range(2 * n):
        j = (i + 1) % (2 * n)
        bm.faces.new((rim[j], rim[i], a)); bm.faces.new((rim[i], rim[j], b))
    return P.make(bm, name, mat, sharp=1)


def sky():
    """What's in the night sky (the new Olympus): a golden star nail (its head, and a shank 10 long that the game
    shortens as it's driven in), a burnt-out old star on its bent stub, and three asteroids. All face +Z."""
    sg = P.paint("gold", size=3, base=0.50, edge=0.35, light=0.26)
    nailm = P.paint("gold", size=1.2, base=0.42, edge=0.3, light=0.2, name="shank_gold")
    old = P.paint("stone", ramp_colors=["#241c3c", "#3c3158", "#5c4c78", "#83709a", "#b09ab8", "#dcc8d4"], size=4, base=0.42, light=0.3, grain=0.5, edge=0.5, scale=0.5)
    ember = P.paint("rust", kind="plain", ramp_colors=["#3a1430", "#6c2038", "#a83a34", "#d8623a", "#f09a56", "#fcd49a"], size=2, base=0.45, light=0.2)
    iron = P.paint("iron", size=1.4, base=0.5)
    rock = P.paint("stone", ramp_colors=["#241c38", "#43345a", "#6a527a", "#957a96", "#c4a8ac", "#f0dcc8"], size=6, base=0.5, light=0.32, crease=0.8, grain=0.4, scale=0.4)
    out = [P.join("star_head", [star("s", 6.4, 2.9, 2.2, sg)]),
           P.join("star_shank", [P.sweep("k", [(0, 0, 0), (0, 0, 7), (0, 0, 10)], [(0.25, 0.25), (0.95, 0.95), (1.05, 1.05)], nailm, sides=6, up=(0, 1, 0))])]
    q = star("o", 5.4, 2.7, 2.0, old)
    for v in q.data.vertices:                                      # chipped and lopsided
        v.co.x *= random.uniform(0.82, 1.1); v.co.y *= random.uniform(0.82, 1.1)
    o = [q, P.sweep("stub", [(0, 0, -0.4), (0.3, 0.2, -4), (1.4, 0.8, -8)], [(0.9, 0.9), (0.8, 0.8), (0.3, 0.3)], iron, sides=6, up=(0, 1, 0))]
    for a, l in ((0.5, 3.0), (2.6, 2.4), (4.4, 2.8)):              # cracks with the last of its fire in them
        d = Vector((math.cos(a), math.sin(a), 0))
        o.append(P.sweep("crack", [d * 0.3 + Vector((0, 0, 2.1)), d * l * 0.6 + Vector((0.3, 0, 1.35)), d * l + Vector((0, 0, 0.8))], [(0.3, 0.3), (0.42, 0.3), (0.1, 0.1)], ember, sides=5))
    out.append(P.join("old_star", o))
    for k in range(3):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=6)
        st = Vector((random.uniform(0.95, 1.3), random.uniform(0.75, 1.0), random.uniform(0.75, 0.95)))
        dents = [(Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.2, 1))).normalized(), random.uniform(0.35, 0.6)) for _ in range(6)]
        lumps = [(Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1))).normalized(), random.uniform(0.7, 1.1)) for _ in range(4)]
        for v in bm.verts:
            n = v.co.normalized(); f = 1.0
            for d, w in lumps:
                f += 0.16 * max(0, 1 - n.angle(d) / w)
            for d, w in dents:                                     # craters, each with a raised lip
                t = n.angle(d) / w
                f += -0.17 * (1 - t * t) if t < 1 else 0.05 * max(0, 1 - (t - 1) / 0.35)
            v.co = Vector((v.co.x * st.x, v.co.y * st.y, v.co.z * st.z)) * f
        out.append(P.join("rock_%s" % "abc"[k], [P.make(bm, "rock", rock, sharp=28)]))
    return out, 512


def clouds():
    ramp = ["#a893cc", "#cdaed2", "#ecc4ca", "#fadcc6", "#fff0de", "#fffdf6"]
    m = P.paint("marble", kind="plain", ramp_colors=ramp, size=70, base=0.47, edge=0.0, crease=0.42, light=0.42, grain=0.08, scale=0.02)
    out = []
    for name, blobs in (("cloud_a", 9), ("cloud_b", 7), ("cloud_c", 11)):
        o = []
        for k in range(blobs):
            a = 2.399 * k; r = 78 * math.sqrt(k / blobs)
            R = random.uniform(34, 50) * (1.1 - 0.4 * r / 78)
            c = Vector((math.cos(a) * r, math.sin(a) * r * 0.8, random.uniform(0, 22) * (1.2 - r / 78)))
            bm = bmesh.new()
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=R)
            for v in bm.verts:
                v.co += c
                if v.co.z < -14:
                    v.co.z = -14 + (v.co.z + 14) * 0.25
            o.append(P.make(bm, "puff", m, sharp=60))
        q = P.join(name, o)
        mod = q.modifiers.new("r", "REMESH"); mod.mode = "VOXEL"; mod.voxel_size = 0.13      # one skin, no hidden insides
        s = q.modifiers.new("s", "SMOOTH"); s.iterations = 3
        bpy.context.view_layer.objects.active = q
        for mm in list(q.modifiers):
            bpy.ops.object.modifier_apply(modifier=mm.name)
        q.data.shade_smooth()
        out.append(q)
    # a floating rock with a tiny temple on it, for the distance
    rock = P.paint("stone", ramp_colors=["#4a4078", "#6e5c94", "#9a80a8", "#c8a6b0", "#ecccba", "#fff0da"], size=20, base=0.5, light=0.3, crease=0.6, grain=0.3, scale=0.1)
    grass = P.paint("green", kind="plain", size=14, base=0.6, light=0.25, grain=0.2, scale=0.1)
    o = [L("rock", [(-150, 6), (-110, 30), (-60, 62), (-20, 92), (-6, 100)], rock, 9), L("grass", [(-10, 101), (-2, 106), (5, 98), (8, 60)], grass, 12)]
    for v in o[0].data.vertices:                                   # crags, not a cone
        if v.co.z < -0.12:
            k = random.uniform(0.78, 1.25)
            v.co.x *= k; v.co.y *= k; v.co.z += random.uniform(-0.1, 0.08)
    for x, y, z, r in ((-52, -30, -40, 34), (40, -40, -58, 30), (8, -46, -88, 22), (50, 34, -36, 32)):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        for v in bm.verts:
            v.co = v.co * random.uniform(0.8, 1.2) * 1.0 + Vector((x, y, z)); 
            v.co.z -= abs(v.co.z - z) * 0.4
        o.append(P.make(bm, "crag", rock, sharp=20))
    for i in range(6):
        x = -45 + 18 * i
        o.append(L("col", [(8, 5), (62, 4.2)], marble, 7, (x, -34, 0)))
    o.append(P.box("cella", (84, 50, 52), marble2, at=(0, 0, 34)))
    o.append(P.box("ent", (108, 82, 9), marble, at=(0, 0, 66), bevel=1.5))
    o.append(P.prism("ped", [(-57, 0), (57, 0), (0, 28)], 86, roof, plane="XZ", at=(0, 0, 70), bevel=1.5))
    for x, y, h in ((-72, -10, 60), (70, 14, 74), (80, -18, 48)):
        o.append(L("cypress", [(4, 3), (12, 11), (h * 0.4, 12), (h * 0.8, 6), (h, 0.6)], grass, 8, (x, y, 0)))
    out.append(P.join("islet", o))
    return out, 1024


obs, px = {"temple": temple, "anvil": anvil, "clouds": clouds, "table": table, "sky": sky}[ONLY]()
P.report(obs)
for i, q in enumerate(obs):              # lift them apart while they're painted
    q.location = Vector((i * 6.0, 0, 0))
bpy.context.view_layer.update()
m = P.paint_group(obs, "olympus", px, (-0.35, 0.45, 0.8) if ONLY == "sky" else (0.2, -0.45, 0.85), samples=10, tag=ONLY)
for q in obs:
    q.location = (0, 0, 0)
P.use_paint(obs, m)
P.export(obs, "olympus_" + ONLY)
