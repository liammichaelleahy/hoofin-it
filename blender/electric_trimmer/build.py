"""The spinning trimmers: act 1's electric trimmer, act 2's angle grinder, act 3's lightning trimmer.

  Blender -b --factory-startup --python-exit-code 1 --python blender/electric_trimmer/build.py [-- <model name>]

Writes godot/models/electric_trimmer.glb, angle_grinder.glb and lightning_trimmer.glb. Seen from above (+Z
toward you). The origin is the front of the disc's rim. The game spins "disc" about its own Z, and hangs
"teeth" and "nut" on it (shoes/tools.gd). Red and black mark the trimming line (Liam).
"""
import math, os, sys
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

R = 6.2
C = (0, R, 0)
ZB = 3.7                    # the height of the motor body


def around(n, k, r, off=0.0):
    a = 2 * math.pi * (k + off) / n - math.pi / 2
    return a, (r * math.cos(a), R + r * math.sin(a))


def disc_teeth(disc_ramp, tooth_ramp, n=8, jag=False):
    """The wheel, thick teeth round its rim (or lightning-bolt points), and the nut under it"""
    plate = H.disc("disc", R - 0.45, -0.4, 0.4, P.paint(disc_ramp, size=1.1, base=0.42, edge=0.6, light=0.3), sides=16, centre=C, bevel=0.25)
    ts = []
    for k in range(n):
        a, (x, y) = around(n, k, R - 0.75)
        if jag:         # a three-cornered spark, swept back
            t = lambda r, d: ((r * math.cos(a + d)), R + r * math.sin(a + d))
            ts.append(P.prism("t", [t(R - 1.9, -0.13), t(R + 0.0, 0.0), t(R + 0.9, 0.3), t(R - 0.35, 0.24), t(R - 1.6, 0.32)], 0.95, P.paint(tooth_ramp, size=0.7, base=0.66, light=0.2), plane="XY", bevel=0.16))
        else:
            ts.append(P.box("t", (1.05, 1.75, 1.15), P.paint(tooth_ramp, size=0.7, base=0.62, light=0.34), at=(x, y, 0), rot=(0, 0, math.degrees(a) + 90 + 60), bevel=0.2))
    slots = [P.lathe("s", [(-0.5, 0.42), (0.5, 0.42)], P.paint("black", base=0.2, size=0.5), sides=6, axis="Z", centre=around(n, k, 3.75, 0.5)[1] + (0,), caps=(None, "flat")) for k in range(n)]
    nut = P.lathe("nut", [(-1.0, 0.8), (-0.9, 1.6), (-0.3, 1.6)], P.paint("steel", size=0.8), sides=6, axis="Z", centre=C)
    return plate, P.join("teeth", ts + (slots if not jag else [])), nut


def gear_head(metal, button):
    """A rounded cast housing over the middle of the disc, widening back to the motor"""
    ov = lambda y, x, zl, zh: P.ring((0, y, (zl + zh) / 2), (0, 1, 0), x, (zh - zl) / 2, 8, power=4)
    head = P.loft("head", [ov(R - 2.4, 1.2, 1.7, 4.2), ov(R - 1.6, 2.2, 1.2, 5.0), ov(R + 0.6, 2.6, 1.0, 5.4), ov(R + 2.6, 2.75, 1.2, 6.0), ov(R + 4.4, 3.0, 1.0, 6.3)],
                  P.paint(metal, size=1.8, base=0.44, light=0.38))
    neck = P.lathe("neck", [(0.2, 1.7), (1.4, 1.9)], P.paint(metal, size=0.8, base=0.4), sides=8, axis="Z", centre=C)
    btn = P.lathe("lock_button", [(4.9, 1.05), (5.85, 1.05), (6.05, 0.75)], P.paint(button, size=0.8, base=0.5), sides=8, axis="Z", centre=(0, R + 0.1, 0))
    return head, neck, btn


def guard(ramp):
    """A half shell over the back of the disc"""
    rows, n = [], 9
    for k in range(n):
        a = math.radians(8 + 164 * k / (n - 1))
        c, s = math.cos(a), math.sin(a)
        q = lambda r, z: (r * c, R + r * s, z)
        rows.append([q(R + 0.95, -0.9), q(R + 0.95, 1.0), q(R + 0.6, 1.3), q(1.5, 1.3), q(1.5, 0.75), q(R + 0.45, 0.75), q(R + 0.45, -0.9)])
    return P.loft("guard", rows, P.paint(ramp, size=1.4, base=0.46, light=0.36, edge=0.7), caps=("flat", "flat"))


def motor(y0, rows, mat, name="body"):
    return P.lathe(name, [(y0 + a, r) for a, r in rows], mat, sides=8, centre=(0, 0, ZB))


