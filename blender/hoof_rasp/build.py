"""The hoof rasp (act 1), the draw rasp (act 2) and the silver rasp (act 3).

  Blender -b --factory-startup --python-exit-code 1 --python blender/hoof_rasp/build.py [-- <model name>]

Writes godot/models/hoof_rasp.glb, draw_rasp.glb and silver_rasp.glb. The origin is the middle of the toothed field, on the
flat of the blade; the teeth stand up toward +Z, which faces you. Red marks the trimming line (Liam).
"""
import math, os, sys
import bmesh
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

HALF = 2.95                 # half the blade's width


def teeth(y0, y1, mat, pitch=1.42, base=0.66, tall=0.5):
    """Big staggered pyramid teeth, their points leaning toward the tip"""
    bm = bmesh.new()
    rows = int((y1 - y0) / pitch) + 1
    for j in range(rows):
        n = 4 if j % 2 == 0 else 3
        for i in range(n):
            x, y = (i - (n - 1) / 2) * 1.42, y0 + j * pitch
            c = [bm.verts.new((x + dx * base, y + dy * base, -0.05)) for dx, dy in ((-1, 0), (0, -1), (1, 0), (0, 1))]
            top = bm.verts.new((x, y - 0.28, tall))
            for k in range(4):
                bm.faces.new([c[k], c[(k + 1) % 4], top])
    return P.make(bm, "teeth", mat, flat=True)


def blade(metal, tip, heel, base=0.36):
    out = [(-HALF + 0.7, tip), (HALF - 0.7, tip), (HALF, tip + 0.7), (HALF, heel - 1.8), (HALF - 0.6, heel - 0.9), (1.0, heel), (-1.0, heel), (-HALF + 0.6, heel - 0.9), (-HALF, heel - 1.8), (-HALF, tip + 0.7)]
    return P.prism("blade", out, 1.0, P.paint(metal, size=1.0, base=base, light=0.36, edge=0.7), plane="XY", at=(0, 0, -0.5), bevel=0.24)


def hoof_rasp():
    b = blade("steel", -10.6, 12.4)
    t = teeth(-8.9, 7.0, P.paint("steel", size=0.5, base=0.62, light=0.5, crease=0.7))
    mark = H.shoe_mark("mark", (0, 9.3, 0.02), 2.6, "steel_dark", axis="Z", turn=-40)
    tang = P.box("tang", (1.5, 2.4, 0.9), P.paint("steel", size=0.8, base=0.4), at=(0, 13.0, -0.5), bevel=0.15)
    z = -0.5
    fer = P.lathe("ferrule", [(13.5, 1.2), (13.7, 1.55), (15.0, 1.6), (15.3, 1.75), (15.8, 1.6)], P.paint("steel", size=1.1, base=0.5), sides=8, centre=(0, 0, z))
    grip = P.lathe("grip", [(15.5, 1.5), (15.7, 1.72), (17.5, 1.9), (20.0, 2.3), (22.2, 2.4), (23.8, 2.15), (24.2, 1.95)], P.paint("red", size=1.8, base=0.48, light=0.38), sides=8, centre=(0, 0, z))
    band = P.lathe("end_band", [(23.9, 2.05), (24.1, 2.3), (25.6, 2.2), (26.3, 1.4)], P.paint("black", size=1.3, base=0.5), sides=8, centre=(0, 0, z))
    H.done([b, t, mark, tang, fer, grip, band], "hoof_rasp", H.LIGHT_Y, [("teeth", "blade"), ("mark", "blade"), ("tang", "blade"), ("ferrule", "tang"), ("grip", "ferrule"), ("end_band", "grip")],
           note="act 1", folder=HERE)


