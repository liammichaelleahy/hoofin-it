"""The centaur and the satyr, from the waist up: they're people down to there, so they take the carrot themselves
(Liam, Dec 29). Made with the family's kit (blender/family_people/build.py), painted faces and all.

  Blender -b --factory-startup --python-exit-code 1 --python blender/carrots/people.py -- centaur satyr

Writes godot/models/head_centaur.glb and head_satyr.glb. They face -Y (toward you in the game) with the mouth at
height 0. Three faces in the picture, like the family's: eyes open, a blink, and mouth open (which is how they chew).
"""
import importlib.util, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
spec = importlib.util.spec_from_file_location("family", os.path.join(HERE, "..", "family_people", "build.py"))
F = importlib.util.module_from_spec(spec); spec.loader.exec_module(F)
import numpy as np
from mathutils import Vector
import handpaint as H
V = Vector

TAN = ["#4c2234", "#7c3d3c", "#a95f47", "#cc8558", "#e6ab78", "#f8d3a2"]
RUDDY = ["#58263a", "#8c4242", "#ba6a50", "#dc9266", "#f2b98c", "#ffdcb2"]
CHESTNUT = ["#210f1e", "#421c22", "#6b2f26", "#934a2c", "#bb6c38", "#e39a58"]
CURLS = ["#1c1420", "#352428", "#54382f", "#765040", "#9a7052", "#c49c74"]
WINE = ["#250c26", "#4a1230", "#761d38", "#a03040", "#c94f4c", "#ee8a68"]
OLIVE = ["#1c2426", "#35422e", "#556436", "#7c8a42", "#a8b25a", "#d8da8c"]
LINEN = ["#6d5360", "#9c7f78", "#c6aa90", "#e4cfac", "#f6e8c8", "#fffae6"]
LEAF = ["#16302e", "#24553a", "#3c7c42", "#62a24a", "#98c65e", "#d2e88a"]


def bust(z0, wide, cloth, sleeve):
    """Body, neck and arms, built like the family's dad"""
    d = z0 - 145.5
    rows = [[80, 15, 10.6, 11, 0], [94, 15.8, 10.8, 11.0, 0], [104, 17.2, 12.4, 11.6, 0], [113, 19.4, 13.2, 12.2, 0], [122, 22.2, 13.8, 12.8, 0], [130, 22.8, 12.4, 12.6, 0],
            [136, 20.6, 9.8, 11.2, .4], [140.6, 14, 7.8, 9.2, .8], [143.2, 8.6, 6.6, 7.6, 1.2]]
    rows = [[z + d, w * wide, f * (wide * .5 + .5), b, c] for z, w, f, b, c in rows]
    T = F.torso_fn(rows)
    obs = [F.body("body", rows, cloth, caps=(False, True), crease=.45),
           H.tube("neck", [H.ringz(136 + d, 8, 7, 7.6, .8, n=10), H.ringz(142 + d, 7.2, 6.6, 7.2, .8, n=10), H.ringz(152 + d, 6.8, 6.2, 6.8, .8, n=10)], "skin", size=6.0, **dict(F.SKINP, crease=.5))]
    for sd in (-1, 1):
        x = 21.5 * wide
        obs.append(H.limb("arm", [(sd * x, .4, 134 + d), (sd * (x + 2.4), .4, 121 + d), (sd * (x + 3.4), .8, 106 + d), (sd * (x + 2.4), -2, 84 + d)], [(6, 6.4), (6.4, 6.8), (4.9, 5.2), (3.6, 4)], "skin", n=10, size=4.0, **F.SKINP))
        obs.append(H.limb("sleeve", [(sd * (x - 5), .4, 138.4 + d), (sd * (x - .6), .4, 135.6 + d), (sd * (x + 1.8), .4, 128 + d), (sd * (x + 3), .4, 117.5 + d)], [(4.4, 6), (6.6, 7.4), (7.4, 8), (7.6, 8.2)], sleeve, n=10, **dict(F.CLOTH, size=5.0, crease=.3)))
    return obs, T, d


