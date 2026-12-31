"""What fills the barn up as you play (Liam, Dec 27: a keepsake for each new animal, your old tools on the wall, and
small touches of the season).

  ONLY=keepsakes Blender -b --factory-startup --python-exit-code 1 --python blender/keepsakes/build.py     (or seasons, or options)

Writes godot/models/keepsakes.glb (one part for each animal, named by its id in data/full.gd, the board for old tools, and the hooks they hang on)
and barn_seasons.glb. Sizes in the barn's cm (100 = 1 unit in the game). Everything faces -Y (toward you) with its
origin where it hangs from, or where it stands. barn/keepsakes.gd puts them in their places.
"""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import bpy, bmesh
from mathutils import Matrix, Vector

ONLY = os.environ.get("ONLY", "keepsakes")
LIGHT = tuple(Vector((-1.2, -2.0, 1.5)).normalized())
rng = random.Random(4)
P.reset()
C, S = math.cos, math.sin
TAU = math.pi * 2


def pm(ramp, size=4, base=.52, light=.28, **k):
    return P.paint(ramp, size=size, base=base - .09, light=light, **k)          # a bit dark: the game's own light goes on top


def ball(name, at, r, m, seg=10):
    r = r if isinstance(r, (tuple, list)) else (r, r, r)
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(5, seg * 2 // 3), radius=1)
    for v in bm.verts: v.co = Vector((v.co.x * r[0] + at[0], v.co.y * r[1] + at[1], v.co.z * r[2] + at[2]))
    return P.make(bm, name, m, sharp=60)


def hoop(name, c, rx, rz, t, m, n=16, a0=0, a1=TAU, y=0.0, sides=6):
    """a ring of tube facing you, or part of one"""
    full = abs(a1 - a0 - TAU) < 1e-3
    k = n if full else n + 1
    pts = [Vector((c[0] + rx * C(a0 + (a1 - a0) * i / n), c[1] + y, c[2] + rz * S(a0 + (a1 - a0) * i / n))) for i in range(k)]
    if not full: return P.sweep(name, pts, (t, t), m, sides, up=(0, 1, 0))
    return P.loft(name, [P.ring(p, pts[(i + 1) % k] - pts[i - 1], t, t, sides, up=(0, 1, 0)) for i, p in enumerate(pts)], m, closed=True)


def leaf(name, at, to, w, m, up=(0, -1, 0), thick=.35):
    a, b = Vector(at), Vector(to)
    return P.sweep(name, [a, a.lerp(b, .35), a.lerp(b, .7), b], [(w * .3, thick), (w, thick), (w * .7, thick), (w * .05, thick * .4)], m, 4, up=up)


def turned(obs, rot=(0, 0, 0), at=(0, 0, 0)):
    M = Matrix.Translation(Vector(at) * P.CM) @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ Matrix.Rotation(math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
    for o in (obs if isinstance(obs, list) else [obs]): o.data.transform(M)
    return obs


gold = pm("gold", 2, .5, light=.3); brass = pm("brass", 2, .5); wood = pm("wood", 4, .48, axis="X"); woodz = pm("wood", 4, .48)
dark = pm("wood_dark", 4, .5); cream = pm("cream", 3, .58); red = pm("red", 3, .5); blue = pm("denim", 3, .5, ramp_colors=["#141a44", "#1f3478", "#2f57ae", "#4a82d2", "#7fb2ea", "#c6e2f8"], kind="cloth")
green = pm("green", 3, .52); steel = pm("steel", 3, .43); leather = pm("leather", 2, .5); rope = pm("rope", 1.2, .55); straw = pm("straw", 4, .56, kind="cloth")
white = pm("marble", 3, .66, kind="plain"); bone = pm("horn", 5, .66); bronze = pm("bronze", 3, .52)
iron = pm("iron", 1.5, .5); hook_iron = pm("black", 1.4, .5, light=.4); tip_red = pm("red", 1.4, .56); worn = pm("rust", 3, .5, light=.34)


def quarter():
    """the old shoe off the first hoof you did: rusty, worn thin at the toe, hung by its toe over one nail, open end down (Liam, Dec 30)"""
    c = -11.2                                        # its middle: the inside of the toe rests on the nail
    o = shoe(12.5, 5.6, 2.4, worn, (170, 200, 230, 310, 340, 10))      # six holes, three a side, like the ones you nail on
    turned(o, (0, 180, 0), (0, 0, c))
    for v in o[0].data.vertices:                     # years of road: thin at the toe, one heel a bit bent
        x, z = v.co.x * 100, v.co.z * 100 - c
        if z > 8 and abs(x) < 7 and v.co.y < -.012: v.co.y += .007
        if x > 4 and z < -8: v.co.x += .008; v.co.y -= .004
    o.append(P.lathe("nail", [(-5.4, .4), (-5.2, 1.7), (-4.4, 1.7), (-4.2, .8), (1, .8)], iron, 8, "Y", (0, 0, -.9)))
    return o


def pony():
    """a child's crayon drawing of the pony, in a frame"""
    paper = pm("cream", 9, .66, crease=0, edge=0); sky = pm("teal", 9, .8, kind="plain", crease=0, edge=0); tan = pm("leather_tan", 3, .55, crease=.1); grass = pm("green", 6, .7, crease=0)
    o = [P.box("back", (36, 1.4, 28), paper, (0, -.7, -15))]
    for z in (-1, -29): o.append(P.box("fr", (41, 3, 3.6), wood, (0, -1.5, z), bevel=.6))
    for x in (-19, 19): o.append(P.box("frs", (3.6, 3, 31), woodz, (x, -1.5, -15), bevel=.6))
    y = -1.7
    o.append(P.prism("sky", [(-17, 0), (17, 0), (17, 5.4), (9, 4.2), (0, 5.8), (-9, 4.4), (-17, 5.6)], .3, sky, plane="XZ", at=(0, y, -8.6)))
    o.append(P.prism("grass", [(-17, -4), (17, -4), (17, 0), (12, 1.4), (6, -.4), (0, 1.2), (-7, -.2), (-12, 1.3), (-17, 0)], .3, grass, plane="XZ", at=(0, y, -23)))
    o.append(P.lathe("sun", [(-.4, .1), (-.3, 2.8), (.2, 2.8)], gold, 9, "Y", (12, y, -7)))
    # the pony: a fat body, stick legs, a big smiling head
    o.append(P.prism("body", [(-8, -3), (-9, 1), (-6, 3.4), (4, 3.2), (7, 1), (6, -3), (0, -3.8)], .5, tan, plane="XZ", at=(-1, y - .2, -16)))
    for x in (-8, -4.6, 1.4, 4.8): o.append(P.box("leg", (1.7, .5, 6.6), tan, (x, y - .2, -21)))
    o.append(P.prism("neck", [(1.6, 0), (5.8, -1), (9.6, 7), (6, 8.6)], .5, tan, plane="XZ", at=(-1, y - .25, -14)))
    o.append(P.prism("head", [(4.6, 9.6), (7, 11), (13.4, 7.4), (13.6, 4.8), (10.6, 4.4), (5.6, 6)], .5, tan, plane="XZ", at=(-1, y - .3, -14)))
    o.append(P.prism("mane", [(5.6, 11.8), (3.4, 8), (1.6, 2.6), (.2, 2.4), (.8, 6), (2.4, 10.4)], .6, dark, plane="XZ", at=(-1, y - .4, -14)))
    o.append(P.prism("tail", [(-9, 2), (-12, 1), (-13.6, -5.6), (-11.4, -5), (-9.4, -1)], .5, dark, plane="XZ", at=(-1, y - .3, -15)))
    o.append(P.box("eye", (1, .4, 1), dark, (7.4, y - .7, -6)))
    o += [P.sweep("wire", [(-9, -.6, -1), (0, -.6, 6), (9, -.6, -1)], (.4, .4), iron, 4), P.lathe("nail", [(-2, 1.3), (-1, 1.4), (1, .6)], iron, 6, "Y", (0, 0, 6))]
    return o


def shoe(r, wide, thick, m, holes, zz=0):
    rs = []
    for k in range(19):
        a = math.radians(120 + 300 * k / 18)
        c = Vector((r * .95 * C(a), 0, r * 1.1 * S(a) + zz)); n = Vector((C(a), 0, S(a))).normalized(); w = wide * (.8 if k in (0, 18) else 1); t = thick
        a_, b_, g = c + n * w / 2, c - n * w / 2, c + n * w * .12
        rs.append([a_ + Vector((0, 0, 0)), a_ + Vector((0, -t, 0)), g + n * .8 + Vector((0, -t, 0)), g + Vector((0, -t + 1.0, 0)), g - n * .8 + Vector((0, -t, 0)), b_ + Vector((0, -t, 0)), b_])
    o = [P.loft("shoe", rs, m, ("flat", "flat"), sharp=30)]
    for h in holes:
        a = math.radians(h); o.append(P.box("hole", (1.5, .8, 1.5), iron, (r * .95 * C(a) * 1.03, -thick + .6, r * 1.1 * S(a) * 1.03 + zz)))
    return o


def clyde():
    """one of the Clydesdale's own giant shoes, with a red bow"""
    o = shoe(17, 7.6, 3, steel, (170, 200, 230, 310, 340, 10), -19)
    z = -1.5
    for t in (-1, 1):
        o.append(P.prism("loop", [(0, 0), (t * 7, 4.6), (t * 10, 2), (t * 9.4, -3), (t * 6, -3.6)], 1.6, red, plane="XZ", at=(0, -4, z), bevel=.4))
        o.append(P.prism("end", [(0, -1), (t * 3, -2), (t * 7.4, -11), (t * 4.6, -10), (t * 3, -12)], 1, red, plane="XZ", at=(0, -3.6, z)))
    o.append(P.box("knot", (4, 3, 4), red, (0, -4.6, z), bevel=1))
    o.append(P.sweep("cord", [(-13, -1.6, z - 6), (0, -1.6, z + 1), (13, -1.6, z - 6)], (.6, .6), red, 4))
    return o


def donkey():
    """a plain straw hat with a red band; it sits on the hay (Liam, Dec 30: no ear holes, no flower)"""
    o = [P.lathe("brim", [(0, 25), (.6, 26), (1.6, 25), (2.2, 15), (2.4, 12)], straw, 24, "Z"),
         P.lathe("crown", [(1, 13), (6, 12.6), (12, 11.6), (15, 9), (14.6, 5), (13.8, .4)], straw, 18, "Z"),
         P.lathe("band", [(2, 13.6), (2.4, 13.9), (6, 13.4), (6.2, 12.7)], red, 18, "Z")]
    for v in o[0].data.vertices: v.co.z += .018 * math.sin(math.atan2(v.co.y, v.co.x) * 3) * (math.hypot(v.co.x, v.co.y) / .25)
    return o


def goat():
    """an empty tin can, its lid peeled back, with a big bite out of the front (Liam, Dec 30: "try again", no daisies)"""
    R, H, N = 9.0, 24.0, 96
    tin = pm("steel", 3, .52, light=.34); inside = pm("steel", 3, .2, light=.1); lab = pm("red", 4, .54); cr = pm("cream", 4, .66); orange = pm("rust", 2, .6, kind="plain", ramp_colors=["#7a2a12", "#b8480f", "#e8701c", "#ff9434", "#ffb862", "#ffdca0"])
    def top(a):                                      # how high the tin still stands, all the way round: a goat's row of teeth took the rest
        u = R * ((a + math.pi / 2 - .22 + math.pi) % TAU - math.pi)
        if abs(u) >= 7.2: return H
        big = H + 1.5 - 13.5 * math.sqrt(max(0, 1 - (u / 7.2) ** 2))
        return min(H, big - 1.7 * abs(math.sin((u + 7.2) / 14.4 * math.pi * 4)) + 1.2)      # four round tooth marks
    def wall(name, r, lo, hi, m, t=.35):
        """a sheet round the can from lo to hi, cut off by the bite"""
        bm = bmesh.new(); vo, vi, gone = [], [], []
        for i in range(N):
            a = TAU * i / N; gone.append(top(a) <= lo + .05); h = max(lo + .02, min(hi, top(a)))
            zs = [lo + (h - lo) * k / 6 for k in range(7)]
            rr = lambda z: r + (.28 * abs(math.sin(z * 1.35)) if m is tin and (z < 4.6 or z > H - 4.6) else 0)
            vo.append([bm.verts.new((rr(z) * C(a), rr(z) * S(a), z)) for z in zs]); vi.append([bm.verts.new(((r - t) * C(a), (r - t) * S(a), z)) for z in zs])
        for i in range(N):
            j = (i + 1) % N
            if gone[i] and gone[j]: continue
            for k in range(6):
                bm.faces.new([vo[i][k], vo[j][k], vo[j][k + 1], vo[i][k + 1]]); bm.faces.new([vi[j][k], vi[i][k], vi[i][k + 1], vi[j][k + 1]])
            bm.faces.new([vo[i][6], vo[j][6], vi[j][6], vi[i][6]]); bm.faces.new([vo[j][0], vo[i][0], vi[i][0], vi[j][0]])
        return P.make(bm, name, m, sharp=40)
    o = [wall("can", R, 0, H, tin), wall("in", R - .4, .4, H - .3, inside, .2), wall("label", R + .3, 5, H - 5, lab, .3), wall("stripe", R + .42, 5.8, 7.2, cr, .3), wall("stripe2", R + .42, H - 7.2, H - 5.8, cr, .3),
         P.lathe("bottom", [(.2, .1), (.3, R - .3), (1, R - .3), (1.1, .1)], tin, 24, "Z")]
    good = [TAU * i / N for i in range(N) if top(TAU * i / N) >= H - .01]      # the rolled rim, where there's still a top
    a0 = min(good, key=lambda a: (a + math.pi / 2 - .22) % TAU); n = len(good) - 1
    o.append(P.sweep("rim", [(R * 1.02 * C(a0 + TAU * k / N), R * 1.02 * S(a0 + TAU * k / N), H) for k in range(n + 1)], (.62, .62), tin, 6))
    # the lid, bent back on its last bit of tin, with a jagged edge
    pts = [((R - .4) * (1 if i % 2 else .9) * C(TAU * i / 32), (R - .4) * (1 if i % 2 else .9) * S(TAU * i / 32) + R - .4) for i in range(32)]
    lid = [P.prism("lid", pts, .5, tin, plane="XZ"), hoop("ridge", (0, -.4, R - .4), 5.4, 5.4, .4, tin, 20)]
    o += turned(lid, (-24, 0, 0), (0, R - .6, H - 1.2))
    # a carrot on the label, left of the bite
    A = -math.pi / 2 - .62
    def on(u, z): a = A + u / R; return ((R + .75) * C(a), (R + .75) * S(a), z)
    o.append(P.sweep("carrot", [on(1.4, 14.6), on(.6, 12.6), on(-.6, 10.4), on(-1.7, 8.4)], [(1.5, .3), (1.4, .3), (.9, .3), (.15, .2)], orange, 6, up=(C(A), S(A), 0)))
    for q in (-.6, .9, 2.4): o.append(P.sweep("top", [on(1.4, 14.4), on(1.4 + q, 17)], [(.6, .25), (.25, .2)], green, 4, up=(C(A), S(A), 0)))
    return o


def cow():
    """a brass cowbell on a leather strap"""
    w = [(0, 5.0, 3.6), (1.2, 5.8, 4.2), (9, 6.8, 5), (17, 8.6, 6.4), (18.6, 9.4, 7), (19, 8.8, 6.4)]
    o = [P.loft("bell", [P.ring((0, 0, -13 - z), (0, 0, -1), a, b, 12, up=(0, 1, 0), power=3.4) for z, a, b in w], brass, ("flat", "flat"), sharp=35),
         ball("clap", (0, -1, -33), 2.4, iron, 8), P.box("seam", (1, 9.6, 14), gold, (0, 0, -21))]
    o += [P.sweep("strap", [(-4.6, 0, -13.5), (-7, 0, -8), (-4, 0, -1.4), (0, 0, 0), (4, 0, -1.4), (7, 0, -8), (4.6, 0, -13.5)], (2.4, .7), red, 4, up=(0, 0, 1)), P.box("buckle", (4.4, 6, 4.4), gold, (6.4, 0, -7), rot=(0, 14, 0), bevel=.6),
          P.lathe("peg", [(-5, 1.8), (-4, 2.2), (6, 1.4)], woodz, 7, "Y", (0, 0, 0))]
    return o


def ox():
    """a carved wooden yoke: two bows that go up through the beam and are pinned on top, and a ring on a plate (Liam, Dec 30: nothing in midair)"""
    pts = [(-48, 0, -4), (-40, 0, -1), (-30, 0, 5), (-20, 0, 5.6), (-10, 0, 1), (0, 0, 0), (10, 0, 1), (20, 0, 5.6), (30, 0, 5), (40, 0, -1), (48, 0, -4)]
    o = [P.sweep("beam", pts, [(3, 2.6), (3.4, 3.6), (3.8, 4), (3.8, 4), (4, 5), (4.2, 5.6), (4, 5), (3.8, 4), (3.8, 4), (3.4, 3.6), (3, 2.6)], wood, 8)]
    for t in (-1, 1):
        o.append(P.sweep("bow", [(t * 25 - 7, 0, 12.4), (t * 25 - 7, 0, 5), (t * 25 - 7, 0, -4)] + [(t * 25 + 7 * C(a), 0, -4 + 9 * S(a)) for a in [math.radians(180 + 20 * k) for k in range(1, 9)]] + [(t * 25 + 7, 0, -4), (t * 25 + 7, 0, 5), (t * 25 + 7, 0, 12.4)], (1.25, 1.25), dark, 7, up=(0, 1, 0)))
        for q in (-7, 7): o.append(P.sweep("pin", [(t * 25 + q - 2.6, 0, 11), (t * 25 + q + 2.6, 0, 11)], (.6, .6), brass, 5))
    o += [P.box("plate", (7, 1.6, 8), iron, (0, -5.9, 0), bevel=.5), P.sweep("eye", [(0, -6.4, 0), (0, -9, -.4), (0, -9.4, -2.4), (0, -8, -3.6), (0, -6.4, -3)], (.8, .8), iron, 6, up=(1, 0, 0)), hoop("ring", (0, -8, -6.6), 4.4, 4.4, .95, iron, 16)]
    for x in (-36, -12, 12, 36): o.append(P.lathe("stud", [(-5.2, .3), (-4.8, 1.2), (-3, 1.4)], brass, 7, "Y", (x, .6, 1 if abs(x) < 20 else 1.6)))
    return o


def reindeer():
    """sleigh bells on a red strap"""
    o = [P.sweep("strap", [(0, 0, 1), (0, -.6, -16), (0, -.3, -32), (0, -.8, -48)], (4.4, .8), red, 4, up=(0, 1, 0)), P.lathe("peg", [(-4, 1.8), (-3, 2.2), (6, 1.4)], woodz, 7, "Y", (0, 0, 0))]
    for i in range(5):
        z = -6.5 - i * 9.3
        o += [ball("bell", (0, -4, z), (4.4, 4.2, 4.2), gold, 10), P.box("slit", (5.4, 1, .8), dark, (0, -7.8, z - 1)), ball("dot", (0, -7.8, z - 1), (1.1, .7, 1.1), dark, 6)]
    o.append(P.prism("tip", [(-4.4, 0), (4.4, 0), (0, -6)], 1.2, red, plane="XZ", at=(0, -.8, -48)))
    return o


def bison():
    """a woven blanket, thrown over the hay (its origin is the bale's top front edge)"""
    cols = [red, cream, blue, gold, cream, red, blue, cream, red]
    o = []
    bend = [(18, 1.4), (6, 1.6), (0, .6), (-2.2, -2), (-2.8, -10), (-3.6, -19), (-3, -27)]                    # (y, z): along the top, then down the front
    xs = [-17, -13.4, -11.4, -7.4, -2, 2, 7.4, 11.4, 13.4, 17]
    for k in range(9):
        bm = bmesh.new(); rows = []
        for j, (y, z) in enumerate(bend):
            rows.append([bm.verts.new((x + .9 * S(j * 1.3 + x), y - .8 * S(x * .5 + j), z + (.7 * S(x * .4) if j == 6 else 0))) for x in (xs[k], xs[k + 1])])
        for a, b in zip(rows, rows[1:]): bm.faces.new([a[0], a[1], b[1], b[0]])
        ret = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:]); bmesh.ops.translate(bm, vec=(0, .8, -.8), verts=[g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)])
        o.append(P.make(bm, "band", cols[k], sharp=50))
    for i in range(3): o.append(P.prism("dia", [(-2.6, 0), (0, 3.6), (2.6, 0), (0, -3.6)], .5, red, plane="XZ", at=(0, -3.9, -5 - i * 8)))
    for i in range(12): o.append(P.sweep("fringe", [(-16 + i * 2.9, -3, -26.5), (-16 + i * 2.9 + rng.uniform(-.6, .6), -3.4, -32)], (.6, .5), cream, 4))
    return o


