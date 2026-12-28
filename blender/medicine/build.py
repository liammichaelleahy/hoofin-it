"""What patches up a sore spot (Liam, Dec 28): a spray bottle, a tin of powder and a roll of bandage.

  ONLY=spray Blender -b --factory-startup --python-exit-code 1 --python blender/medicine/build.py     (or powder, wrap)

Writes godot/models/med_spray.glb, med_powder.glb and med_wrap.glb. Sizes in cm, fronts toward -Y (the player).
Each has its working end at the origin: the spray's nozzle (it sprays toward -X), the tin's lid (it shakes out
toward +Z; the game tips it over), the middle of the roll. "trigger" is its own piece, hinged at its origin.
The mint is Liam's: the green spray in Nate the Hoof Guy's videos, about #61FFD8 (godot/scripts/phases/mend.gd MINT).
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import bpy
from mathutils import Matrix, Vector

P.RAMPS["mint"] = ["#123a4a", "#1c6b70", "#2ba892", "#4fe0bd", "#8dfbdc", "#e2fff2"]
P._KIND["mint"] = "plain"
LIGHT = (-0.35, -0.6, 0.75)

HEART = [(0, -1.0), (.55, -.5), (1.0, .05), (1.0, .55), (.7, .88), (.35, .88), (0, .5),
         (-.35, .88), (-.7, .88), (-1.0, .55), (-1.0, .05), (-.55, -.5)]


def heart(name, at, size, mat, depth=.5):
    return P.prism(name, [(x * size, z * size) for x, z in reversed(HEART)], depth, mat, plane="XZ", at=at, bevel=.08)


def spray():
    mint = P.paint("mint", size=3, base=.55, light=.3)
    white = P.paint("cream", size=2, base=.62, light=.3)
    red = P.paint("red", size=1.4, base=.5, light=.32)
    # the bottle hangs down and to the right of its nozzle
    bx = 6.4
    body = P.lathe("body", [(-17.4, 3.3), (-17.0, 3.9), (-8.4, 3.9), (-6.6, 3.3), (-5.0, 1.7), (-3.4, 1.55)], mint, 14, "Z", centre=(bx, 0, 0), caps=("flat", "flat"), sharp=40)
    label = P.lathe("label", [(-15.4, 3.95), (-15.2, 4.1), (-9.6, 4.1), (-9.4, 3.95)], white, 14, "Z", centre=(bx, 0, 0), caps=(None, None))
    mark = heart("mark", (bx, -4.05, -12.3), 1.75, red, .5)
    collar = P.lathe("collar", [(-4.2, 2.0), (-4.0, 2.2), (-2.4, 2.2), (-2.2, 1.9)], red, 12, "Z", centre=(bx, 0, 0), caps=("flat", "flat"))
    top = P.prism("top", [(1.0, -.95), (4.2, -.95), (5.0, -2.4), (8.2, -2.4), (9.6, -.6), (9.2, 1.1), (7.0, 1.7), (1.0, .95)], 2.7, white, plane="XZ", bevel=.4)
    tip = P.lathe("tip", [(.1, .75), (.3, .95), (1.3, .95), (1.5, .8)], red, 8, "X", caps=("flat", "flat"))
    trig = P.sweep("trigger", [(3.9, 0, -.8), (3.3, 0, -2.4), (2.7, 0, -4.0), (2.5, 0, -5.2)], [(.75, .55), (.75, .5), (.7, .45), (.6, .4)], red, sides=6)
    bottle = P.join("bottle", [body, label, mark, collar, top, tip])
    trig.data.transform(Matrix.Translation(Vector((-3.9, 0, .8)) * P.CM))
    trig.location = Vector((3.9, 0, -.8)) * P.CM
    bpy.context.view_layer.update()
    P.finish_model([bottle, trig], "med_spray", 512, LIGHT, samples=16)


def powder():
    tin = P.paint("gold", size=2.5, base=.5, light=.32)
    band = P.paint("cream", size=2.5, base=.6, light=.3)
    lid = P.paint("steel", size=1.6, base=.5, light=.34)
    red = P.paint("red", size=1.4, base=.5, light=.32)
    dark = P.paint("black", size=1, base=.2)
    obs = [P.lathe("tin", [(-11.6, 3.4), (-11.3, 3.7), (-1.9, 3.7), (-1.6, 3.5)], tin, 14, "Z", caps=("flat", "flat"), sharp=40),
           P.lathe("band", [(-10.0, 3.72), (-9.8, 3.88), (-3.6, 3.88), (-3.4, 3.72)], band, 14, "Z", caps=(None, None)),
           P.lathe("lid", [(-1.9, 3.8), (-1.7, 3.95), (-.6, 3.95), (-.1, 3.3), (.1, 2.2)], lid, 14, "Z", caps=("flat", "flat"), sharp=40)]
    # the label shows whichever way the tin is tipped
    for i, a in enumerate((0, 90, -90, 180)):
        h = heart("mark%d" % i, (0, -3.85, -6.7), 1.7, red, .5)
        h.data.transform(Matrix.Rotation(math.radians(a), 4, "Z")); obs.append(h)
    for i in range(7):
        a = 2 * math.pi * i / 6; r = 0 if i == 6 else 1.45
        obs.append(P.lathe("hole%d" % i, [(.05, .36), (.2, .36)], dark, 6, "Z", centre=(r * math.cos(a), r * math.sin(a), 0), caps=("flat", "flat")))
    P.finish_model([P.join("tin_all", obs)], "med_powder", 512, LIGHT, samples=16)


def wrap():
    cloth = P.paint("cream", kind="cloth", size=2.4, base=.56, light=.3, grain=.26)
    core = P.paint("leather_tan", size=1.4, base=.4)
    edge = P.paint("cream", size=.7, base=.36, light=.2, crease=.7)
    obs = [P.lathe("roll", [(-3.3, 2.3), (-3.1, 2.55), (3.1, 2.55), (3.3, 2.3)], cloth, 16, "Z", caps=("flat", "flat"), sharp=40),
           P.lathe("core", [(-3.42, .75), (3.42, .75)], core, 10, "Z", caps=("flat", "flat"))]
    mint = P.paint("mint", size=1, base=.5, light=.3)
    for z in (-2.45, 2.45):
        obs.append(P.lathe("thread", [(z - .16, 2.53), (z - .14, 2.62), (z + .14, 2.62), (z + .16, 2.53)], mint, 16, "Z", caps=(None, None)))
    for s in (-1, 1):                               # the wound layers, showing at each end
        for r in (1.15, 1.6, 2.05):
            obs.append(P.sweep("coil", [(r * math.cos(2 * math.pi * k / 14), r * math.sin(2 * math.pi * k / 14), s * 3.34) for k in range(15)], (.12, .12), edge, sides=4))
    P.finish_model([P.join("roll_all", obs)], "med_wrap", 256, LIGHT, samples=16)


P.reset()
{"spray": spray, "powder": powder, "wrap": wrap}[os.environ.get("ONLY", "spray")]()
