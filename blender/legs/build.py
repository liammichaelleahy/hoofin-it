"""Every animal's lower leg, in the painted-pixel style (Dec 23, 2026). Replaces blender/horse_leg, goat_leg
and cow_leg (Liam's approved legs, still in the game as versions 1 and 2: Shift+L in the barn).

    Blender -b --factory-startup --python blender/legs/build.py -- horse cow goat

Writes godot/models/leg_<kind>.glb: "horse" for one-toed animals, "cow" for the big cloven ones, "goat" for
the small ones. Each has these parts, which hoof.gd shows, hides and tints per animal (LEG_LOOKS):
  leg       hairline, pastern, fetlock with its sesamoid bumps, cannon with the tendons down its back
  bulbs     the two heel bulbs (horse) or the skin in the cleft (cloven)
  claws     dewclaws (cloven)
  fringe    clumps of hair hanging over the heels;  tuft: at the back of the fetlock
  shag      long clumps all over (bison, moose, satyr);  feathers: the Clydesdale's curtains
Hair ("coat") is painted in neutral greys and tinted in the game. Its second set of uvs says how far up the
leg each point is (cm above the heels / 20), so the game can add socks, dark points and stripes.

Which way it faces: the hoof's own space (hoof.gd), in cm: X across, +Y toward the toe, +Z out of the sole
toward the camera, origin in the middle of the outline at the back of the wall. On screen the toe points
down, so -Y is up and hair falls toward +Y. The shape follows Liam's photos (blender/horse_leg/ref,
cow_leg/ref): a waist at the pastern about 0.6 of the hoof's width, then the fetlock swelling out again.
"""
import json
import math
import os
import re
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paint as P  # noqa: E402

PX = 0.95 / 300.0 * 16.0       # cm per drawing pixel (hoof.gd: 0.95 units across 300 pixels, 1 unit = 16 cm)
SIDES = 18
COAT = ["#4f4a55", "#7d767d", "#a69e9d", "#cbc4be", "#e6e0d7", "#f7f3ea"]     # neutral, dark to light: the game tints it
X = Vector((1, 0, 0))
LIGHT = (0.45, -0.5, 0.75)     # up and left on screen, toward the camera
SRC = open(os.path.join(P.ROOT, "godot", "scripts", "hoof.gd"), encoding="utf-8").read()

KINDS = {
    #         pastern: length, half widths at the heel and the waist, half depths; fetlock; cannon (half width, depth)
    "horse": dict(tilt=40, bend=33, plen=7.6, heel=(4.5, 3.5), waist=(3.55, 2.9), fet=(4.75, 4.5), can=(3.55, 3.3), back=1.0),
    "cow":   dict(tilt=40, bend=33, plen=7.4, heel=(4.3, 3.4), waist=(3.5, 2.9), fet=(4.45, 4.0), can=(3.3, 3.0), back=0.7),
    "goat":  dict(tilt=40, bend=33, plen=7.4, heel=(3.9, 3.2), waist=(3.0, 2.6), fet=(3.8, 3.5), can=(2.7, 2.6), back=0.5),
}


# ---------- the game's hoof outlines ----------

def bezier(cmds, steps=16):
    pts, cur = [], None
    for c in cmds:
        q = [Vector((c[i], c[i + 1])) for i in range(1, len(c), 2)]
        if c[0] == "M":
            cur = q[0]; pts.append(cur)
        elif c[0] == "L":
            pts += [cur.lerp(q[0], s / steps) for s in range(1, steps + 1)]; cur = q[0]
        else:
            for s in range(1, steps + 1):
                t = s / steps
                pts.append((1 - t) ** 3 * cur + 3 * (1 - t) ** 2 * t * q[0] + 3 * (1 - t) * t * t * q[1] + t ** 3 * q[2])
            cur = q[2]
    pts.pop()
    return pts