def buffalo():
    """a red paper lantern"""
    paper = pm("red", 8, .60, light=.18, kind="plain", grain=.1)
    n = 12
    rings = [(-6, 5), (-7.5, 8.6), (-11, 12.6), (-15.5, 14.4), (-20, 14.4), (-24.5, 12.6), (-28, 8.6), (-29.5, 5)]
    bm = bmesh.new(); vr = []
    for z, r in rings: vr.append([bm.verts.new((r * (1 if i % 2 else .92) * C(TAU * i / 24), r * (1 if i % 2 else .92) * S(TAU * i / 24), z)) for i in range(24)])
    for a, b in zip(vr, vr[1:]):
        for i in range(24): bm.faces.new([a[i], a[(i + 1) % 24], b[(i + 1) % 24], b[i]])
    o = [P.make(bm, "paper", paper, sharp=60), P.lathe("cap", [(-7, 5.4), (-6, 6), (-3.4, 5.4), (-3, 1)], gold, 12, "Z"), P.lathe("foot", [(-32.4, 1), (-32, 5.4), (-29.6, 6), (-28.8, 5.2)], gold, 12, "Z"),
         P.sweep("string", [(0, 0, 4), (0, 0, -4)], (.5, .5), iron, 4), P.sweep("tassel", [(0, 0, -32), (0, 0, -35), (0, 0, -37), (0, 0, -46)], [(.6, .6), (1.6, 1.6), (1.3, 1.3), (2.6, 2.6)], gold, 7)]
    return o


