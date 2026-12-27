"""Shapes the hand tools share, on top of the painting kit (paint.py): handles, rivets, collars, wraps,
flat bars, and the finishing step. Every tool is built in cm with its working point at the origin and its
handle along +Y. In the game it lies across the screen, handle down and to the right (kit.gd posed()).

These are drawn small, about 3 painted pixels to a cm, so anything thinner than 0.4 cm disappears:
make few, fat parts and let the colours keep them apart.
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

import paint as P

CM = P.CM
# where the painted light comes from, so that it falls from the top left of the SCREEN in the game's pose
LIGHT_X = (0.3, -0.62, 0.72)        # tools that show their +X side (hooks, knives, hammers, the nailer)
LIGHT_Y = (-0.72, -0.62, 0.3)       # tools that show their top, +Z (loop knife, nippers, rasp, trimmer)
LIGHT_UNDER = (0.72, -0.62, -0.3)   # the grinder: held turned over, so its underside shows

# small things need stronger light and dark than big ones: more painted light, a deeper middle tone, less grain
for r in P._RECIPES.values():
    r["light"] *= 1.7
    r["base"] -= 0.05
    r["grain"] *= 0.8
P._RECIPES["steel"]["base"] -= 0.04
P._RECIPES["steel"]["edge"] *= 0.7
# the barn's light is warm, so the tools' metals are painted cooler (steel) or richer (brass, gold) than they should look
P.RAMPS.update({
    "steel":      ["#1c2138", "#39466a", "#617497", "#8ea6c4", "#bed3e8", "#f2faff"],
    "steel_dark": ["#10121f", "#20263e", "#364260", "#54658a", "#7f95b5", "#bccfe4"],
    "silver":     ["#2a2f5e", "#566399", "#8a9dcb", "#bccfea", "#e2eefb", "#ffffff"],
    "iron":       ["#14121e", "#2a2735", "#443f50", "#625c6b", "#89828c", "#bdb4b4"],
    "brass":      ["#3c1a26", "#743c22", "#ad6a1c", "#dd9a22", "#f8bf28", "#fff09a"],
    "gold":       ["#4c1e28", "#924a1e", "#cd7e14", "#f0ae26", "#ffd23c", "#ffe48c"],
    "red":        ["#280a2c", "#540e34", "#8c1232", "#c41c30", "#e6363c", "#ff8078"],
    "bronze":     ["#260f24", "#542420", "#8a4522", "#bb6e2a", "#e3a048", "#ffdc94"],
    "black":      ["#07070f", "#100f19", "#1b1a26", "#2c2a38", "#4a4857", "#8a8796"],
})

# how much deeper each colour's middle tone sits than the number a build script asks for: judged in the game,
# where the barn's light lifts everything
DEEPER = {"steel": 0.08, "silver": 0.10, "iron": 0.10, "bronze": 0.12, "copper": 0.12, "ice": 0.16, "storm": 0.2, "gold": 0.0, "marble": 0.04}
_paint = P.paint


def paint(ramp, kind=None, **k):
    if ramp in DEEPER:
        r = P._RECIPES[kind or P._KIND.get(ramp, "default")]
        k["base"] = k.get("base", r["base"]) - DEEPER[ramp]
    return _paint(ramp, kind, **k)


P.paint = paint             # the build scripts' P.paint, from here on


def prism(name, outline, depth, mat, plane="YZ", at=(0, 0, 0), bevel=0.0, **kw):
    """paint.py's prism, but safe for outlines that bend inward (a horseshoe, a lightning bolt): that one works
    out its triangles before the faces know which way they point, which fills in the bend when seen side-on"""
    ax = {"XY": (0, 1, 2), "YZ": (1, 2, 0), "XZ": (0, 2, 1)}[plane]
    bm = bmesh.new()
    lay = []
    for s in (-0.5, 0.5):
        vs = []
        for a, b in outline:
            p = [0, 0, 0]
            p[ax[0]], p[ax[1]], p[ax[2]] = a + at[ax[0]], b + at[ax[1]], s * depth + at[ax[2]]
            vs.append(bm.verts.new(p))
        lay.append(vs)
    n = len(outline)
    f0, f1 = bm.faces.new(lay[0]), bm.faces.new(list(reversed(lay[1])))
    for k in range(n):
        bm.faces.new([lay[0][k], lay[0][(k + 1) % n], lay[1][(k + 1) % n], lay[1][k]])
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list({e for f in (f0, f1) for e in f.edges}), offset=bevel, segments=1, affect="EDGES", profile=0.5)
    bm.normal_update()
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return P.make(bm, name, mat, **kw)


P.prism = prism


def wanted(names):
    """Which models to build: all of them, or only those named after -- on the command line"""
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return [n for n in names if not a or n in a]


def oval(y, x, z, zc=0.0, sides=8, power=2.4, xc=0.0):
    """One ring of a handle at y: x and z are half sizes, zc its centre's height"""
    return P.ring((xc, y, zc), (0, 1, 0), x, z, sides, power=power)


