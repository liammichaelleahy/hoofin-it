"""The centaur's and the satyr's heads. Like the animals they lean in from the left of the screen, side on, looking to
the right and a little up at the carrot, with no body to see (Liam, Dec 30). A big head on a neck of ordinary length:
Liam saw long ones and said "Ew! Way too long". The neck runs off the edge of the screen, which carrots.gd keeps close
behind them. The heads are made with the family's kit (blender/family_people/build.py), painted faces and all.

  Blender -b --factory-startup --python-exit-code 1 --python blender/carrots/people.py -- centaur satyr

Writes godot/models/head_centaur.glb and head_satyr.glb. Built facing -Y like the family, then turned (lean()) so the
files are just like the animals' heads: facing +X, the lips at the origin, "jaw" its own piece (the lower lip and the
beard) hinged at its origin. Three faces in the picture, like the family's: eyes open, a blink, and mouth open.
"""
import importlib.util, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
spec = importlib.util.spec_from_file_location("family", os.path.join(HERE, "..", "family_people", "build.py"))
F = importlib.util.module_from_spec(spec); spec.loader.exec_module(F)
import numpy as np
from mathutils import Matrix, Vector
import handpaint as H
V = Vector

TAN = ["#4c2234", "#7c3d3c", "#a95f47", "#cc8558", "#e6ab78", "#f8d3a2"]
RUDDY = ["#58263a", "#8c4242", "#ba6a50", "#dc9266", "#f2b98c", "#ffdcb2"]
CHESTNUT = ["#210f1e", "#421c22", "#6b2f26", "#934a2c", "#bb6c38", "#e39a58"]
CURLS = ["#1c1420", "#352428", "#54382f", "#765040", "#9a7052", "#c49c74"]
LIP = ["#5a2430", "#8a3c40", "#b85c54", "#d67c6a", "#eea088", "#ffc8ae"]
LEAF = ["#16302e", "#24553a", "#3c7c42", "#62a24a", "#98c65e", "#d2e88a"]


TILT = 13                        # how far the nose is tipped up
MOUTH = 4.7                      # the mouth's height above the chin (and where z = 0 is while building)


def lean(hd):
    """The move from how it's built (upright, facing -Y) to how the game wants it: facing +X, nose up, lips at the origin"""
    lips = hd.point(0, MOUTH, .8)
    return Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(math.radians(-TILT), 4, "X") @ Matrix.Translation(-lips)


def neck(hd, r):
    """An ordinary neck, down and back from under the skull and off the left of the screen. Only its first 15 cm or so
    are ever seen; the rest is there so its end never is. Its path is in the finished picture's cm: x along the
    screen, z up, the lips at 0"""
    back = lean(hd).inverted()
    path = [(-11, 5), (-16, 1), (-22, -3.4), (-29, -7.6), (-37, -11.4), (-46, -15), (-60, -20), (-76, -25)]
    wide = [.98, .96, .95, .96, 1.0, 1.08, 1.2, 1.3]
    rings = H.rings_along([back @ V((x, 0, z)) for x, z in path], [(r * k, r * k * 1.1) for k in wide], 12, up=(0, 0, 1), p=2.2)
    obs = [H.tube("neck", rings, "neck", caps=(False, False), size=6.0, **dict(F.SKINP, crease=.4, light=.17, base=.52))]
    obs.append(H.blob("apple", 2.0, "neck", at=tuple(back @ V((-22.5, 0, -3.4 - r * .96))), stretch=(.8, 1.3, .9), flat=False, sub=2, size=3, **{k: v for k, v in F.SKINP.items() if k != "sharp"}))      # his Adam's apple
    return obs


def neck_paint(S, hd, skin):
    """The neck's own colours, with a couple of soft folds where the head tips back"""
    m = lean(hd); X = m[0][0] * S.x + m[0][1] * S.y + m[0][2] * S.z + m[0][3]; Z = m[2][0] * S.x + m[2][1] * S.y + m[2][2] * S.z + m[2][3]
    n = S.is_("neck"); S.ramp(n, skin)
    for x, w, k in ((-24, .5, .86), (-29.5, .5, .88)): S.shade(n & (np.abs(X + .55 * (Z + 4) - x) < w), k)


def lips(hd, w, tag="lip"):
    """A pair of lips stuck out for the carrot: the upper one, and the lower one, which goes with the jaw"""
    out = []
    for name, z, corner, r, off in (("upper", MOUTH + 1.0, -.55, .85, .5), ("lower", MOUTH - .95, .6, 1.0, .35)):
        path = [hd.point(a * w, z + corner * abs(a) ** 2, off + .5 * (1 - abs(a))) for a in (-1, -.6, -.2, .2, .6, 1)]
        out.append(H.limb(name, path, [(r * k, r * k * 1.1) for k in (.35, .8, 1, 1, .8, .35)], tag, n=6, up=(0, -1, 0), size=2, **dict(F.SKINP, base=.58)))
    return out