def moose():
    """big shed antlers on a plaque"""
    o = [P.prism("plaque", [(-9, 8), (0, 10), (9, 8), (8, -5), (0, -12), (-8, -5)], 2.6, wood, plane="XZ", at=(0, -1.3, 0), bevel=.7), ball("boss", (0, -3.4, 1), (4.6, 2.4, 4), leather, 8)]
    for t in (-1, 1):
        o.append(P.sweep("stem", [(t * 3, -4, 1), (t * 9, -6, 2), (t * 15, -6.4, 5)], [(1.9, 1.9), (1.8, 1.8), (2.4, 1.8)], bone, 7))
        palm = [(13, 2), (20, 1.4), (29, 4), (37, 10), (41, 11), (38, 14.6), (42, 19), (36.6, 19.6), (38, 25.6), (32, 23), (31, 29.6), (26.4, 24), (23, 29), (21, 21), (16, 22.6), (17, 14), (12.6, 7)]
        o.append(P.prism("palm", [(t * x, z) for x, z in palm], 2.4, bone, plane="XZ", at=(0, -6.4, 0), bevel=.6))
        o.append(P.sweep("brow", [(t * 11, -6.4, 3), (t * 13, -9, 8), (t * 11, -10, 13)], [(1.4, 1.4), (1.1, 1.1), (.2, .2)], bone, 6))
    return o