def out(name, hd, face, fd, skin, hair, body_obs, paint):
    head = H.join("head", hair); F.slim([face, head], .88, .92)
    bod = H.join("body", body_obs)
    tree = [("root", (0, 0, 0), None), (bod, (0, 0, 0), "root"), (head, (0, 0, 0), "root"), (face, (0, 0, 0), "head")]
    F.finish(name, hd, face, fd, skin, [bod, head], tree, paint, px=1024, out="head_" + name)


def centaur():
    """Broad and calm: long chestnut hair tied back (like his coat), a short beard, a wine cloak and a gold pin"""
    H.reset()
    hd = F.Head(-4.7, [[0, 6.4, 6.4, 3.4, -2.8, 3.0], [1.8, 9.4, 9.4, 6.4, -1.6, 3.0], [5.6, 11.6, 11.4, 10.4, -.5, 2.8], [10, 13, 12.3, 12.8, 0, 2.6], [14.4, 13.4, 11.7, 13.8, 0, 2.6],
                       [18.8, 13.5, 11.5, 14.2, 0, 2.6], [23.4, 13, 11.7, 14, 0, 2.5], [27.6, 11.2, 10.2, 12.4, 0, 2.4], [31, 7.8, 7.2, 8.8, 0, 2.2], [33, 3.6, 3.4, 4.2, 0, 2]])
    face = hd.build()
    edge = lambda a: float(np.interp(abs(a), [0, 40, 58, 72, 88, 104, 130, 180], [25.5, 25, 21, 13, 7, 5, 0, -2]))
    hair = [F.cap("hair", hd, edge, 1.4, "hair")]
    L = lambda *a, **k: hair.append(F.lock("lock%d" % len(hair), hd, "hair", *a, **k))
    for sd in (-1, 1):                              # swept back off the brow, long to the shoulders
        L(sd * 8, 27, sd * 50, 30, 5.5, 2.4, out=2.2, tip=1)
        L(sd * 30, 26.5, sd * 88, 19, 6, 2.4, out=2.2, tip=1.6)
        L(sd * 60, 24, sd * 104, 6, 6, 2.2, out=2, tip=1.4)
        L(sd * 86, 22, sd * 112, -9, 6.4, 2.6, out=2, tip=3.0)
        L(sd * 116, 24, sd * 128, -12, 7.4, 2.8, out=2, tip=3.4)
        L(sd * 150, 26, sd * 152, -13, 8, 3, out=2, tip=3.4)
    L(180, 28, 180, -13, 8, 3, out=2, tip=3)
    for a in range(-78, 79, 13):                    # the beard, close along the jaw
        z = 6.6 if abs(a) > 55 else (3.4 if abs(a) > 30 else 1.9)
        L(a, z + (4 if abs(a) > 60 else 0), a * .9, z - 7.6 + abs(a) * .03, 4.4, 1.7, out=1.0, tip=.4, bend=.2, end=.3)
    for sd in (-1, 1): L(sd * 2, 7.1, sd * 25, 4.9, 1.8, 1.1, out=.5, tip=.2, end=.3)
    for i, a in enumerate(range(-100, 101, 20)):    # a gold circlet
        p = hd.point(a, 22.8, 1.9); hair.append(H.box("band", (4.9, .9, 1.7), "gold", at=tuple(p), rot=(0, 0, a), bevel=.2, size=1.5))
    hair += [H.blob("gem", 1.5, "gem", at=tuple(hd.point(0, 23, 2.6)), size=1), F.ear("ear_l", hd, 1, 11.4, 3.3), F.ear("ear_r", hd, -1, 11.4, 3.3), F.nose(hd, 8.4, 4.2, 5.4, 2.8)]
    obs, T, d = bust(hd.z0, 1.12, "linen", "linen")
    up = [(-100, 141.5, 3), (-60, 142, 3.4), (-25, 140, 3), (0, 137.5, 2.8), (25, 135, 2.8), (52, 133.5, 3), (80, 136, 3.4), (120, 139, 3.4), (180, 142, 3.2), (240, 141.5, 3)]
    pts = [T(a, z + d, 1.6) for a, z, _ in up] + [T(-100, 141.5 + d, 1.6)]           # the cloak: a thick roll round the neck, hanging down behind and over one arm
    obs.append(H.limb("roll", pts, [(3.4, 2.4)] * len(pts), "cloak", n=8, up=(0, 0, 1), **dict(F.CLOTH, size=4)))
    for a, w in ((60, 7), (82, 8), (104, 8), (128, 8), (152, 8), (180, 8), (208, 8), (232, 8), (256, 7)):
        obs.append(H.limb("fold", [T(a, z + d, o) for z, o in ((139, 1.4), (128, 5.5 if abs(a - 180) > 70 else 2.6), (112, 9 if abs(a - 180) > 70 else 3.4), (84, 11 if abs(a - 180) > 70 else 4))], [(w * .7, 1.6), (w, 1.9), (w * 1.1, 1.9), (w * 1.1, 1.6)], "cloak", n=6, up=T(a, 120 + d, 5) - V((0, 0, 120 + d)), **dict(F.CLOTH, size=5)))
    obs.append(H.lathe("pin", [(3.0, 0), (3.0, .8), (2.2, 1.4), (.6, 1.7)], "gold", n=12, at=tuple(T(38, 134.4 + d, 3.2)), rot=(90, 0, 38), size=1.4))
    strap = [T(a, z + d, 1.0) for a, z in ((-62, 136), (-40, 128), (-14, 119), (14, 110), (40, 101), (62, 92))]
    obs.append(H.limb("strap", strap, [(2.4, .8)] * 6, "strap", n=4, up=(0, -1, .2), **dict(F.CLOTH, size=2.5, kind="leather")))

    def paint(S):
        S.ramp(S.is_("skin"), TAN); S.ramp(S.is_("hair"), CHESTNUT); F.hair_shine(S, hd, 29, 2.4, .3)
        S.ramp(S.is_("linen"), LINEN); S.ramp(S.is_("cloak"), WINE); S.ramp(S.is_("strap"), "leather"); S.ramp(S.is_("gold"), "gold"); S.ramp(S.is_("gem"), "teal", dv=.15)
    fd = {"eye": (4.9, 14.2, 2.1, 1.75), "iris_r": 1.25, "iris": ["#2c1a1c", "#6b3d1e", "#a0662a", "#d8a04c"], "lash": "#2c1822", "lash_w": .75, "lid": .7, "tilt": -.02, "look": (0, 0),
          "brow": (17.5, 1.6, .6, -.4), "brow_col": ["#421c22", "#5a2824", "#83402a"], "mouth": (0, 4.7, 2.7), "smile": (.6, .7), "mouth_col": ("#6d3034", "#b86a58"), "grin_deep": 3.0, "grin_eyes": "open",
          "blush": .2, "blush_col": "#d0694e", "socket": .45, "stubble": 8.6, "stubble_col": "#5a2c26"}
    out("centaur", hd, face, fd, TAN, hair, obs, paint)


