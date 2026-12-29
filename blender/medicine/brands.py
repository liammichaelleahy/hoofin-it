"""Three made-up brands for the spray can and the powder tin (options for Liam, Dec 29): build.py's BRAND=a, b or c.

  a  WALK IT OFF   feed-store red, cream words stacked up the can, an arrow and a horseshoe
  b  HOLD STILL    warning yellow and black: hazard stripes and a stop sign with a hand on it
  c  OLD NAG       bottle green, a sway-backed old horse standing on her own name

It's all flat ink wrapped round the can: no thickness, no small print. The band by the lid says what's inside: mint for the
spray, cream for the powder. Each letter is a little grid: '#' is ink, and / \\ ` , are corners cut off it.
To change a word, colour or size, look in SPRAY and POWDER at the bottom of each brand's part of `label`.
"""
import math
import bmesh, bpy
import paint as P
from mathutils import Vector

P.RAMPS.update({
    "feed_red":  ["#2c0d26", "#53152c", "#86202f", "#b3302f", "#d24a36", "#f08a5c"],
    "warning":   ["#4a2230", "#8a4a1e", "#c47a16", "#e8a41a", "#f8c632", "#ffe680"],
    "bottle":    ["#0f1a2a", "#142f38", "#1b4a43", "#2a674f", "#4a8a62", "#8dbb85"],
})
for n in ("feed_red", "warning", "bottle"): P._KIND[n] = "plain"

LETTERS = {     # two squares to a stroke
    "W": ["##....##", "##....##", "##....##", "##.##.##", "##.##.##", "##.##.##", "##.##.##", "########", "########", "`##..##/"],
    "A": [",####.", "######", "##..##", "##..##", "##..##", "######", "######", "##..##", "##..##", "##..##"],
    "L": ["##...", "##...", "##...", "##...", "##...", "##...", "##...", "##...", "#####", "#####"],
    "K": ["##..##", "##..##", "##.##/", "#####.", "####/.", "####,.", "#####.", "##.##,", "##..##", "##..##"],
    "I": ["##"] * 10,
    "T": ["######", "######"] + ["..##.."] * 8,
    "O": [",####.", "######"] + ["##..##"] * 6 + ["######", "`####/"],
    "F": ["#####", "#####", "##...", "##...", "####.", "####.", "##...", "##...", "##...", "##..."],
    "H": ["##..##"] * 4 + ["######"] * 2 + ["##..##"] * 4,
    "D": ["#####.", "######"] + ["##..##"] * 6 + ["######", "#####/"],
    "S": [",#####", "######", "##....", "##....", "#####.", "`#####", "....##", "....##", "######", "#####/"],
    "N": ["##...##", "###..##", "###..##", "####.##", "#######", "#######", "##.####", "##..###", "##..###", "##...##"],
    "G": [",#####", "######", "##....", "##....", "##.###", "##.###", "##..##", "##..##", "######", "`####/"],
}
# '.' at the end of a top row means "cut that corner": drawn as the slanted half of a square
for k, rows in LETTERS.items():
    if rows[0].endswith("#.") and k in "AOD": rows[0] = rows[0][:-1] + "\\"
CUT = {",": ((1, 0), (1, 1), (0, 0)), "\\": ((0, 0), (1, 0), (0, 1)), "/": ((0, 0), (1, 1), (0, 1)), "`": ((1, 0), (1, 1), (0, 1))}


def word(text, width, height, cx, z):
    """a word as flat shapes, `width` cm across, centred on cx, standing on z"""
    n = sum(len(LETTERS[c][0]) for c in text) + 1.4 * (len(text) - 1)
    w, h, x, out = width / n, height / 10, cx - width / 2, []
    for c in text:
        for j, row in enumerate(LETTERS[c]):
            for i, q in enumerate(row):
                if q == ".": continue
                pts = CUT.get(q, ((0, 0), (1, 0), (1, 1), (0, 1)))
                out.append([(x + (i + a) * w, z + (9 - j + b) * h) for a, b in pts])
        x += (len(LETTERS[c][0]) + 1.4) * w
    return out