def centaur():
    """a small bronze shield, leaning (origin at its foot)"""
    r = 20; c = (0, 0, r)
    o = [P.lathe("dish", [(-7, .2), (-6.4, 5), (-4.6, 12), (-2.4, 16.6), (-2.6, 17.6), (-2.4, r), (0, r + .4), (.6, r - 1), (-.4, 12), (-1, .2)], bronze, 20, "Y", c, sharp=25), P.lathe("bossr", [(-9.4, .3), (-8.6, 2.8), (-6.6, 4)], gold, 10, "Y", c),
         hoop("meander", (0, -2.9, r), 14.3, 14.3, .7, blue, 24)]
    for i in range(8):
        a = TAU * i / 8 + math.pi / 2; d = Vector((C(a), 0, S(a))); s = Vector((-S(a), 0, C(a))); m = Vector(c)
        bm = bmesh.new(); L = 11.6 if i % 2 == 0 else 8.4
        v = [bm.verts.new(p) for p in (m + d * 3.4 - s * 1.9 + Vector((0, -7.1, 0)), m + d * 3.4 + s * 1.9 + Vector((0, -7.1, 0)), m + d * L + Vector((0, -5, 0)), m + d * 3.4 + Vector((0, -8.4, 0)))]
        for f in ((0, 3, 2), (3, 1, 2), (0, 1, 3)): bm.faces.new([v[k] for k in f])
        o.append(P.make(bm, "ray", red, sharp=10))
    return turned(o, (-14, 0, 6))


def satyr():
    """reed pipes tied with a cord"""
    o = [P.sweep("cord", [(-6, -1.6, -11), (-3, -1, -2), (0, -.6, 0), (3, -1, -2), (6, -1.6, -11)], (.5, .5), green, 4), P.lathe("peg", [(-4, 1.8), (-3, 2.2), (6, 1.4)], woodz, 7, "Y")]
    for i in range(6):
        x = -8.5 + i * 3.4; L = 27 - i * 3.2
        o.append(P.lathe("reed", [(-9, 1), (-9.2, 1.9), (-9 - L * .5, 1.75), (-9 - L * .5 - .8, 2.05), (-9 - L * .5 - 1.6, 1.75), (-9 - L, 1.8), (-9.2 - L, .4)], straw if i % 2 else pm("horn", 2, .6), 8, "Z", (x, -2, 0), sharp=30))
        o.append(P.lathe("mouth", [(-9.1, 1.3), (-8.9, .1)], dark, 8, "Z", (x, -2, 0)))
    for z in (-13, -16.4): o.append(P.box("tie", (22, 4.9, 1.9), leather, (0, -2, z), bevel=.5))
    return turned(o, (0, 8, 0))


def pegasus():
    """a great white feather, hung by its quill"""
    o = [P.sweep("quill", [(0, -.4, 0), (.6, -1, -12), (.2, -1.4, -26), (-2.4, -1.2, -43)], [(.8, .8), (.9, .8), (.7, .6), (.2, .2)], cream, 5)]
    pale = pm("marble", 5, .7, kind="hair", axis="X", grain=.16)
    for t, w in ((-1, 5.6), (1, 7.4)):
        pts = [(.4, -8), (t * w * .7, -10), (t * w, -17), (t * w * 1.02, -27), (t * w * .66, -37), (-2.2, -44), (.1, -28), (.5, -16)]
        cut = [(.4, -8), (t * w * .7, -11), (t * w * .98, -17), (t * w * .72, -19), (t * w * 1.04, -23), (t * w, -31), (t * w * .7, -30), (t * w * .74, -36), (-2.4, -44), (.1, -28), (.5, -16)]
        o.append(P.prism("vane", cut if t > 0 else pts, .7, pale, plane="XZ", at=(0, -1 - .2 * t, 0)))
    for i in range(4): o.append(P.sweep("down", [(0, -1, -5 - i), (3.4 * (-1) ** i, -1.8, -8.5 - i * .6)], [(.9, .5), (.2, .2)], pale, 4))
    o.append(P.lathe("nail", [(-3, 1.4), (-2, 1.5), (2, .6)], gold, 7, "Y"))
    return turned(o, (0, -14, 0))


