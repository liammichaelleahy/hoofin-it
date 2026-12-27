"""Old Hollis, the talking portrait: a painted bust, rendered and turned into 48x48 pixel-art pictures.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 \
        --python blender/hollis/build.py

One run makes everything: godot/ui/art/hollis_<mood>.png (48x48, see-through background) and
blender/hollis/preview.png. How it works:

1. This file models him (cm, Z up, facing -Y, the chin at height 0) with the same pieces as the family in the
   ice cream shop (Head, ears, locks of hair from family_people/build.py) and poses him for each mood.
2. Each pose is photographed as plain numbers at 480x480: which part each spot is (its tag), how lit it is, and
   where it is in cm.
3. pixels.py, next to this file, turns those numbers into pixel art and draws the eyes, mouth and straw by hand.
"""
import importlib.util
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
sys.path.insert(0, HERE)
import bpy
import numpy as np
from mathutils import Matrix, Vector

import handpaint as H
import paint as P
import pixels

_spec = importlib.util.spec_from_file_location("family", os.path.join(HERE, "..", "family_people", "build.py"))
F = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(F)
F.REAL = 0.0                # his face was drawn with the family's first, rounder head shapes

V = Vector
BIG = pixels.BIG            # the render is this many pixels across
TURN = 27                   # how far he's turned toward screen right (degrees)
WIDE = 52.5                 # how many cm the picture shows
MIDDLE = (0.2, 15.2)        # what's in the middle of it: cm right of his middle, and cm above the chin
OUT = os.path.join(P.ROOT, "godot", "ui", "art")

# What changes from mood to mood. brow: (raise, tilt) in cm for his right (near) and left (far) brow, tilt + = inner
# end up; tache: how far its ends lift; hat: (tip toward the viewer's right, tip back) in degrees; head: tilt, nod
POSES = {
    "neutral":   dict(brow=((0.0, -0.5), (0.5, -0.3)), tache=0.7),
    "happy":     dict(brow=((1.3, 0.2), (1.3, 0.2)), tache=1.9, head=(3, -1)),
    "wince":     dict(brow=((-1.2, -1.6), (-1.2, -1.6)), tache=0.8, head=(-3, 3)),
    "proud":     dict(brow=((1.0, -0.2), (1.0, -0.2)), tache=1.5, hat=(6, 3), head=(3, -1), down=1.2),
    "surprised": dict(brow=((2.6, 0.6), (2.6, 0.6)), tache=-0.3, hat=(-2, 7), down=0.6),
}


