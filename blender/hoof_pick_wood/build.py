"""The starter hoof pick (act 1), and the picks that start acts 2 and 3: a hooked steel claw on a short handle.

  Blender -b --factory-startup --python-exit-code 1 --python blender/hoof_pick_wood/build.py [-- <model name>]

Writes godot/models/hoof_pick_wood.glb, trail_pick.glb and bronze_pick.glb. The origin is the claw's tip;
the claw curls down and back under itself in the Y-Z plane, so the game shows it side-on (+X toward you).
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

R = 1.75              # the curl's radius
CURL = 186            # how far round it goes, degrees
SHANK = 3.4           # straight rod between the curl and the handle

LOOKS = {
    "hoof_pick_wood": dict(metal="steel", wood="wood", trim="brass", thong="leather_tan", note="act 1: warm wood, brass, a leather thong"),
    "trail_pick": dict(metal="iron", wood="wood_dark", trim="iron", wrap="rope", note="act 2: dark wood, black iron, a rope-wound grip"),
    "bronze_pick": dict(metal="bronze", wood="marble", trim="gold", note="act 3: cast bronze on a marble handle"),
}


def claw(metal):
    """A forged bar: square at the handle, curling round, then flattened into a broad blunt tip"""
    pts, sizes = [(0, SHANK + 1.2, 2 * R), (0, SHANK, 2 * R), (0, 0.9, 2 * R)], [(0.62, 0.62), (0.56, 0.58), (0.52, 0.6)]
    n = 9
    for k in range(n):
        t = k / (n - 1)
        a = math.radians(CURL * t)
        pts.append((0, -R * math.sin(a), R + R * math.cos(a)))
        sizes.append((0.54 - 0.12 * t - (0.2 if k == n - 1 else 0), 0.6 + 0.42 * max(0, t - 0.35)))
    pts.append((0, pts[-1][1] + 0.75, pts[-1][2] + 0.12))
    sizes.append((0.1, 0.86))
    tip = pts[-1]
    ob = H.bar("hook", pts, sizes, P.paint(metal, size=0.6, base=0.5, light=0.36, edge=0.5))
    H.shift([ob], (0, -tip[1], -tip[2]))
    return ob, tip


for name in H.wanted(LOOKS):
    k = LOOKS[name]
    P.reset()
    hook, tip = claw(k["metal"])
    y0, z0 = SHANK - tip[1] + 0.5, 2 * R - tip[2]
    obs = [hook] + H.wood_grip(y0, 11.0, z0, k["wood"], k["metal"], k["trim"], thong=k.get("thong"), fat=1.06, grain=0.35 if k["wood"] == "marble" else 0.6)
    joints = [("hook", "collar"), ("collar", "handle"), ("tang", "handle"), ("rivet_1", "handle"), ("rivet_2", "handle")]
    if k.get("wrap"):
        obs.append(H.wrap("wrap", y0 + 7.0, y0 + 10.4, (1.62, 2.02), P.paint(k["wrap"], size=0.8), turns=4, z0=z0 + 0.3))
        joints.append(("wrap", "handle"))
    H.done(obs, name, H.LIGHT_X, joints, note=k["note"], folder=HERE)