def out(name, hd, face, fd, skin, hair, jaw, body_obs, paint):
    head = H.join("head", hair); jaw = H.join("jaw", jaw); F.slim([face, head, jaw], .88, .92)
    bod = H.join("neck", body_obs); obs = [bod, head, jaw]
    S = H.bake_sheet([face], F.FACE_PX, light=(-0.4, -0.6, 0.7), samples=32, margin=8)
    F.paint_face(S, hd, skin, fd)
    fm = H.painted_material(H.to_image(name + "_face", S.img), F.FACE_PX / F.FACE_PER_CM)
    bm = H.paint_all(obs, name, 1024, paint)
    H.put_material([face], fm); H.put_material(obs, bm)
    m = lean(hd)
    hinge = m @ V((0, 1.5, hd.z0 + 9)); m.translation = m.translation * H.CM
    for ob in [face] + obs: ob.data.transform(m)
    for ob in (face, bod, head): H.pivot(ob, (0, 0, 0))
    H.pivot(jaw, hinge)
    H.export("head_" + name)


def centaur():
    """Broad and calm: chestnut hair tied back in a tail (like his coat), a short beard and a gold circlet"""
    H.reset()
    hd = F.Head(-4.7, [[0, 6.4, 6.4, 3.4, -2.8, 3.0], [1.8, 9.4, 9.4, 6.4, -1.6, 3.0], [5.6, 11.6, 11.4, 10.4, -.5, 2.8], [10, 13, 12.3, 12.8, 0, 2.6], [14.4, 13.4, 11.7, 13.8, 0, 2.6],
                       [18.8, 13.5, 11.5, 14.2, 0, 2.6], [23.4, 13, 11.7, 14, 0, 2.5], [27.6, 11.2, 10.2, 12.4, 0, 2.4], [31, 7.8, 7.2, 8.8, 0, 2.2], [33, 3.6, 3.4, 4.2, 0, 2]])
    face = hd.build()
    edge = lambda a: float(np.interp(abs(a), [0, 40, 58, 72, 88, 104, 130, 180], [25.5, 25, 21, 13, 7, 5, 0, -2]))
    hair = [F.cap("hair", hd, edge, 1.4, "hair")]
    L = lambda *a, **k: hair.append(F.lock("lock%d" % len(hair), hd, "hair", *a, **k))
    for sd in (-1, 1):                              # swept back off the brow to the tie
        L(sd * 8, 27, sd * 50, 30, 5.5, 2.4, out=2.2, tip=1)
        L(sd * 30, 26.5, sd * 96, 23, 6, 2.4, out=2.2, tip=1)
        L(sd * 56, 24, sd * 128, 18, 6, 2.2, out=1.8, tip=.6)
        L(sd * 76, 18, sd * 142, 14, 5.4, 2.2, out=1.6, tip=.6)
        L(sd * 88, 9, sd * 150, 10, 4.6, 2.0, out=1.2, tip=.6)
    L(180, 32, 180, 14, 8, 3, out=1.6, tip=.6)
    for sd in (-1, 1):
        L(sd * 100, 31, sd * 142, 17, 7, 2.6, out=1.6, tip=.4); L(sd * 145, 32, sd * 164, 15, 7, 2.8, out=1.6, tip=.4)
        L(sd * 80, 11.5, sd * 58, 3.4, 4.2, 1.5, out=.9, tip=.5, end=.4)      # sideburns, down into the beard
    # the tail: out of a gold ring at the back, up a little, and down past his neck on your side
    t0 = hd.point(180, 20, .5); T = [t0 + V(q) for q in ((0, -1, 0), (-1, 4, 2.4), (-4, 7.5, 1.6), (-7.5, 8.5, -4), (-9.2, 7, -12), (-9.4, 5.4, -20), (-8.6, 6.4, -27))]
    for dx, dy, k, dz in ((0, 0, 1, 0), (-1.0, -1.2, .8, 2), (-1.4, 1.2, .72, 5)):
        hair.append(H.limb("tail", [q + V((dx, dy, 0)) * min(1, i / 3) + V((0, 0, dz * i / 6)) for i, q in enumerate(T)], [(w * k, d * k) for w, d in ((1.7, 1.7), (2.3, 2.5), (3.0, 3.5), (3.4, 4.0), (3.1, 3.6), (2.2, 2.5), (.3, .3))], "hair", n=8, up=(-1, .2, .2), flat=True, kind="hair", axis="Z", size=3.0, **F.HAIR))
    hair.append(H.limb("tie", [t0 + V((-.3, 1.8, 1.4)), t0 + V((-1.2, 4.0, 2.5))], [(2.7, 2.7), (2.7, 2.7)], "gold", n=10, up=(0, 0, 1), size=1.5))
    jaw = []
    for a in range(-52, 53, 13):                    # the beard, close along the jaw (it goes with the lower lip)
        z = 3.4 if abs(a) > 30 else 1.9
        jaw.append(F.lock("beard", hd, "hair", a, z, a * .9, z - 7.6 + abs(a) * .03, 4.4, 1.7, out=1.0, tip=.4, bend=.2, end=.3))
    for sd in (-1, 1): L(sd * 2, 7.6, sd * 30, 5.2, 1.8, 1.1, out=.9, tip=.4, end=.3)
    up_, lo_ = lips(hd, 24); hair.append(up_); jaw.append(lo_)
    ring = [hd.point(a, 23.6 - 2.5 * (1 - math.cos(math.radians(a))) / 2, 5.3) for a in range(-180, 180, 15)]      # a gold circlet, over the hair
    hair.append(H.limb("band", ring + ring[:1], [(.5, 1.15)] * 25, "gold", n=6, up=(0, 0, 1), size=1.5))
    hair += [H.blob("gem", 1.5, "gem", at=tuple(hd.point(0, 23.6, 6.0)), size=1), F.ear("ear_l", hd, 1, 11.4, 3.3), F.ear("ear_r", hd, -1, 11.4, 3.3), F.nose(hd, 8.4, 4.4, 6.4, 4.4)]

    def paint(S):
        S.ramp(S.is_("skin"), TAN); neck_paint(S, hd, TAN); S.ramp(S.is_("lip"), LIP); S.ramp(S.is_("hair"), CHESTNUT); F.hair_shine(S, hd, 29, 2.4, .3)
        S.ramp(S.is_("gold"), "gold"); S.ramp(S.is_("gem"), "teal", dv=.15)
    fd = {"eye": (5.6, 14.4, 2.3, 2.0), "iris_r": 1.25, "iris": ["#2c1a1c", "#6b3d1e", "#a0662a", "#d8a04c"], "lash": "#2c1822", "lash_w": .75, "lid": .84, "tilt": -.02, "look": (.45, 0),
          "brow": (18.2, 1.6, .8, -.4), "brow_col": ["#421c22", "#5a2824", "#83402a"], "mouth": (0, 4.7, 3.6), "smile": (.6, .7), "mouth_col": ("#6d3034", "#b86a58"), "grin_deep": 3.0, "grin_eyes": "open",
          "blush": .2, "blush_col": "#d0694e", "socket": .45, "stubble": 8.6, "stubble_col": "#5a2c26"}
    out("centaur", hd, face, fd, TAN, hair, jaw, neck(hd, 7.6), paint)