def model(brow=((0, 0), (0, 0)), tache=0.0, hat=(0, 0), head=(0, 0), down=0.0):
    H.reset()
    hd = F.Head(0.0, [
        [-1.8, 6.4, 6.2, 3.4, -2.8, 2.6], [0.4, 9.8, 9.4, 6.4, -1.6, 2.6], [5.0, 12.6, 11.8, 10.4, -0.5, 2.6], [10.0, 13.6, 12.3, 12.8, 0, 2.5],
        [14.4, 13.4, 11.6, 13.8, 0, 2.5], [18.8, 13.2, 11.6, 14.2, 0, 2.5], [23.4, 13.0, 11.7, 14.0, 0, 2.5], [27.6, 11.2, 10.2, 12.4, 0, 2.4],
        [31.0, 7.8, 7.2, 8.8, 0, 2.2], [33.0, 3.6, 3.4, 4.2, 0, 2.0]], n=18)
    face = hd.build()
    up = [face]
    # --- a big nose: the bridge, a round tip and two wings
    y = hd.point(0, 9, 0).y
    up.append(H.limb("bridge", [(0, y + 1.0, 16.5), (0, y - 1.4, 13.0), (0, y - 3.2, 10.2)], [(1.3, 1.2), (1.7, 1.7), (2.3, 2.2)], "nose", n=8, size=3.0, **F.SKINP))
    up.append(H.blob("tip", 3.4, "nose", at=(0, y - 2.7, 9.4), stretch=(1.0, 1.0, 0.92), sub=2, flat=False, size=3.0, **F.SKINP))
    for sd in (-1, 1):
        up.append(H.blob("wing", 1.9, "nose", at=(sd * 2.5, y - 0.9, 8.9), sub=2, flat=False, size=3.0, **F.SKINP))
    up += [big_ear(hd, 1), big_ear(hd, -1)]
    # --- white hair: the temples, the sideburns and the back
    edge = lambda a: float(np.interp(abs(a), [0, 55, 66, 78, 90, 104, 130, 180], [27, 26, 21, 13.5, 14.0, 5.0, 1.0, 0.0]))
    up.append(F.cap("hair", hd, edge, 1.2, "hair"))
    for sd in (-1, 1):
        for a0, z0, a1, z1, w, t in ((69, 23, 73, 7.0, 2.4, 1.3), (112, 23, 118, 3.0, 4.4, 2.4), (134, 22, 138, 0.0, 5.0, 2.6)):
            up.append(F.lock("lock", hd, "hair", sd * a0, z0, sd * a1, z1, w, t, out=1.0, tip=1.0))
    # --- bushy brows
    for sd, (rise, tilt) in zip((-1, 1), brow):
        pts = [(9, 17.0 + tilt), (20, 18.2 + tilt * 0.6), (34, 17.7), (49, 15.9)]
        up.append(H.limb("brow", [hd.point(sd * a, z + rise, 1.0) for a, z in pts], [(1.5, 1.4), (2.0, 1.9), (1.8, 1.7), (0.8, 0.8)], "brow", n=6, size=2.0, flat=True, **F.HAIR))
    # --- the moustache: two big swept lobes
    for sd in (-1, 1):
        pts = [(1, 6.7, 2.2), (14, 6.2, 2.4), (30, 4.6 + tache * 0.35, 1.9), (44, 3.4 + tache * 0.9, 1.5), (54, 3.9 + tache * 1.5, 1.2)]
        up.append(H.limb("tache", [hd.point(sd * a, z, o) for a, z, o in pts], [(2.0, 1.8), (3.1, 2.6), (3.0, 2.3), (2.0, 1.6), (0.6, 0.6)], "tache", n=8, size=3.0, flat=True, **F.HAIR))
    # --- the hat, tipped back a little so the brows show
    hatp = make_hat()
    turn_about(hatp, (0, 0, 22), hat[0], -6 - hat[1])
    turn_about(up + hatp, (0, 2, 0), *head)
    for o in up + hatp:
        o.data.transform(Matrix.Translation(V((0, 0, -down)) * H.CM))
    body = make_body()
    for o in body:
        o.data.transform(Matrix.Translation(V((0, 0, 2.2)) * H.CM))


def big_ear(hd, sd):
    """An old man's ear: a rim, and a hollow that catches the shadow"""
    q = hd.point(sd * 88, 10.8, 0.6)
    o = lambda k: [(2.9 * k * math.cos(a) - 0.7 * math.sin(a), 4.6 * k * math.sin(a) * (1.0 if math.sin(a) > 0 else 0.9)) for a in [math.radians(d) for d in range(0, 360, 36)]]
    kw = dict(F.SKINP, size=3.0)
    a = H.slab("ear", o(1.0), 1.9, "ear", plane="YZ", at=(q.x + sd * 1.0, q.y, q.z), rot=(0, 0, sd * -28), bevel=0.5, **kw)
    n = V((sd * math.cos(math.radians(28)), -math.sin(math.radians(28)), 0))
    b = H.slab("hollow", o(0.52), 0.6, "hollow", plane="YZ", at=V((q.x + sd * 1.0, q.y, q.z)) + n * 0.8, rot=(0, 0, sd * -28), **kw)
    return H.join("ear", [a, b])


def turn_about(obs, at, roll, nod):
    """roll: lean toward the viewer's right; nod: forward (+) or back (-), in degrees"""
    at = V(at) * H.CM
    m = Matrix.Translation(at) @ Matrix.Rotation(math.radians(roll), 4, "Y") @ Matrix.Rotation(math.radians(nod), 4, "X") @ Matrix.Translation(-at)
    for o in obs:
        o.data.transform(m)


