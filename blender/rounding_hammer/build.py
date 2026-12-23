"""Two-faced hammers: the rounding hammer (act 1), its forged iron cousin (act 2), the bronze hammer (act 3),
act 2's sledge, and act 3's Hammer of Hephaestus.

  Blender -b --factory-startup --python-exit-code 1 --python blender/rounding_hammer/build.py [-- <model name>]

Writes godot/models/rounding_hammer.glb, iron_hammer.glb, bronze_hammer.glb, sledge.glb and hephaestus_hammer.glb.
The origin is the middle of the striking face; the head runs up +Z from it, the handle along +Y. Seen from
the side (+X toward you). Black and gold mark the shoeing line (Liam): a black core between two gold plates.
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

ZH = 5.6                    # how far up the head the handle goes through


def drum_head(metal, r=2.35, dark=None):
    """Two round striking drums with narrow waists, on a faceted eye block"""
    m = lambda b: P.paint(metal, size=1.5, base=b, light=0.36, edge=0.7)
    low = P.lathe("face_flat", [(0, r - 0.4), (0.3, r), (2.1, r), (2.6, r - 0.45), (3.1, r - 0.75), (3.8, r - 0.7)], m(0.44), sides=8, axis="Z")
    top = 2 * ZH
    high = P.lathe("face_round", [(top - 3.8, r - 0.7), (top - 3.1, r - 0.75), (top - 2.6, r - 0.45), (top - 2.1, r), (top - 0.35, r), (top + 0.05, r - 0.5), (top + 0.35, 0.9)], m(0.44), sides=8, axis="Z")
    eye = P.box("eye_block", (3.9, 4.9, 4.3), P.paint(dark or metal, size=1.6, base=0.42, light=0.36, edge=0.7), at=(0, 0.1, ZH), bevel=0.75)
    return [low, high, eye]


def wedge(metal, y=-2.35):
    """The end of the handle showing through the eye, a wedge driven into it"""
    return [P.box("tenon", (1.7, 0.5, 2.9), P.paint("black", size=0.8, base=0.4), at=(0, y - 0.1, ZH), bevel=0.15),
            P.box("wedge", (0.45, 0.5, 2.3), P.paint(metal, size=0.6, base=0.7), at=(0, y - 0.3, ZH), bevel=0.1)]


HEAD = [("face_flat", "eye_block"), ("face_round", "eye_block"), ("tenon", "eye_block"), ("wedge", "tenon"), ("core", "eye_block")]
GRIP = [("plate_right", "core"), ("plate_left", "core"), ("rivets", "plate_right")]


def neck(metal, y=2.3, r=1.55, name="neck"):
    return P.loft(name, [H.oval(y, r * 0.8, r * 1.15, ZH, power=3), H.oval(y + 0.25, r, r * 1.35, ZH, power=3), H.oval(y + 1.1, r, r * 1.35, ZH, power=3), H.oval(y + 1.35, r * 0.8, r * 1.15, ZH, power=3)],
                  P.paint(metal, size=1.0, base=0.5))


def rounding_hammer():
    obs = drum_head("steel") + wedge("brass") + [H.shoe_mark("mark", (1.95, 0.1, ZH), 3.2, "steel_dark", turn=220, thick=0.16)]
    obs += H.gold_grip(2.0, 27.5, ZH) + [neck("black")]
    H.done(obs, "rounding_hammer", H.LIGHT_X, HEAD + GRIP + [("mark", "eye_block"), ("neck", "core")], note="act 1", folder=HERE)


def iron_hammer():
    """Act 2: forge-black iron, brass plates half hidden under a leather wrap"""
    obs = drum_head("iron", 2.45) + wedge("steel") + H.gold_grip(2.0, 27.5, ZH, core="black", plate="brass", pin="iron", rivets=(0.13, 0.36, 0.93)) + [neck("iron")]
    obs.append(H.wrap("wrap", 13.6, 24.0, (1.5, 1.95), P.paint("leather", size=0.9, base=0.52), turns=7, z0=ZH))
    H.done(obs, "iron_hammer", H.LIGHT_X, HEAD + GRIP + [("neck", "core"), ("wrap", "core")], note="act 2", folder=HERE)


def bronze_hammer():
    """Act 3: bronze, the plates turned round: black between gold edges, gold pins and a pommel"""
    obs = drum_head("bronze", 2.4) + wedge("gold") + [H.shoe_mark("mark", (1.95, 0.1, ZH), 3.2, "gold", turn=220, thick=0.2)]
    obs += H.gold_grip(2.0, 26.0, ZH, core="gold", plate="black", pin="gold") + [neck("gold")]
    obs.append(P.lathe("pommel", [(25.6, 1.5), (25.9, 2.1), (27.0, 2.1), (27.5, 1.4), (28.0, 0.5)], P.paint("gold", size=1.1, base=0.5), sides=8, centre=(0, 0, ZH)))
    H.done(obs, "bronze_hammer", H.LIGHT_X, HEAD + GRIP + [("mark", "eye_block"), ("neck", "core"), ("pommel", "core")], note="act 3", folder=HERE)


def sledge():
    """Act 2's heavy one: a great eight-sided block of iron, brass bands, a long black haft wound in rope"""
    top = 2 * ZH + 1.0
    zc = top / 2
    prof = [(0, 2.4), (0.55, 3.0), (2.4, 3.0), (2.7, 2.75), (top - 2.7, 2.75), (top - 2.4, 3.0), (top - 0.55, 3.0), (top, 2.4)]
    head = P.lathe("eye_block", prof, P.paint("iron", size=2.0, base=0.42, light=0.4, edge=0.8), sides=8, axis="Z")
    bands = [P.lathe(n, [(a, 2.7), (a + 0.12, 3.2), (a + 0.8, 3.2), (a + 0.92, 2.7)], P.paint("brass", size=1.0, base=0.5), sides=8, axis="Z") for n, a in (("band_low", 2.6), ("band_high", top - 3.52))]
    faces = [P.lathe(n, [(a, 2.3), (b, 2.45)], P.paint("steel", size=1.0, base=0.6), sides=8, axis="Z") for n, a, b in (("face_flat", -0.02, 0.2), ("face_round", top + 0.02, top - 0.2))]
    obs = [head] + bands + faces + H.gold_grip(2.4, 29.0, zc, deep=(1.5, 1.7), plate="gold")
    obs.append(H.wrap("wrap", 6.9, 13.4, (1.5, 1.85), P.paint("rope", size=0.9, base=0.46), turns=5, z0=zc))
    obs.append(P.loft("neck", [H.oval(2.2, 1.5, 1.9, zc), H.oval(2.5, 1.9, 2.3, zc), H.oval(3.7, 1.8, 2.2, zc), H.oval(4.0, 1.3, 1.7, zc)], P.paint("iron", size=1.0, base=0.56), ))
    H.done(obs, "sledge", H.LIGHT_X, [("band_low", "eye_block"), ("band_high", "eye_block"), ("face_flat", "eye_block"), ("face_round", "eye_block"), ("core", "eye_block"), ("neck", "eye_block"), ("wrap", "core")] + GRIP,
           note="act 2", folder=HERE)