def side_handle(mat, band, x0=-2.3):
    """A stubby second handle, screwed into the side of the head"""
    c = (0, R + 1.6, ZB - 0.4)
    g = P.lathe("side_handle", [(x0, 0.75), (x0 - 1.1, 0.75), (x0 - 1.2, 1.9), (x0 - 1.8, 1.9), (x0 - 2.0, 1.15), (x0 - 4.2, 1.35), (x0 - 7.0, 1.4), (x0 - 7.7, 0.9)][::-1], mat, sides=8, axis="X", centre=c)
    b = P.lathe("side_band", [(x0 - 6.0, 1.3), (x0 - 5.85, 1.62), (x0 - 5.1, 1.62), (x0 - 4.95, 1.3)], band, sides=8, axis="X", centre=c)
    return g, b


JOINTS = [("teeth", "disc"), ("nut", "disc"), ("neck", "disc"), ("neck", "head"), ("lock_button", "head"), ("guard", "neck"), ("side_handle", "head"), ("side_band", "side_handle"), ("body", "seam")]


def vents(y, n, r, ramp="black"):
    """Dark slots where you can see them, cut across the top of the body"""
    out = []
    for k in range(n):
        for q in (22, 68, 112, 158):
            if q in (22, 158):
                continue
            a = math.radians(q)
            out.append(P.box("v", (1.35, 0.42, 0.3), P.paint(ramp, base=0.12, light=0.05, edge=0.1), at=(r * math.cos(a), y + k * 0.95, ZB + r * math.sin(a)), rot=(0, 90 - q, 0)))
    return P.join("vents", out)


def electric_trimmer():
    d, t, n = disc_teeth("steel_dark", "steel")
    head, neck, btn = gear_head("steel", "black")
    y = R + 4.0
    collar = motor(y, [(0, 2.8), (0.15, 3.3), (0.9, 3.35), (1.1, 3.0)], P.paint("black", size=1.4, base=0.55), "seam")
    body = motor(y + 0.8, [(0, 3.05), (0.4, 3.35), (3.0, 3.1), (6.5, 2.8), (9.5, 3.1), (9.8, 2.9)], P.paint("red", size=2.4, base=0.46, light=0.4, edge=0.5))
    cap = motor(y + 10.2, [(0, 2.9), (0.3, 3.3), (4.6, 3.2), (5.9, 2.5), (6.0, 1.2)], P.paint("black", size=2.0, base=0.5, light=0.36, edge=0.7), "rear_cap")
    stripe = motor(y + 9.9, [(0, 3.0), (0.1, 3.42), (0.65, 3.42), (0.75, 3.0)], P.paint("steel", size=1.0, base=0.5), "stripe")
    v = vents(y + 11.5, 3, 3.02)
    sw = P.box("switch", (1.3, 2.6, 0.9), P.paint("black", size=0.8, base=0.56), at=(0, y + 5.2, ZB + 2.95), rot=(-6, 0, 0), bevel=0.22)
    cord = P.lathe("cord_stub", [(y + 15.8, 1.0), (y + 16.8, 0.95), (y + 17.0, 0.7), (y + 18.6, 0.5)], P.paint("black", size=0.8, base=0.5), sides=6, centre=(0, 0, ZB))
    g, b = side_handle(P.paint("black", size=1.3, base=0.5, light=0.36, edge=0.6), P.paint("red", size=0.9, base=0.52))
    H.done([d, t, n, head, neck, btn, guard("black"), g, b, collar, body, stripe, cap, v, sw, cord], "electric_trimmer", H.LIGHT_Y,
           JOINTS + [("seam", "head"), ("rear_cap", "body"), ("stripe", "body"), ("vents", "rear_cap"), ("switch", "body"), ("cord_stub", "rear_cap")], note="act 1", spin=[(d, C)], folder=HERE)


