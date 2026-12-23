"""Long steel tweezers for pulling out finds and stuck stones.

  Blender -b --factory-startup --python-exit-code 1 --python blender/tweezers/build.py

Writes godot/models/tweezers.glb. Seen from above (+Z toward you), the origin between the tips. arm_a (+X) and
arm_b (-X) hinge where they join at the back, which is their own origins (barn/tweezers.gd squeezes them).
"""
import os, sys
from mathutils import Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

L = 21.0


def arm(name, s):
    spring = P.sweep("s", [(s * 0.45, L + 0.6, 0), (s * 0.75, L - 1.5, 0), (s * 1.55, L - 5.0, 0), (s * 2.1, L - 10.0, 0), (s * 2.0, 6.0, 0), (s * 2.05, 3.6, 0)],
                     [(0.42, 0.75), (0.42, 0.85), (0.42, 1.0), (0.45, 1.1), (0.45, 0.95), (0.45, 0.75)], P.paint("steel", size=0.8, base=0.42, light=0.36), power=5)
    tip = P.sweep("t", [(s * 2.1, 4.0, 0), (s * 1.95, 2.2, 0), (s * 2.25, 0.9, 0), (s * 2.05, -0.1, 0)], [(0.5, 0.8), (0.48, 0.65), (0.42, 0.55), (0.25, 0.42)], P.paint("steel", size=0.6, base=0.68, light=0.3), power=5)
    pads = [P.box("p", (0.75, 0.75, 2.45), P.paint("black", size=0.7, base=0.5), at=(s * (2.22 - 0.01 * k), 12.2 - 1.35 * k, 0), bevel=0.18) for k in range(4)]
    ob = P.join(name, [spring, tip] + pads)
    ob.data.transform(Matrix.Translation((0, -L * P.CM, 0)))
    ob.location = (0, L * P.CM, 0)
    return ob


P.reset()
cap = P.box("cap", (2.7, 3.2, 2.5), P.paint("brass", size=1.0, base=0.5), at=(0, L + 0.7, 0), bevel=0.45)
pin = P.lathe("pin", [(-1.55, 0.4), (-1.4, 0.65), (1.4, 0.65), (1.55, 0.4)], P.paint("steel", size=0.6, base=0.55), sides=6, axis="Z", centre=(0, L + 0.6, 0))
H.done([arm("arm_a", 1), arm("arm_b", -1), cap, pin], "tweezers", H.LIGHT_Y, [("arm_a", "cap"), ("arm_b", "cap"), ("pin", "cap")], folder=HERE)
