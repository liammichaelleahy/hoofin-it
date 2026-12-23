"""Each act's third pick: the hoof knife (act 1), the mud scraper (act 2) and the golden scraper (act 3).

  Blender -b --factory-startup --python-exit-code 1 --python blender/hoof_knife/build.py [-- <model name>]

Writes godot/models/hoof_knife.glb, mud_scraper.glb and golden_scraper.glb. The origin is the middle of the
cutting edge. The knife is seen from the side (+X toward you), so its hooked tip shows; the two scrapers are
seen from above (+Z), so their handles are rolled a quarter turn to show the rivets.
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H

GRIP_JOINTS = [("collar", "handle"), ("tang", "handle"), ("rivet_1", "handle"), ("rivet_2", "handle")]


def hoof_knife():
    """A strip of steel, straight out of the handle, sweeping down, its tip curled into a small hook"""
    pts = H.turtle((0, 0), 180, [(4.2, -4), (4.6, 62), (4.1, 175), (0.5, 0)], step=2.0)
    n = len(pts) - 1
    wide = [2.1 if k / n < 0.45 else 2.1 - 1.25 * min(1, (k / n - 0.45) / 0.4) for k in range(n + 1)]
    wide[-1] = 0.6
    obs = H.blade("blade", pts, wide, 0.72, "steel", side=1)
    mid = pts[next(k for k in range(n) if pts[k][1] < -6.0)]         # the origin: on the edge, where the sweep is
    off = (0, -mid[1] - 0.1, -mid[2] + 0.75)
    H.shift(obs, off)
    obs += H.wood_grip(off[1] - 0.2, 11.6, off[2], fat=1.06)
    H.done(obs, "hoof_knife", H.LIGHT_X, [("blade", "blade_edge"), ("blade", "collar")] + GRIP_JOINTS, note="act 1", folder=HERE)


def mud_scraper():
    """A wide dished iron blade, like a boot scraper, on a forked socket"""
    N = 9
    def row(y, half, lift, th, sag):
        top, bot = [], []
        for k in range(N):
            u = -1 + 2 * k / (N - 1)
            z = lift + 0.75 * u * u                    # dished: the corners lift
            yy = y + sag * u * u
            top.append((u * half, yy, z + th)); bot.append((u * half, yy, z - th))
        return top + bot[::-1]
    edge = P.loft("edge", [row(0, 3.7, 0.1, 0.05, 0.35), row(1.1, 3.75, 0.25, 0.34, 0.25)], P.paint("steel", size=0.5, base=0.72, light=0.25), caps=("flat", "flat"))
    body = P.loft("blade", [row(1.05, 3.75, 0.25, 0.34, 0.25), row(3.2, 3.5, 0.7, 0.36, 0.1), row(4.2, 2.6, 1.0, 0.4, 0.1)],
                  P.paint("iron", size=1.0, base=0.6, light=0.36, edge=0.6), caps=("flat", "flat"))
    fork = [P.sweep("f%d" % s, [(s * 1.9, 2.4, 1.2), (s * 1.7, 3.8, 1.75), (s * 0.55, 5.6, 1.75), (0, 6.6, 1.75), (0, 7.6, 1.75)],
                    [(0.42, 0.32), (0.45, 0.4), (0.5, 0.5), (0.7, 0.6), (0.75, 0.65)], P.paint("iron", size=0.7, base=0.5, light=0.36), power=5) for s in (-1, 1)]
    fork = P.join("fork", fork)
    pins = P.join("pins", [P.lathe("n%d" % s, [(0.6, 0.55), (1.75, 0.55), (1.95, 0.3)], P.paint("brass", size=0.6, base=0.66), sides=6, axis="Z", centre=(s * 1.9, 2.45, 0)) for s in (-1, 1)])
    obs = [edge, body, fork, pins] + H.wood_grip(7.5, 11.4, 1.75, "wood_dark", "iron", "iron", turned=True, fat=1.1, curve=0.35)
    obs.append(H.wrap("wrap", 15.2, 18.0, (2.02, 1.62), P.paint("leather_tan", size=0.8), turns=3, z0=1.75))
    H.done(obs, "mud_scraper", H.LIGHT_Y, [("edge", "blade"), ("fork", "blade"), ("pins", "fork"), ("fork", "collar"), ("wrap", "handle")] + GRIP_JOINTS,
           note="act 2: wet mud comes off clean", folder=HERE)


def golden_scraper():
    """A golden scallop shell, its wide lip the cutting edge, on a marble handle"""
    RIBS = 7
    N = RIBS * 2 + 1
    def row(t, th):                   # t: 0 at the lip, 1 at the shell's hinge
        r = 6.0 * (1 - t) + 0.75 * t
        top, bot = [], []
        for k in range(N):
            a = math.radians(-50 + 100 * k / (N - 1))
            rib = (0.32 if k % 2 else -0.05) * (0.35 + 0.65 * (1 - t))
            scal = (0.42 if k % 2 else 0.0) * (1 - t)
            z = 0.55 + 1.0 * math.sin(math.pi * min(1, t * 0.9 + 0.1)) + rib
            p = ((r + scal) * math.sin(a), 6.4 - (r + scal) * math.cos(a), z)
            top.append((p[0], p[1], z + th)); bot.append((p[0], p[1], z - rib - th))
        return top + bot[::-1]
    lip = P.loft("edge", [row(0, 0.06), row(0.17, 0.3)], P.paint("gold", size=0.5, base=0.8, light=0.2), caps=("flat", "flat"))
    shell = P.loft("blade", [row(0.16, 0.3), row(0.45, 0.34), row(0.78, 0.36), row(1.0, 0.4)], P.paint("gold", size=0.9, base=0.47, light=0.4, crease=0.9), caps=("flat", "flat"))
    knot = P.lathe("hinge", [(4.8, 0.9), (5.1, 1.35), (6.0, 1.35), (6.5, 0.85), (7.6, 0.8)], P.paint("gold", size=0.9, base=0.55), sides=8, centre=(0, 0, 1.3))
    gem = P.lathe("pearl", [(2.3, 0.75), (2.75, 0.75), (3.1, 0.35)], P.paint("pink", size=0.7, base=0.7), sides=8, axis="Z", centre=(0, 5.6, 0))
    obs = [lip, shell, knot, gem] + H.wood_grip(7.4, 11.4, 1.3, "marble", "gold", "gold", turned=True, fat=1.06, curve=0.4, grain=0.35)
    H.shift(obs, (0, 0, -0.5))
    H.done(obs, "golden_scraper", H.LIGHT_Y, [("edge", "blade"), ("hinge", "blade"), ("pearl", "hinge"), ("hinge", "collar")] + GRIP_JOINTS, note="act 3: peels rainbow crust", folder=HERE)


for name in H.wanted(["hoof_knife", "mud_scraper", "golden_scraper"]):
    P.reset()
    globals()[name]()
