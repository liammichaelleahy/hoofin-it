"""Each act's last pick: the hoof grinder (act 1), the steam plow (act 2) and the trident (act 3).

  Blender -b --factory-startup --python-exit-code 1 --python blender/hoof_grinder/build.py [-- <model name>]

Writes godot/models/hoof_grinder.glb, steam_plow.glb and trident.glb. The origin is the front of the disc's
rim (the trident's middle point). The grinder is held turned over (Liam), so its underside, -Z, faces you:
the steel head sits on top of the gold disc. The other two show their top, +Z.
The game spins "disc" about its own Z and hangs "washer" on it; on the trident it spins the "gem" (barn/picks.gd).
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H


def cog(name, r, r_in, teeth, thick, mat, centre, rake=0.0, bevel=0.18):
    """A flat wheel with teeth: each one steps out to r, then slopes back in to r_in"""
    pts = []
    for k in range(teeth):
        for f, q in ((0.0, r_in), (0.12 + rake, r), (0.62, r)):
            a = 2 * math.pi * (k + f) / teeth - math.pi / 2 - 2 * math.pi * 0.37 / teeth
            pts.append((q * math.cos(a), q * math.sin(a)))
    ob = P.prism(name, pts, thick, mat, plane="XY", at=centre, bevel=bevel)
    return ob


def hoof_grinder():
    """A gold grit disc under a right-angle steel head, a stepped steel neck, and a wooden motor grip"""
    R = 4.1
    C = (0, R, 0)
    disc = cog("disc", R, R - 0.62, 9, 0.95, P.paint("grit", size=0.9, base=0.52, light=0.24, grain=0.55, scale=1.6), C)
    washer = P.lathe("washer", [(0.3, 1.5), (0.75, 1.5), (0.8, 0.75), (1.25, 0.7)], P.paint("steel", size=0.8), sides=8, axis="Z", centre=C)
    zh = -2.0                                       # the height of the neck and grip
    head = P.lathe("head", [(-0.4, 1.7), (-0.75, 2.15), (-2.7, 2.15), (-3.3, 1.75), (-3.55, 1.0)], P.paint("steel", size=1.5, base=0.5, light=0.38), sides=8, axis="Z", centre=C)
    cap = P.lathe("cap", [(-3.4, 0.8), (-3.75, 0.8), (-3.95, 0.5)], P.paint("brass", size=0.6, base=0.62), sides=6, axis="Z", centre=C)
    # a half guard round the back left of the disc, so gold shows at the front and right
    arc, n = [], 7
    for k in range(n):
        a = math.radians(62 + 128 * k / (n - 1))
        c, s = math.cos(a), math.sin(a)
        q = lambda r, z: (r * c, R + r * s, z)
        arc.append([q(R + 0.75, -0.95), q(R + 0.75, 0.55), q(R + 0.3, 0.55), q(R + 0.3, -0.6), q(1.9, -0.6), q(1.9, -0.95)])
    guard = P.loft("guard", arc, P.paint("steel_dark", size=1.0, base=0.6, light=0.34, edge=0.7), caps=("flat", "flat"))
    nose = P.lathe("nose", [(R + 1.2, 1.35), (R + 2.6, 1.35), (R + 3.1, 1.15), (R + 4.6, 1.15), (R + 5.0, 1.6), (R + 6.8, 1.75), (R + 7.3, 1.95), (R + 8.2, 1.95)],
                   P.paint("steel", size=1.4, base=0.48, light=0.36), sides=8, centre=(0, 0, zh))
    y0 = R + 7.6
    L = 13.0
    prof = [(0, 1.85, 1.85), (0.05, 2.1, 2.1), (0.35, 2.0, 2.05), (0.7, 2.2, 2.25), (0.93, 2.2, 2.25), (1.0, 1.75, 1.8)]
    grip = H.handle("handle", [(y0 + t * L, x, z, zh) for t, x, z in prof], P.paint("wood", size=1.8))
    bands = P.join("bands", [P.lathe("b%d" % k, [(a, 1.9), (a + 0.12, r), (a + w - 0.12, r), (a + w, 1.9)], P.paint("brass", size=1.0, base=0.56), sides=8, centre=(0, 0, zh))
                             for k, (a, w, r) in enumerate([(y0 - 0.3, 1.0, 2.35), (y0 + L - 1.3, 0.95, 2.45)])])
    # the trigger paddle runs along the side that ends up on top in your hand
    lever = P.sweep("lever", [(1.75, y0 + 9.6, zh - 0.2), (2.6, y0 + 9.0, zh - 0.2), (2.95, y0 + 5.2, zh - 0.2), (3.35, y0 + 2.0, zh - 0.2), (3.0, y0 + 1.2, zh - 0.2)],
                    [(0.28, 0.6), (0.3, 0.68), (0.32, 0.72), (0.32, 0.72), (0.25, 0.6)], P.paint("steel_dark", size=0.7, base=0.6, light=0.34), power=5)
    cord = P.lathe("cord", [(y0 + L - 0.3, 1.0), (y0 + L + 0.7, 1.0), (y0 + L + 0.9, 0.7), (y0 + L + 2.4, 0.55)], P.paint("black", size=0.8, base=0.55), sides=6, centre=(0, 0, zh))
    obs = [disc, washer, head, cap, guard, nose, grip, bands, lever, cord]
    H.done(obs, "hoof_grinder", H.LIGHT_UNDER, [("washer", "disc"), ("head", "disc"), ("cap", "head"), ("guard", "head"), ("nose", "head"), ("handle", "nose"),
           ("bands", "handle"), ("lever", "handle"), ("cord", "handle")], note="act 1", spin=[(disc, C)], folder=HERE)


def steam_plow():
    """A little copper boiler that drives a toothed iron wheel: chimney, brass bands and a pressure gauge"""
    R = 4.4
    C = (0, R, 0)
    disc = cog("disc", R, R - 0.95, 8, 1.0, P.paint("steel", size=1.0, base=0.42, light=0.34, edge=0.7), C, rake=0.1)
    washer = P.join("washer", [P.lathe("w", [(0.3, 2.2), (0.85, 2.2), (1.05, 1.9), (1.05, 1.0), (1.6, 0.9), (1.75, 0.5)], P.paint("brass", size=0.9, base=0.52), sides=8, axis="Z", centre=C)]
                    + [P.lathe("h%d" % k, [(0.9, 0.38), (1.35, 0.38), (1.45, 0.2)], P.paint("iron", size=0.5, base=0.35), sides=6, axis="Z",
                               centre=(1.5 * math.cos(q), R + 1.5 * math.sin(q), 0)) for k, q in enumerate([math.pi * (0.25 + 0.5 * j) for j in range(4)])])
    fork = [P.sweep("f%d" % s, [(s * 0.0, R - 0.4, s * 1.95), (0, R + 2.0, s * 1.95), (0, R + 5.6, s * 1.95), (0, R + 6.9, s * 1.2)], [(0.85, 0.3), (0.95, 0.36), (1.0, 0.4), (1.2, 0.6)],
                    P.paint("iron", size=0.8, base=0.6, light=0.34), power=5) for s in (-1, 1)]
    axle = P.lathe("axle", [(-2.4, 0.5), (-2.2, 0.7), (2.35, 0.7), (2.55, 0.45)], P.paint("brass", size=0.6, base=0.66), sides=6, axis="Z", centre=C)
    fork = P.join("fork", fork)
    b0 = R + 5.9
    boiler = P.lathe("boiler", [(b0, 1.7), (b0 + 0.5, 2.6), (b0 + 1.0, 2.95), (b0 + 7.0, 2.95), (b0 + 7.5, 2.6), (b0 + 7.9, 1.8)], P.paint("copper", size=1.9, base=0.46, light=0.36), sides=8)
    bands = P.join("bands", [P.lathe("b%d" % k, [(a, 2.9), (a + 0.1, 3.25), (a + 0.75, 3.25), (a + 0.85, 2.9)], P.paint("brass", size=1.0, base=0.58), sides=8) for k, a in enumerate((b0 + 0.8, b0 + 3.6, b0 + 6.4))])
    stack = P.lathe("chimney", [(2.2, 1.0), (4.6, 0.85), (4.9, 1.35), (6.0, 1.5), (6.1, 1.0), (5.5, 0.9)], P.paint("iron", size=0.9, base=0.52, light=0.36), sides=8, axis="X", centre=(0, b0 + 2.6, 0))
    stack.data.transform(__import__("mathutils").Matrix.Scale(-1, 4, (1, 0, 0)))
    stack.data.flip_normals()
    gauge = P.join("gauge", [P.lathe("g", [(2.6, 1.25), (3.55, 1.3), (3.7, 1.1)], P.paint("brass", size=0.8, base=0.6), sides=8, axis="Z", centre=(0, b0 + 5.45, 0)),
                             P.lathe("dial", [(3.6, 1.0), (3.76, 1.0)], P.paint("cream", size=0.8, base=0.75), sides=8, axis="Z", centre=(0, b0 + 5.45, 0)),
                             P.box("needle", (0.3, 1.25, 0.14), P.paint("red", base=0.5), at=(0.15, b0 + 5.25, 3.82), rot=(0, 0, 35))])
    grip = H.wood_grip(b0 + 8.4, 10.0, 0.0, "wood_dark", "iron", "brass", turned=True, fat=1.16, curve=0.0)
    obs = [disc, washer, fork, axle, boiler, bands, stack, gauge] + grip
    H.done(obs, "steam_plow", H.LIGHT_Y, [("washer", "disc"), ("axle", "disc"), ("fork", "axle"), ("fork", "boiler"), ("bands", "boiler"), ("chimney", "boiler"),
           ("gauge", "boiler"), ("collar", "boiler"), ("collar", "handle")], note="act 2: clears every layer", spin=[(disc, C)], folder=HERE)


def trident():
    """Three gold prongs with barbs, a teal gem, a marble shaft bound in gold"""
    def prong(name, pts, w):
        return P.sweep(name, pts, w, P.paint("gold", size=0.7, base=0.5, light=0.36, edge=0.5), sides=6, power=2.6)
    mid = prong("prong_mid", [(0, 1.9, 0), (0, 3.6, 0), (0, 10.2, 0)], [(1.0, 0.45), (0.55, 0.5), (0.62, 0.6)])
    side = []
    for s in (-1, 1):
        side.append(prong("prong_%s" % ("r" if s > 0 else "l"), [(s * 4.0, 3.2, 0), (s * 3.95, 5.0, 0), (s * 3.6, 7.2, 0), (s * 2.5, 9.0, 0), (s * 0.9, 9.8, 0), (0, 9.9, 0)],
                          [(0.95, 0.42), (0.5, 0.48), (0.6, 0.55), (0.72, 0.6), (0.75, 0.62), (0.6, 0.6)]))
    def point(name, x, y0, y1, w):        # a barbed spear head
        out = [(x, y0), (x + w, y1 - 0.75), (x + w * 0.42, y1), (x - w * 0.42, y1), (x - w, y1 - 0.75)]
        return P.prism(name, out, 0.85, P.paint("gold", size=0.6, base=0.74, light=0.24), plane="XY", bevel=0.26)
    heads = P.join("points", [point("p0", 0, 0, 3.1, 1.35), point("p1", 4.0, 1.5, 4.3, 1.2), point("p2", -4.0, 1.5, 4.3, 1.2)])
    socket = P.lathe("socket", [(9.0, 1.0), (9.4, 1.6), (10.8, 1.6), (11.3, 1.15), (12.6, 1.05), (12.9, 1.45), (13.6, 1.45), (13.8, 1.1)], P.paint("gold", size=1.0, base=0.5, light=0.36), sides=8)
    gem = P.lathe("gem", [(1.2, 0.9), (1.75, 0.95), (2.2, 0.45)], P.paint("teal", size=0.6, base=0.66), sides=6, axis="Z", centre=(0, 10.1, 0))
    shaft = P.lathe("handle", [(13.4, 1.0), (13.8, 1.2), (17.5, 1.1), (24.5, 1.15), (25.0, 1.0)], P.paint("marble", size=1.2, grain=0.4, base=0.5), sides=8)
    bands = P.join("bands", [P.lathe("b%d" % k, [(a, 1.1), (a + 0.1, 1.42), (a + 0.6, 1.42), (a + 0.7, 1.1)], P.paint("gold", size=0.8, base=0.56), sides=8) for k, a in enumerate((17.2, 18.2, 21.6, 22.6))])
    pommel = P.lathe("pommel", [(24.6, 1.1), (24.9, 1.6), (25.7, 1.6), (26.1, 1.0), (27.4, 0.35)], P.paint("gold", size=1.0, base=0.56), sides=8)
    obs = [mid] + side + [heads, socket, gem, shaft, bands, pommel]
    H.done(obs, "trident", H.LIGHT_Y, [("points", "prong_mid"), ("prong_l", "socket"), ("prong_r", "socket"), ("prong_mid", "socket"), ("gem", "socket"), ("socket", "handle"),
           ("bands", "handle"), ("pommel", "handle")], note="act 3: clears every layer", spin=[(gem, (0, 10.1, 0))], folder=HERE)


for name in H.wanted(["hoof_grinder", "steam_plow", "trident"]):
    P.reset()
    globals()[name]()
