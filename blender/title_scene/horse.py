"""The horse on the title screen: a chunky chestnut with a white blaze and socks, one hind hoof resting.

Sizes in cm, Z up. It faces -X, and the side toward the camera is -Y. Built from a side silhouette first (deep
chest, tucked belly, arched neck, long head, real knees, hocks and fetlocks), then melted into one skin so no
seams show, then each face is told whether it's coat, sock, blaze or muzzle.
"""
import math

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import handpaint as H
import paint as P

CM = 0.01

# ---- the side silhouette: (x, top, bottom, half width) ----
BODY = [(-84, 124, 100, 13), (-76, 139, 86, 23), (-62, 151, 75, 30), (-44, 159, 69, 34), (-22, 153, 67, 37),
        (4, 149, 69, 38), (28, 150, 76, 37), (50, 155, 86, 37), (70, 151, 95, 33), (86, 138, 104, 23), (92, 128, 112, 12)]
# neck: centre (x, y, z), half width, half depth; it bends toward the camera (-Y) so the blaze shows
NECK = [((-46, 0, 122), 26, 37), ((-64, -1, 140), 20, 32), ((-82, -5, 162), 15.5, 27), ((-96, -11, 183), 13, 22.5),
        ((-104, -17, 199), 12, 18)]
POLL = Vector((-103, -17, 203))
NOSE = Vector((-151, -51, 154))
# along the head from the poll to the nose: (how far 0..1, half width, half depth, push down off the line)
HEAD = [(-0.10, 11, 13, 2), (0.06, 16, 21, 1), (0.24, 18.5, 26, 5), (0.42, 15.5, 21, 3), (0.62, 12.5, 15.5, 0.5),
        (0.82, 13, 15.5, 0.5), (0.97, 12, 14, 1.5), (1.06, 8, 9, 3)]


def legs():
    """(name, path of joints, (half width, half depth) at each, sock starts below this z)"""
    def fore(y, dx):
        return [((-52 + dx, y * 0.9, 104), 13, 19), ((-53 + dx, y, 84), 11.5, 15), ((-54 + dx, y, 66), 9, 10.5),
                ((-54 + dx, y, 53), 9.5, 10.5), ((-53.5 + dx, y, 42), 7, 7.5), ((-53 + dx, y, 28), 6.5, 7.2),
                ((-53 + dx, y, 19), 8, 9), ((-56 + dx, y, 11), 7.4, 8), ((-58 + dx, y, 6), 8, 9)]

    def hind(y, dx):
        return [((62 + dx, y * 0.8, 122), 16, 27), ((58 + dx, y, 100), 15, 24), ((60 + dx, y, 82), 11.5, 17),
                ((70 + dx, y, 66), 8.8, 11.5), ((79 + dx, y, 54), 8.6, 11.5), ((79 + dx, y, 42), 7, 8.6), ((77 + dx, y, 28), 6.5, 7.4),
                ((76 + dx, y, 19), 8, 9.4), ((72 + dx, y, 11), 7.4, 8), ((70 + dx, y, 6), 8, 9)]

    # the far hind rests: stepped forward under the belly, hock and hoof lifted, the toe tipped down
    rest = [((60, 15, 122), 16, 27), ((46, 18, 101), 15, 24), ((40, 19, 86), 11.5, 17), ((50, 19, 73), 9, 11.5),
            ((60, 19, 64), 8.6, 11.5), ((56, 19, 52), 7, 8.6), ((48, 19, 38), 6.5, 7.4), ((43, 19, 29), 8, 9.2),
            ((42, 19, 21), 7.2, 8), ((42, 19, 16), 7.6, 8.4)]
    return [("fore_far", fore(19, -14), 34, "S"), ("fore_near", fore(-19, 4), 34, "S"),
            ("hind_far", rest, 49, "R"), ("hind_near", hind(-19, 6), 38, "S")]


def _limb(name, spec, up, n=12, p=2.2):
    return H.limb(name, [s[0] for s in spec], [(s[1], s[2]) for s in spec], "coat", n=n, up=up, p=p)


