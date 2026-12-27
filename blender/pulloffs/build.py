"""The shoe pull-offs: long pincers that grip an old shoe or a nail head and lever it off.

  Blender -b --factory-startup --python-exit-code 1 --python blender/pulloffs/build.py

Writes godot/models/pulloffs.glb. Blunt round jaws (the nippers' are square and sharp), long arms and black
grips (the nippers' are red), so the two read as different tools. Seen from above (+Z toward you); the origin
is where the jaws meet. half_a opens with a + turn about the bolt, half_b with a - (shoes/pulloffs.gd).
"""
import math, os, sys
from mathutils import Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

PY = 6.6


def half(name, s):
    jaw = P.prism("jaw", [(1.1, 0.25), (2.3, 0.7), (3.3, 1.9), (3.55, 3.5), (3.0, 5.1), (1.6, 6.6), (0.4, 5.9), (0.8, 4.9), (1.55, 4.1), (1.75, 3.1), (1.4, 2.2), (0.7, 1.7)], 2.2,
                  P.paint("steel_dark", size=1.2, base=0.5, light=0.36, edge=0.7), plane="XY", bevel=0.42)
    bite = P.prism("bite", [(0.0, 0.0), (0.9, 0.0), (1.55, 0.35), (1.5, 1.9), (0.7, 1.9), (0.0, 1.35)], 2.5, P.paint("steel", size=0.7, base=0.66, light=0.3), plane="XY", bevel=0.24)
    boss = P.lathe("boss", [(0.0, 1.9), (0.85, 1.9), (1.1, 1.6)], P.paint("steel_dark", size=1.1, base=0.5), sides=8, axis="Z", centre=(0, PY, 0))
    end = lambda t: (-1.5 - 2.6 * t, 11.5 + 23.0 * t, 0)
    arm = P.sweep("arm", [(0.5, PY - 0.2, 0.55), (-0.7, PY + 1.6, 0.5), (-1.25, PY + 3.4, 0.15), end(0), end(0.46)], [(1.05, 0.55), (0.9, 0.55), (0.8, 0.6), (0.75, 0.62), (0.72, 0.62)],
                  P.paint("steel", size=0.9, base=0.4, light=0.36), power=5)
    grip = P.sweep("grip", [end(t) for t in (0.4, 0.415, 0.44, 0.6, 0.78, 0.92, 1.0)], [(0.9, 0.8), (1.4, 1.2), (1.3, 1.1), (1.25, 1.1), (1.45, 1.25), (1.45, 1.25), (0.85, 0.75)],
                   P.paint("black", size=1.3, base=0.52, light=0.4, edge=0.8), sides=8)
    bands = []
    for t in (0.52, 0.86):
        x, y, z = end(t)
        bands.append(P.lathe("b", [(y - 0.45, 1.25), (y - 0.3, 1.62), (y + 0.3, 1.62), (y + 0.45, 1.25)], P.paint("gold", size=0.8, base=0.5), sides=8, centre=(x, 0, 0)))
    ob = P.join(name, [jaw, bite, boss, arm, grip] + bands)
    if s < 0:
        ob.data.transform(Matrix.Diagonal((-1, 1, -1, 1)))
    ob.data.transform(Matrix.Translation((0, -PY * P.CM, 0)))
    ob.location = (0, PY * P.CM, 0)
    return ob


P.reset()
bolt = P.lathe("pivot_bolt", [(-1.3, 0.7), (-1.15, 1.0), (1.15, 1.0), (1.5, 0.9), (1.65, 0.5)], P.paint("brass", size=0.7, base=0.5), sides=8, axis="Z", centre=(0, PY, 0))
obs = [half("half_a", 1), half("half_b", -1), bolt]
H.done(obs, "pulloffs", H.LIGHT_Y, [("half_a", "pivot_bolt"), ("half_b", "pivot_bolt")], folder=HERE)
