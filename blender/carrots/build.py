"""Carrots for the animals (Liam, Dec 26): a pail of them for the barn's shelf, one to hold, and the head that
leans in to eat it (one for each kind in KINDS; the game tints the coat, hair and nose to each animal. The centaur's
and satyr's are people: people.py).

  ONLY=pail Blender -b --factory-startup --python-exit-code 1 --python blender/carrots/build.py     (or carrot, or a head: see KINDS)

Writes godot/models/carrot_pail.glb, carrot.glb and head_<kind>.glb. Sizes in real cm. The heads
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
P.RAMPS["milk"] = ["#6c6480", "#9a90a0", "#c9bfc0", "#e9e1d8", "#f8f3ea", "#fffdf8"]
P._KIND["milk"] = "hair"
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


# Every animal's own head (Liam, Dec 29: "make all the animals look correct"). like: whose skull it starts from;
# k: its length, w and h: its width and height, against that skull.
HORSE = ([(-125, 6, 17, 38), (-106, 18, 14, 32), (-88, 27, 12.5, 27), (-74, 31, 12, 23), (-60, 26, 12, 21), (-46, 17.5, 11, 17), (-34, 10.5, 9, 13), (-23, 5.8, 7.6, 10), (-13, 2.8, 7.2, 8.7), (-5, 1.3, 7.5, 8.2), (0, .4, 6.9, 7.2), (3, -.6, 5, 5.2), (4.3, -1.2, 2.6, 3)],
         [(-62, 7, 8, 13), (-46, 0, 7, 9), (-32, -5, 5.6, 5.4), (-20, -7, 4.9, 3.7), (-10, -7.7, 4.7, 3.1), (-3, -7.5, 4.3, 3), (0, -7, 2.7, 2)])
COW = ([(-125, 2, 23, 38), (-106, 12, 19, 31), (-88, 20, 16, 25), (-74, 24, 14, 22), (-60, 20, 14, 20), (-46, 14, 12.5, 16.5), (-34, 9, 11, 12.5), (-23, 5.5, 9.8, 10.2), (-13, 3, 9.8, 9.2), (-5, 1.6, 10, 8.6), (0, .8, 9.2, 7.4), (3, .2, 7, 5.4), (4.2, 0, 4, 3)],
       [(-60, 4, 9, 11), (-46, -2, 8, 8), (-32, -5.5, 6.8, 5), (-20, -7, 6, 3.6), (-10, -7.6, 5.8, 3.1), (-3, -7.4, 5, 2.9), (0, -6.8, 3, 1.8)])
MOOSE = ([(-125, 0, 20, 36), (-106, 10, 17, 30), (-88, 18, 14, 24), (-74, 21, 12.5, 20), (-60, 18, 12.5, 18), (-46, 13, 10.5, 15), (-34, 10, 9, 12.8), (-23, 8, 8.8, 12.4), (-13, 5.6, 9.6, 13), (-5, 2.4, 10, 12.6), (0, -.2, 9.2, 11), (3.6, -2.4, 6.8, 7.6), (5, -3.4, 3.5, 4)],
         [(-60, 3, 8, 10), (-46, -3, 7, 7.4), (-32, -7, 6, 4.6), (-20, -9, 5.4, 3.4), (-12, -9.6, 5, 3), (-7, -9.4, 4, 2.6), (-4, -9, 2.6, 1.8)])
# The neck goes on down to the chest, off the edge of the screen: it used to stop in mid-air. (x, z, then this much wider and taller than its last ring)
CHEST = [(-250, -80, 9, 48), (-205, -60, 7, 42), (-176, -37, 5, 30), (-150, -15, 3, 14)]
KINDS = {
    "horse": dict(like=HORSE), "clyde": dict(like=HORSE, w=1.07, h=1.06), "donkey": dict(like=HORSE, k=.72, w=.98, h=.96), "unicorn": dict(like=HORSE, w=.95), "pegasus": dict(like=HORSE), "hippocampus": dict(like=HORSE, w=.95),
    "cow": dict(like=COW), "ox": dict(like=COW, w=1.06, h=1.04), "bison": dict(like=COW, k=.72, w=1.12, h=1.12), "buffalo": dict(like=COW, w=1.04), "minotaur": dict(like=COW, k=.66, w=1.1, h=1.08),
    "goat": dict(like=COW, k=.6, w=.6, h=.7), "reindeer": dict(like=COW, k=.7, w=.68, h=.8), "moose": dict(like=MOOSE, k=.86),
}


def head(kind):
    spec = KINDS[kind]
    k, w, h = spec.get("k", .78), spec.get("w", 1), spec.get("h", 1)      # a bit shorter than life: more of it fits on the screen
    horsey = spec["like"] is HORSE
    up, lo = [[(x, z * h, a * w, b * h) for x, z, a, b in rows] for rows in spec["like"]]
    if kind == "clyde": up = [(x, z + 1.7 * math.exp(-((x + 27) / 13) ** 2), a, b) for x, z, a, b in up]      # a heavy horse's Roman nose
    up = [(x, z * h, up[0][2] + a * w, up[0][3] + b * h) for x, z, a, b in CHEST] + up
    V = Vector
    coat = P.paint("coat", kind="hair", axis="X", size=6, base=.56, light=.24, crease=.5, grain=.2)
    skin = P.paint("coat", kind="leather", size=3, base=.5, light=.3, edge=.2, grain=.12)
    dark = P.paint("black", size=2, base=.22, light=.3)
    hair = P.paint("coat", kind="hair", axis="X", size=3, base=.55, light=.3)
    red = P.paint("red", size=1.5, base=.5, light=.3); gold = P.paint("gold", size=1, base=.55, light=.3)
    horn = P.paint("horn", size=2.5, base=.56, light=.3, crease=.4); tip = P.paint("horn", size=2, base=.2, light=.3)
    black = P.paint("iron", size=2.5, base=.4, light=.34); bone = P.paint("horn", size=3, base=.42, light=.32, crease=.5)
    body = {"coat": [], "skin": [], "hair": [], "dark": []}; jaw = {"coat": [], "skin": [], "hair": [], "own": []}

    def loft(name, rows, m, grow=0.0):
        return P.loft(name, [P.ring((x * k, 0, z), (1, 0, 0), a + grow, b + grow, 12, power=2.3) for x, z, a, b in rows], m, sharp=45)
    def cap(name, rows, x0, m, back=7):            # the bare skin over the end, a hair proud of the coat
        rows = [q for q in rows if q[0] > x0 - back]
        while len(rows) > 2 and rows[1][0] <= x0: rows = rows[1:]      # (start from the last ring before x0, or the skin folds back inside out: the moose's chin did)
        first = rows[0]; second = rows[1]; t = max(0, (x0 - first[0]) / (second[0] - first[0]))
        rows = [tuple(first[i] + (second[i] - first[i]) * t for i in range(4))] + rows[1:]
        rows = [(q[0] + .9 * j / (len(rows) - 1), *q[1:]) for j, q in enumerate(rows)]
        return loft(name, rows, m, .4)
    def on(rows, x):                               # centre and half sizes at x
        for a, b in zip(rows, rows[1:]):
            if a[0] <= x <= b[0]:
                t = (x - a[0]) / (b[0] - a[0]); return [a[i] + (b[i] - a[i]) * t for i in range(4)]
    def top(x): q = on(up, x); return q[1] + q[3]
    def skull(x, sd, up_=.0):                      # a spot on its side: up_ from -1 (under) to 1 (on top)
        q = on(up, x); return V((x * k, sd * q[2] * (1 - abs(up_) ** 2.3) ** (1 / 2.3), q[1] + q[3] * up_))
    def ear(x, sd, up_, way, long, wide, face, bend=(0, 0, 0), tag="coat"):
        """a leaf-shaped ear, its hollow showing toward `face`"""
        a = skull(x, sd, up_) - V((0, sd * 1.5, 1)); d = V(way).normalized() * long; f = V(face).normalized(); b = V(bend)
        path = [a, a + d * .22 + b * .1, a + d * .55 + b * .4, a + d * .84 + b * .8, a + d + b]
        body[tag].append(P.sweep("ear", path, [(wide * .55, wide * .5), (wide * .92, wide * .5), (wide, wide * .42), (wide * .56, wide * .3), (.25, .2)], coat if tag == "coat" else hair, 8, up=f))
        body["skin"].append(P.sweep("inear", [p + f * wide * .3 for p in path[1:4]], [(wide * .45, wide * .26), (wide * .66, wide * .28), (wide * .26, wide * .1)], skin, 6, up=f))
    def curved(pts, r0, r1, m, end=None, ridges=0, flat=1.0, n=13):
        """a horn through these points, thick to thin; its last fifth in another colour; ridges: how bumpy"""
        pts = [V(p) for p in pts]; out = []
        for i in range(n):
            t = i / (n - 1) * (len(pts) - 1); q = min(int(t), len(pts) - 2); u = t - q
            p0, p1, p2, p3 = pts[max(q - 1, 0)], pts[q], pts[q + 1], pts[min(q + 2, len(pts) - 1)]
            out.append(.5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (3 * p1 - p0 - 3 * p2 + p3) * u ** 3))
        r = [(r0 + (r1 - r0) * (i / (n - 1)) ** 1.2) * (1 + ridges * (i % 2) * (i < n - 3)) for i in range(n)]
        cut = n - 4 if end else n - 1
        obs = [P.sweep("horn", out[:cut + 1], [(q, q * flat) for q in r[:cut + 1]], m, 8)]
        if end: obs.append(P.sweep("horntip", out[cut:], [(q * 1.02, q * flat * 1.02) for q in r[cut:]], end, 8))
        return obs
    def locks(tag, spots, wide, thick, m=hair):    # chunks of hair: [(from, middle, end), ...]
        for a, b, c in spots:
            a, b, c = V(a), V(b), V(c)
            (jaw if tag == "jaw" else body)["hair"].append(P.sweep("lock", [a, (a + b) / 2 + (b - (a + c) / 2) * .4, b, c], [(wide * .7, thick), (wide, thick * 1.1), (wide * .85, thick * .9), (wide * .15, thick * .3)], m, 6, up=(1, 0, .15) if abs((c - a).z) > abs((c - a).x) * 1.6 else (0, 0, 1)))

    nose = {"goat": -5, "reindeer": -4, "moose": -3, "bison": -9, "buffalo": -8}.get(kind, -9 if horsey else -7)
    body["coat"].append(loft("skull", up, coat)); body["skin"].append(cap("nose", up, nose, skin))
    jaw["coat"].append(loft("jawbone", lo, coat)); jaw["skin"].append(cap("chin", lo, -6, skin))
    own = body["own"] = []
    if kind == "clyde":                            # the white face of a Clydesdale: a broad blaze, widest over the muzzle, and a white chin
        white = P.paint("milk", kind="hair", axis="X", size=6, base=.5, light=.26, crease=.35, edge=.1, grain=.12)
        def patch(name, rows, edge, x0, x1, sign=1):
            """white laid over the coat from x0 to x1. edge: how far down each side it reaches, as (x, up_) like skull()'s"""
            rings = []
            for i in range(29):
                x = x0 + (x1 - x0) * i / 28; q = on(rows, x)
                e0 = next(a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]) for a, b in zip(edge, edge[1:]) if a[0] <= x <= b[0]) + .05 * math.sin(i * 2.1)
                t0 = math.acos(max(-1, min(1, e0))); out = []
                for g in (.55, -.8):               # the outside, its edges tucked in, then back along the inside
                    arc = []
                    for j in range(13):
                        t = t0 * (j / 6 - 1); tuck = -.5 if j in (0, 12) else g
                        s_, c_ = math.sin(t), math.cos(t); s_ = math.copysign(abs(s_) ** (2 / 2.3), s_); c_ = math.copysign(abs(c_) ** (2 / 2.3), c_)
                        arc.append((x * k, s_ * (q[2] + tuck), q[1] + sign * c_ * (q[3] + tuck)))
                    out += arc if g > 0 else arc[::-1][1:-1]
                rings.append(out)
            return P.loft(name, rings, white, ("flat", "flat"), sharp=50)
        own.append(patch("blaze", up, [(-73, .97), (-64, .84), (-55, .74), (-46, .70), (-40, .5), (-34, .25), (-28, .05), (-21, -.25), (-15, -.7), (-7, -.95)], -72.5, -7.2))
        jaw["own"].append(patch("whitechin", lo, [(-27, .55), (-22, .1), (-16, -.4), (-5, -.9)], -26, -5.2, -1))
    e = min(1.0, (w + h) / 2 + .08)
    for sd in (-1, 1):
        if horsey: body["coat"].append(ellipsoid("cheek", (-57 * k, sd * 6.6 * w, 11 * h), (15 * k, 6.6 * w, 15 * h), coat, 14))
        # the nostril: a dark comma with a raised lip
        q = on(up, -.5); nx, nz, ny = -.2, q[1] + q[3] * .32, sd * (q[2] - .7)
        body["skin"].append(ellipsoid("lip", (nx - .3, ny - sd * .5, nz + .35), (2.6 * e, 1.0, 1.9 * e), skin, tilt=38))
        body["dark"].append(ellipsoid("nostril", (nx, ny + sd * .35, nz), (1.9 * e, .8, 1.15 * e), dark, tilt=38))
        # the eye: a dark ball under a heavy lid, with a glint
        q = on(up, -47); ex, ey, ez = -47 * k, sd * (q[2] - 1.2), q[1] + q[3] * .4
        if kind == "goat":                         # yellow, with a goat's flat pupil
            own.append(ellipsoid("eye", (ex, ey, ez), (2.9, 1.9, 2.6), P.paint("gold", size=2, base=.5)))
            body["dark"].append(ellipsoid("pupil", (ex, ey + sd * 1.5, ez), (1.9, .7, .75), dark))
        else: body["dark"].append(ellipsoid("eye", (ex, ey, ez), (3.1 * e, 2.0, 2.9 * e), dark))
        own.append(ellipsoid("glint", (ex + 1.0, ey + sd * 1.8, ez + 1.1), (.8, .5, .8), P.paint("cream", base=.95)))
        body["coat"].append(P.sweep("lid", [(ex + 4.3 * e * math.cos(q), ey + sd * (.4 + 1.3 * math.sin(q)), ez + 3.3 * e * math.sin(q)) for q in (math.pi * j / 7 for j in range(8))], (.9, .8), coat, sides=6))
        if kind == "minotaur": body["hair"].append(P.sweep("brow", [(ex - 6, ey + sd * .6, ez + 5), (ex, ey + sd * 2.2, ez + 5.2), (ex + 6.5, ey + sd * .8, ez + 1.8)], [(1.2, 1), (2, 1.7), (.8, .7)], hair, 6))

        # ears
        if kind in ("horse", "clyde", "pegasus", "unicorn"): ear(-69, sd, .8, (.14, sd * .2, 1), 17, 4.0, (.9, sd * .55, .1), (2, -sd * 1.5, 0))
        elif kind == "donkey": ear(-69, sd, .78, (-.12, sd * .34, 1), 33, 5.0, (.9, sd * .5, .1), (2.5, -sd * 3, 0))
        elif kind == "hippocampus":                # webbed fins, three spines each
            a = skull(-68, sd, .6); tips = [a + V(v) for v in ((-4, sd * 9, 19), (-11, sd * 14, 14), (-16, sd * 15, 5))]
            web = [a + V((3, 0, 3)), tips[0], (tips[0] + tips[1]) / 2 * .8 + a * .2, tips[1], (tips[1] + tips[2]) / 2 * .8 + a * .2, tips[2], a + V((-5, 0, -4))]
            body["hair"].append(P.loft("fin", [[tuple(p + V((d, sd * d * -.5, 0))) for p in web] for d in (-.45, .45)], hair, ("flat", "flat"), sharp=20))
            for t in tips: body["coat"].append(P.sweep("spine", [a, (a + t) / 2 + V((1, 0, .5)), t], [(1.3, 1.3), (.9, .9), (.3, .3)], coat, 5))
        elif kind == "goat": ear(-66, sd, .45, (-.2, sd, -.12), 17, 3.2, (.8, sd * .1, .3), (2, 0, -3))
        elif kind == "reindeer": ear(-68, sd, .6, (-.35, sd, .35), 13, 3.6, (.9, sd * .1, .1))
        elif kind == "moose": ear(-70, sd, .72, (-.5, sd, .7), 21, 5.0, (.9, sd * .1, 0))
        elif kind == "bison": ear(-64, sd, .1, (-.5, sd, -.15), 13, 3.6, (.8, 0, .3))
        else: ear(-65, sd, .42, (-.35, sd, -.02 if kind != "buffalo" else -.2), 21, 5.0, (.85, 0, .25), (0, 0, -3), "hair" if kind == "cow" else "coat")

        # horns and antlers
        b = lambda x, u: skull(x, sd, u) - V((0, sd * 1.5, .6))
        if kind == "cow": a = b(-66, .8); own += curved([a, a + V((0, sd * 7, 3)), a + V((3, sd * 11, 9)), a + V((5, sd * 9.5, 15))], 2.7, .5, horn, tip)
        if kind == "ox": a = b(-66, .78); own += curved([a, a + V((0, sd * 12, 2)), a + V((4, sd * 24, 9)), a + V((7, sd * 28, 21)), a + V((5, sd * 26, 29))], 3.8, .5, horn, tip)
        if kind == "bison": a = b(-62, .55); own += curved([a, a + V((0, sd * 9, 0)), a + V((2, sd * 14, 7)), a + V((3, sd * 11, 16))], 3.9, .5, black, tip)
        if kind == "buffalo": a = b(-64, .8); own += curved([a - V((0, sd * 5, 0)), a + V((-3, sd * 9, 0)), a + V((-11, sd * 23, -3)), a + V((-18, sd * 29, 6)), a + V((-19, sd * 24, 17))], 5.4, .6, black, ridges=.1, flat=.66, n=16)
        if kind == "minotaur": a = b(-62, .74); own += curved([a, a + V((1, sd * 12, 0)), a + V((9, sd * 19, 5)), a + V((17, sd * 17, 15)), a + V((20, sd * 13, 22))], 4.3, .5, horn, tip, ridges=.05)
        if kind == "goat": a = b(-60, .86); own += curved([a, a + V((-1, sd * 1.5, 10)), a + V((-9, sd * 4, 18)), a + V((-20, sd * 7, 18)), a + V((-27, sd * 10, 11))], 2.9, .5, bone, ridges=.16, n=17)
        if kind == "reindeer":
            a = b(-65, .84); beam = [a, a + V((-7, sd * 5, 9)), a + V((-13, sd * 13, 19)), a + V((-9, sd * 18, 31)), a + V((1, sd * 17, 41))]
            own += curved(beam, 1.9, .8, bone, n=15)
            for p, t in ((.4, (13, sd * 1, 7)), (1.2, (12, sd * 2, 8)), (2.6, (-8, sd * 3, 7)), (3.3, (-7, sd * 4, 8)), (3.7, (9, sd * -1, 5))):
                i = int(p); q = beam[i].lerp(beam[i + 1], p - i); t = V(t); own.append(P.sweep("tine", [q, q + t * .55 + V((0, 0, -.8)), q + t + V((0, 0, 2))], [(1.3, 1.3), (1.0, 1.0), (.3, .3)], bone, 6))
        if kind == "moose":                        # wide open palms, with fingers
            a = b(-66, .72); rim = [(-1, -2.4), (9, -1.6), (17, -1), (30, -3), (31, .4), (25, 4), (39, 6), (40, 9.4), (29.5, 12.4), (43, 19), (43, 22.4), (31, 21), (41, 33), (39.4, 36), (28, 29), (31, 42), (27.6, 43.6), (21, 32), (17, 39), (14, 38), (14.5, 25), (11, 14), (5, 4), (-1, 2.4)]
            slab = P.prism("palm", [(sd * y, z) for y, z in rim][::sd], 2.6, bone, plane="YZ", bevel=.7)
            slab.data.transform(Matrix.Translation(a * P.CM) @ Matrix.Rotation(math.radians(-14), 4, "Y") @ Matrix.Rotation(math.radians(sd * 16), 4, "Z")); own.append(slab)
            own.append(P.sweep("beam", [a, a + V((-.3, sd * 9, 1))], [(2.6, 2.6), (2.3, 2.3)], bone, 8))

    z = top
    if horsey and kind != "hippocampus":           # a forelock over the brow, and a mane down the neck on your side
        stiff = kind == "donkey"
        if not stiff: locks("head", [((x * k, -1 - i % 3, z(x) - 1), ((x + 7) * k, -4.5 - i % 3, z(x + 7) + 1.4), ((x + 17) * k, -5.5 - i % 2 * 2, z(x + 17) + .4)) for i, x in enumerate((-72, -68, -65, -62))], 3.4, 1.7)
        for i in range(11):
            x = -122 + i * 4.8; g = 7 if stiff else 21 - (i % 3) * 3
            if stiff: locks("head", [((x * k, 0, z(x) - 2), ((x + 1) * k, 0, z(x) + 4), ((x + 3) * k, 0, z(x) + g + 1))], 3.2, 2.2)
            else: locks("head", [((x * k, 1, z(x) - .5), ((x - 1) * k, -on(up, x)[2] * .86, z(x) - g * .42), ((x - 5 + (4 if kind == "pegasus" else 0)) * k, -on(up, x)[2] - 1.6, z(x) - g * 1.15))], 3.6, 1.7)
    if kind == "hippocampus":                      # one tall crest of fin from brow to back
        xs = [-54, -62, -72, -84, -98, -112, -124]; hi = [2, 12, 10, 14, 11, 14, 8]; out = []
        for i, x in enumerate(xs):
            out.append(V((x * k - 3, 0, z(x) + hi[i])))
            if i < len(xs) - 1: m = (x + xs[i + 1]) / 2; out.append(V((m * k - 2, 0, z(m) + min(hi[i], hi[i + 1]) * .55)))
        foot = [V((x * k, 0, z(x) - 2)) for x in reversed(xs)]
        body["hair"].append(P.loft("crest", [[tuple(p + V((0, d, 0))) for p in out + foot] for d in (-.7, .7)], hair, ("flat", "flat"), sharp=20))
        for i, x in enumerate(xs): body["coat"].append(P.sweep("ray", [(x * k, 0, z(x) - 1), out[i * 2] + V((0, 0, .5))], [(1.1, 1.3), (.3, .4)], coat, 5))
        for sd in (-1, 1):                         # gills
            for i in range(3): x = -80 - i * 6; q = on(up, x); body["skin"].append(P.sweep("gill", [(x * k, sd * q[2] * .93, q[1] + q[3] * .32), ((x - 3) * k, sd * (q[2] + .35), q[1]), (x * k, sd * q[2] * .93, q[1] - q[3] * .32)], [(.4, .4), (1.0, .8), (.4, .4)], skin, 5))
    if kind == "unicorn":                          # the horn: ivory and gold, twisted
        a = V((-55 * k, 0, z(-55) - 2)); d = V((.62, 0, 1)).normalized(); s_, u_ = V((0, 1, 0)), d.cross(V((0, 1, 0)))
        own.append(P.sweep("uhorn", [a, a + d * 14, a + d * 29], [(2.5, 2.5), (1.6, 1.6), (.25, .25)], P.paint("cream", size=3, base=.6, light=.3), 9))
        own.append(P.sweep("twist", [a + d * t + (s_ * math.cos(t * .95) + u_ * math.sin(t * .95)) * (2.45 - t * .078) for t in [q * .75 for q in range(37)]], [(.5 - q * .009,) * 2 for q in range(37)], gold, 5))
        own.append(P.lathe("ring", [(-.8, 2.7), (.2, 3.1), (1.2, 2.6)], gold, 10, "Z", centre=tuple(a + V((.6, 0, 2.2)))))
    if kind == "cow":                              # a dark patch over the near eye, a tuft on top
        q = on(up, -50); body["hair"].append(ellipsoid("patch", (-51 * k, -q[2] + 4.6, q[1] + q[3] * .34), (10.5, 5.2, 9.4), hair, 14))
        body["dark"][1].data.transform(Matrix.Translation(V((0, -.7, 0)) * P.CM))
    if kind in ("cow", "ox", "buffalo", "minotaur"):
        locks("head", [(((-70 + i) * k, y, z(-70) - 1.5), ((-62 + i % 2 * 2) * k, y * 1.15, z(-62) + 2.6), ((-53 + i % 3 * 2) * k, y * 1.3, z(-54) + .6)) for i, y in enumerate((-5.5, -2, 1.6, 5))], 2.8, 1.7)
    if kind == "bison":                            # a great woolly hat and beard
        for i in range(30):
            x, y = -72 + (i % 6) * 4.6, (-1 + 2 * ((i * 7) % 11) / 10) * 11; q = on(up, x); g = q[1] + q[3] * (1 - abs(y / 15) ** 2.3) ** (1 / 2.3)
            body["hair"].append(ellipsoid("wool", (x * k, y, g + .4), (5, 4.4, 3.6), hair, 7))
        for sd in (-1, 1): locks("head", [((x * k, sd * (on(up, x)[2] - 1), on(up, x)[1] + dz), ((x - 2) * k, sd * (on(up, x)[2] + 2.6), on(up, x)[1] + dz - 9), ((x - 1) * k, sd * (on(up, x)[2] + 1), on(up, x)[1] + dz - 19)) for x in (-122, -112, -102, -92, -82, -73) for dz in (20, 4, -12)], 5.2, 2.6)
        locks("jaw", [((x * k, y, on(lo, x)[1] - on(lo, x)[3] + 1.5), ((x - 2) * k, y * 1.1, on(lo, x)[1] - 14), ((x - 1) * k, y * .6, on(lo, x)[1] - 25 - i % 2 * 4)) for i, (x, y) in enumerate(((-14, 0), (-22, -4), (-22, 4), (-31, -5), (-31, 5), (-40, -5), (-40, 5), (-30, 0)))], 3.6, 2.4)
    if kind == "goat":
        locks("jaw", [((x * k, y, on(lo, x)[1] - 1), ((x - 3) * k, y * 1.1, on(lo, x)[1] - 9), ((x + 1) * k, y * .3, on(lo, x)[1] - 18 - i % 2 * 3)) for i, (x, y) in enumerate(((-9, 0), (-14, -2), (-14, 2), (-19, 0)))], 2.4, 1.8)
        locks("head", [((-70 * k, y, z(-70) - 1), (-60 * k, y, z(-60) + 1.8), (-50 * k, y * 1.2, z(-50) + .5)) for y in (-3, 0, 3)], 2.2, 1.4)
    if kind == "reindeer":                         # a pale ruff
        for sd in (-1, 1): locks("head", [((x * k, sd * (on(up, x)[2] * .9), on(up, x)[1] + dz), ((x - 1) * k, sd * (on(up, x)[2] + 1.6), on(up, x)[1] + dz - 9), ((x + 1) * k, sd * (on(up, x)[2] * .9), on(up, x)[1] + dz - 19)) for x in (-121, -112, -103, -94, -86) for dz in (10, -4, -16)], 4.2, 1.9)
    if kind == "moose": locks("jaw", [((x * k, y, on(lo, x)[1]), ((x - 1) * k, y, on(lo, x)[1] - 15), ((x + 1) * k, 0, on(lo, x)[1] - 27 - i % 2 * 4)) for i, (x, y) in enumerate(((-48, 0), (-44, -1.6), (-52, 1.6)))], 3.4, 2.6)
    if kind == "minotaur":                         # a brass ring through his nose, and a shaggy neck
        own.append(P.loft("ring", [P.ring((4.6 + 1.2 * math.sin(q), 3.6 * math.cos(q), -3.2 + 3.6 * math.sin(q)), (-1.2 * math.cos(q), 3.6 * math.sin(q), -3.6 * math.cos(q)), .6, .6, 6, up=(1, 0, 0)) for q in [2 * math.pi * i / 14 for i in range(14)]], gold, closed=True))
        for sd in (-1, 1): locks("head", [((x * k, sd * (on(up, x)[2] - 1), on(up, x)[1] + dz), ((x - 1) * k, sd * (on(up, x)[2] + 2), on(up, x)[1] + dz - 9), ((x + 1) * k, sd * (on(up, x)[2] + 1), on(up, x)[1] + dz - 18)) for x in (-104, -94, -84, -75) for dz in (14, 0, -12)], 4.6, 2.2)
    if kind in ("horse", "clyde", "pegasus", "donkey"):     # a halter: red, and gold for the one with wings
        strap = P.paint("gold", size=2, base=.44, light=.3) if kind == "pegasus" else (P.paint("teal", size=1.5, base=.5, light=.3) if kind == "donkey" else red)
        c = on(up, -29); l = on(lo, -29); hi, bot = c[1] + c[3], l[1] - l[3]
        ring = P.ring((-29 * k, 0, (hi + bot) / 2), (1, 0, .12), max(c[2], l[2]) + .9, (hi - bot) / 2 + .8, 14, power=2.3)
        own.append(P.loft("noseband", [P.ring(p, V(ring[(q + 1) % 14]) - V(ring[q - 1]), .5, 1.25, 4, up=(1, 0, 0)) for q, p in enumerate(ring)], strap, closed=True))
        for sd in (-1, 1):
            by = sd * (on(up, -29)[2] + 1.2)
            own.append(P.sweep("cheekstrap", [(-30 * k, by, 5 * h), (-45 * k, sd * (on(up, -45)[2] + 2.2), 8 * h), (-60 * k, sd * 14.4 * w, 14 * h), (-72 * k, sd * 13.4 * w, 26 * h), (-75 * k, sd * 11 * w, 40 * h)], [(1.2, .5)] * 5, strap, sides=4))
            own.append(ellipsoid("buckle", (-29.6 * k, by + sd * .3, 5 * h), (2.1, .9, 2.1), gold, 8))
    for q in sum(jaw.values(), []):                 # hinged at the back of the cheek
        q.data.transform(Matrix.Translation(Vector((44 * k, 0, 0)) * P.CM))
    return {a: b for a, b in body.items() if b}, {a: b for a, b in jaw.items() if b}, (-44 * k, 0, 0)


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
    P.finish_model(out, name, 768, LIGHT, samples=12)      # (the long necks take up more of the picture)


P.reset()
only = os.environ.get("ONLY", "carrot")
if only in KINDS:
    two_tone("head_" + only, *head(only))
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