def build():
    """Returns the horse's parts, standing on z = 0 at the origin, and named spots for the pixel artist"""
    skin = []
    rings = []
    for x, top, bot, w in BODY:
        c, h = (top + bot) / 2, (top - bot) / 2
        r = []
        for k in range(16):
            a = 2 * math.pi * k / 16
            s, cs = math.sin(a), math.cos(a)
            # the ribs are widest a little below the middle
            r.append((x, s * w * (1.0 - 0.12 * cs), c + cs * h))
        rings.append(r)
    skin.append(H.tube("body", rings, "coat"))
    skin.append(_limb("neck", NECK, (1, 0, 0.6)))
    d = (NOSE - POLL)
    L = d.length
    d.normalize()
    side = d.cross(Vector((0, 0, 1))).normalized()
    face = side.cross(d).normalized()                    # out of the forehead
    if face.z < 0:
        face, side = -face, -side
    hp = [tuple(POLL + d * (t * L) - face * dn) for t, w, h, dn in HEAD]
    skin.append(H.limb("head", hp, [(w, h) for _, w, h, _ in HEAD], "coat", n=12, up=tuple(face), p=2.5))
    L_ = legs()
    for name, spec, _, _ in L_:
        skin.append(_limb(name, spec, (1, 0, 0), n=10))
    # muscle: shoulder and haunch
    skin.append(H.blob("shoulder", 1, "coat", at=(-50, -14, 114), stretch=(24, 20, 30), sub=3, rot=(0, 20, 0), flat=False))
    skin.append(H.blob("haunch", 1, "coat", at=(62, -13, 126), stretch=(26, 23, 27), sub=3, flat=False))
    src = {o.name: BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get()) for o in skin}
    body = H.join("horse_skin", skin)
    m = body.modifiers.new("melt", "REMESH")
    m.mode = "VOXEL"
    m.voxel_size = 0.016
    s = body.modifiers.new("soft", "SMOOTH")
    s.factor = 0.5
    s.iterations = 5
    bpy.context.view_layer.objects.active = body
    for md in ("melt", "soft"):
        bpy.ops.object.modifier_apply(modifier=md)
    me = body.data
    me.shade_smooth()
    tags = []
    socks = {n: z for n, _, z, _ in L_}
    for f in me.polygons:
        c = f.center
        near = min(src, key=lambda n: src[n].find_nearest(c)[3])
        q = c / CM - POLL
        t, lat, up = q.dot(d) / L, q.dot(side), q.dot(face)
        nf = f.normal.dot(face)
        tag = "coat"
        if near in socks and c.z / CM < socks[near] + 2.0 * math.sin(c.x * 60):
            tag = "sock"
        elif near == "head" and t > -0.05:
            wide = 5.2 if t < 0.22 else (3.6 if t < 0.75 else 5.5)
            if nf > 0.25 and abs(lat) < wide and t > 0.02:
                tag = "blaze"
            elif t > 0.86:
                tag = "muzzle"
        tags.append(H.tag_id(tag))
    if "tag" in me.attributes:
        me.attributes.remove(me.attributes["tag"])
    me.attributes.new("tag", "INT", "FACE").data.foreach_set("value", tags)
    obs = [body]

    # hooves: a cone cut off, the toe ahead of the leg
    for name, spec, _, how in L_:
        (x, y, z), _, _ = spec[-1]
        tip = 0 if how == "S" else 38
        obs.append(H.lathe("hoof_" + name, [(11.5, -6.5), (11.2, -5), (8.6, 5.5)], "hoof", n=10,
                           at=(x - 2 if tip == 0 else x, y, z + (0.5 if tip == 0 else -3)), rot=(0, -tip, 0)))
    # ears, and a forelock between them
    for sgn in (-1, 1):
        base = POLL + side * (7.0 * sgn) + face * 7 + d * 1
        up = (Vector((0.05, 0, 1)) + side * 0.24 * sgn + face * 0.2).normalized()
        obs.append(H.limb("ear%d" % sgn, [tuple(base - up * 4), tuple(base + up * 7), tuple(base + up * 16), tuple(base + up * 25)],
                          [(5.5, 5), (7, 5), (5.4, 4), (1, 1)], "ear", n=8, up=tuple(d)))
    fl = POLL + face * 11
    obs.append(H.limb("forelock", [tuple(POLL + Vector((8, 1, 9))), tuple(fl + d * 4 + face * 5), tuple(fl + d * 17 + face * 6 - side * 1),
                                   tuple(fl + d * 27 + face * 5 - side * 2)], [(7, 5), (8.5, 5), (6, 4), (1.2, 1.2)], "mane", n=8, up=tuple(face)))
    # mane: chunky locks falling over the near side of the crest
    crest = [Vector(c) + Vector((0.80, 0, 0.55)).normalized() * dp for (c, _, dp) in NECK[1:]] + [POLL + Vector((9, 1, 8))]
    crest[0] = Vector((-42, 0, 160))
    locks = 7
    for i in range(locks):
        t = i / (locks - 1) * (len(crest) - 1.001)
        k = int(t)
        a = crest[k].lerp(crest[k + 1], t - k)
        ln = 34 - 7 * abs(i - 3) / 3 + (4 if i % 2 else 0)
        out = Vector((-0.32, -0.50, -0.80)).normalized()
        obs.append(H.limb("lock%d" % i, [tuple(a + Vector((3, 6, 0))), tuple(a + Vector((0, -5, 5))), tuple(a + Vector((-3, -14, -3)) + out * ln * 0.35),
                                         tuple(a + Vector((-1, -12, 0)) + out * ln * 0.8), tuple(a + Vector((2, -9, 0)) + out * ln * 1.08)],
                          [(8, 5), (10.5, 6), (10, 5), (7, 4), (1.5, 1.5)], "mane", n=8, up=(0, -1, 0.4)))
    # tail: a full arc, narrow at the dock, wide low down, a point at the end
    obs.append(H.limb("tail", [(84, 0, 141), (97, -1, 140), (108, -2, 124), (112, -3, 98), (110, -3, 72), (105, -3, 52), (100, -3, 38)],
                      [(5, 5), (7.5, 7), (10, 9.5), (12, 11.5), (12.5, 11.5), (9, 8), (1.5, 1.5)], "tail", n=10, up=(1, 0, 0)))
    eye = POLL + d * (0.30 * L) + face * 9
    spots = {"eye": tuple(eye + side * (-13 if side.y > 0 else 13)), "nostril": tuple(POLL + d * (0.93 * L) + side * (-8 if side.y > 0 else 8) + face * 2),
             "blaze_top": tuple(POLL + d * (0.12 * L) + face * 17), "blaze_end": tuple(NOSE + face * 10)}
    return obs, spots