def outlines(kind):
    """The hoof's outline(s) in cm: one for a horse, two claws for the cloven"""
    if kind == "horse":
        pts = bezier(json.loads(re.search(r"const OUTER := (\[.*?\])\n", SRC).group(1)))
        return [[Vector(((p.x - 150) * PX, -(p.y - 150) * PX)) for p in pts]]
    body = re.search(r"const CLAWS := \[\n(.*?)\n\]", SRC, re.S).group(1)
    pts = bezier(json.loads([l for l in body.split("\n") if l.strip()][1].strip().rstrip(",")))
    return [[Vector(((p.x - 150) * s * PX, -(p.y - 150) * PX)) for p in (pts if s > 0 else reversed(pts))] for s in (1, -1)]


def hull(pts):
    ps = sorted({(round(p.x, 5), round(p.y, 5)) for p in pts})

    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and (h[-1][0] - h[-2][0]) * (p[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0]) <= 0:
                h.pop()
            h.append(p)
        return h[:-1]
    return [Vector(p) for p in half(ps) + half(ps[::-1])]


def polar(poly, n, centre=Vector((0, 0))):
    """n points round an outline at even angles from centre (0 = +X, a quarter turn = the toe)"""
    out = []
    for k in range(n):
        q = 2 * math.pi * k / n
        d = Vector((math.cos(q), math.sin(q)))
        best = 0
        for a, b in zip(poly, poly[1:] + poly[:1]):
            e = b - a; r = a - centre
            den = d.y * e.x - d.x * e.y
            if abs(den) < 1e-9:
                continue
            t = (r.y * e.x - r.x * e.y) / den
            s = (r.y * d.x - r.x * d.y) / den
            if t > 0 and -1e-6 <= s <= 1 + 1e-6:
                best = max(best, t)
        out.append(centre + d * best)
    return out


# ---------- shapes ----------

def ring(c, t, a, b, tendon=0.0, hollow=0.0, knobs=0.0):
    """A ring across the leg. The back of the leg faces the camera: tendon raises a cord down its middle
    with a groove each side, hollow dents the middle, knobs raises the two bumps at the back of the fetlock"""
    t = Vector(t).normalized()
    w = X.cross(t).normalized()
    out = []
    for k in range(SIDES):
        q = 2 * math.pi * k / SIDES
        dq = (q + math.pi / 2 + math.pi) % (2 * math.pi) - math.pi       # 0 at the back
        m = 1 + tendon * (math.exp(-(dq / 0.3) ** 2) - 0.8 * math.exp(-((abs(dq) - 0.7) / 0.28) ** 2))
        m += -hollow * math.exp(-(dq / 0.42) ** 2) + knobs * math.exp(-((abs(dq) - 0.62) / 0.3) ** 2)
        out.append(tuple(Vector(c) + (a * math.cos(q) * X + b * math.sin(q) * w) * m))
    return out