def handle(name, rows, mat, sides=8, power=2.4, **kw):
    """A handle from rows of (y, half width x, half height z, centre height)"""
    return P.loft(name, [oval(y, x, z, c, sides, power) for y, x, z, c in rows], mat, **kw)


def bow(t, much):
    """The gentle banana curve all wooden handles share: level ends, the middle lifted"""
    return much * math.sin(math.pi * t)


def wood_grip(y0, length=11.0, z0=0.0, wood="wood", metal="steel", trim="brass", curve=0.55, fat=1.0, turned=False,
              collar=True, grain=0.6, thong=None):
    """The pick line's shared wooden handle (Liam's photos): oval, swelling to a round butt, a banana curve,
    two brass rivets through the side, the steel tang in a slot underneath, and a brass collar in front.
    turned: rolled a quarter turn, so the riveted side is on top (for tools that show their top)."""
    prof = [(0.0, 0.92, 1.12), (0.03, 1.08, 1.3), (0.2, 1.06, 1.28), (0.42, 1.24, 1.5), (0.66, 1.34, 1.66), (0.86, 1.4, 1.8),
            (0.96, 1.2, 1.55), (1.0, 0.7, 0.95)]
    rows = []
    for t, x, z in prof:
        r = oval(y0 + t * length, x * fat, z * fat, z0 + bow(t, curve))
        low = min(p[2] for p in r)
        # the slot: the two lowest points split into four, the middle pair pushed up into the wood
        i = min(range(len(r)), key=lambda k: (round(r[k][2], 4), r[k][0]))
        j = [k for k in range(len(r)) if abs(r[k][2] - low) < 1e-3 and k != i][0]
        a, b = (i, j) if (i + 1) % len(r) == j else (j, i)
        dep = 0.45 if 0.0 < t < 0.95 else 0.02
        sgn = 1 if r[a][0] < r[b][0] else -1
        cut = [(-0.28 * sgn, r[a][1], low), (-0.28 * sgn, r[a][1], low + dep), (0.28 * sgn, r[a][1], low + dep), (0.28 * sgn, r[a][1], low)]
        r = r[:a + 1] + cut + r[a + 1:] if b > a else r + cut
        rows.append(r)
    wd = P.loft("handle", rows, P.paint(wood, grain=grain, size=1.6))
    obs = [wd]
    # the tang: a steel strip lying in the slot
    t0, t1 = 0.06, 0.84
    pts, n = [], 6
    for k in range(n):
        t = t0 + (t1 - t0) * k / (n - 1)
        half = [p for p in prof if p[0] <= t][-1]
        nxt = [p for p in prof if p[0] >= t][0]
        f = 0 if nxt[0] == half[0] else (t - half[0]) / (nxt[0] - half[0])
        zh = (half[2] + (nxt[2] - half[2]) * f) * fat
        pts.append((0, y0 + t * length, z0 + bow(t, curve) - zh * 0.93 + 0.28))
    obs.append(P.sweep("tang", pts, (0.17, 0.2), P.paint(metal, base=0.5), sides=4, turn=0, power=6))
    for k, at in enumerate((0.25, 0.55)):
        obs.append(rivet("rivet_%d" % (k + 1), (0, y0 + at * length, z0 + bow(at, curve) + 0.12), 1.24 * fat + 0.13, 0.62, trim))
    if collar:
        obs.append(P.lathe("collar", [(y0 - 0.55, 1.0 * fat), (y0 - 0.35, 1.28 * fat), (y0 + 0.45, 1.36 * fat), (y0 + 0.75, 1.2 * fat)],
                           P.paint(trim, size=1.2), sides=8, centre=(0, 0, z0)))
    if thong:       # a leather thong through the butt, tied in a knot
        yb, zb = y0 + length, z0
        obs.append(P.sweep("thong", [(0.9, yb - 0.9, zb + 0.1), (1.5, yb + 0.1, zb - 0.5), (0.9, yb + 1.5, zb - 1.5), (0.1, yb + 2.0, zb - 2.6),
                                      (-0.9, yb + 1.2, zb - 1.4), (-1.3, yb - 0.1, zb - 0.4), (-0.9, yb - 0.9, zb + 0.1)], (0.3, 0.3), P.paint(thong), sides=5))
        obs.append(P.box("knot", (0.95, 1.0, 1.0), P.paint(thong, base=0.55), at=(0.1, yb + 1.95, zb - 2.6), rot=(35, 20, 0), bevel=0.25))
    if turned:
        for o in obs:
            o.data.transform(Matrix.Translation((0, 0, z0 * CM)) @ Matrix.Rotation(math.radians(-90), 4, "Y") @ Matrix.Translation((0, 0, -z0 * CM)))
    return obs