def make_hat():
    n = 28
    z0 = 21.5
    felt = dict(F.CLOTH, size=6.0, sharp=50, crease=0.4)
    def oval(z, w, d, fn=None, cy=0.6):
        out = []
        for k in range(n):
            a = 2 * math.pi * k / n
            s, c = math.sin(a), math.cos(a)
            out.append(V((-s * w, cy + c * d, z + (fn(s, c) if fn else 0))))
        return out
    # the brim: the sides roll up, the front and back dip
    def lift(t):
        return lambda s, c: 8.4 * t ** 1.7 * abs(s) ** 2.2 - 3.4 * t ** 1.1 * abs(c) ** 2
    rings = []
    for t in (0.0, 0.33, 0.66, 0.9, 1.0):
        rings.append(oval(z0 + 0.5, 14.2 + 10.6 * t, 15.6 + 7.6 * t, lift(t)))
    for t in (1.0, 0.9, 0.5, 0.0):
        rings.append(oval(z0 - 0.7, 14.0 + 10.6 * t, 15.4 + 7.6 * t, lift(t)))
    brim = H.tube("brim", rings, "brim", caps=(False, False), **felt)
    # the crown: pinched at the front, a dent along the top
    def top(k):
        return lambda s, c: k * (-1.5 * abs(c) ** 3 + 1.0 * abs(s))
    crown = H.tube("crown", [oval(z0 - 0.5, 14.3, 15.7), oval(z0 + 4, 14.2, 15.4), oval(z0 + 9.5, 13.4, 14.2, top(0.6)), oval(z0 + 14.0, 12.0, 12.8, top(1.4)),
                             oval(z0 + 16.6, 10.0, 11.0, top(1.9)), oval(z0 + 17.0, 7.6, 9.2, top(1.7)), oval(z0 + 14.0, 3.0, 6.5, top(0.4))], "crown", caps=(False, True), **felt)
    band = H.tube("band", [oval(z0 + 0.4, 14.3, 15.7), oval(z0 + 0.6, 14.9, 16.3), oval(z0 + 3.9, 14.8, 16.1), oval(z0 + 4.0, 14.0, 15.3)], "band", caps=(False, False), **dict(felt, kind="leather"))
    return [brim, crown, band]


def make_body():
    before = set(bpy.data.objects)
    rows = [[-26, 19, 11.0, 12, 0], [-17, 23.5, 12.0, 13, 0], [-11.5, 22.0, 11.0, 12.6, 0.3], [-7.5, 17.0, 9.0, 11, 0.8], [-4.0, 9.5, 7.4, 8.6, 1.4]]
    H.tube("body", [H.ringz(z, w, f, b, cy, 0, 16, 2.4) for z, w, f, b, cy in rows], "shirt", **dict(F.CLOTH, size=8.0))
    for sd in (-1, 1):
        H.limb("arm", [(sd * 15, 1, -7.4), (sd * 22, 1, -11.5), (sd * 25.5, 1, -19), (sd * 26, 1, -28)], [(5, 6), (6, 7), (5.8, 6.6), (5.4, 6)], "shirt", n=8, up=(0, -1, 0), **dict(F.CLOTH, size=5.0))
    H.tube("neck", [H.ringz(z, w, w, w + 0.6, 1.0, n=10) for z, w in ((-8, 7.6), (-2, 7.2), (8, 7.0))], "neck", **dict(F.SKINP, size=6.0))
    # the neckerchief: a fat roll round the neck, a knot and the bib of the triangle
    n = 16
    roll = []
    for r_, dz in ((8.2, 1.6), (10.2, 1.2), (10.8, -0.8), (9.6, -2.6), (7.6, -2.8)):
        roll.append([V((-math.sin(2 * math.pi * k / n) * r_, 0.6 + math.cos(2 * math.pi * k / n) * r_, -3.4 + dz + 1.6 * math.cos(2 * math.pi * k / n))) for k in range(n)])
    H.tube("roll", roll, "scarf", caps=(False, False), **dict(F.CLOTH, size=4.0))
    H.slab("bib", [(-8.5, 0), (8.5, 0), (4.5, -6.5), (0, -11.5), (-4.5, -6.5)], 2.0, "scarf", at=(0, -11.0, -5.5), rot=(-10, 0, 0), bevel=0.7, **dict(F.CLOTH, size=4.0))
    for sd in (-1, 1):      # the shirt collar's points
        H.slab("point", [(sd * 5.5, 2.0), (sd * 13.0, 3.0), (sd * 14.0, -3.0), (sd * 9.0, -7.5)][::sd], 1.6, "collar", at=(0, -9.6, -6.0), rot=(-28, 0, sd * 16), bevel=0.15, **dict(F.CLOTH, size=3.0))
    return [o for o in bpy.data.objects if o not in before]