def hippocampus():
    """a big pink conch"""
    shell = P.paint("pink", kind="plain", size=5, base=.62, light=.28, grain=.24, scale=.6); inner = pm("pink", 3, .42, kind="plain")
    pts, sz = [], []
    for k in range(34):
        t = k / 33; a = t * TAU * 3.1; r = 9 * (1 - t) ** 1.25
        pts.append(Vector((-9 + 27 * t, r * .8 * C(a) , 8 + r * .8 * S(a) - t * 1.5))); sz.append((6.4 * (1 - t) ** .9 + .5,) * 2)
    o = [P.sweep("whorl", pts, sz, shell, 8, up=(1, 0, 0))]
    o.append(P.prism("lip", [(-15, 3), (-9, 0), (3, .6), (6, 5), (2, 11), (-8, 13), (-14, 10)], 3, shell, plane="XZ", at=(0, -7.4, 0), bevel=1.2))
    o.append(P.prism("mouth", [(-12, 4), (-8, 2.4), (1.4, 3), (3, 6), (-2, 9), (-9, 9.6)], .8, inner, plane="XZ", at=(0, -9, 0)))
    for i in range(5):
        a = TAU * i / 5; o.append(P.sweep("knob", [(-6 + i * 1.7, 5.4 * C(a), 8.4 + 6.4 * S(a) * .9), (-7 + i * 1.7, 9.6 * C(a), 8.6 + 10.4 * S(a) * .9)], [(1.8, 1.8), (.3, .3)], shell, 5))
    return o


def unicorn():
    """a rainbow of glass drops on a thread, to catch the sun in the window"""
    o = [P.sweep("thread", [(0, 0, 0), (0, 0, -52)], (.35, .35), iron, 4)]
    for i, (c0, r) in enumerate((("#ff5a5a", 3.0), ("#ff9a3c", 3.2), ("#ffd94a", 3.4), ("#5fd07a", 3.6), ("#4aa8ff", 3.9), ("#b07aff", 4.6))):
        c = [int(c0[k:k + 2], 16) / 255 for k in (1, 3, 5)]
        ramp = ["#%02x%02x%02x" % tuple(int(255 * min(1, x * f + g)) for x in c) for f, g in ((.45, .02), (.65, .03), (.85, .04), (1, .08), (1, .28), (1, .6))]
        m = P.paint("ice", kind="plain", ramp_colors=ramp, size=2.4, base=.40, light=.26, grain=.08, edge=.3)
        z = -8 - i * 7.9
        o.append(P.lathe("drop", [(-r * 1.15, .1), (-r * .2, r), (r * .4, r * .8), (r * 1.15, .1)], m, 6, "Z", (0, 0, z), flat=True))
    return o


def minotaur():
    """the ball of red thread from the maze, with a gold nose ring leaning on it (stands on its foot)"""
    o = [ball("core", (0, 0, 13), 12, red, 12)]
    for k in range(9):
        a = k * 1.1; t = Matrix.Rotation(a, 3, "Z") @ Matrix.Rotation(.5 + k * .67, 3, "X"); r = 12.5
        for q in (-.9, 0, .9):
            pts = [t @ Vector((C(u) * r, S(u) * r, q * 1.7)) + Vector((0, 0, 13)) for u in [TAU * i / 18 for i in range(18)]]
            if q == 0 or k % 2: o.append(P.loft("wind", [P.ring(p, pts[(i + 1) % 18] - pts[i - 1], .75, .75, 4) for i, p in enumerate(pts)], red, closed=True))
    o.append(P.sweep("end", [(8, -8, 5), (14, -12, 1), (21, -11, .8), (27, -14, .8), (33, -11, .8)], (.75, .75), red, 4))
    o += turned([hoop("nose", (0, 0, 7), 7, 7, 1.3, gold, 18, y=0)], (-16, 0, 20), (-14, -12, 0))
    return o


# What the old tools hang on (Liam, Dec 30, from the photos in ref/: "they need to be hanging somehow"): a wood board, and
# iron hooks the game puts wherever each tool needs one. Each hook's origin is on the board's front, where the tool rests.

def board(w):
    """a plank w cm wide, its front at y = -2.4"""
    o = [P.box("board", (w, 2.4, 9), wood, (0, -1.2, 0), bevel=.8)]
    for t in (-1, 1):
        for z in (-2.3, 2.3): o.append(P.lathe("bolt", [(-3.1, .3), (-2.9, 1.0), (-2.3, 1.0)], iron, 6, "Y", (t * (w / 2 - 3), 0, z)))
    return o


def prong(x):
    """one iron arm: out from the board and up at the end, with a rounded rubber tip"""
    return [P.sweep("prong", [(x, 0, -.7), (x, -4, -.8), (x, -8.2, -.6), (x, -9.8, .5), (x, -10.3, 2.3)], (.72, .72), hook_iron, 7, up=(1, 0, 0)), ball("tip", (x, -10.35, 2.7), 1.0, tip_red, 8)]


def plate(w): return [P.box("plate", (w, .8, 6.4), hook_iron, (0, -.4, -1.2), bevel=.3)] + [P.lathe("rivet", [(-1.4, .2), (-1.2, .6), (-.8, .6)], steel, 6, "Y", (0, 0, z)) for z in (1.2, -3.5)]


def fork(): return plate(7.6) + prong(-3.0) + prong(3.0)
def hook(): return plate(3.4) + prong(0)


def loop():
    """a leather loop: over a hook at the origin, round the end of a handle 5 cm below"""
    pts = [(-.5, 0, -5.4), (-1.5, 0, -3.2), (-1.25, 0, -.4), (0, 0, .9), (1.25, 0, -.4), (1.5, 0, -3.2), (.5, 0, -5.4)]
    return [P.sweep("thong", pts, (.42, .7), leather, 5, up=(0, 1, 0)), P.lathe("tie", [(-7.2, 1.75), (-7.0, 2.1), (-5.6, 2.1), (-5.4, 1.75)], leather, 9, "Z", caps=("flat", "flat"))]


# ---------------------------------------------------------------- the seasons

