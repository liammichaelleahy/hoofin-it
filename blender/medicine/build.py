"""What patches up a sore spot (Liam, Dec 28): a spray can, a tin of powder and a roll of bandage. They look like
work gear, not toys (Liam, Dec 29).

  ONLY=spray Blender -b --factory-startup --python-exit-code 1 --python blender/medicine/build.py     (or powder, wrap)
  BRAND=a (or b, c) prints one of the made-up brands in brands.py on the spray and the tin instead of the cross and lines.
  These are options for Liam to pick from, so they're never written into the game: they go to the folder OUT=/some/folder
  (or the computer's temporary folder) as med_spray_a.glb and so on. Without BRAND it builds what the game uses.

Writes godot/models/med_spray.glb, med_powder.glb and med_wrap.glb. Sizes in cm, fronts toward -Y (the player).
Each has its working end at the origin: the spray's nozzle (it sprays toward -X), the tin's lid (it shakes out
toward +Z; the game tips it over), the middle of the roll. "trigger" is the can's button, its own piece: the game pushes it down.
The mint is Liam's: the green spray in Nate the Hoof Guy's videos, about #61FFD8 (godot/scripts/phases/mend.gd MINT).
"""
import math, os, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import bpy, bmesh
from mathutils import Matrix, Vector

P.RAMPS["mint"] = ["#123a4a", "#1c6b70", "#2ba892", "#4fe0bd", "#8dfbdc", "#e2fff2"]
P._KIND["mint"] = "plain"
LIGHT = (-0.35, -0.6, 0.75)
BRAND = os.environ.get("BRAND", "").lower()
OUT = os.environ.get("OUT") or (tempfile.gettempdir() if BRAND else "")
if BRAND:
    sys.path.insert(0, HERE)
    import brands


def out(name):
    """where the model goes: None is the game's own folder"""
    if not OUT: return None
    os.makedirs(OUT, exist_ok=True)
    return os.path.join(OUT, name + ("_" + BRAND if BRAND else "") + ".glb")


SIDES = 28


def can(name, r, bands, x=0):
    """The can's side in painted bands, [(from, to, paint), ...], all one smooth wall: a label is ink, not a lump
    (Liam, Dec 29: "too much depth, they should be just labels slapped on the sides")"""
    return [P.lathe("%s%d" % (name, k), [(a, r), (b, r)], m, SIDES, "Z", centre=(x, 0, 0), caps=(None, None)) for k, (a, b, m) in enumerate(bands)]


def printed(name, rects, r, turn, x, z, mat):
    """flat shapes [(left, right, bottom, top), ...] printed on a can of radius r: one skin with no sides, a hair off it"""
    bm = bmesh.new()
    for x0, x1, z0, z1 in rects:
        n = max(1, math.ceil((x1 - x0) / .3)); cols = []
        for k in range(n + 1):
            a = (x0 + (x1 - x0) * k / n) / r + math.radians(turn)
            cols.append([bm.verts.new((x + (r + .035) * math.sin(a), -(r + .035) * math.cos(a), z + q)) for q in (z0, z1)])
        for a, b in zip(cols, cols[1:]): bm.faces.new([a[0], b[0], b[1], a[1]])
    ob = P.make(bm, name, mat)
    if ob.data.polygons[0].normal.dot(Vector((math.sin(math.radians(turn)), -math.cos(math.radians(turn)), 0))) < 0: ob.data.flip_normals()
    return ob


def label(r, turn, x, z):
    """a cross and three lines of small print"""
    flat = dict(crease=0, edge=0, grain=.1)
    red = P.paint("red", size=1.4, base=.5, light=.3, **flat); ink = P.paint("black", size=1, base=.36, light=.2, **flat)
    cross = [(-2.7, -1.75, -.5, .5), (-1.75, -.75, -1.5, 1.5), (-.75, .2, -.5, .5)]
    return [printed("mark", cross, r, turn, x, z, red), printed("words", [(.8, 2.7, .7, 1.1), (.8, 2.2, -.2, .2), (.8, 2.5, -1.1, -.7)], r, turn, x, z, ink)]


