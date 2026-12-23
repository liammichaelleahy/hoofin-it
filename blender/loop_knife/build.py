"""Each act's second pick: the loop knife (act 1), the ice chisel (act 2) and the silver pick (act 3).

  Blender -b --factory-startup --python-exit-code 1 --python blender/loop_knife/build.py [-- <model name>]

Writes godot/models/loop_knife.glb, ice_chisel.glb and silver_pick.glb. The origin is the middle of the
cutting edge (the silver pick's point). The loop and the chisel are seen from above (+Z toward you), so
their handles are rolled a quarter turn to show the rivets; the silver pick is seen from the side (+X).
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

GRIP_JOINTS = [("collar", "handle"), ("tang", "handle"), ("rivet_1", "handle"), ("rivet_2", "handle")]


def loop_knife():
    """A steel band bent into a closed oval, standing on its edge, sharp round the bottom"""
    A, B, T, TALL, N = 2.35, 2.75, 0.75, 1.15, 14          # half across, half long, band thickness, band height
    rows = []
    for k in range(N):
        q = 2 * math.pi * (k + 0.5) / N
        c, s = math.cos(q), math.sin(q)
        at = lambda m, z: ((A - m) * c, B - T * 0.5 + (B - m) * s, z)
        rows.append([at(0.12, TALL), at(0, TALL - 0.15), at(0.05, 0.45), at(T - 0.12, 0), at(T, 0.1), at(T, TALL - 0.12), at(T - 0.12, TALL)])
    loop = P.loft("loop", rows, P.paint("steel", size=0.6, base=0.55, light=0.36, edge=0.5), closed=True)
    y = 2 * B - T
    neck = P.sweep("neck", [(0, y - 0.1, 0.62), (0, y + 0.8, 0.75), (0, y + 2.2, 1.5), (0, y + 3.6, 1.6), (0, y + 4.6, 1.6)],
                   [(1.25, 0.5), (0.72, 0.5), (0.55, 0.5), (0.6, 0.5), (0.7, 0.6)], P.paint("steel", size=0.7, base=0.5, light=0.36), power=5)
    obs = [loop, neck] + H.wood_grip(y + 4.2, 11.0, 1.6, turned=True, fat=1.04)
    H.done(obs, "loop_knife", H.LIGHT_Y, [("loop", "neck"), ("neck", "collar")] + GRIP_JOINTS, note="act 1", folder=HERE)


def ice_chisel():
    """A broad flared chisel on a square shank, an iron cap on the butt for the mallet"""
    row = lambda y, w, h: P.ring((0, y, 1.0), (0, 1, 0), w, h, 8, power=6)
    edge = P.loft("edge", [row(0, 2.75, 0.06), row(1.25, 2.62, 0.42)], P.paint("ice", size=0.6, base=0.62, light=0.2))
    body = P.loft("blade", [row(1.2, 2.62, 0.42), row(3.2, 2.3, 0.52), row(4.4, 1.35, 0.62), row(5.0, 0.8, 0.7), row(7.4, 0.72, 0.72)],
                  P.paint("steel_dark", size=0.9, base=0.62, light=0.34, edge=0.7))
    ring = P.lathe("ring", [(5.0, 0.95), (5.2, 1.25), (5.75, 1.25), (5.95, 0.95)], P.paint("iron", size=0.8, base=0.6), sides=8, centre=(0, 0, 1.0))
    obs = [edge, body, ring] + H.wood_grip(7.4, 11.0, 1.0, "wood_dark", "iron", "iron", turned=True, fat=1.08, curve=0.3)
    obs.append(H.wrap("wrap", 14.6, 16.9, (1.98, 1.6), P.paint("rope", size=0.8), turns=3, z0=1.0))
    obs.append(P.lathe("cap", [(17.3, 1.5), (17.4, 1.95), (18.7, 1.95), (19.1, 1.6)], P.paint("iron", size=1.4, base=0.6), sides=8, centre=(0, 0, 1.0)))
    H.done(obs, "ice_chisel", H.LIGHT_Y, [("edge", "blade"), ("ring", "blade"), ("blade", "collar"), ("cap", "handle"), ("wrap", "handle")] + GRIP_JOINTS,
           note="act 2: cracks ice", folder=HERE)


def silver_pick():
    """A small climbing pick: a long silver beak for popping barnacles, a stub of a hammer behind it"""
    beak = [(0, 0, 0), (0, 0.55, 1.5), (0, 1.35, 2.9), (0, 2.5, 4.2), (0, 3.9, 5.0), (0, 5.2, 5.2)]
    size = [(0.08, 0.1), (0.42, 0.34), (0.66, 0.48), (0.85, 0.6), (1.0, 0.72), (0.95, 0.8)]
    head = H.bar("beak", beak, size, P.paint("silver", size=0.8, base=0.54, light=0.36))
    poll = P.box("poll", (1.9, 1.7, 2.1), P.paint("silver", size=1.0, base=0.6, light=0.34), at=(0, 4.6, 6.4), rot=(-14, 0, 0), bevel=0.28)
    gem = P.lathe("stud", [(-1.12, 0.35), (-0.95, 0.72), (0.95, 0.72), (1.12, 0.35)], P.paint("teal", base=0.62, size=0.6), sides=6, axis="X", centre=(0, 4.3, 5.0))
    neck = H.bar("neck", [(0, 4.2, 5.1), (0, 6.0, 5.1), (0, 7.4, 5.1)], [(0.95, 0.7), (0.7, 0.6), (0.8, 0.7)], P.paint("silver", size=0.8, base=0.5, light=0.34))
    obs = [head, poll, gem, neck] + H.wood_grip(7.2, 11.0, 5.1, "marble", "silver", "gold", fat=1.02, grain=0.35)
    H.done(obs, "silver_pick", H.LIGHT_X, [("beak", "poll"), ("stud", "beak"), ("neck", "beak"), ("neck", "collar")] + GRIP_JOINTS, note="act 3: pops barnacles", folder=HERE)


for name in H.wanted(["loop_knife", "ice_chisel", "silver_pick"]):
    P.reset()
    globals()[name]()