def flowers():
    """a clump of meadow flowers (origin on the ground)"""
    o = []
    cols = [pm("gold", 2, .62), pm("pink", 2, .62, kind="plain"), white, P.paint("denim", kind="plain", ramp_colors=["#2c2466", "#4a3c9a", "#6f5fc8", "#9a8ae6", "#c6baf8", "#efeaff"], size=2, base=.55)]
    for i in range(15):
        x = rng.uniform(-20, 20); y = rng.uniform(-6, 6); h = rng.uniform(12, 27) * (1 - abs(x) / 40); top = Vector((x + rng.uniform(-4, 4), y - 1, h))
        o.append(P.sweep("stem", [(x * .7, y, -1), (x * .9, y, h * .5), top], (.5, .5), green, 4))
        o.append(leaf("lf", (x * .75, y, h * .2), (x + rng.choice((-6, 6)), y - 2, h * .55), 1.3, green))
        m = cols[i % 4]
        for k in range(6): b = TAU * k / 6; o.append(leaf("petal", top, top + Vector((C(b) * 3.4, -1.4, S(b) * 3.2)), 1.25, m))
        o.append(ball("eye", top + Vector((0, -1.1, 0)), (1.2, .8, 1.2), cols[0] if i % 4 else cream, 6))
    return o


def pumpkin():
    """three pumpkins"""
    skin = P.paint("rust", kind="plain", ramp_colors=["#4a1626", "#8e2f1f", "#c8541c", "#ea7a24", "#fba23e", "#ffd488"], size=9, base=.5, light=.32, crease=.6)
    o = []
    for x, y, r in ((0, 0, 15), (25, -5, 10.5), (13, -17, 7.4)):
        bm = bmesh.new(); vr = []
        for k in range(1, 8):
            u = math.pi * k / 8
            vr.append([bm.verts.new((x + r * S(u) ** .8 * (1 if i % 3 else .84) * C(TAU * i / 24), y + r * S(u) ** .8 * (1 if i % 3 else .84) * S(TAU * i / 24), r * .78 * (1 - C(u)) - (1.4 if k == 7 else 0))) for i in range(24)])
        for a, b in zip(vr, vr[1:]):
            for i in range(24): bm.faces.new([a[i], a[(i + 1) % 24], b[(i + 1) % 24], b[i]])
        bm.faces.new(vr[0][::-1]); bm.faces.new(vr[-1])
        o.append(P.make(bm, "skin", skin, sharp=50))
        o.append(P.sweep("stalk", [(x, y, r * 1.38), (x + 1, y, r * 1.66), (x + r * .25, y - 1, r * 1.9)], [(r * .16, r * .16), (r * .1, r * .1), (r * .12, r * .12)], green, 6))
    o += [P.sweep("vine", [(3, -2, 25), (12, -9, 16), (20, -13, 12), (24, -18, 3)], (.6, .6), green, 4), leaf("lf", (14, -10, 14.6), (22, -16, 16), 3.6, green)]
    return o


def icicles():
    """a row of icicles, 100 long, hanging from its origin line, with a little snow along the top"""
    ice = P.paint("ice", size=2, base=.6, light=.3); snow = P.paint("ice", kind="plain", ramp_colors=["#7f9cc8", "#a9c4e2", "#cfe2f2", "#e8f3fa", "#f8fcff", "#ffffff"], size=5, base=.62, light=.3)
    o = []; x = -48
    while x < 49:
        L = rng.choice((6, 9, 13, 18, 24)) * rng.uniform(.8, 1.1); w = 1.3 + L * .055
        o.append(P.lathe("ici", [(-L, .1), (-L * .55, w * .45), (-L * .2, w * .8), (1, w)], ice, 6, "Z", (x, rng.uniform(-1, 1), 0))); x += rng.uniform(3.4, 8)
    pts = [(-51 + 6 * k, 0, .6 + .6 * S(k * 1.7)) for k in range(18)]
    o.append(P.sweep("snow", pts, [(2.6, 1.4 + .9 * abs(S(k * 1.1))) for k in range(18)], snow, 7))
    return o


def drift():
    """a soft little bank of snow, 60 wide"""
    snow = P.paint("ice", kind="plain", ramp_colors=["#7f9cc8", "#a9c4e2", "#cfe2f2", "#e8f3fa", "#f8fcff", "#ffffff"], size=8, base=.6, light=.32)
    return [ball("a", (0, 0, 0), (30, 7, 4.4), snow, 14), ball("b", (-12, -1, .6), (14, 6.4, 5.4), snow, 12), ball("c", (15, .6, .4), (11, 5.6, 4.6), snow, 12)]


def ivy():
    """ivy climbing 150 up a post 26 wide, with tiny star flowers (origin at the foot of its front face)"""
    o = []; pts = [Vector((11 * S(k * .62), -1.4, k * 6.0)) for k in range(26)]
    o.append(P.sweep("vine", pts, [(.8 - .02 * k,) * 2 for k in range(26)], pm("green", 1.5, .4), 5, up=(0, 1, 0)))
    for k, p in enumerate(pts):
        for t in (-1, 1):
            if rng.random() < .82:
                q = p + Vector((t * rng.uniform(4, 6.4), -1.4, rng.uniform(-1, 3.6))); o.append(leaf("lf", p, q, rng.uniform(1.8, 2.8), green, thick=.5))
        if k % 4 == 2:
            for j in range(5): a = TAU * j / 5 + 1.57; o.append(leaf("st", p + Vector((0, -2.4, 0)), p + Vector((C(a) * 3.4, -2.8, S(a) * 3.4)), 1.1, gold))
    return o


# ---------------------------------------------------------------- ideas for the Pony's and the Clydesdale's (Liam, Dec 30: "swap", "give me options")
# ONLY=options: godot/models/keepsake_options.glb, only for pictures (barn/keepsakes.gd, --keepsake-options). Once Liam has
# picked, the winners move up into the list above and the rest go.

