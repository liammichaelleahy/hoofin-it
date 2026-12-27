"""Carrots for the animals (Liam, Dec 26): a pail of them for the barn's shelf, one to hold, and the head that
leans in to eat it (a horse's and a cow's; the game tints the coat, hair and nose to each animal).

  ONLY=pail Blender -b --factory-startup --python-exit-code 1 --python blender/carrots/build.py     (or carrot, horse, cow)

Writes godot/models/carrot_pail.glb, carrot.glb, head_horse.glb and head_cow.glb. Sizes in real cm. The heads
face +X with the lips near the origin; "jaw" is its own piece, hinged at its origin, so the game can chew.
"""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import bpy
from mathutils import Matrix, Vector

P.RAMPS["carrot"] = ["#4a1626", "#8e2f1f", "#cf5a1c", "#f5852a", "#ffb04d", "#ffe09a"]
P._KIND["carrot"] = "plain"
LIGHT = (-0.3, -0.55, 0.8)
rng = random.Random(5)


def carrot(name, at, to, r, m, leaf, leaves=4, long=7.0, bite=0.0):
    """a fat carrot from its crown (at) to its tip (to), with a tuft of leaves. bite: how much of the tip is gone"""
    a, b = Vector(at), Vector(to); d = (b - a); n = d.normalized(); L = d.length
    side = n.cross(Vector((0, 1, 0.2))).normalized()
    pts, sizes = [], []
    for t, k in ((0, .45), (.03, .86), (.12, 1.0), (.3, .93), (.42, .86), (.55, .74), (.7, .58), (.85, .38), (.96, .2), (1, .06)):
        if t > 1 - bite:
            pts.append(tuple(a + d * (1 - bite) + side * .3)); sizes.append((r * k, r * k)); break
        pts.append(tuple(a + d * t + side * (math.sin(t * 5) * r * .12)))
        sizes.append((r * k * (1 + .05 * (len(pts) % 2)),) * 2)
    obs = [P.sweep(name, pts, sizes, m, sides=8)]
    for i in range(leaves):
        g = 2 * math.pi * i / leaves + rng.uniform(-.3, .3)
        out = (side * math.cos(g) + n.cross(side) * math.sin(g))
        p = [a - n * .2, a - n * long * .45 + out * r * .5, a - n * long * rng.uniform(.8, 1.05) + out * r * rng.uniform(1.0, 1.7)]
        obs.append(P.sweep("%s_l%d" % (name, i), [tuple(q) for q in p], [(r * .16, r * .16), (r * .42, r * .2), (r * .16, r * .08)], leaf, sides=5))
    return obs


def ellipsoid(name, at, r, m, sides=12, tilt=0):
    ob = P.lathe(name, [(-math.cos(math.pi * k / 6), max(.02, math.sin(math.pi * k / 6))) for k in range(7)], m, sides, "Y")
    ob.data.transform(Matrix.Translation(Vector(at) * P.CM) @ Matrix.Rotation(math.radians(tilt), 4, "Y") @ Matrix.Diagonal((r[0], r[1], r[2], 1)))
    return ob