def satyr():
    """Small and cheeky: tight curls, ridged little horns, goat's ears, a pointed beard and a garland of vine leaves"""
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
    for a in (-24, -12, 0, 12, 24): L(a, 2.0, a * .35, -9 - (24 - abs(a)) * .16, 3.6, 2.0, out=1.0, tip=1.6, bend=.1, end=.1)          # the goatee
    for sd in (-1, 1):
        L(sd * 2, 7.2, sd * 27, 5.8, 1.6, 1.0, out=.5, tip=.8, end=.1)
        L(sd * 80, 12, sd * 62, 1.5, 3.4, 1.4, out=.8, tip=.8, end=.2)
        a = hd.point(sd * 34, 27.5, -.5)            # horns, back and round
        path = [a + V(q) for q in ((0, 0, 0), (sd * 2.0, -2.6, 5), (sd * 5, -1.6, 10), (sd * 8.4, 3.0, 12.6), (sd * 11, 8.2, 11), (sd * 12.4, 11.2, 6.6))]
        hair.append(H.limb("horn", path, [(2.9, 2.9), (2.7, 2.7), (2.3, 2.3), (1.8, 1.8), (1.2, 1.2), (.35, .35)], "horn", n=8, size=2, base=.5, light=.26))
        e = hd.point(sd * 90, 12.5, 0)              # a goat's ear, out and a little down
        for tag, g, y in (("fur", 1, 0), ("skin", .6, -.9)):
            hair.append(H.limb("ear", [e + V((sd * x * (1 if tag == "fur" else .9) + sd * (0 if tag == "fur" else 1), y + b, z)) for x, b, z in ((-1, 0, 0), (4, -.4, .8), (9.5, 0, .2), (14.5, 1, -2.4))], [(2.0 * g, 1), (3.4 * g, 1.1), (2.9 * g, .9), (.4, .3)], tag, n=6, up=(0, -1, 0), size=2.5, base=.52, light=.24))
    hair.append(F.nose(hd, 8.6, 3.9, 4.6, 2.7))
    obs, T, d = bust(hd.z0, .92, "vest", "linen")
    obs.append(H.tube("collar", [H.ringz(138 + d, 10.6, 8.6, 9.8, .8, n=10), H.ringz(143.4 + d, 8.8, 7.4, 8.6, 1, n=10)], "linen", caps=(False, False), **dict(F.CLOTH, size=3)))
    for i in range(20):                             # the garland: vine leaves and bunches of grapes
        a = i * 18; sag = 8 * max(0, math.cos(math.radians(a))); p = T(a, 136.5 + d - sag, 2.0); q = 8 * (1 if i % 2 else -1)
        o = [(0, 4.4), (1.6, 2.2), (4.2, 1.8), (2.8, -.6), (3.4, -3), (0, -2.4), (-3.4, -3), (-2.8, -.6), (-4.2, 1.8), (-1.6, 2.2)]
        obs.append(H.slab("leaf", [(x * .95, -z * .95) for x, z in o][::-1], .9, "leaf", at=tuple(p + V((0, 0, q * .12))), rot=(-18, q, a), bevel=.2, size=2, light=.3, base=.5))
    for a in (-24, 26):
        c = T(a, 127 + d, 2.4)
        for i, (x, z) in enumerate(((-2.4, 0), (0, .4), (2.4, 0), (-1.3, -2.2), (1.3, -2.2), (0, -4.3))): obs.append(H.blob("grape", 1.5, "grape", at=tuple(c + V((x, -.3 * (i % 2), z))), size=1, base=.52, light=.34))

    def paint(S):
        S.ramp(S.is_("skin"), RUDDY); S.ramp(S.is_("hair"), CURLS); S.ramp(S.is_("fur"), CURLS, dv=.12)
        S.ramp(S.is_("horn"), "horn"); S.shade(S.is_("horn") & ((S.z * 1.0 + S.y * .5) % 2.6 < .8), .72)
        S.ramp(S.is_("vest"), OLIVE); S.flat(S.is_("vest") & (S.y < 0) & (np.abs(S.x) < .5), "#2a3428"); S.ramp(S.is_("linen"), LINEN); S.ramp(S.is_("leaf"), LEAF); S.ramp(S.is_("grape"), "pink", dv=-.2)
    fd = {"eye": (4.9, 14.0, 2.4, 2.1), "iris_r": 1.5, "iris": ["#2a3018", "#66702a", "#a0a83c", "#dcd878"], "lash": "#2c1822", "lash_w": .8, "lid": .72, "tilt": .12, "look": (.1, 0),
          "brow": (18.0, 1.5, .9, .9), "brow_up": (.1, .9), "brow_col": ["#352428", "#4a302c", "#6b4a3a"], "mouth": (.3, 4.7, 3.1), "smile": (.9, 1.6), "mouth_col": ("#7a3034", "#c87a66"), "grin_deep": 3.4, "grin_eyes": "open",
          "blush": .5, "blush_col": "#e0604e", "socket": .3, "freckles": [(-6.5, 10.5), (-8, 11.4), (6.4, 10.6), (8, 11.2), (7.2, 9.6), (-7.2, 9.4)]}
    out("satyr", hd, face, fd, RUDDY, hair, obs, paint)


for w in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["centaur", "satyr"]): {"centaur": centaur, "satyr": satyr}[w]()