def rivet(name, at, reach, r, ramp="brass", sides=8, dome=0.16, axis="X", **tweak):
    """A pin right through the handle, a low domed head on both sides. reach: middle to the head's base"""
    p = [(-reach - dome, r * 0.55), (-reach, r), (-reach + 0.25, r), (reach - 0.25, r), (reach, r), (reach + dome, r * 0.55)]
    return P.lathe(name, p, P.paint(ramp, size=0.8, base=tweak.pop("base", 0.5), **tweak), sides=sides, axis=axis, centre=at)


def bar(name, pts, sizes, mat, up=(1, 0, 0), **kw):
    """A flat forged bar along pts: eight-sided, so its corners are bevelled. With up along X (the default),
    sizes are (half thickness in the Y-Z plane, half width along X)"""
    return P.sweep(name, pts, sizes, mat, sides=8, up=up, power=5, **kw)


def wrap(name, y0, y1, r, mat, turns=5, z0=0.0, width=None, sides=8, curve=None):
    """A strap or cord wound round a handle: separate fat bands, each a little barrel. r: (x, z) half sizes"""
    step = (y1 - y0) / turns
    bm = bmesh.new()
    for k in range(turns):
        a = y0 + step * k + 0.04
        b = a + (width or step - 0.08)
        zc = z0 + (curve((a + b) / 2) if curve else 0)
        rows = [oval(a, r[0] * 0.9, r[1] * 0.9, zc, sides), oval(a + (b - a) * 0.3, r[0] * 1.06, r[1] * 1.06, zc, sides),
                oval(a + (b - a) * 0.7, r[0] * 1.06, r[1] * 1.06, zc, sides), oval(b, r[0] * 0.9, r[1] * 0.9, zc, sides)]
        P.loft(name, rows, mat, bm=bm)
    return P.make(bm, name, mat)


def gold_grip(y0, y1, z0, deep=(1.45, 1.75), core="black", plate="gold", pin="black", thick=0.62, rivets=(0.13, 0.5, 0.87), wood=None):
    """The shoeing line's handle (Liam's idea): a black steel core with a gold plate on each side, held by
    black rivets, the core showing along both edges. deep: half depth at the head and at the butt"""
    d0, d1 = deep
    L = y1 - y0
    def out(m, a, b, c):        # the handle's outline seen from the side, m in from the edges, corners cut by c
        za, zb = d0 - m, d1 - m
        zf = lambda y: za + (zb - za) * (y - y0) / L
        return [(a + c, z0 - zf(a)), (b - c, z0 - zf(b)), (b, z0 - zf(b) + c), (b, z0 + zf(b) - c), (b - c, z0 + zf(b)), (a + c, z0 + zf(a)),
                (a, z0 + zf(a) - c), (a, z0 - zf(a) + c)]
    obs = [P.prism("core", out(0, y0, y1, 0.5), 1.0, P.paint(core, size=1.5, base=0.5, edge=0.6), bevel=0.18)]
    for s, n in ((1, "plate_right"), (-1, "plate_left")):
        obs.append(P.prism(n, out(0.38, y0 + 0.7, y1 - 0.55, 0.6), thick, P.paint(plate, axis="Y", size=1.4, base=0.635 if plate == "gold" else 0.57, light=0.16, grain=0.2), at=(s * (0.45 + thick / 2), 0, 0), bevel=0.2))
    pins = [rivet("pin%d" % k, (0, y0 + t * L, z0), 0.45 + thick, 0.55, pin, base=0.3) for k, t in enumerate(rivets)]
    obs.append(P.join("rivets", pins))
    return obs


def shoe_mark(name, at, size, ramp, axis="X", turn=0.0, thick=0.12, base=0.3):
    """A little horseshoe, the maker's mark, standing a hair proud. axis: the way it faces. size: across, cm"""
    n, r, w = 7, size * 0.5, size * 0.17
    ang = [math.radians(-62 + 304 * k / (n - 1)) for k in range(n)]
    pts = [(r * math.cos(a), r * 1.12 * math.sin(a)) for a in ang] + [((r - w) * math.cos(a), (r * 1.12 - w) * math.sin(a)) for a in reversed(ang)]
    q = math.radians(turn)
    pts = [(a * math.cos(q) - b * math.sin(q), a * math.sin(q) + b * math.cos(q)) for a, b in pts]
    plane = {"X": "YZ", "Y": "XZ", "Z": "XY"}[axis]
    return P.prism(name, pts, thick, P.paint(ramp, base=base, crease=0.2), plane=plane, at=at)