def draw_rasp():
    """Dark iron, brass-capped at the tip; red-painted wood, worn bare and wound with rope. (It had a second
    handle standing at the tip, but from the front that was just a red ball: Liam, Dec 26.)"""
    b = blade("iron", -11.0, 12.4, base=0.42)
    t = teeth(-8.0, 7.9, P.paint("steel", size=0.5, base=0.55, light=0.5, crease=0.7))
    z = -0.5
    tang = P.box("tang", (1.6, 2.6, 1.0), P.paint("iron", size=0.8, base=0.5), at=(0, 13.0, z), bevel=0.18)
    fer = P.lathe("ferrule", [(13.4, 1.4), (13.6, 1.85), (14.9, 1.85), (15.1, 1.5)], P.paint("brass", size=1.1, base=0.48), sides=8, centre=(0, 0, z))
    grip = P.lathe("grip", [(14.9, 1.4), (15.3, 1.7), (18.0, 1.65), (21.0, 2.15), (23.2, 2.25), (24.4, 1.5)], P.paint("red", kind="wood", size=1.8, base=0.46, grain=0.7, edge=0.6, light=0.36), sides=8, centre=(0, 0, z))
    w = H.wrap("wrap", 15.7, 18.6, (1.78, 1.78), P.paint("rope", size=0.8), turns=3, z0=z)
    cap = P.box("tip_cap", (6.3, 1.7, 1.5), P.paint("brass", size=1.0, base=0.48), at=(0, -10.5, z), bevel=0.3)
    H.done([b, t, tang, fer, grip, w, cap], "draw_rasp", H.LIGHT_Y, [("teeth", "blade"), ("tang", "blade"), ("ferrule", "tang"), ("grip", "ferrule"), ("wrap", "grip"), ("tip_cap", "blade")],
           note="act 2", folder=HERE)


def silver_rasp():
    """Act 3: a bright silver blade edged in gold, gold teeth, a horseshoe mark, a red grip with a gold pommel.
    (It was a pair of shears that filed like a rasp, which made no sense: Liam, Dec 26.)"""
    z = -0.5
    b = blade("silver", -11.0, 12.4, base=0.44)
    t = teeth(-8.4, 6.8, P.paint("gold", size=0.5, base=0.5, light=0.5, crease=0.7))
    rails = P.join("rails", [P.box("r", (0.7, 20.5, 1.5), P.paint("gold", size=0.9, base=0.48), at=(s * 2.85, -0.4, z), bevel=0.2) for s in (-1, 1)])
    mark = H.shoe_mark("mark", (0, 9.3, 0.02), 2.6, "gold", axis="Z", turn=-40)
    tang = P.box("tang", (1.6, 2.4, 1.0), P.paint("silver", size=0.8, base=0.45), at=(0, 13.0, z), bevel=0.16)
    fer = P.lathe("ferrule", [(13.3, 1.3), (13.5, 1.95), (14.3, 1.95), (14.6, 1.6), (15.2, 1.6), (15.5, 1.95), (16.0, 1.7)], P.paint("gold", size=1.1, base=0.48), sides=8, centre=(0, 0, z))
    grip = P.lathe("grip", [(15.6, 1.55), (15.9, 1.8), (17.8, 1.95), (20.2, 2.35), (22.4, 2.4), (23.9, 2.0)], P.paint("red", size=1.8, base=0.48, light=0.38), sides=8, centre=(0, 0, z))
    pom = P.lathe("pommel", [(23.6, 1.9), (23.9, 2.4), (25.2, 2.4), (26.0, 1.7), (26.5, 0.7)], P.paint("gold", size=1.2, base=0.48), sides=8, centre=(0, 0, z))
    H.done([b, t, rails, mark, tang, fer, grip, pom], "silver_rasp", H.LIGHT_Y, [("teeth", "blade"), ("rails", "blade"), ("mark", "blade"), ("tang", "blade"), ("ferrule", "tang"), ("grip", "ferrule"), ("pommel", "grip")],
           note="act 3", folder=HERE)


for name in H.wanted(["hoof_rasp", "draw_rasp", "silver_rasp"]):
    P.reset()
    globals()[name]()