def head(cow):
    k = 0.78                                        # a bit shorter than life: more of it fits on the screen
    coat = P.paint("coat", kind="hair", axis="X", size=6, base=.56, light=.24, crease=.5, grain=.2)
    skin = P.paint("coat", kind="leather", size=3, base=.5, light=.3, edge=.2, grain=.12)
    dark = P.paint("black", size=2, base=.22, light=.3)
    hair = P.paint("coat", kind="hair", axis="X", size=3, base=.55, light=.3)
    red = P.paint("red", size=1.5, base=.5, light=.3); gold = P.paint("gold", size=1, base=.55, light=.3)
    if cow:
        up = [(-74, 24, 14, 22), (-60, 20, 14, 20), (-46, 14, 12.5, 16.5), (-34, 9, 11, 12.5), (-23, 5.5, 9.8, 10.2), (-13, 3, 9.8, 9.2), (-5, 1.6, 10, 8.6), (0, .8, 9.2, 7.4), (3, .2, 7, 5.4), (4.2, 0, 4, 3)]
        lo = [(-60, 4, 9, 11), (-46, -2, 8, 8), (-32, -5.5, 6.8, 5), (-20, -7, 6, 3.6), (-10, -7.6, 5.8, 3.1), (-3, -7.4, 5, 2.9), (0, -6.8, 3, 1.8)]
        nose = -7
    else:
        up = [(-74, 31, 12, 23), (-60, 26, 12, 21), (-46, 17.5, 11, 17), (-34, 10.5, 9, 13), (-23, 5.8, 7.6, 10), (-13, 2.8, 7.2, 8.7), (-5, 1.3, 7.5, 8.2), (0, .4, 6.9, 7.2), (3, -.6, 5, 5.2), (4.3, -1.2, 2.6, 3)]
        lo = [(-62, 7, 8, 13), (-46, 0, 7, 9), (-32, -5, 5.6, 5.4), (-20, -7, 4.9, 3.7), (-10, -7.7, 4.7, 3.1), (-3, -7.5, 4.3, 3), (0, -7, 2.7, 2)]
        nose = -9
    def loft(name, rows, m, grow=0.0):
        rings = [P.ring((x * k, 0, z), (1, 0, 0), a + grow, b + grow, 12, power=2.3) for x, z, a, b in rows]
        return P.loft(name, rings, m, sharp=45)
    def cap(name, rows, x0, m):                    # the bare skin over the end, a hair proud of the coat
        rows = [q for q in rows if q[0] > x0 - 7]
        first = rows[0]; second = rows[1]; t = (x0 - first[0]) / (second[0] - first[0])
        rows = [tuple(first[i] + (second[i] - first[i]) * t for i in range(4))] + rows[1:]
        rows = [(q[0] + .9 * j / (len(rows) - 1), *q[1:]) for j, q in enumerate(rows)]
        return loft(name, rows, m, .4)
    def on(rows, x):                               # centre and half sizes at x
        for a, b in zip(rows, rows[1:]):
            if a[0] <= x <= b[0]:
                t = (x - a[0]) / (b[0] - a[0]); return [a[i] + (b[i] - a[i]) * t for i in range(4)]
    body = {"coat": [loft("skull", up, coat)], "skin": [cap("nose", up, nose, skin)], "dark": []}
    jaw = {"coat": [loft("jawbone", lo, coat)], "skin": [cap("chin", lo, -6, skin)]}
    if not cow: body["coat"].append(ellipsoid("cheek", (-57 * k, -6.6, 11), (15 * k, 6.6, 15), coat, 16))
    # the nostril: a dark comma with a raised lip
    nx, nz, ny = (.3, 3.4, -on(up, 0)[2] + .7) if cow else (-.2, 2.6, -on(up, -1)[2] + .7)
    body["skin"].append(ellipsoid("lip", (nx - .3, ny + .5, nz + .35), (2.6, 1.0, 1.9), skin, tilt=38))
    body["dark"].append(ellipsoid("nostril", (nx, ny - .35, nz), (1.9, .8, 1.15), dark, tilt=38))
    # the eye: a dark ball under a heavy lid, with a glint
    ex, ez = -47 * k, 25 if not cow else 21
    ey = -on(up, -47)[2] + 1.2
    body["dark"].append(ellipsoid("eye", (ex, ey, ez), (3.1, 2.0, 2.9), dark))
    body["coat"].append(P.sweep("lid", [(ex + 4.3 * math.cos(q), ey - .4 - 1.3 * math.sin(q), ez + 3.3 * math.sin(q)) for q in (math.pi * j / 7 for j in range(8))], (.9, .8), coat, sides=6))
    body["glint"] = [ellipsoid("glint", (ex + 1.0, ey - 1.8, ez + 1.1), (.8, .5, .8), P.paint("cream", base=.95))]
    # hair: a forelock falling over the brow
    locks = []
    for i in range(5):
        x = (-68 + i * 4.2) * k; z = on(up, x / k)[1] + on(up, x / k)[3]
        n = rng.uniform(9, 14)
        locks.append(P.sweep("lock%d" % i, [(x - 3, -2 - i % 3, z - 1), (x + 3, -6 - i % 3, z + .8), (x + n * .8, -8.6, z - n * .55), (x + n, -9.4, z - n)], [(2.2, 1.6), (3.4, 1.8), (2.6, 1.4), (.5, .4)], hair, sides=6))
    body["hair"] = locks
    if not cow:                                     # a red halter
        c = on(up, -29); l = on(lo, -29)
        top, bot = c[1] + c[3], l[1] - l[3]
        ring = P.ring((-29 * k, 0, (top + bot) / 2), (1, 0, .12), max(c[2], l[2]) + .9, (top - bot) / 2 + .8, 14, power=2.3)
        body["tack"] = [P.loft("noseband", [P.ring(p, Vector(ring[(q + 1) % 14]) - Vector(ring[q - 1]), .5, 1.25, 4, up=(1, 0, 0)) for q, p in enumerate(ring)], red, closed=True)]
        by = -on(up, -29)[2] - 1.2
        body["tack"].append(P.sweep("cheekstrap", [(-30 * k, by, 5), (-45 * k, -on(up, -45)[2] - 2.2, 8), (-60 * k, -15, 13), (-72 * k, -16, 19)], [(1.2, .5)] * 4, red, sides=4))
        body["gold"] = [ellipsoid("buckle", (-29.6 * k, by - .3, 5), (2.1, .9, 2.1), gold, 8)]
    for q in jaw["coat"] + jaw["skin"]:             # hinged at the back of the cheek
        q.data.transform(Matrix.Translation(Vector((44 * k, 0, 0)) * P.CM))
    return body, jaw, (-44 * k, 0, 0)