def pony_a():
    """a hobby horse: a stuffed pony's head on a stick (stands on the stick's foot, leaning back)"""
    felt = pm("leather_tan", 5, .56, kind="cloth"); yarn = pm("cream", 2.4, .6, kind="cloth")
    o = [P.sweep("stick", [(0, 0, 0), (0, 0, 66)], (1.5, 1.5), woodz, 8), ball("foot", (0, 0, 1.2), 2.2, red, 8), P.sweep("bar", [(0, -7, 52), (0, 7, 52)], (1.1, 1.1), red, 7)]
    head = [P.sweep("neck", [(0, 0, 60), (1, 0, 70), (0, 0, 80), (-4, 0, 88)], [(6, 4.6), (7.6, 5), (7.4, 4.8), (6.4, 4.4)], felt, 10, up=(0, 1, 0)),
            P.sweep("face", [(3, 0, 88), (-6, 0, 87), (-14, 0, 81), (-20, 0, 76)], [(4.6, 4), (6.8, 4.8), (5, 4), (3.8, 3.4)], felt, 10, up=(0, 1, 0)), ball("nose", (-20.4, 0, 75.8), (4, 3.6, 3.8), pm("cream", 4, .62, kind="cloth"), 10),
            P.sweep("collar", [(0, 0, 59), (0, 0, 62)], [(6.6, 5.2), (6.8, 5.3)], red, 10, up=(0, 1, 0))]
    for t in (-1, 1):
        head += [ball("eye", (-8.4, t * 4.6, 88), (1.3, .7, 1.5), dark, 8), P.sweep("ear", [(1, t * 2.6, 91), (1.6, t * 3.6, 95), (.6, t * 3.8, 99)], [(2.2, 1), (2, .9), (.3, .3)], felt, 6, up=(0, 1, 0)),
                 P.sweep("rein", [(-15, t * 4.2, 82), (-6, t * 6, 72), (3, t * 6, 66), (8, t * 2, 62)], (.6, .4), red, 4)]
    head += [P.loft("noseband", [P.ring((-15 + q, 0, 80.6 + q * .7), (1, 0, .62), 4.3, 5.3, 12, up=(0, 1, 0)) for q in (-.8, .8)], red)]
    for i in range(9):
        u = i / 8; x, z = 1 + 7 * min(1, u * 1.6), 95 - 30 * u
        for t in (-1, 1): head.append(P.sweep("yarn", [(x - 2, 0, z), (x + 2.4, t * 1.6, z - .4), (x + 4.6, t * 2.6, z - 5)], [(1.5, 1.5), (1.5, 1.5), (.7, .7)], yarn, 5))
    head.append(P.sweep("fore", [(1, 0, 95), (-4, -1.4, 94), (-7.4, -1.6, 90)], [(1.6, 1.6), (1.5, 1.5), (.5, .5)], yarn, 5))
    return turned(o + head, (0, 7, 14))


def pony_b():
    """a small child's red cowboy boots"""
    boot = pm("red", 5, .54); star = pm("cream", 3, .7); sole = dark
    o = []
    for x, turn in ((-7.5, 16), (8, -20)):
        b = [P.loft("shaft", [P.ring((0, y, z), (0, 0, 1), a, c, 12, up=(0, 1, 0)) for z, y, a, c in ((3, 1, 4.2, 5.4), (7, 1.6, 4.2, 5.2), (12, 2, 4.4, 4.8), (20, 2, 5.4, 5.8), (24, 2, 5.7, 6.2))], boot, ("flat", "flat")),
             P.sweep("toe", [(0, 5, 4), (0, -2, 4.4), (0, -8, 3.6), (0, -13, 2.6)], [(4.2, 3.4), (4.4, 3.8), (3.8, 2.8), (1.6, 1.4)], boot, 10, up=(1, 0, 0)),
             P.prism("sole", [(-3.4, 6), (3.4, 6), (3.6, 0), (4.6, -5), (3.6, -10.6), (0, -15), (-3.6, -10.6), (-4.6, -5), (-3.6, 0)], 1.1, sole, plane="XY", at=(0, 0, 1.6)), P.box("heel", (6.6, 5.6, 2.4), sole, (0, 3.6, .6), bevel=.4),
             P.loft("hole", [P.ring((0, 2, 24.4), (0, 0, 1), a, a * 1.08, 12, up=(0, 1, 0)) for a in (4.9, .2)], dark)]
        for q in (-1, 1): b.append(P.sweep("pull", [(q * 5.6, 2, 21), (q * 6.6, 2, 25), (q * 5.2, 2, 21.6)], (.9, .5), star, 4))
        b.append(P.loft("cuff", [P.ring((0, 2, z), (0, 0, 1), 5.95 - .02 * z, 6.45 - .02 * z, 12, up=(0, 1, 0)) for z in (22.4, 24.3)], star))
        five = [((2.7 if i % 2 == 0 else 1.15) * S(math.pi * i / 5), (2.7 if i % 2 == 0 else 1.15) * C(math.pi * i / 5) + 16) for i in range(10)]
        b.append(P.prism("star", five, .8, star, plane="XZ", at=(0, -3.9, 0)))
        o += turned(b, (0, 0, turn), (x, 0, 0))
    return o


def pony_c():
    """a wooden pull-along pony on wheels, with a string"""
    paint = pm("teal", 5, .56); o = [P.box("base", (30, 11, 2.2), red, (0, 0, 6), bevel=.7)]
    for x in (-10, 10):
        o.append(P.sweep("axle", [(x, -7.6, 4), (x, 7.6, 4)], (.7, .7), iron, 6))
        for y in (-7, 7): o += [P.lathe("wheel", [(-1.1, .3), (-1.1, 4), (1.1, 4), (1.1, .3)], gold, 14, "Y", (x, y, 4)), P.lathe("hub", [(-1.7, .2), (-1.5, 1.2), (1.5, 1.2), (1.7, .2)], red, 8, "Y", (x, y, 4))]
    side = [(-11, 7), (-7.4, 7), (-6.4, 14), (4.6, 14), (5.6, 7), (9.2, 7), (10, 17), (11.4, 21), (9, 25), (-3, 24), (-6, 27), (-7.6, 33), (-9, 37.4), (-11, 34.6), (-18.4, 31), (-19.4, 27.6), (-17, 26), (-12.6, 27.4), (-11.6, 22)]
    o.append(P.prism("pony", side, 5.4, paint, plane="XZ", at=(0, 0, 0), bevel=.9))
    o += [P.sweep("mane", [(-9, 0, 37), (-5.6, 0, 34), (-3.6, 0, 28), (-1, 0, 24.6)], [(1.6, 1.5), (2, 1.9), (2, 1.9), (1, 1)], cream, 6), P.sweep("tail", [(10.6, 0, 23), (15, 0, 21), (15.6, 0, 13), (17.4, 0, 10)], [(1.3, 1.3), (2.2, 2), (2, 1.8), (.4, .4)], cream, 6),
          P.prism("saddle", [(-3, 25), (6.6, 25.4), (6, 19.4), (-2.2, 19)], 6.4, red, plane="XZ", bevel=.5)]
    for t in (-1, 1): o += [ball("eye", (-12.4, t * 2.9, 31.4), (1.1, .6, 1.1), dark, 7), ball("nos", (-17.6, t * 2.9, 28.6), (.6, .4, .6), dark, 6)]
    o += [P.sweep("string", [(-15, 0, 6), (-20, -2, 2), (-26, -6, .6), (-31, -3, .6), (-35, -7, .6)], (.5, .5), rope, 4), hoop("grip", (-37.6, -7, .9), 2.6, 2.6, .6, red, 10)]
    return turned(o, (0, 0, 24))