def bez(p0, p1, p2, p3, n):
    return [(1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3
            for t in (j / (n - 1) for j in range(n))]


def clump(bm, path, width, thick, face, root=0.75, belly=0.35):
    """One fat clump of hair: a pointed, faceted lock along path, flat side toward face, widest near `belly`"""
    face = Vector(face).normalized()
    n = len(path)
    rings = []
    for j, p in enumerate(path):
        k = j / (n - 1)
        t = (path[min(j + 1, n - 1)] - path[max(j - 1, 0)]).normalized()
        side = t.cross(face)
        side = side.normalized() if side.length > 0.2 else X
        up = side.cross(t).normalized()
        w = root + (1 - root) * k / belly if k < belly else max(0.13, 1 - ((k - belly) / (1 - belly)) ** 1.7)
        a, b = width / 2 * w, thick / 2 * w
        # five corners: a ridge toward you, so each lock has a lit side and a dark side
        rings.append([tuple(p + side * a * u + up * b * v) for u, v in ((-1, -0.3), (-0.35, 0.8), (0.12, 1.0), (1, -0.3), (0, -0.8))])
    P.loft("", rings, None, bm=bm)
    bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    # its own strip of the picture, laid out flat: round it is across, root to tip is down
    uvl = bm.loops.layers.uv.verify(); ids = bm.faces.layers.int.get("strip") or bm.faces.layers.int.new("strip")
    bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    long_ = [0.0]
    for a, b in zip(path, path[1:]):
        long_.append(long_[-1] + (b - a).length)
    round_ = [0.0]
    for k in range(5):
        round_.append(round_[-1] + max((Vector(r[(k + 1) % 5]) - Vector(r[k])).length for r in rings))
    STRIPS.append((round_[-1], long_[-1]))
    vs = list(bm.verts)[-(5 * n + 2):]                   # the rings, then the two cap points
    pos = {v: i for i, v in enumerate(vs)}
    for f in list(bm.faces)[-(5 * (n - 1) + 10):]:
        f[ids] = len(STRIPS)
        idx = [pos[l.vert] for l in f.loops]
        ks = [i % 5 for i in idx if i < 5 * n]
        wrap = 0 in ks and 4 in ks
        for l, i in zip(f.loops, idx):
            if i >= 5 * n:                               # a cap's middle
                l[uvl].uv = (round_[-1] / 2, 0.0 if i == 5 * n else long_[-1]); continue
            k, j = i % 5, i // 5
            l[uvl].uv = (round_[5] if (wrap and k == 0) else round_[k], long_[j])


STRIPS = []                     # every clump's strip: (cm across, cm long)


def pack(obs, margin=0.12):
    """Put the clumps' strips side by side in one square picture. Returns how many cm its side covers"""
    order = sorted(range(len(STRIPS)), key=lambda i: -STRIPS[i][1])
    side = math.sqrt(sum((w + margin) * (h + margin) for w, h in STRIPS)) * 1.02
    while True:
        at, x, y, row = {}, 0.0, 0.0, 0.0
        for i in order:
            w, h = STRIPS[i]
            if x + w + margin > side:
                x = 0.0; y += row; row = 0.0
            at[i + 1] = (x + margin / 2, y + margin / 2)
            row = max(row, h + margin); x += w + margin
        if y + row <= side:
            break
        side *= 1.03
    for o in obs:
        uv = o.data.uv_layers[0]
        uv.name = "UVMap"
        ids = o.data.attributes["strip"].data
        for f in o.data.polygons:
            ox, oy = at[ids[f.index].value]
            for li in f.loop_indices:
                q = uv.data[li].uv
                uv.data[li].uv = ((q.x + ox) / side, (q.y + oy) / side)
    print("PACKED %d clumps in %.1f cm" % (len(STRIPS), side))
    return side


def pad(bm, c, r, axes, segs=10, rings=6, power=2.0):
    """A soft lump"""
    top = None
    prev = None
    for j in range(rings + 1):
        ph = math.pi * j / rings
        if j in (0, rings):
            v = bm.verts.new(Vector(c) + axes[2] * r[2] * math.cos(ph))
            if j == 0:
                top = v; continue
            for k in range(segs):
                bm.faces.new([prev[k], prev[(k + 1) % segs], v])
            continue
        cur = [bm.verts.new(Vector(c) + axes[0] * r[0] * math.sin(ph) * math.cos(q) + axes[1] * r[1] * math.sin(ph) * math.sin(q)
                            + axes[2] * r[2] * math.cos(ph)) for q in (2 * math.pi * k / segs for k in range(segs))]
        for k in range(segs):
            if prev is None:
                bm.faces.new([cur[(k + 1) % segs], cur[k], top])
            else:
                bm.faces.new([prev[k], prev[(k + 1) % segs], cur[(k + 1) % segs], cur[k]])
        prev = cur


# ---------- a leg ----------

def build(kind):
    P.reset()
    K = KINDS[kind]
    horse = kind == "horse"
    claws = outlines(kind)
    hl = hull([p for c in claws for p in c])
    heel_y = min(p.y for p in hl); toe_y = max(p.y for p in hl); half_w = max(p.x for p in hl)
    rnd = np.random.default_rng(7)
    U = rnd.uniform

    tp, tc = math.radians(K["tilt"]), math.radians(K["tilt"] - K["bend"])
    d1 = Vector((0, -math.cos(tp), -math.sin(tp))); d2 = Vector((0, -math.cos(tc), -math.sin(tc)))
    dm = (d1 + d2).normalized()
    b1, bm_, b2 = (-X.cross(d).normalized() for d in (d1, dm, d2))        # the back of the leg: toward the camera
    s0 = Vector((0, heel_y + 2.0, -1.8))
    fet = s0 + d1 * K["plen"]
    (ha, hb), (wa, wb), (fa, fb), (ca, cb) = K["heel"], K["waist"], K["fet"], K["can"]

    coat = P.paint("coat", axis="Y", size=3.0, scale=0.55, ramp_colors=COAT)
    hair = P.paint("coat", axis="Y", size=1.0, scale=1.0, crease=0.34, light=0.2, base=0.58, edge=0.1, grain=0.55, ramp_colors=COAT)
    skin = P.paint("skin_dark", kind="leather", size=2.5, base=0.5, light=0.3)

    # --- the leg itself: the hairline's roll over the wall, the pastern's waist, the fetlock, the cannon
    base = polar(hl, SIDES)
    rings = [
        [(p.x * 0.97, p.y * 0.97, 0.05) for p in base],
        [(p.x * 1.035, p.y * 1.02, -0.35) for p in base],
        [(p.x * 1.0, p.y * 0.99, -1.15) for p in base],
        ring(s0 - d1 * 0.2, d1, ha, hb),
        ring(s0 + d1 * 1.7, d1, (ha + wa * 2) / 3, (hb + wb * 2) / 3, hollow=0.10),
        ring(s0 + d1 * 2.2, d1, (ha + wa * 2) / 3 + 0.14, (hb + wb * 2) / 3 + 0.16, hollow=0.05),      # a fold of skin
        ring(s0 + d1 * 3.6, d1, wa, wb, hollow=0.08),
        ring(fet - d1 * 1.9 + b1 * 0.2, d1, (wa + fa) / 2, (wb + fb) / 2, knobs=0.03),
        ring(fet + bm_ * K["back"] * 0.55, dm, fa, fb, knobs=0.075, hollow=0.03),
        ring(fet + d2 * 2.0 + b2 * K["back"] * 0.4, d2, fa * 0.94, fb * 0.92, knobs=0.05),
        ring(fet + d2 * 4.4, d2, ca * 1.04, cb * 1.02, tendon=0.10),
        ring(fet + d2 * 9.0, d2, ca, cb, tendon=0.13),
        ring(fet + d2 * 17.0, d2, ca * 1.02, cb * 1.02, tendon=0.13),
        ring(fet + d2 * 30.0, d2, ca * 1.08, cb * 1.08, tendon=0.10),
    ]
    leg = P.loft("leg", rings, coat, caps=("fan", None), sharp=30)

    # --- skin: heel bulbs carrying the frog's heart shape up into the leg, or the cleft between the claws
    bm = bmesh.new()
    if horse:
        for s in (1, -1):
            ax = [Vector((1, s * 0.22, 0)).normalized(), Vector((-s * 0.22, 1, 0)).normalized(), Vector((0, 0, 1))]
            pad(bm, (s * 2.25, heel_y + 0.35, 1.7), (2.35, 1.45, 2.35), ax, 12, 7)
    else:
        n = 10
        secs = []
        for i in range(n + 1):
            y = heel_y + 0.3 + (toe_y - 1.6 - heel_y) * i / n
            xs = [abs(p.x) for p in claws[0] if abs(p.y - y) < 0.7]
            g = min(xs) + 0.2 if xs else 0.4
            z = 1.0 - 0.55 * min(1.0, i / (n * 0.5))
            secs.append([(-g, y, -0.6), (g, y, -0.6), (g, y, z - 0.15), (0, y, z + 0.1), (-g, y, z - 0.15)])
        P.loft("", secs, None, bm=bm, caps=("fan", "fan"))
        bm.faces.ensure_lookup_table()
    bulbs = P.make(bm, "bulbs", skin, sharp=40)

    # --- dewclaws: two blunt toes round toward the sides of the leg, pointing down it. Not on the flat of
    # the back, where they look like a pair of eyes (Liam's note)
    obs_skin = [bulbs]
    if not horse:
        horn = P.paint("horn", size=1.2, ramp_colors=["#120e17", "#221b22", "#382c2d", "#54453d", "#786552", "#a8937a"])
        bm = bmesh.new()
        for s in (1, -1):
            th = math.radians(62) * s
            at = s0 + d1 * 4.6
            nrm = (X * math.sin(th) + b1 * math.cos(th)).normalized()
            base_ = at + X * wa * math.sin(th) + b1 * wb * math.cos(th) - nrm * 0.2
            side = d1.cross(nrm).normalized()
            down = (-d1 * 0.9 + nrm * 0.35).normalized()
            secs = []
            for k, (w, h) in enumerate([(0.95, 0.75), (1.05, 0.85), (0.9, 0.7), (0.5, 0.4)]):
                c = base_ + down * k * 0.95
                up = side.cross(down).normalized()
                secs.append([tuple(c + side * w * math.cos(q) + up * h * math.sin(q)) for q in (2 * math.pi * (j + 0.5) / 7 for j in range(7))])
            P.loft("", secs, None, bm=bm)
        obs_skin.append(P.make(bm, "claws", horn, sharp=35))

    # --- hair on the leg: tiers of fur wrapped round its back, each with a jagged hem, like thatch
    ts = [-0.2, 1.7, 2.2, 3.6, K["plen"] - 1.9, K["plen"], K["plen"] + 2.0, K["plen"] + 4.4, K["plen"] + 9.0, K["plen"] + 17.0, K["plen"] + 30.0]

    def on_leg(t, q, out=0.0):
        """A point on the leg: t cm up from the heels, q degrees round from the middle of the back, out cm off it"""
        i = 0
        while i < len(ts) - 2 and t > ts[i + 1]:
            i += 1
        f = max(-0.4, (t - ts[i]) / (ts[i + 1] - ts[i]))
        A, B = rings[3 + i], rings[4 + i]
        k = ((q - 90) % 360) / 360 * SIDES
        k0 = int(k) % SIDES; g = k - int(k); k1 = (k0 + 1) % SIDES
        def at(R):
            return Vector(R[k0]).lerp(Vector(R[k1]), g)
        def mid(R):
            return sum((Vector(v) for v in R), Vector()) / SIDES
        p = at(A).lerp(at(B), f)
        return p + (p - mid(A).lerp(mid(B), f)).normalized() * out

    def tier(bm, t0, t1, wide, teeth, out=0.5, ragged=0.35, taper=0.0):
        """One tier: rooted round the leg at t0, its hem at t1, from -wide to +wide degrees. taper: 1 makes
        the hem come to a point in the middle (a tassel)"""
        uvl = bm.loops.layers.uv.verify(); ids = bm.faces.layers.int.get("strip") or bm.faces.layers.int.new("strip")
        cols = teeth * 2 + 1
        grid = []
        for i in range(cols):
            q = -wide + 2 * wide * i / (cols - 1)
            tip = i % 2 == 1
            full = 1 - taper * (abs(q) / wide) ** 1.5
            drop = (t0 - t1) * full * (U(1 - ragged * 0.3, 1 + ragged) if tip else U(0.52, 0.68))
            lift = out * (1.0 if tip else 0.62) * (0.4 + 0.6 * full)
            if 0 < i < cols - 1:
                q += U(-0.25, 0.25) * 2 * wide / cols
            grid.append([(on_leg(t0 - drop * f, q, o), f * drop) for f, o in ((0, -0.05), (0.3, lift * 0.8), (0.68, lift), (1.0, lift * (0.75 if tip else 0.9)))])
        w = 2 * wide / 360 * 2 * math.pi * 4.2
        h = max(c[-1][1] for c in grid)
        STRIPS.append((w, h))
        vs = [[bm.verts.new(p) for p, _ in c] for c in grid]
        for i in range(cols - 1):
            for j in range(3):
                f = bm.faces.new([vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]])
                f[ids] = len(STRIPS)
                for l, (ii, jj) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                    l[uvl].uv = (w * ii / (cols - 1), grid[ii][jj][1])

    def hairs(name, fn):
        bm = bmesh.new()
        fn(bm)
        return P.make(bm, name, hair, sharp=24)

    def fringe(bm):                 # over the heels, its hem just above the bulbs
        tier(bm, 2.9, 0.3, 112, 13, out=0.5)

    def tuft(bm):                   # the tassel at the back of the fetlock
        tier(bm, K["plen"] + 1.0, K["plen"] - 2.6, 62, 5, out=0.55, taper=0.75)
        tier(bm, K["plen"] + 1.6, K["plen"] - 1.0, 74, 7, out=0.75, taper=0.6)

    def shag(bm):                   # long and rough, all over
        for t0, t1, n, out in ((3.6, -0.2, 10, 0.7), (6.0, 1.9, 10, 0.95), (8.6, 4.2, 9, 1.05), (11.4, 6.8, 9, 1.1), (14.4, 9.6, 8, 1.1), (18.0, 12.6, 8, 1.1)):
            tier(bm, t0, t1, 118, n, out=out, ragged=0.55)

    def feathers(bm):               # the Clydesdale: curtains down each side past the toe, a skirt behind (Liam, Dec 5)
        for side in (1, -1):        # (the -X side hangs closer in: Liam found it bulky there)
            for i in range(9):
                u = i / 8
                root = s0 + d1 * (0.4 + 8.0 * u) + X * side * U(2.8, 3.6) + b1 * U(-0.6, 0.8)
                out = half_w + 0.6 + 2.6 * u ** 0.7 * (1.0 if side > 0 else 0.5)
                end = toe_y + U(0.5, 5.0) - 2.6 * u
                z = (-1.6 if i % 2 == 0 else -0.2)
                path = bez(root, Vector((side * (half_w + 0.4), root.y + 3.0, z)), Vector((side * out, (root.y + end) / 2, z)),
                           Vector((side * (out - 0.9), end, z - 0.4)), 8)
                clump(bm, path, U(2.6, 3.3), 1.3, (side * 0.3, 0, 1), belly=0.45)
        for i in range(7):
            x = -4.6 + 9.2 * i / 6
            path = bez(s0 + d1 * 2 + X * x * 0.7, Vector((x * 0.9, heel_y, -3.8)), Vector((x, 0, -3.8)),
                       Vector((x * 1.02, toe_y + U(2.0, 5.5), -3.2)), 7)
            clump(bm, path, 3.0, 1.2, (0, 0, 1), belly=0.6)
        for t0, t1, n, out in ((3.4, 0.1, 10, 0.6), (6.0, 2.0, 9, 0.9), (9.0, 4.6, 8, 1.0), (12.4, 7.4, 8, 1.0)):
            tier(bm, t0, t1, 112, n, out=out, ragged=0.45)

    STRIPS.clear()
    coats = [leg]
    short = [hairs("fringe", fringe), hairs("tuft", tuft)]
    joints = [("fringe", "leg"), ("tuft", "leg"), ("bulbs", "leg")]
    if kind != "horse":
        joints.append(("claws", "leg"))
    long_hair = [hairs("shag", shag)] + ([hairs("feathers", feathers)] if horse else [])

    P.report(coats + short + long_hair + obs_skin, joints)
    # each group gets its own picture. The long hair is left out of the others' shade: most animals don't have it
    for o in long_hair:
        o.hide_render = True
    m_coat = P.paint_group(coats, "leg_" + kind, 512, LIGHT, samples=12, tag="coat")
    m_skin = P.paint_group(obs_skin, "leg_" + kind, 256, LIGHT, samples=12, tag="skin")
    for o in long_hair:
        o.hide_render = False
    m_hair = P.paint_group(short + long_hair, "leg_" + kind, 768 if horse else 512, LIGHT, samples=8, tag="hair", cm=pack(short + long_hair))
    P.use_paint(coats, m_coat); P.use_paint(obs_skin, m_skin); P.use_paint(short + long_hair, m_hair)
    for o in coats + short + long_hair:     # how far up the leg (cm above the heels / 20)
        uv = o.data.uv_layers.new(name="Up")
        for lp in o.data.loops:
            uv.data[lp.index].uv = (max(0.0, heel_y + 1.0 - o.data.vertices[lp.vertex_index].co.y / P.CM) / 20.0, 0.5)
    P.export(coats + short + long_hair + obs_skin, "leg_" + kind)


for k in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(KINDS)):
    build(k)