def moved(shape, size, cx, z):
    return [(cx + x * size, z + y * size) for x, y in shape]


def ink(name, shapes, r, turn, x, mat, layer=0):
    """flat shapes (outlines in cm, x across and z up) printed on a can of radius r: one skin with no sides, a hair off it"""
    bm = bmesh.new()
    for s in shapes: bm.faces.new([bm.verts.new((a, 0, b)) for a, b in s])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.004)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    lo, hi = min(v.co.x for v in bm.verts), max(v.co.x for v in bm.verts)
    for k in range(math.floor(lo / .4), math.ceil(hi / .4) + 1):        # slice it upright, so it bends round the can
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=.004, plane_co=(k * .4, 0, 0), plane_no=(1, 0, 0))
    q = r + .035 + .03 * layer
    for v in bm.verts:
        a = v.co.x / r + math.radians(turn)
        v.co = Vector((x + q * math.sin(a), -q * math.cos(a), v.co.z))
    ob = P.make(bm, name, mat)
    for f in ob.data.polygons:
        if f.normal.x * (f.center.x - x * P.CM) + f.normal.y * f.center.y < 0: f.flip()       # all facing out
    return ob


# the logos, about 1 across, standing on 0
def horseshoe():
    """a U of quads, open at the top"""
    out, n = [], 14
    pts = [(math.cos(a), math.sin(a)) for a in [math.radians(122 + 296 * k / n) for k in range(n + 1)]]
    for (a, b), (c, d) in zip(pts, pts[1:]):
        out.append([(.44 * a, .56 + .56 * b), (.44 * c, .56 + .56 * d), (.22 * c, .58 + .36 * d), (.22 * a, .58 + .36 * b)])
    return out


ARROW = [(-.5, .33), (.05, .33), (.05, 0), (.5, .5), (.05, 1), (.05, .67), (-.5, .67)]
STOP = [(-.21, 0), (.21, 0), (.5, .29), (.5, .71), (.21, 1), (-.21, 1), (-.5, .71), (-.5, .29)]
HAND = [(-.13, .14), (.15, .14), (.24, .30), (.24, .68), (.14, .68), (.14, .50), (.115, .50), (.115, .80), (.015, .80), (.015, .50),
        (-.01, .50), (-.01, .84), (-.11, .84), (-.11, .50), (-.135, .50), (-.135, .76), (-.235, .76), (-.235, .42), (-.33, .54), (-.40, .47), (-.24, .26)]
NAG = [(0, 5.6), (.1, 6.9), (2.5, 9.7), (2.8, 11.3), (3.9, 10.3), (6.0, 9.8), (7.6, 10.1), (9.4, 7.6), (11.4, 7.1), (13.4, 8.1), (15.2, 10.1),
       (17.0, 9.5), (18.1, 7.8), (18.7, 3.2), (17.5, 3.2), (17.0, 6.6), (16.5, 5.0), (17.0, 2.8), (16.8, 0), (15.5, 0), (15.6, 2.6), (14.9, 3.9),
       (14.2, 2.6), (14.3, 0), (13.0, 0), (12.9, 2.8), (13.0, 4.5), (11.0, 3.9), (9.3, 4.3), (9.1, 0), (7.8, 0), (7.7, 3.9), (6.9, 3.9), (6.7, 0),
       (5.4, 0), (5.5, 4.4), (5.0, 6.0), (4.2, 7.2), (3.2, 6.9), (1.5, 5.0), (.5, 4.9)]
NAG = [((x - 9.4) / 18.7, y / 18.7) for x, y in NAG]