def clyde_a():
    """a wagon wheel off the delivery cart it pulls (stands on its rim, leaning back)"""
    R = 38
    def rim(name, r, deep, wide, m):
        pts = [Vector((r * C(TAU * i / 40), 0, R + r * S(TAU * i / 40))) for i in range(40)]
        return P.loft(name, [P.ring(p, pts[(i + 1) % 40] - pts[i - 1], deep, wide, 8, up=(0, 1, 0), power=5) for i, p in enumerate(pts)], m, closed=True, sharp=30)
    o = [rim("felloe", R - 3, 2.2, 2.4, red), rim("tyre", R - .5, .6, 2.8, iron),
          P.lathe("hub", [(-8.6, .3), (-8.4, 3), (-6, 4), (-5.4, 6.4), (3.6, 6.4), (4, .3)], wood, 14, "Y", (0, 0, R), sharp=30), P.lathe("cap", [(-9.4, .3), (-9, 2.6), (-7.4, 3)], brass, 10, "Y", (0, 0, R)), P.lathe("band", [(-5.7, 5), (-5.6, 6.9), (-3.8, 6.9), (-3.6, 6)], iron, 14, "Y", (0, 0, R))]
    for i in range(12):
        a = TAU * (i + .5) / 12; d = Vector((C(a), 0, S(a))); c = Vector((0, 0, R)); o.append(P.sweep("spoke", [c + d * 5, c + d * 14, c + d * (R - 4)], [(1.5, 1.5), (1.9, 1.7), (1.5, 1.4)], pm("cream", 4, .58), 7, up=(0, 1, 0)))
    return turned(o, (-13, 0, 0))


def clyde_b():
    """its great leather collar with brass-knobbed hames (hangs from its top)"""
    n = 26; pts = [Vector(((17 + 2.4 * S(a)) * C(a) * (1 - .16 * S(a)), 0, 25 * S(a) - 27)) for a in [math.pi / 2 + TAU * i / n for i in range(n)]]
    fat = pm("leather", 5, .5); o = [P.loft("pad", [P.ring(p, pts[(i + 1) % n] - pts[i - 1], 5.4 + 1.5 * (1 - S(math.pi / 2 + TAU * i / n)) / 2, 4.6, 9, up=(0, 1, 0)) for i, p in enumerate(pts)], fat, closed=True)]
    for t in (-1, 1):
        o.append(P.sweep("hame", [(t * 3.2, -4, 10), (t * 7.4, -5.2, 1), (t * 15.4, -5.4, -11), (t * 19.6, -5.4, -27), (t * 14.4, -5.4, -43), (t * 5, -5, -52)], [(1.2, 1.2), (1.7, 1.4), (1.9, 1.5), (1.9, 1.5), (1.8, 1.5), (1.2, 1.2)], red, 7, up=(0, 1, 0)))
        o += [ball("knob", (t * 3, -4, 12), 2.5, brass, 9), hoop("ring", (t * 20.4, -8.2, -30), 3, 3, .75, brass, 12), P.lathe("stud", [(-8, .3), (-7.6, 1.4), (-6, 1.6)], brass, 8, "Y", (t * 16.4, 0, -13)), P.lathe("stud", [(-8, .3), (-7.6, 1.4), (-6, 1.6)], brass, 8, "Y", (t * 14.4, 0, -43))]
    o += [P.sweep("strap", [(-6.4, -6.2, 2), (0, -6.6, 3), (6.4, -6.2, 2)], (1.4, .5), dark, 4, up=(0, 0, 1)), P.sweep("strap2", [(-5, -6.2, -51), (0, -6.6, -52.4), (5, -6.2, -51)], (1.4, .5), dark, 4, up=(0, 0, 1)), P.lathe("peg", [(-10, 2), (-9, 2.4), (6, 1.8)], woodz, 8, "Y", (0, 0, -7.6))]
    return o


def clyde_c():
    """a wooden crate of milk bottles off its delivery round"""
    glass = pm("cream", 5, .74, kind="plain", light=.2); o = []
    W, D, H = 40, 27, 17
    for z in (3, 9, 15): o += [P.box("slat", (W, 1.4, 4.6), wood, (0, y, z), bevel=.4) for y in (-D / 2, D / 2)] + [P.box("side", (1.4, D, 4.6), wood, (x, 0, z), bevel=.4) for x in (-W / 2, W / 2)]
    for x in (-1, 1):
        for y in (-1, 1): o.append(P.box("post", (2.4, 2.4, H + 1), dark, (x * (W / 2 - .4), y * (D / 2 - .2), (H + 1) / 2), bevel=.3))
    o += [P.box("floor", (W, D, 1.2), dark, (0, 0, 1)), P.box("in", (W - 2, D - 2, .6), dark, (0, 0, 9))]
    for i in range(3):
        for j in range(2):
            x, y = -12.4 + 12.4 * i, -6 + 12 * j
            o += [P.lathe("bottle", [(2, 1), (2.2, 5), (17, 5), (20.6, 4.2), (24, 2.6), (28, 2.5)], glass, 12, "Z", (x, y, 0)), P.lathe("lip", [(27.6, 2.5), (27.8, 3.1), (29, 3.1), (29.2, 2.6)], glass, 12, "Z", (x, y, 0)), P.lathe("top", [(28.8, 3.3), (30, 3.3), (30.6, 2.6), (30.7, .1)], (red, blue)[(i + j) % 2], 12, "Z", (x, y, 0))]
    # a horse's head stencilled on the front
    o.append(P.prism("mark", [(-4.6, -5), (4.6, -5), (4.2, .6), (2, 5), (.4, 7), (-.6, 4.8), (-5.6, 1.4), (-5.2, -.6), (-1.6, .2)], .5, red, plane="XZ", at=(0, -D / 2 - .8, 8.4)))
    return turned(o, (0, 0, -16))


if ONLY == "keepsakes":
    todo = {f.__name__: f for f in (quarter, pony, clyde, donkey, goat, cow, ox, reindeer, bison, buffalo, moose, centaur, satyr, pegasus, hippocampus, unicorn, minotaur)}
    obs = [P.join(n, f()) for n, f in todo.items()] + [P.join("rail_tools", board(110)), P.join("fork", fork()), P.join("hook", hook()), P.join("loop", loop())]
elif ONLY == "options":
    obs = [P.join(f.__name__, f()) for f in (pony_a, pony_b, pony_c, clyde_a, clyde_b, clyde_c)]
else:
    obs = [P.join(f.__name__, f()) for f in (flowers, pumpkin, icicles, drift, ivy)]
P.report(obs)
for i, o in enumerate(obs): o.location = ((i % 5) * 1.6, 0, -(i // 5) * 1.3)            # apart, so they don't shade each other
bpy.context.view_layer.update()
name = {"keepsakes": "keepsakes", "options": "keepsake_options"}.get(ONLY, "barn_seasons")
# a few parts to a picture: with too many on one, their colours run into each other
size = 5 if ONLY == "keepsakes" else 3
done = [(obs[i:i + size], P.paint_group(obs[i:i + size], name, 1024, LIGHT, samples=8, tag="abcdef"[i // size])) for i in range(0, len(obs), size)]
for part, m in done: P.use_paint(part, m)
if os.environ.get("BLEND"): bpy.ops.wm.save_as_mainfile(filepath=os.environ["BLEND"])
for o in obs: o.location = (0, 0, 0)
P.export(obs, name)
