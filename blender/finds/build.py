"""Everything you can find in a hoof, the stones wedged in it and the clods of mud that fly off, in the
painted-pixel style (Dec 23, 2026).

    tools/art/build.sh finds finds clods

Writes godot/models/finds_finds.glb and finds_clods.glb. One named part per kind (scripts/barn/finds.gd), built
round its own origin, its face to -Y. Sizes are in the hoof's space: 100 here is one unit there (16 cm), so a
coin 10 across is 1.6 cm. All a touch bigger than life, so they read at a glance.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paint as P  # noqa: E402

P.reset()
random.seed(11)
ONLY = os.environ.get("ONLY", "finds")
T = dict(size=1.6, edge=0.2, light=0.17)
gold = P.paint("gold", base=0.37, **T)
gold_d = P.paint("gold", base=0.20, size=1.6)
steel = P.paint("steel", base=0.37, **T)
steel_d = P.paint("steel_dark", base=0.27, **T)
rust = P.paint("rust", base=0.37, **T)
bronze = P.paint("brass", ramp_colors=["#1e2a36", "#4a4030", "#7f5a34", "#b07c42", "#d8a860", "#f4dca0"], base=0.33, **T)
red = P.paint("red", base=0.42, **T)
cream = P.paint("cream", base=0.49, **T)
bone = P.paint("cream", kind="wood", axis="Z", base=0.43, **T)
stone = P.paint("stone", base=0.37, **T)
flint = P.paint("stone", ramp_colors=["#20222e", "#3a3c48", "#5c5a60", "#827a76", "#aca092", "#dccfb8"], base=0.37, **T)
wood = P.paint("wood", axis="Z", base=0.37, **T)
wood_d = P.paint("wood_dark", kind="plain", base=0.37, **T)
black = P.paint("black", base=0.27, size=1.6)
teal = P.paint("teal", base=0.47, **T)
sky = P.paint("teal", kind="plain", ramp_colors=["#1c3c78", "#2f6cb0", "#54a4dc", "#92d4f2", "#cdf2fb", "#ffffff"], base=0.37, size=1.6, edge=0.45, light=0.3)
violet = P.paint("pink", kind="plain", ramp_colors=["#2a1058", "#5a2096", "#9440cc", "#c878ec", "#ecb4fa", "#fff0ff"], base=0.32, size=2.2, edge=0.45, light=0.3)
leaf = P.paint("green", kind="plain", base=0.42, **T)
pearl = P.paint("cream", kind="plain", ramp_colors=["#8a7aa8", "#b8a4c4", "#dcc8d4", "#f4e4e0", "#fff8ee", "#ffffff"], base=0.42, size=3, light=0.3, edge=0)


def disc(name, prof, mat, n=14, at=(0, 0, 0)):
    """A flat round thing facing -Y; prof: (toward you, radius)"""
    return P.lathe(name, [(-a, r) for a, r in prof], mat, sides=n, axis="Y", centre=at, sharp=28)


def loop(name, R, r, mat, a0=0, a1=360, at=(0, 0, 0), sides=7, n=18, squash=1.0):
    pts = [Vector(at) + Vector((math.cos(a) * R, 0, math.sin(a) * R * squash)) for a in [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]]
    return P.sweep(name, pts, (r, r), mat, sides=sides, up=(0, 1, 0))


def ball(name, r, mat, at=(0, 0, 0), squash=(1, 1, 1), rough=0.0, n=2, sharp=40, seed=None):
    rng = random.Random(seed) if seed is not None else random
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=n, radius=r)
    for v in bm.verts:
        k = 1 + rng.uniform(-rough, rough)
        v.co = Vector([c * k * s + a for c, s, a in zip(v.co, squash, at)])
    return P.make(bm, name, mat, sharp=sharp)


def jewel(name, r, mat, at=(0, 0, 0), h=0.7, n=8):
    """A cut stone: a flat table, a girdle and a point, its table to -Y"""
    return P.lathe(name, [(-r * h, r * 0.55), (-r * h * 0.35, r), (0, r * 0.96), (r * 0.7, 0.05)], mat, sides=n, axis="Y", centre=at, sharp=10)


def horse_nail(m, k=1.0):
    """A horseshoe nail: a wedge head, a square shank that tapers and a bevelled tip"""
    sec = [(6.4, 1.6, 1.3), (5.6, 2.9, 1.9), (4.4, 2.5, 1.7), (3.2, 1.25, 1.05), (-3.5, 0.95, 0.75), (-6.0, 0.7, 0.5), (-7.4, 0.12, 0.12)]
    return P.loft("n", [[(x * w * k, y * d * k, z * k) for x, y in ((-1, -0.7), (-0.7, -1), (0.7, -1), (1, -0.7), (1, 0.7), (0.7, 1), (-0.7, 1), (-1, 0.7))] for z, w, d in sec], m, sharp=22)


def made():
    k = {}
    k["goldnail"] = [horse_nail(gold), P.box("b", (3.4, 2.7, 0.9), gold, at=(0, 0, 2.6), bevel=0.3)]
    k["nail"] = [horse_nail(rust, 0.82)]
    o = [disc("c", [(-0.6, 3.5), (0.9, 3.0), (1.3, 2.4), (1.3, 0.1)], red, 20)]
    for i in range(18):
        a = 2 * math.pi * i / 18
        o.append(ball("t", 0.52, red, (math.cos(a) * 3.35, 0.35, math.sin(a) * 3.35), (1, 1.5, 1), n=1))
    s = [(math.cos(math.pi / 2 + i * math.pi / 5) * (1.9 if i % 2 == 0 else 0.8), math.sin(math.pi / 2 + i * math.pi / 5) * (1.9 if i % 2 == 0 else 0.8)) for i in range(10)]
    k["cap"] = o + [P.prism("star", s, 0.6, cream, plane="XZ", at=(0, -1.35, 0))]
    k["coin"] = [disc("c", [(-0.55, 4.6), (0.55, 4.6), (0.8, 4.3), (0.8, 3.7), (0.4, 3.5), (0.4, 0.1)], bronze, 18), loop("h", 1.75, 0.5, bronze, -55, 235, (0, -0.55, 0.1), 6, 14, 1.15)] + \
                [ball("d", 0.3, bronze, (math.cos(math.radians(a)) * 2.95, -0.45, math.sin(math.radians(a)) * 2.95), n=1) for a in range(0, 360, 30)]
    pts = [(0, 5.4), (1.5, 2.6), (3.0, -1.2), (2.9, -2.6), (1.4, -1.8), (1.2, -3.6), (-1.1, -3.7), (-1.5, -1.8), (-3.0, -2.4), (-2.9, -0.8), (-1.6, 2.4)]
    bm = bmesh.new()                                     # a knapped arrowhead: a ridge down the middle, chipped flakes either side
    ed = [bm.verts.new((x, 0, z)) for x, z in pts]
    for side in (-1, 1):
        inner = [bm.verts.new((x * 0.42 + random.uniform(-0.2, 0.2), side * (0.75 + random.uniform(-0.15, 0.2)), z * 0.62)) for x, z in pts]
        for i in range(len(pts)):
            j = (i + 1) % len(pts)
            bm.faces.new((ed[i], ed[j], inner[j], inner[i]))
        bmesh.ops.triangulate(bm, faces=[bm.faces.new(inner)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    k["arrow"] = [P.make(bm, "a", flint, sharp=8), loop("w", 1.35, 0.42, wood, 0, 360, (0, 0, -2.7), 5, 10, 0.45)]
    k["earring"] = [loop("h", 1.9, 0.34, gold, -80, 250, (0, 0, 3.0)), jewel("s", 1.5, sky, (0, -0.2, -0.4)), loop("st", 1.6, 0.36, gold, 0, 360, (0, 0, -0.4)),
                    P.lathe("dr", [(-1.9, 0.3), (-2.8, 0.9), (-4.0, 1.25), (-4.9, 0.7), (-5.2, 0.1)], pearl, sides=9, axis="Z")]
    heart = [(math.copysign(abs(math.sin(t)) ** 3, math.sin(t)) * 3.1, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * 0.195) for t in [2 * math.pi * i / 20 for i in range(20)]]
    o = [P.prism("l", heart, 1.7, gold, plane="XZ"), P.prism("l2", [(x * 0.55, z * 0.55 + 0.1) for x, z in heart], 2.5, red, plane="XZ"), loop("b", 0.7, 0.26, gold, 0, 360, (0, 0, 2.9), 6, 10)]
    for i in range(13):                                  # the chain, link by link
        a = math.radians(-60 + 300 * i / 12)
        o.append(ball("ch", 0.42, gold, (math.cos(a) * 2.9, 0, 6.2 + math.sin(a) * 2.6), n=1))
    k["locket"] = o
    k["ring"] = [loop("r", 2.9, 0.62, gold, 0, 360, (0, 0, -0.8), 8, 20), P.lathe("cl", [(1.7, 0.7), (2.6, 1.6), (3.0, 1.7)], gold, sides=8, axis="Z"),
                 P.lathe("gem", [(1.9, 0.5), (3.2, 2.0), (3.9, 2.0), (4.9, 1.2), (4.95, 0.1)], sky, sides=8, axis="Z", sharp=10)] + \
                [ball("s", 0.5, pearl, (x, -0.1, 1.5), n=1) for x in (-2.0, 2.0)]
    nug = lambda r, s: [ball("n", r, gold, squash=(1.15, 0.8, 0.9), rough=0.17, sharp=16, seed=s), ball("n2", r * 0.55, gold, (r * 0.75, -r * 0.2, -r * 0.4), rough=0.2, n=1, sharp=16, seed=s + 1)]
    k["nugget"] = nug(3.4, 5)
    k["pannugget"] = nug(4.2, 21) + [ball("n3", 1.7, gold, (-3.4, -0.6, 1.8), rough=0.2, n=1, sharp=16, seed=9), ball("q", 1.5, cream, (0.6, -2.8, 1.4), rough=0.2, n=1, sharp=16, seed=2)]
    o = [P.lathe("core", [(-3.6, 0.8), (-2, 2.0), (1, 1.6), (3.8, 0.3)], wood_d, sides=8, axis="Z")]
    for row in range(7):
        u = row / 6; z = -3.0 + 6.4 * u; r = 2.35 * math.sin(math.pi * (0.28 + 0.66 * u)) + 0.35
        for i in range(8):
            a = 2 * math.pi * (i + 0.5 * (row % 2)) / 8
            d = Vector((math.cos(a), math.sin(a), 0))
            o.append(P.sweep("sc", [d * r * 0.5 + Vector((0, 0, z - 0.4)), d * r + Vector((0, 0, z)), d * (r + 0.55) + Vector((0, 0, z + 0.75))], [(0.7, 0.4), (0.95 * (1.1 - u * 0.6), 0.34), (0.2, 0.12)], P_cone, sides=6, up=(0, 0, 1)))
    k["pinecone"] = o
    k["pebble"] = [ball("p", 3.4, stone, squash=(1.1, 0.8, 0.72), rough=0.03), loop("v", 3.0, 0.42, cream, 0, 360, (0, 0, 0), 6, 18, 0.55)]
    k["pebble"][1].data.transform(Matrix.Rotation(0.6, 4, "Y"))
    k["tooth"] = [P.sweep("t", [(-1.2, 0, 3.4), (-0.9, 0, 1.6), (0.0, 0, -0.8), (1.5, 0, -3.0), (2.9, 0, -4.2)], [(1.2, 1.0), (1.7, 1.3), (1.4, 1.1), (0.8, 0.65), (0.1, 0.1)], bone, sides=9, up=(0, 1, 0)),
                  P.sweep("band", [(-1.2, 0, 3.0), (-0.95, 0, 1.9)], (1.8, 1.45), bronze, sides=10, up=(0, 1, 0)), loop("b", 0.8, 0.28, bronze, 0, 360, (-1.3, 0, 4.2), 6, 10)]
    o = [disc("case", [(-0.9, 3.8), (0.7, 3.9), (1.1, 3.6), (1.1, 3.1), (0.6, 3.0), (0.6, 0.1)], bronze, 18), disc("face", [(0.5, 3.0), (0.75, 3.0), (0.75, 0.1)], cream, 18), loop("b", 0.9, 0.32, bronze, 0, 360, (0, 0, 4.7), 6, 10)]
    for i in range(8):
        a = math.pi * i / 4
        o.append(P.box("tk", (0.4, 0.4, 0.9 if i % 2 == 0 else 0.5), black, at=(math.sin(a) * 2.4, -0.85, math.cos(a) * 2.4), rot=(0, math.degrees(a), 0)))
    d = Vector((math.sin(0.5), 0, math.cos(0.5))); q = Vector((d.z, 0, -d.x))
    for s_, m in ((1, red), (-1, steel_d)):
        o.append(P.prism("nd", [((q * 0.6).x, (q * 0.6).z), ((d * 2.3 * s_).x, (d * 2.3 * s_).z), ((q * -0.6).x, (q * -0.6).z)], 0.45, m, plane="XZ", at=(0, -1.0, 0)))
    k["compass"] = o + [ball("pv", 0.42, gold, (0, -1.25, 0), n=1)]
    o = [ball("b", 3.0, gold, squash=(1, 1, 0.95)), loop("bh", 0.95, 0.34, gold, 0, 360, (0, 0, 3.6), 6, 10), P.lathe("rim", [(-0.3, 3.0), (-0.15, 3.3), (0.25, 3.3), (0.4, 3.0)], gold, sides=16, axis="Z")]
    o += [P.box("slot", (4.2, 1.2, 0.55), black, at=(0, -2.5, -1.3), bevel=0.2), ball("h1", 0.6, black, (-2.0, -2.0, -1.3), n=1), ball("h2", 0.6, black, (2.0, -2.0, -1.3), n=1)]
    k["bell"] = o
    blade = [(-0.9, 0), (0.9, 0), (1.1, 3.6), (0.5, 5.4), (-0.7, 6.4), (-0.9, 4.6)]
    k["knife"] = [P.prism("bl", blade, 0.6, steel, plane="XZ", at=(0, 0, 0.4), bevel=0.2), P.box("gd", (3.0, 1.3, 0.7), bronze, at=(0, 0, 0.1), bevel=0.25),
                  P.sweep("hd", [(0, 0, -0.2), (0.1, 0, -2.0), (0, 0, -4.2), (0.2, 0, -5.4)], [(0.95, 0.8), (1.25, 0.95), (1.05, 0.85), (1.3, 0.9)], wood, sides=8, up=(0, 1, 0))] + \
                 [disc("rv", [(0, 0.34), (0.25, 0.3), (0.35, 0.1)], gold, 8, (0.05, -0.85, z)) for z in (-1.6, -3.8)]
    st = [(math.cos(i * math.pi / 8) * (2.3 if i % 2 == 0 else 1.15), math.sin(i * math.pi / 8) * (2.3 if i % 2 == 0 else 1.15)) for i in range(16)]
    k["spur"] = [loop("y", 2.9, 0.55, steel, -20, 200, (0, 0, 1.6), 7, 16), P.box("nk", (0.9, 0.9, 1.6), steel, at=(0, 0, 5.1), bevel=0.25),
                 P.prism("rw", [(x, z) for x, z in st], 0.55, steel, plane="XZ", at=(0, 0, 7.4), bevel=0.12), ball("pin", 0.55, gold, (0, -0.35, 7.4), n=1),
                 ball("b1", 0.8, gold, (-2.75, 0, 0.5), n=1), ball("b2", 0.8, gold, (2.75, 0, 0.5), n=1)]
    for q_ in k["spur"]:
        q_.data.transform(Matrix.Translation(Vector((0, 0, -0.036))))
    k["seaglass"] = [ball("g", 3.3, teal, squash=(1.1, 0.5, 0.85), rough=0.09, sharp=25, seed=4)]
    k["olivepit"] = [P.lathe("p", [(-3.4, 0.2), (-2.6, 1.1), (-0.6, 1.75), (1.4, 1.5), (2.8, 0.8), (3.4, 0.15)], wood, sides=9, axis="Z"), P.sweep("se", [(0, -0.9, -2.7), (0, -1.75, -0.4), (0, -1.45, 1.5), (0, -0.6, 3.0)], (0.2, 0.25), wood_d, sides=5)]
    owl = [(-1.7, 1.9), (-1.0, 1.5), (0, 1.7), (1.0, 1.5), (1.7, 1.9), (1.7, -0.6), (0.9, -2.2), (-0.9, -2.2), (-1.7, -0.6)]
    k["drachma"] = [disc("c", [(-0.6, 3.9), (0.5, 4.2), (0.85, 3.9), (0.85, 3.4), (0.45, 3.2), (0.45, 0.1)], bronze, 13), P.prism("o", owl, 0.9, bronze, plane="XZ", at=(0, -0.65, 0), bevel=0.25)] + \
                   [disc("e", [(0, 0.62), (0.3, 0.55), (0.35, 0.1)], black, 8, (x, -1.05, 0.7)) for x in (-0.75, 0.75)] + [P.prism("bk", [(-0.35, 0.2), (0.35, 0.2), (0, -0.7)], 0.5, gold, plane="XZ", at=(0, -1.15, 0))]
    fv = []
    for i in range(9):                                   # a feather: a curved quill with barbs laid either side
        u = i / 8
        for s_ in (-1, 1):
            c = Vector((0.9 * math.sin(u * 1.6) - 0.4, 0, -2.6 + 7.6 * u))
            w = 2.1 * math.sin(math.pi * (0.16 + 0.8 * u)) + 0.15
            fv.append(P.sweep("ba", [c, c + Vector((s_ * w * 0.6, -0.1, 0.6)), c + Vector((s_ * w, 0, 1.6))], [(0.55, 0.22), (0.62, 0.2), (0.12, 0.08)], gold, sides=5, up=(0, 1, 0)))
    k["feather"] = fv + [P.sweep("q", [(-0.55, -0.1, -5.6), (-0.4, -0.12, -2.6), (0.35, -0.12, 1.5), (0.5, -0.1, 5.0)], [(0.32, 0.32), (0.34, 0.34), (0.24, 0.26), (0.08, 0.08)], cream, sides=6)]
    k["pearl"] = [ball("p", 2.7, pearl, n=3)]
    o = [loop("s", 3.3, 0.32, wood_d, 118, 422, sides=5, n=20)]
    for i in range(22):
        a = math.radians(122 + 296 * i / 21)
        d, tn = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a))) * (1 if i > 10 else -1)
        side = 1 if i % 2 else -1
        o.append(P.sweep("l", [d * 3.3, d * (3.3 + side * 0.7) + tn * 0.9 + Vector((0, -0.3, 0)), d * (3.3 + side * 1.0) + tn * 2.1], [(0.25, 0.15), (0.72, 0.24), (0.08, 0.06)], leaf if i % 5 else gold, sides=5, up=(0, 1, 0)))
    k["laurel"] = o + [ball("k", 0.75, gold, (0, -0.2, -3.4), n=1)]
    k["gemstone"] = [P.lathe("g", [(-3.6, 0.1), (-0.2, 3.1), (0.8, 3.1), (2.3, 1.9), (2.35, 0.1)], violet, sides=8, axis="Z", sharp=8)]
    o = []
    for i in range(15):
        a = i * 2.399; r = 2.6 * math.sqrt(i / 15)
        o.append(ball("f", 1.45 - 0.03 * i, gold, (math.cos(a) * r * 1.15, random.uniform(-0.7, 0.4), math.sin(a) * r), (1, 0.9, 1), 0.1, 1, 30))
    for i in range(6):
        a = 2 * math.pi * i / 6 + 0.3
        c = Vector((math.cos(a) * 3.3, -0.3, math.sin(a) * 2.8))
        o.append(P.sweep("cu", [c + Vector((math.cos(a + t) * (1.0 - t * 0.12), 0, math.sin(a + t) * (1.0 - t * 0.12))) for t in (0, 0.9, 1.8, 2.7, 3.6)], [(0.4, 0.4)] * 4 + [(0.12, 0.12)], gold, sides=5, up=(0, 1, 0)))
    k["fleece"] = o
    return k


P_cone = P.paint("wood", kind="plain", base=0.5, size=1.0, edge=0.6, light=0.3, crease=0.9)


def clods():
    """Three stones and four clods of mud. The clods are neutral: the game tints them with the mud's own colour"""
    k = {}
    river = P.paint("stone", ramp_colors=["#34303e", "#565060", "#7c7480", "#a39a9a", "#cbc0b2", "#efe6d0"], size=4, base=0.42, edge=0.25, light=0.22, grain=0.4, scale=0.5)
    for i in range(3):
        k["stone_%d" % i] = [ball("s", 5.2, river, squash=((1.15, 0.7, 0.9), (0.95, 0.75, 1.1), (1.2, 0.65, 0.8))[i], rough=0.10, sharp=18, seed=40 + i)]
    dirt = P.paint("stone", ramp_colors=["#5c5564", "#8a8288", "#b2a8a4", "#d2c8bc", "#ece2d2", "#fffaf0"], size=18, base=0.5, edge=0.35, light=0.36, grain=0.7, scale=0.18, crease=0.8)
    st = P.paint("straw", size=6, base=0.6)
    for i in range(4):
        rng = random.Random(70 + i)
        o = [ball("c", 60, dirt, squash=(rng.uniform(0.95, 1.3), rng.uniform(0.6, 0.8), rng.uniform(0.75, 1.05)), rough=0.16, sharp=14, seed=60 + i)]
        for q in range(3):
            v = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
            o.append(ball("c", rng.uniform(22, 34), dirt, v * 48, rough=0.2, n=1, sharp=14, seed=80 + i * 5 + q))
        if i % 2 == 0:
            for q in range(3):
                v = Vector((rng.uniform(-1, 1), rng.uniform(-1, 0), rng.uniform(-1, 1))).normalized()
                w = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
                o.append(P.sweep("st", [v * 46 - w * 34, v * 66, v * 58 + w * 46], (3.4, 2.2), st, sides=5))
        k["clod_%d" % i] = o
    return k


parts = {n: P.join(n, o) for n, o in (made() if ONLY == "finds" else clods()).items()}
obs = list(parts.values())
P.report(obs)
for i, q in enumerate(obs):              # lift them apart while they're painted
    q.location = Vector((i * 4.0, 0, 0))
bpy.context.view_layer.update()
m = P.paint_group(obs, "finds", 2048 if ONLY == "finds" else 512, (-0.35, -0.7, 0.6), samples=10, tag=ONLY, angle=80 if ONLY == "finds" else 50)
for q in obs:
    q.location = (0, 0, 0)
P.use_paint(obs, m)
P.export(obs, "finds_" + ONLY)