def _wall(ramp, **kw): return P.paint(ramp, size=3, **dict(dict(base=.46, light=.3, edge=0, crease=.2, grain=.16), **kw))
def _ink(ramp, **kw): return P.paint(ramp, size=1.4, **dict(dict(base=.5, light=.26, crease=0, edge=0, grain=.1), **kw))


ENDS = {"spray": (-17.4, -4.4), "powder": (-11.2, -2.0)}         # the bottom and top of each one's side


def side(brand, which):
    """the can's own colours, in bands from the bottom up"""
    lo, hi = ENDS[which]
    tell = _wall("mint", base=.5) if which == "spray" else _wall("cream", base=.56)     # what's inside
    dark = _wall("black", base=.3, light=.2)
    if brand == "a": return [(lo, lo + .9, dark), (lo + .9, hi - 1.0, _wall("feed_red")), (hi - 1.0, hi, tell)]
    if brand == "b": return [(lo, hi - 1.0, _wall("warning")), (hi - 1.0, hi, tell)]
    return [(lo, lo + .8, _wall("bottle")), (lo + .8, lo + 1.15, _wall("straw", base=.5)), (lo + 1.15, hi - 1.0, _wall("bottle")), (hi - 1.0, hi, tell)]


def label(brand, which, r, turn, x):
    """the brand's printing, facing `turn` degrees round"""
    lo, hi = ENDS[which]; tall = which == "spray"
    def put(name, shapes, mat, layer=0): return ink(name, shapes, r, turn, x, mat, layer)
    if brand == "a":
        cream = _ink("cream", base=.6)
        w, h, gap, top = (5.6, 2.1, .5, hi - 1.7) if tall else (6.0, 1.65, .4, hi - 1.55)
        z1, z2, z3 = top - h, top - 2 * h - gap, top - 3 * h - 2 * gap
        obs = [put("walk", word("WALK", w, h, 0, z1), cream), put("it", word("IT", w * .42, h, -w * .29, z2), cream),
               put("off", word("OFF", w, h, 0, z3), cream), put("arrow", [[(w * .24 + a * w * .5, z2 + b * h) for a, b in ARROW]], _ink("straw", base=.56))]
        if tall: obs.append(put("shoe", [moved(s, 2.0, 0, lo + 1.25) for s in horseshoe()], _ink("straw", base=.56)))
        return obs
    if brand == "b":
        black, yellow = _ink("black", base=.24, light=.16), _ink("warning", base=.6)
        w, h, gap, top = (5.6, 2.2, .5, hi - 1.6) if tall else (6.0, 1.7, .4, hi - 1.45)
        sign = 3.3 if tall else 2.2
        z = top - 2 * h - gap - sign - (.5 if tall else .3)
        obs = [put("hold", word("HOLD", w, h, 0, top - h), black), put("still", word("STILL", w, h, 0, top - 2 * h - gap), black),
               put("sign", [moved(STOP, sign, 0, z)], black), put("hand", [moved(HAND, sign, .03 * sign, z)], yellow, 1)]
        if turn in (0, 32):                     # hazard stripes right round the bottom, once
            round_, n, t = 2 * math.pi * r, 12, 1.3 if tall else .9
            obs.append(put("stripes", [[(k * round_ / n, lo), ((k + .5) * round_ / n, lo), ((k + .5) * round_ / n + t * .7, lo + t), (k * round_ / n + t * .7, lo + t)] for k in range(n)], black))
        return obs
    cream = _ink("cream", base=.6); straw = _ink("straw", base=.56)
    w, h, top = (5.8, 3.3, hi - 1.5) if tall else (6.0, 2.2, hi - 1.25)
    z = lo + (1.9 if tall else 1.4)
    obs = [put("nag", word("NAG", w, h, 0, z), cream), put("horse", [moved(NAG, 6.0 if tall else 4.4, 0, z + h + .06)], straw)]
    obs.append(put("old", word("OLD", *((4.2, 1.8, 0, top - 1.8) if tall else (3.4, 1.15, 0, top - 1.15))), cream))
    return obs