def angle_grinder():
    """Act 2: a heavy workshop grinder, dented iron and chipped red, an orange stone wheel, leather on the grip"""
    d = H.disc("disc", R, -0.55, 0.55, P.paint("rust", size=1.2, base=0.55, light=0.3, grain=0.6, scale=1.5), sides=14, centre=C, bevel=0.3)
    ts = P.join("teeth", [P.box("t", (0.6, 2.2, 1.26), P.paint("iron", size=0.5, base=0.2), at=around(7, k, R - 1.35)[1] + (0,), rot=(0, 0, math.degrees(around(7, k, 1)[0]) + 90 + 28), bevel=0.1) for k in range(7)])
    n = P.lathe("nut", [(-1.1, 0.9), (-1.0, 1.7), (-0.3, 1.7)], P.paint("iron", size=0.8), sides=6, axis="Z", centre=C)
    head, neck, btn = gear_head("iron", "brass")
    y = R + 4.0
    collar = motor(y, [(0, 2.8), (0.15, 3.6), (1.3, 3.6), (1.5, 3.0)], P.paint("iron", size=1.4, base=0.6, edge=0.7), "seam")
    bolts = P.join("bolts", [P.lathe("b", [(y - 0.5, 0.5), (y + 0.1, 0.5)], P.paint("brass", size=0.5, base=0.6), sides=6, centre=(3.0 * math.cos(math.radians(q)), 0, ZB + 3.0 * math.sin(math.radians(q)))) for q in (40, 90, 140)])
    body = motor(y + 1.2, [(0, 3.2), (0.4, 3.55), (5.4, 3.55), (5.8, 3.2)], P.paint("red", size=2.4, base=0.42, light=0.4, edge=0.8, grain=0.4, scale=0.7))
    rib = P.join("ribs", [motor(y + 2.0 + k * 1.5, [(0, 3.4), (0.1, 3.85), (0.65, 3.85), (0.75, 3.4)], P.paint("red", size=1.0, base=0.5, light=0.4, edge=0.7), "r") for k in range(3)])
    grip = motor(y + 6.6, [(0, 2.7), (0.3, 2.6), (7.6, 2.6), (8.0, 2.9)], P.paint("leather", size=2.0, base=0.5), "grip")
    wr = H.wrap("wrap", y + 7.3, y + 13.6, (2.72, 2.72), P.paint("leather_tan", size=0.9, base=0.46), turns=5, z0=ZB)
    cap = motor(y + 14.3, [(0, 2.8), (0.2, 3.35), (2.0, 3.35), (2.7, 2.6), (2.8, 1.2)], P.paint("iron", size=1.6, base=0.54, light=0.36, edge=0.7), "rear_cap")
    ring = P.lathe("cord_stub", [(y + 16.9, 0.95), (y + 17.9, 0.95), (y + 18.1, 0.65), (y + 19.4, 0.5)], P.paint("black", size=0.8, base=0.5), sides=6, centre=(0, 0, ZB))
    g, b = side_handle(P.paint("leather", size=1.3, base=0.5, light=0.36), P.paint("red", size=0.9, base=0.52))
    H.done([d, ts, n, head, neck, btn, guard("iron"), g, b, collar, bolts, body, rib, grip, wr, cap, ring], "angle_grinder", H.LIGHT_Y,
           JOINTS + [("seam", "head"), ("bolts", "seam"), ("ribs", "body"), ("grip", "body"), ("wrap", "grip"), ("rear_cap", "grip"), ("cord_stub", "rear_cap")], note="act 2", spin=[(d, C)], folder=HERE)


def lightning_trimmer():
    """Act 3: a thunderbolt with a handle: a storm-blue wheel throwing sparks, gold castings, red enamel, marble"""
    d, t, n = disc_teeth("gold", "storm", n=7, jag=True)
    core = P.lathe("glow", [(0.3, 3.9), (0.62, 3.7), (0.62, 1.5)], P.paint("storm", size=1.0, base=0.6, light=0.2), sides=14, axis="Z", centre=C)
    t = P.join("teeth", [t, core])
    head, neck, btn = gear_head("gold", "storm")
    y = R + 4.0
    collar = motor(y, [(0, 2.8), (0.15, 3.5), (1.0, 3.5), (1.2, 3.0)], P.paint("gold", size=1.4, base=0.52), "seam")
    body = motor(y + 0.9, [(0, 3.0), (0.4, 3.3), (4.0, 3.15), (6.6, 2.9), (7.0, 2.7)], P.paint("red", size=2.2, base=0.46, light=0.42))
    b2 = motor(y + 7.6, [(0, 2.7), (0.2, 3.3), (0.95, 3.3), (1.15, 2.7)], P.paint("gold", size=1.2, base=0.52), "stripe")
    grip = motor(y + 8.5, [(0, 2.5), (0.3, 2.7), (3.0, 2.5), (6.2, 2.75), (6.5, 2.5)], P.paint("marble", size=2.0, base=0.48, grain=0.45), "grip")
    cap = motor(y + 14.7, [(0, 2.5), (0.2, 3.2), (1.3, 3.2), (2.2, 2.0), (3.6, 0.4)], P.paint("gold", size=1.4, base=0.52), "rear_cap")
    bolt = lambda f, dy: [(f * a, y + dy + b) for a, b in ((-0.3, 0), (1.3, 0), (0.55, 1.9), (1.5, 1.9), (-1.0, 5.4), (-0.3, 2.9), (-1.2, 2.9))]
    mark = P.prism("bolt", bolt(1, 1.6), 0.5, P.paint("gold", size=0.8, base=0.78, light=0.2), plane="XY", at=(0, 0, ZB + 3.1), bevel=0.12)
    g, b = side_handle(P.paint("marble", size=1.3, base=0.48, grain=0.4), P.paint("gold", size=0.9, base=0.52))
    H.done([d, t, n, head, neck, btn, guard("gold"), g, b, collar, body, b2, grip, cap, mark], "lightning_trimmer", H.LIGHT_Y,
           JOINTS + [("seam", "head"), ("stripe", "body"), ("grip", "stripe"), ("rear_cap", "grip"), ("bolt", "body")], note="act 3", spin=[(d, C)], folder=HERE)


for name in H.wanted(["electric_trimmer", "angle_grinder", "lightning_trimmer"]):
    P.reset()
    globals()[name]()
