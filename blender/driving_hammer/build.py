"""The driving hammer (act 1) and the silver hammer (act 3): a small square face, a claw swept back over the handle.

  Blender -b --factory-startup --python-exit-code 1 --python blender/driving_hammer/build.py [-- <model name>]

Writes godot/models/driving_hammer.glb and silver_hammer.glb. The origin is the middle of the striking face;
the head runs up +Z from it, the handle along +Y, and +X faces you, so you see the claw's curve side-on.
Black and gold mark the shoeing line (Liam).
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

ZH = 6.0


def head(metal):
    m = lambda b, s=1.2: P.paint(metal, size=s, base=b, light=0.36, edge=0.7)
    face = P.loft("face", [P.ring((0, 0, z), (0, 0, 1), a, a, 8, (0, 1, 0), power=6) for z, a in ((0, 1.35), (0.3, 1.7), (1.8, 1.7), (2.4, 1.15))], m(0.5))
    body = H.bar("head", [(0, 0, 1.9), (0, -0.25, 3.4), (0, -0.1, 5.2), (0, 0.5, 6.9), (0, 1.5, 8.3)], [(1.0, 0.95), (0.95, 0.95), (1.5, 1.05), (1.6, 1.1), (1.05, 1.15)], m(0.42))
    throat = H.bar("throat", [(0, 0.0, ZH), (0, 2.2, ZH), (0, 3.1, ZH)], [(1.5, 1.0), (1.25, 0.95), (1.45, 1.05)], m(0.42))
    prongs = [H.bar("p", [(s * 0.15, 1.0, 7.7), (s * 0.62, 2.4, 9.3), (s * 0.78, 4.3, 10.9), (s * 0.86, 6.6, 12.0)], [(0.95, 0.62), (0.78, 0.55), (0.52, 0.52), (0.14, 0.46)], m(0.46, 0.9)) for s in (-1, 1)]
    return [face, body, throat, P.join("claw", prongs)]


JOINTS = [("face", "head"), ("throat", "head"), ("claw", "head"), ("core", "throat"), ("plate_right", "core"), ("plate_left", "core"), ("rivets", "plate_right"), ("collar", "core")]


def collar(ramp):
    return P.loft("collar", [H.oval(2.9, 1.1, 1.5, ZH, power=3), H.oval(3.1, 1.45, 1.95, ZH, power=3), H.oval(4.0, 1.45, 1.95, ZH, power=3), H.oval(4.2, 1.1, 1.5, ZH, power=3)], P.paint(ramp, size=1.0, base=0.5))


for name in H.wanted(["driving_hammer", "silver_hammer"]):
    P.reset()
    if name == "driving_hammer":
        obs = head("steel") + H.gold_grip(3.0, 27.5, ZH) + [collar("black")]
        # a black pocket forged into each cheek, like the photo's
        obs.append(P.prism("pocket", [(-0.75, 4.2), (0.35, 4.6), (0.9, 6.9), (0.2, 6.6)], 2.26, P.paint("black", size=0.8, base=0.3), bevel=0.05))
        H.done(obs, name, H.LIGHT_X, JOINTS + [("pocket", "head")], note="act 1", folder=HERE)
    else:
        obs = head("silver") + H.gold_grip(3.0, 25.6, ZH, core="gold", plate="black", pin="gold") + [collar("gold")]
        obs.append(P.lathe("gem", [(-1.4, 0.45), (-1.05, 0.9), (1.05, 0.9), (1.4, 0.45)], P.paint("teal", size=0.7, base=0.6), sides=6, axis="X", centre=(0, 0.3, ZH)))
        obs.append(P.lathe("pommel", [(25.2, 1.5), (25.5, 2.1), (26.6, 2.1), (27.1, 1.4), (27.6, 0.5)], P.paint("gold", size=1.1, base=0.5), sides=8, centre=(0, 0, ZH)))
        H.done(obs, name, H.LIGHT_X, JOINTS + [("gem", "head"), ("pommel", "core")], note="act 3", folder=HERE)