# ---------- the photographs ----------

def shoot(name, samples):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    path = os.path.join(bpy.app.tempdir, name + ".exr")
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(path)
    im.colorspace_settings.name = "Non-Color"
    a = np.empty(BIG * BIG * 4, np.float32)
    im.pixels.foreach_get(a)
    bpy.data.images.remove(im)
    return a.reshape(BIG, BIG, 4)[::-1].astype(np.float64)      # the top row first


def photograph():
    """The current model as arrays: tag names, light 0..1, place in cm (x, y, z)"""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.cycles.pixel_filter_type = "BOX"
    sc.cycles.filter_width = 0.01
    sc.render.resolution_x = sc.render.resolution_y = BIG
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    sc.render.image_settings.color_mode = "RGBA"
    t = math.radians(TURN)
    fwd, right, upw = V((math.sin(t), math.cos(t), 0)), V((math.cos(t), -math.sin(t), 0)), V((0, 0, 1))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = WIDE * H.CM
    cam.location = (right * MIDDLE[0] + upw * MIDDLE[1]) * H.CM - fwd * 3
    cam.rotation_euler = (math.radians(90), 0, -t)
    sc.collection.objects.link(cam)
    sc.camera = cam
    ld = (right * -0.72 - fwd * 0.42 + upw * 0.62).normalized()        # from the upper left, in front
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.2
    sun.data.angle = math.radians(12)
    sun.rotation_euler = ld.to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(sun)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.13, 0.13, 1)
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    # 1: the painting kit's own light, creases and worn edges
    for m in H._mats.values():
        n = m.node_tree.nodes.get("PAINT_LIGHT")
        if n:
            n.inputs[1].default_value = ld
    out = {"paint": shoot("paint", 24)[..., 0] ** (1 / 2.2)}
    def every(m):
        for o in obs:
            for s in o.material_slots:
                s.material = m
    # 2: real light and shadow on white clay (the brim's shade on his brow, the nose's on his cheek)
    clay = bpy.data.materials.new("clay")
    clay.use_nodes = True
    clay.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1)
    clay.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
    every(clay)
    out["lit"] = np.clip(shoot("lit", 48)[..., 0], 0, 1.2) ** (1 / 2.2)
    # 3 and 4: which part, and where
    every(H._pass_materials(obs, "tag"))
    a = shoot("tag", 1)
    out["tag"] = np.where(a[..., 3] > 0.5, np.rint(a[..., 0] * 256), 0).astype(int)
    every(H._pass_materials(obs, "pos"))
    a = shoot("pos", 1)
    out["pos"] = (a[..., :3] - 0.5) / 0.02 / H.CM
    out["names"] = dict(H._tags)
    return out


if __name__ == "__main__":
    shots = {}
    for mood, pose in POSES.items():
        model(**pose)
        shots[mood] = photograph()
        print("SHOT", mood)
    keep = os.environ.get("HOLLIS_KEEP")            # for trying out pixels.py without rendering again
    if keep:
        np.save(keep, np.array(shots, dtype=object), allow_pickle=True)
    pixels.make_all(shots, OUT, os.path.join(HERE, "preview.png"))