def two_tone(name, body, jaw, hinge):
    """Paint it all, then join by tag so the game can tint each: <part>_coat, _skin, _hair, _own"""
    groups = {}
    for side, d in (("head", body), ("jaw", jaw)):
        for tag, obs in d.items():
            t = tag if tag in ("coat", "skin", "hair") else "own"
            groups.setdefault((side, t), []).extend(obs)
    out = [P.join("%s_%s" % key, obs) for key, obs in groups.items()]
    for ob in out:
        if ob.name.startswith("jaw"): ob.location = Vector(hinge) * P.CM
    bpy.context.view_layer.update()
    P.finish_model(out, name, 512, LIGHT, samples=12)


P.reset()
only = os.environ.get("ONLY", "carrot")
if only in ("horse", "cow"):
    two_tone("head_" + only, *head(only == "cow"))
else:
    orange = P.paint("carrot", size=2.4, base=.54, light=.34, crease=.5, grain=.18)
    leaf = P.paint("green", size=2, base=.55, light=.32)
    if only == "carrot":                            # crown at +X end, tip toward -X: you hold it by the leaves
        whole = P.join("carrot_whole", carrot("c", (0, 0, 0), (-17, 0, -1), 2.5, orange, leaf, 5, 8))
        half = P.join("carrot_half", carrot("h", (0, 0, 0), (-17, 0, -1), 2.5, orange, leaf, 5, 8, bite=.5))
        P.finish_model([whole, half], "carrot", 512, LIGHT, samples=16)
    else:                                           # the pail: galvanised, a blue-green band, a wire handle, heaped with carrots
        galv = P.paint("steel", size=3, base=.46, light=.3, edge=.25)
        band = P.paint("teal", size=3, base=.5, light=.3)
        obs = [P.lathe("pail", [(0, 7.6), (.6, 8.0), (15.6, 10.2), (16.4, 10.9), (17.2, 10.6), (16.6, 9.6), (12, 9.0)], galv, 14, "Z", caps=("flat", "flat"), sharp=30),
               P.lathe("band", [(5.2, 8.85), (5.4, 9.05), (10.6, 9.8), (10.8, 9.6)], band, 14, "Z", caps=(None, None))]
        obs.append(P.sweep("bail", [(-10.6, 0, 15), (-9.6, -7.6, 12.5), (0, -11.8, 10.4), (9.6, -7.6, 12.5), (10.6, 0, 15)], (.45, .45), P.paint("iron", size=1), sides=5))
        for i, (x, y, tilt) in enumerate(((-5.5, -3, -26), (0.5, -4.8, 6), (5.6, -2.4, 30), (-2.6, 2.6, -10), (3.4, 3, 16))):
            a = math.radians(tilt); d = Vector((math.sin(a), -.12, math.cos(a)))
            top = Vector((x, y, 14.5)) + d * rng.uniform(5.5, 8.5)
            obs += carrot("k%d" % i, tuple(top), tuple(top - d * 15), 2.7, orange, leaf, 4, 8)
        P.finish_model([P.join("carrot_pail", obs)], "carrot_pail", 512, LIGHT, samples=16)