def satyr():
    """Small and cheeky: tight curls, ridged little horns, goat's ears, a pointed beard and a wreath of vine leaves"""
    H.reset()
    hd = F.Head(-4.7, [[0, 3.6, 5.2, 2.6, -3.6, 2.4], [1.8, 6.6, 8.6, 5.4, -2.2, 2.5], [5.6, 10.2, 11.2, 9.8, -.6, 2.6], [10, 12.8, 12.2, 12.4, 0, 2.5], [14.4, 13.4, 11.7, 13.6, 0, 2.5],
                       [18.8, 13.4, 11.5, 14, 0, 2.5], [23.4, 12.8, 11.5, 13.8, 0, 2.4], [27.6, 10.8, 10, 12.2, 0, 2.3], [31, 7.4, 7, 8.6, 0, 2.2], [33, 3.4, 3.4, 4.2, 0, 2]])
    face = hd.build()
    edge = lambda a: float(np.interp(abs(a), [0, 40, 58, 72, 88, 104, 130, 180], [25, 24.5, 21, 14, 8, 6, 2, 0]))
    hair = [F.cap("hair", hd, edge, 1.4, "hair")]
    k = 0
    for z, n, r in ((25.5, 17, 3.1), (29.5, 13, 3.3), (32.8, 7, 3.3), (20.5, 9, 3.0), (15.5, 8, 2.9), (10.5, 8, 2.8), (5.5, 7, 2.7)):
        for i in range(n):                          # curls, all over
            a = -180 + 360 * (i + .5 * (k % 2)) / n if z > 22 else 82 + 196 * i / (n - 1)
            if z < 22 and a > 180: a -= 360
            p = hd.point(a, z, 1.5 + .5 * ((i * 5 + k) % 3) / 2)
            hair.append(H.blob("curl", r * (.86 + .2 * ((i * 7 + k) % 4) / 3), "hair", at=tuple(p), stretch=(1, 1, .86), seed=i + k * 20, rough=.08, **dict(F.HAIR, size=2.5)))
        k += 1
    L = lambda *a, **q: hair.append(F.lock("lock%d" % len(hair), hd, "hair", *a, **q))
    jaw = [F.lock("goatee", hd, "hair", a, 2.0, a * .35, -9 - (24 - abs(a)) * .16, 3.6, 2.0, out=1.0, tip=1.6, bend=.1, end=.1) for a in (-24, -12, 0, 12, 24)]      # it wags with the lower lip
    up_, lo_ = lips(hd, 24); hair.append(up_); jaw.append(lo_)
    for sd in (-1, 1):
        L(sd * 2, 7.6, sd * 30, 6.2, 1.6, 1.0, out=.9, tip=1.0, end=.1)
        L(sd * 80, 12, sd * 62, 1.5, 3.4, 1.4, out=.8, tip=.8, end=.2)
        a = hd.point(sd * 34, 27.5, -.5)            # horns, back and round
        path = [a + V(q) for q in ((0, 0, 0), (sd * 2.0, -2.6, 5), (sd * 5, -1.6, 10), (sd * 8.4, 3.0, 12.6), (sd * 11, 8.2, 11), (sd * 12.4, 11.2, 6.6))]
        hair.append(H.limb("horn", path, [(2.9, 2.9), (2.7, 2.7), (2.3, 2.3), (1.8, 1.8), (1.2, 1.2), (.35, .35)], "horn", n=8, size=2, base=.5, light=.26))
        e = hd.point(sd * 90, 12.5, 0)              # a goat's ear, out and back
        for tag, g, y in (("fur", 1, 0), ("skin", .6, -.9)):
            hair.append(H.limb("ear", [e + V((sd * x * (1 if tag == "fur" else .9) + sd * (0 if tag == "fur" else 1), y + b, z)) for x, b, z in ((-1, 0, 0), (3.4, 2, 1), (7, 6.5, .6), (9.5, 11.5, -1.6))], [(2.0 * g, 1), (3.4 * g, 1.1), (2.9 * g, .9), (.4, .3)], tag, n=6, up=(0, -1, 0), size=2.5, base=.52, light=.24))
    hair.append(F.nose(hd, 8.6, 4.1, 5.6, 4.6))
    for i in range(26):                             # the wreath: pointed leaves in pairs round his brow, and grapes over the ear
        a = -174 + i * 13.6; p = hd.point(a, 23.2 + (1.5 if i % 2 else -1.1), 5.2); q = (1 if a > 0 else -1) * (62 if i % 2 else 104)
        o = [(0, 4.2), (1.3, 2.0), (1.6, 0), (1.1, -2), (0, -3.4), (-1.1, -2), (-1.6, 0), (-1.3, 2.0)]
        hair.append(H.slab("leaf", [(x, -z) for x, z in o][::-1], .8, "leaf", at=tuple(p), rot=(-12, q, a), bevel=.25, size=2, light=.32, base=.36 + .1 * (i % 3) / 2))
    for sd in (-1, 1):
        c = hd.point(sd * 62, 20, 4.4)
        for i, (x, z) in enumerate(((-1.8, 0), (0, .4), (1.8, 0), (-1, -1.8), (1, -1.8), (0, -3.5))): hair.append(H.blob("grape", 1.3, "grape", at=tuple(c + V((.45 * sd * x, x, z))), size=1, base=.52, light=.34))

    def paint(S):
        S.ramp(S.is_("skin"), RUDDY); neck_paint(S, hd, RUDDY); S.ramp(S.is_("lip"), LIP); S.ramp(S.is_("hair"), CURLS); S.ramp(S.is_("fur"), CURLS, dv=.12)
        S.ramp(S.is_("horn"), "horn"); S.shade(S.is_("horn") & ((S.z * 1.0 + S.y * .5) % 2.6 < .8), .72)
        S.ramp(S.is_("leaf"), LEAF); S.ramp(S.is_("grape"), "pink", dv=-.2)
    fd = {"eye": (5.6, 14.0, 2.6, 2.4), "iris_r": 1.5, "iris": ["#2a3018", "#66702a", "#a0a83c", "#dcd878"], "lash": "#2c1822", "lash_w": .8, "lid": .82, "tilt": .1, "look": (.5, 0),
          "brow": (18.0, 1.5, .9, .9), "brow_up": (.1, .9), "brow_col": ["#352428", "#4a302c", "#6b4a3a"], "mouth": (0, 4.7, 3.7), "smile": (.9, 1.6), "mouth_col": ("#7a3034", "#c87a66"), "grin_deep": 3.4, "grin_eyes": "open",
          "blush": .5, "blush_col": "#e0604e", "socket": .3, "freckles": [(-6.5, 10.5), (-8, 11.4), (6.4, 10.6), (8, 11.2), (7.2, 9.6), (-7.2, 9.4)]}
    out("satyr", hd, face, fd, RUDDY, hair, jaw, neck(hd, 6.8), paint)


for w in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["centaur", "satyr"]): {"centaur": centaur, "satyr": satyr}[w]()