def spray():
    """A farm aerosol can, like a tin of WD-40 without its straw (Liam, Dec 29: it was a cute pump bottle)"""
    green = P.paint("teal", size=3, base=.34, light=.34, edge=0, crease=.2, grain=.24)
    pale = P.paint("cream", size=2, base=.5, light=.3, edge=0, crease=.2)
    dark = P.paint("black", size=1.6, base=.42, light=.34)
    steel = P.paint("steel", size=1.6, base=.46, light=.36)
    red = P.paint("red", size=1.4, base=.5, light=.32, edge=0, crease=.2)
    bx = 1.9                                        # the can stands under its nozzle, which points toward -X
    side = brands.side(BRAND, "spray") if BRAND else [(-17.4, -15.0, green), (-15.0, -14.2, red), (-14.2, -7.0, pale), (-7.0, -6.2, red), (-6.2, -4.4, green)]
    obs = can("side", 3.25, side, bx)
    obs += [P.lathe("foot", [(-18.0, 3.1), (-17.8, 3.45), (-17.4, 3.45), (-17.2, 3.2)], steel, SIDES, "Z", centre=(bx, 0, 0), caps=("flat", None)),
            P.lathe("shoulder", [(-4.6, 3.2), (-4.4, 3.45), (-4.0, 3.4), (-2.9, 2.5), (-2.2, 1.75), (-1.9, 1.7)], steel, SIDES, "Z", centre=(bx, 0, 0), caps=(None, "flat"))]
    obs += brands.label(BRAND, "spray", 3.25, 32, bx) if BRAND else label(3.25, 32, bx, -10.6)      # (turned to face you as it's held)
    # the button on top, with the nozzle in its face; it pushes down (the game moves "trigger")
    cap = [P.lathe("button", [(-2.2, 1.25), (-2.0, 1.4), (.7, 1.4), (1.25, 1.1), (1.05, .5)], dark, 10, "Z", centre=(bx, 0, 0), caps=("flat", "flat"), sharp=40),
           P.lathe("nozzle", [(.1, .42), (.25, .55), (.9, .55)], red, 8, "X", caps=("flat", "flat"))]
    P.finish_model([P.join("can", obs), P.join("trigger", cap)], "med_spray", 512, LIGHT, samples=16, out=out("med_spray"))


def powder():
    """A plain steel shaker of wound powder with a stock label (no hearts: Liam, Dec 29)"""
    tin = P.paint("steel_dark", size=2.5, base=.56, light=.34, edge=0, crease=.2)
    pale = P.paint("cream", size=2.5, base=.5, light=.3, edge=0, crease=.2)
    lid = P.paint("steel", size=1.6, base=.46, light=.36)
    red = P.paint("red", size=1.4, base=.5, light=.32, edge=0, crease=.2)
    dark = P.paint("black", size=1, base=.2)
    side = brands.side(BRAND, "powder") if BRAND else [(-11.2, -10.3, tin), (-10.3, -9.7, red), (-9.7, -4.2, pale), (-4.2, -3.6, red), (-3.6, -2.0, tin)]
    obs = can("side", 3.6, side)
    obs += [P.lathe("foot", [(-11.8, 3.5), (-11.6, 3.8), (-11.2, 3.8), (-11.0, 3.55)], lid, SIDES, "Z", caps=("flat", None)),
            P.lathe("lid", [(-2.3, 3.6), (-2.1, 3.9), (-.6, 3.95), (-.1, 3.4), (.1, 2.4)], lid, SIDES, "Z", caps=("flat", "flat"), sharp=40)]
    for a in (0, 120, 240) if BRAND else (0, 90, 180, 270):
        obs += brands.label(BRAND, "powder", 3.6, a, 0) if BRAND else label(3.6, a, 0, -6.95)      # it shows whichever way the tin is tipped
    for i in range(7):
        a = 2 * math.pi * i / 6; r = 0 if i == 6 else 1.45
        obs.append(P.lathe("hole%d" % i, [(.05, .4), (.2, .4)], dark, 6, "Z", centre=(r * math.cos(a), r * math.sin(a), 0), caps=("flat", "flat")))
    P.finish_model([P.join("tin_all", obs)], "med_powder", 512, LIGHT, samples=16, out=out("med_powder"))


def wrap():
    cloth = P.paint("cream", kind="cloth", size=2.4, base=.56, light=.3, grain=.26)
    core = P.paint("leather_tan", size=1.4, base=.4)
    edge = P.paint("cream", size=.7, base=.36, light=.2, crease=.7)
    obs = [P.lathe("roll", [(-3.3, 2.3), (-3.1, 2.55), (3.1, 2.55), (3.3, 2.3)], cloth, 16, "Z", caps=("flat", "flat"), sharp=40),
           P.lathe("core", [(-3.42, .75), (3.42, .75)], core, 10, "Z", caps=("flat", "flat"))]
    for s in (-1, 1):                               # the wound layers, showing at each end
        for r in (1.15, 1.6, 2.05):
            obs.append(P.sweep("coil", [(r * math.cos(2 * math.pi * k / 14), r * math.sin(2 * math.pi * k / 14), s * 3.34) for k in range(15)], (.12, .12), edge, sides=4))
    P.finish_model([P.join("roll_all", obs)], "med_wrap", 256, LIGHT, samples=16, out=out("med_wrap"))


P.reset()
{"spray": spray, "powder": powder, "wrap": wrap}[os.environ.get("ONLY", "spray")]()