def hephaestus_hammer():
    """The smith god's hammer, fresh from the fire: a black block bound in gold, both faces glowing hot.
    The parts named ember are lit up by the game (shoes/tools.gd)."""
    top = 13.0
    zc = top / 2
    block = P.box("eye_block", (5.2, 5.8, 7.2), P.paint("black", size=2.2, base=0.34, light=0.4, edge=0.9), at=(0, 0, zc), bevel=0.8)
    hot = []
    for z0, d in ((0.0, 1), (top, -1)):
        hot.append(P.loft("ember", [P.ring((0, 0, z0 + d * z), (0, 0, 1), a, a * 1.08, 8, (0, 1, 0), power=5) for z, a in ((0, 2.3), (0.45, 2.8), (3.2, 2.45))],
                          P.paint("ember", size=1.6, base=0.44, light=0.2, grain=0.4, crease=0.3)))
    crack = lambda s: P.prism("ember", [(-1.9, 9.0), (-0.9, 8.0), (-0.3, 8.6), (0.9, 6.9), (0.2, 6.6), (1.7, 4.2), (0.5, 5.6), (-0.5, 5.4), (-0.1, 6.4), (-1.2, 7.3), (-1.1, 7.9)], 0.24, P.paint("ember", size=1.0, base=0.6, light=0.1), at=(s * 2.6, 0, 0))
    ember = P.join("ember", hot + [crack(1), crack(-1)])
    trim = P.join("trim", [P.loft("t", [P.ring((0, 0, z), (0, 0, 1), a, a * 1.1, 8, (0, 1, 0), power=6) for z, a in ((c - 0.45, 2.6), (c - 0.3, 3.0), (c + 0.3, 3.0), (c + 0.45, 2.6))], P.paint("gold", size=1.0, base=0.5)) for c in (3.0, top - 3.0)])
    obs = [block, ember, trim] + H.gold_grip(2.6, 25.5, zc, deep=(1.5, 1.75))
    obs.append(P.loft("neck", [H.oval(2.6, 1.6, 2.0, zc), H.oval(2.9, 2.0, 2.4, zc), H.oval(4.1, 1.9, 2.3, zc), H.oval(4.4, 1.3, 1.7, zc)], P.paint("gold", size=1.0, base=0.5)))
    obs.append(P.lathe("pommel", [(25.0, 1.5), (25.3, 2.2), (26.6, 2.2), (27.2, 1.5), (27.6, 0.6)], P.paint("gold", size=1.1, base=0.5), sides=8, centre=(0, 0, zc)))
    H.done(obs, "hephaestus_hammer", H.LIGHT_X, [("ember", "eye_block"), ("trim", "eye_block"), ("core", "eye_block"), ("neck", "eye_block"), ("pommel", "core")] + GRIP, note="act 3", folder=HERE)


for name in H.wanted(["rounding_hammer", "iron_hammer", "bronze_hammer", "sledge", "hephaestus_hammer"]):
    P.reset()
    globals()[name]()