def spins(ob, centre):
    """A part that spins about an upright axle (Blender Z): its origin goes to the axle, turned so that in Godot
    the axle is the part's own Z, which is what the game turns it about"""
    turn = Matrix.Rotation(math.radians(-90), 4, "X")
    m = Matrix.Translation(Vector(centre) * CM) @ turn
    ob.data.transform(m.inverted())
    ob.matrix_world = m
    return ob


def disc(name, r, z0, z1, mat, sides=16, centre=(0, 0, 0), bevel=0.25, turn=0.0):
    """A flat round plate lying down (its axle along Z)"""
    c = Vector(centre)
    rows = [(z0, r - bevel), (z0 + bevel * 0.6, r), (z1 - bevel * 0.6, r), (z1, r - bevel)]
    return P.loft(name, [P.ring(c + Vector((0, 0, z)), (0, 0, 1), q, q, sides, (0, 1, 0), turn) for z, q in rows], mat)


def shift(obs, by):
    for o in obs:
        o.data.transform(Matrix.Translation(Vector(by) * CM))
    return obs


def done(obs, name, light, joints=(), px=256, note="", folder=None, spin=()):
    """Check, paint and export, then write the measured parts list next to the build script.
    spin: [(part, its axle's centre)] for parts the game spins (see spins)"""
    bpy.context.view_layer.update()
    rows = []
    for o in obs:
        s = o.dimensions / CM
        rows.append({"name": o.name, "size_cm": [round(s.x, 2), round(s.y, 2), round(s.z, 2)], "triangles": P.tris([o])})
    ok = P.report(obs, joints)          # checked before the spinning parts are turned about their axles
    if not ok:
        raise SystemExit("%s: a part floats (see JOINT above)" % name)
    for ob, centre in spin:
        spins(ob, centre)
    P.finish_model(obs, name, px=px, light=light)
    if folder:
        f = os.path.join(folder, "parts.json")
        try:
            old = json.load(open(f))
        except (OSError, ValueError):
            old = {}
        if "models" not in old:
            old = {"about": "Written by build.py on every run: what was built, measured (cm). Blender Z up, the working "
                   "point at the origin, the handle along +Y. The shapes themselves are in build.py.", "models": {}}
        old["models"][name] = {"note": note, "triangles": sum(r["triangles"] for r in rows), "parts": rows}
        json.dump(old, open(f, "w"), indent=1)


def blade(name, pts, wide, thick, metal, edge=None, grind=0.42, side=1, base=0.42, up=(1, 0, 0)):
    """A ground blade along pts (in the Y-Z plane), wide[k] across at each point: a flat body and, on one side,
    a bright bevel running down to the sharp edge. side: 1 puts the edge on the inside of a downward curve.
    Returns [body, edge]"""
    pts = [Vector(p) for p in pts]
    body, keen = [], []
    X = Vector(up)
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = t.cross(X).normalized() * side             # from the spine toward the edge
        w = wide[i]
        th = thick * min(1.0, 0.45 + w)
        a, b, c = p - n * w * 0.5, p + n * w * (0.5 - grind), p + n * w * 0.5
        s, m = X * th * 0.5, X * th * 0.36
        bev = n * min(0.16, w * 0.15)
        body.append([a + m, a + bev + s, b + s, b - s, a + bev - s, a - m])
        keen.append([b + s, c + X * 0.05, c - X * 0.05, b - s])
    return [P.loft(name, body, P.paint(metal, size=0.8, base=base, light=0.34), caps=("flat", "flat")),
            P.loft(name + "_edge", keen, P.paint(edge or metal, size=0.5, base=0.8, light=0.2, crease=0.25), caps=("flat", "flat"))]


def turtle(start, heading, moves, step=0.8):
    """A path in the Y-Z plane, walked like a turtle: heading in degrees (180 = forward, along -Y; 270 = down);
    moves: (length, degrees turned over it), + turns left as seen from +X with +Y to the right"""
    y, z = start
    h = heading
    pts = [(0, y, z)]
    for length, turn in moves:
        n = max(1, int(math.ceil(max(length / step if turn == 0 else 1, abs(turn) / 24))))
        for k in range(n):
            h += turn / n / 2
            y += length / n * math.cos(math.radians(h)); z += length / n * math.sin(math.radians(h))
            h += turn / n / 2
            pts.append((0, y, z))
    return pts
