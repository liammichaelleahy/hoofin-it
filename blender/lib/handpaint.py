"""Painting by hand on top of the painting kit (paint.py): used by the family and the ice cream shop.

paint.py gives every part a colour RAMP and bakes light, creases and wear. This adds what an artist would
then draw on: a check on a shirt, buttons, stitches, bricks, floor tiles, eyes and a mouth. How it works:

1. Every part gets a TAG (a name such as "tee" or "brick") when it's made.
2. finish() bakes three pictures instead of one: how light or dark each spot is (with paint.py's own
   recipes), WHERE each spot is on the model in cm (x, y, z), and which tag it belongs to.
3. Your paint function then colours the picture with plain sums on x, y and z, like
       S.ramp(S.is_("tee"), YELLOW)                         the tee is yellow, light to dark
       S.ramp(S.is_("tee") & (S.z < 44), ORANGE)            ... with an orange band at the hem

The tubes made here (tube) are also unrolled neatly, like a paper label off a tin, so the game's big
pixels run straight round an arm or a leg instead of at odd angles.

Sizes are in cm, Z up; people face -Y (which is "toward you", +Z, in Godot).
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import paint as P

CM = P.CM
GREYS = ["#%02x%02x%02x" % ((round(255 * i / 24),) * 3) for i in range(25)]
_tags = {}
_mats = {}


def reset():
    P.reset()
    _tags.clear()
    _mats.clear()


def tag_id(name):
    return _tags.setdefault(name, len(_tags) + 1)


def _mat(kind, axis, size, tweak):
    key = (kind, axis, size, tuple(sorted(tweak.items())))
    if key not in _mats:
        _mats[key] = P.paint("grey", kind=kind, axis=axis, size=size, ramp_colors=GREYS, **tweak)
    return _mats[key]


# ---------- shapes ----------

def _finish(bm, name, tag, kind="plain", axis="Z", size=3.0, sharp=35, flat=False, faces_out=True, **tweak):
    if faces_out:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.transform(Matrix.Scale(CM, 4))
    if flat:
        me.shade_flat()
    else:
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(sharp))
    me.materials.append(_mat(kind, axis, size, tweak))
    a = me.attributes.new("tag", "INT", "FACE")
    a.data.foreach_set("value", [tag_id(tag)] * len(me.polygons))
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def tube(name, rings, tag, caps=(True, True), u_shift=0.0, **kw):
    """Join rings of points (all the same length) into a tube, unrolled neatly for painting.
    The seam is at each ring's first point."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    R = [[Vector(p) for p in r] for r in rings]
    n = len(R[0])
    vr = [[bm.verts.new(p) for p in r] for r in R]
    # how far round (u) and along (v) each point is, on average, in cm
    u = [0.0]
    for k in range(n):
        u.append(u[-1] + sum((r[(k + 1) % n] - r[k]).length for r in R) / len(R))
    v = [0.0]
    for a, b in zip(R, R[1:]):
        v.append(v[-1] + max(0.05, sum((q - p).length for p, q in zip(a, b)) / n))
    for j in range(len(R) - 1):
        for k in range(n):
            k1 = (k + 1) % n
            vs = [vr[j][k], vr[j][k1], vr[j + 1][k1], vr[j + 1][k]]
            uv = [(u[k], v[j]), (u[k + 1], v[j]), (u[k + 1], v[j + 1]), (u[k], v[j + 1])]
            f = bm.faces.new(vs)
            for lp, c in zip(f.loops, uv):
                lp[uvl].uv = c
    for how, ring, vs, off in ((caps[0], R[0], vr[0], 500.0), (caps[1], R[-1], vr[-1], 1000.0)):
        if not how:
            continue
        c = sum(ring, Vector()) / n
        nor = Vector()
        for k in range(n):
            nor += (ring[k] - c).cross(ring[(k + 1) % n] - c)
        nor = nor.normalized() if nor.length > 1e-9 else Vector((0, 0, 1))
        a = nor.cross(Vector((0, 0, 1)))
        a = a.normalized() if a.length > 0.2 else Vector((1, 0, 0))
        b = nor.cross(a)
        cv = bm.verts.new(c)
        for k in range(n):
            f = bm.faces.new([vs[k], vs[(k + 1) % n], cv])
            for lp in f.loops:
                d = lp.vert.co - c
                lp[uvl].uv = (off + d.dot(a), d.dot(b))
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    return _finish(bm, name, tag, **kw)


def ringz(z, w, f, b, cy=0.0, cx=0.0, n=12, p=2.3, tip=0.0):
    """A level ring at height z for bodies and heads: half width w, depth f to the front (-Y) and b to the
    back. p squares it off (2 = oval, 4 = rounded box). It starts at the back. tip: front lower (cm)"""
    out = []
    for k in range(n):
        a = 2 * math.pi * k / n
        s, c = math.sin(a), math.cos(a)
        s = math.copysign(abs(s) ** (2 / p), s)
        c = math.copysign(abs(c) ** (2 / p), c)
        y = c * (b if c > 0 else f)
        out.append((cx - s * w, cy + y, z + tip * min(0.0, c) * 1.0))
    return out


def rings_along(path, sizes, n=8, up=(0, -1, 0), p=2.0, turn=0.0):
    """Rings across a path: sizes = (half width sideways, half depth along `up`) per point"""
    path = [Vector(q) for q in path]
    if not isinstance(sizes[0], (tuple, list)):
        sizes = [sizes] * len(path)
    out = []
    for i, q in enumerate(path):
        t = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        t.normalize()
        u = Vector(up)
        s = t.cross(u)
        s = s.normalized() if s.length > 1e-4 else Vector((1, 0, 0))
        u = s.cross(t).normalized()
        r = []
        for k in range(n):
            a = 2 * math.pi * (k + 0.5) / n + math.radians(turn)
            cs, sn = math.cos(a), math.sin(a)
            cs = math.copysign(abs(cs) ** (2 / p), cs)
            sn = math.copysign(abs(sn) ** (2 / p), sn)
            r.append(q + s * sizes[i][0] * cs + u * sizes[i][1] * sn)
        out.append(r)
    return out


def limb(name, path, sizes, tag, n=8, up=(0, -1, 0), p=2.0, turn=0.0, caps=(True, True), **kw):
    return tube(name, rings_along(path, sizes, n, up, p, turn), tag, caps, **kw)


def box_uv(bm):
    """Unwrap a boxy shape: each side laid flat, in cm"""
    uvl = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        s = 1 if n[ax] > 0 else -1
        off = 700.0 * (ax * 2 + (s > 0) + 1)
        for lp in f.loops:
            c = lp.vert.co
            a, b = ((c.y * s, c.z), (-c.x * s, c.z), (c.x, c.y * s))[ax]
            lp[uvl].uv = (off + a, b)


def _placed(bm, at, rot):
    bm.transform(Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @
                 Matrix.Rotation(math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X"))


def box(name, dims, tag, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, taper=(1, 1), **kw):
    """A box with its edges cut back by bevel (cm). taper: how much the top shrinks across X and Y"""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        k = taper if v.co.z > 0 else (1, 1)
        v.co = Vector((v.co.x * dims[0] * k[0], v.co.y * dims[1] * k[1], v.co.z * dims[2]))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=bevel, segments=1, affect="EDGES", profile=0.5)
    bm.normal_update()
    box_uv(bm)
    _placed(bm, at, rot)
    return _finish(bm, name, tag, **kw)


def slab(name, outline, depth, tag, plane="XZ", at=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, **kw):
    """A flat outline [(a, b), ...] given a thickness, centred. plane: which two axes a and b are"""
    ax = {"XY": (0, 1, 2), "YZ": (1, 2, 0), "XZ": (0, 2, 1)}[plane]
    bm = bmesh.new()
    lay = []
    for s in (-0.5, 0.5):
        vs = []
        for a, b in outline:
            q = [0, 0, 0]
            q[ax[0]], q[ax[1]], q[ax[2]] = a, b, s * depth
            vs.append(bm.verts.new(q))
        lay.append(vs)
    n = len(outline)
    f0 = bm.faces.new(lay[0])
    f1 = bm.faces.new(list(reversed(lay[1])))
    for k in range(n):
        bm.faces.new([lay[0][k], lay[0][(k + 1) % n], lay[1][(k + 1) % n], lay[1][k]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list({e for f in (f0, f1) for e in f.edges}), offset=bevel, segments=1, affect="EDGES", profile=0.5)
    bm.normal_update()
    box_uv(bm)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    _placed(bm, at, rot)
    return _finish(bm, name, tag, **kw)


def lathe(name, profile, tag, n=12, at=(0, 0, 0), rot=(0, 0, 0), caps=(True, True), squash=1.0, turn=0.0, **kw):
    """Spin [(radius, height), ...] round an upright axis"""
    m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ \
        Matrix.Rotation(math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
    rings = []
    for r, h in profile:
        rings.append([m @ Vector((max(r, 1e-3) * math.sin(2 * math.pi * k / n + math.radians(turn)),
                                  max(r, 1e-3) * squash * math.cos(2 * math.pi * k / n + math.radians(turn)), h)) for k in range(n)])
    return tube(name, rings, tag, caps, **kw)


def blob(name, r, tag, at=(0, 0, 0), stretch=(1, 1, 1), seed=0, rough=0.0, sub=1, rot=(0, 0, 0), flat=True, **kw):
    """A chunky faceted ball (scoops, bushes, tree tops), a little uneven if rough > 0"""
    rng = np.random.RandomState(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    for v in bm.verts:
        k = r * (1.0 + rough * (rng.rand() - 0.5) * 2)
        v.co = Vector((v.co.x * k * stretch[0], v.co.y * k * stretch[1], v.co.z * k * stretch[2]))
    bm.normal_update()
    box_uv(bm)
    _placed(bm, at, rot)
    return _finish(bm, name, tag, flat=flat, **kw)


def join(name, obs):
    return P.join(name, obs)


def pivot(ob, at, parent=None):
    """Move a part's turning point to `at` (cm, in the whole model's space) and hang it from parent"""
    at = Vector(at) * CM
    ob.data.transform(Matrix.Translation(-at))
    if parent is not None:
        ob.parent = parent
        ob.matrix_parent_inverse = Matrix.Identity(4)
        base = Vector(parent["pivot"])
        ob.location = at - base
    else:
        ob.location = at
    ob["pivot"] = tuple(at)
    bpy.context.view_layer.update()


def empty(name, at, parent=None):
    ob = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(ob)
    at = Vector(at) * CM
    ob["pivot"] = tuple(at)
    ob["export"] = True
    if parent is not None:
        ob.parent = parent
        ob.location = at - Vector(parent["pivot"])
    else:
        ob.location = at
    return ob


# ---------- the picture ----------

def _hex(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]


class Sheet:
    """One model's picture while it's being painted. x, y, z: where each spot is (cm); v: how light it is
    (0..1, with light, creases and wear already in); img: the colours so far"""

    def __init__(self, x, y, z, v, tag):
        self.x, self.y, self.z, self.v, self.tag = x, y, z, v, tag
        self.img = np.full(x.shape + (3,), 0.5)

    def is_(self, *names):
        m = np.zeros(self.x.shape, bool)
        for n in names:
            m |= self.tag == _tags.get(n, -1)
        return m

    def ramp(self, mask, ramp, dv=0.0, gain=1.0):
        """Colour the masked spots with a ramp (a RAMPS name or a list, dark to light)"""
        cols = np.array([_hex(c) for c in (P.RAMPS[ramp] if isinstance(ramp, str) else ramp)])
        dv = dv[mask] if isinstance(dv, np.ndarray) else dv
        v = np.clip((self.v[mask] - 0.5) * gain + 0.5 + dv, 0, 0.9999) * (len(cols) - 1)
        i = v.astype(int)
        f = (v - i)[:, None]
        self.img[mask] = cols[i] * (1 - f) + cols[np.minimum(i + 1, len(cols) - 1)] * f

    def flat(self, mask, colour, k=1.0):
        """One plain colour (k < 1 lets what's underneath show through)"""
        self.img[mask] = self.img[mask] * (1 - k) + np.array(_hex(colour)) * k

    def shade(self, mask, k):
        """Darken (k < 1) or lighten (k > 1), towards cool shadow or warm light"""
        t = np.array([1.0, 0.94, 1.02]) if k < 1 else np.array([1.02, 1.0, 0.92])
        self.img[mask] = np.clip(self.img[mask] * k * t, 0, 1)


def noise2(a, b, seed=0):
    """Soft random blobs, 0..1, one blob per unit of a and b"""
    r = np.random.RandomState(seed).rand(64, 64)
    ai, bi = np.floor(a).astype(int), np.floor(b).astype(int)
    fa, fb = a - ai, b - bi
    fa, fb = fa * fa * (3 - 2 * fa), fb * fb * (3 - 2 * fb)
    g = lambda i, j: r[i % 64, j % 64]
    return (g(ai, bi) * (1 - fa) + g(ai + 1, bi) * fa) * (1 - fb) + (g(ai, bi + 1) * (1 - fa) + g(ai + 1, bi + 1) * fa) * fb


def hash2(i, j, seed=0):
    """A random number 0..1 for each whole-number square (one per brick, board, tile)"""
    r = np.random.RandomState(seed + 100).rand(97, 89)
    return r[np.asarray(i).astype(int) % 97, np.asarray(j).astype(int) % 89]


def _pass_materials(obs, what):
    """Swap every material for one that glows with a number: its place ("pos") or its tag ("tag")"""
    m = bpy.data.materials.new("pass_" + what)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    em = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs[0], out.inputs[0])
    if what == "pos":
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        mul = nt.nodes.new("ShaderNodeVectorMath")
        mul.operation = "MULTIPLY_ADD"
        mul.inputs[1].default_value = (0.02,) * 3
        mul.inputs[2].default_value = (0.5,) * 3
        nt.links.new(geo.outputs["Position"], mul.inputs[0])
        nt.links.new(mul.outputs[0], em.inputs[0])
    else:
        at = nt.nodes.new("ShaderNodeAttribute")
        at.attribute_name = "tag"
        div = nt.nodes.new("ShaderNodeMath")
        div.operation = "DIVIDE"
        div.inputs[1].default_value = 256.0
        nt.links.new(at.outputs["Fac"], div.inputs[0])
        nt.links.new(div.outputs[0], em.inputs[0])
    return m


def _bake(obs, img, samples, margin):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.view_settings.view_transform = "Standard"
    for m in {s.material for o in obs for s in o.material_slots if s.material}:
        t = m.node_tree.nodes.get("BAKE_TO") or m.node_tree.nodes.new("ShaderNodeTexImage")
        t.name = "BAKE_TO"
        t.image = img
        m.node_tree.nodes.active = t
        t.select = True
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    sc.render.bake.margin = margin
    sc.render.bake.margin_type = "EXTEND"
    bpy.ops.object.bake(type="EMIT")
    a = np.empty(img.size[0] * img.size[1] * 4, np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4).astype(np.float64)


def bake_sheet(obs, px, light=(-0.35, -0.55, 0.8), samples=20, margin=6):
    """Bake the three passes for these objects (their UVs must be ready) into a Sheet"""
    ld = Vector(light).normalized()
    for m in _mats.values():
        n = m.node_tree.nodes.get("PAINT_LIGHT")
        if n:
            n.inputs[1].default_value = ld
    v = bpy.data.images.new("pass_v", px, px, alpha=False)
    val = _bake(obs, v, samples, margin)[..., 0]
    keep = [[s.material for s in o.material_slots] for o in obs]
    res = {}
    for what in ("pos", "tag"):
        m = _pass_materials(obs, what)
        for o in obs:
            for s in o.material_slots:
                s.material = m
        im = bpy.data.images.new("pass_" + what, px, px, alpha=False, float_buffer=True)
        im.colorspace_settings.name = "Non-Color"
        res[what] = _bake(obs, im, 1, margin)
    for o, ms in zip(obs, keep):
        for s, m in zip(o.material_slots, ms):
            s.material = m
    if os.environ.get("HP_DEBUG"):
        t = np.rint(res["tag"][..., 0] * 256).astype(int)
        print("TAGS", _tags, {int(k): int((t == k).sum()) for k in np.unique(t)})
    pos = (res["pos"][..., :3] - 0.5) / 0.02 / CM
    tag = np.rint(res["tag"][..., 0] * 256).astype(int)
    ok = tag > 0
    for _ in range(12):                 # spread each part's paint a little past its edges, so no gaps show
        for ax, st in ((0, 1), (0, -1), (1, 1), (1, -1)):
            take = ~ok & np.roll(ok, st, ax)
            for a in (tag, val):
                a[take] = np.roll(a, st, ax)[take]
            pos[take] = np.roll(pos, st, ax)[take]
            ok = ok | take
    return Sheet(pos[..., 0], pos[..., 1], pos[..., 2], val, tag)


def pack(obs, px, margin_px=10):
    """Fit every part's unrolled surface (UVs in cm) into one square. Returns how many cm its side covers"""
    def area():
        t = 0.0
        for o in obs:
            uv = o.data.uv_layers["UVMap"].data
            for q in o.data.polygons:
                c = [uv[i].uv for i in q.loop_indices]
                t += abs(sum(c[i].x * c[(i + 1) % len(c)].y - c[(i + 1) % len(c)].x * c[i].y for i in range(len(c)))) / 2
        return t
    a0 = area()
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
        o.data.uv_layers.active = o.data.uv_layers["UVMap"]
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", margin_method="FRACTION", margin=margin_px / px)
    bpy.ops.object.mode_set(mode="OBJECT")
    a1 = area()
    print("UNWRAP uses %.0f%% of the picture" % (a1 * 100))
    return math.sqrt(a0 / a1)


def to_image(name, rgb):
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    a = np.ones((h, w, 4), np.float32)
    a[..., :3] = np.clip(rgb, 0, 1)
    im.pixels.foreach_set(a.ravel())
    im.update()
    im.pack()
    return im


def painted_material(img, cm):
    """The material the game looks for: its name says how many cm wide the picture is (pix.gd reads it)"""
    m = bpy.data.materials.new(("painted_%.2f" % cm).replace(".", "_"))
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.links.new(t.outputs[0], p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = 0.85
    p.inputs["Metallic"].default_value = 0.0
    return m


def put_material(obs, m):
    for o in obs:
        o.data.materials.clear()
        o.data.materials.append(m)
        o.data.polygons.foreach_set("material_index", [0] * len(o.data.polygons))
        if "tag" in o.data.attributes:
            o.data.attributes.remove(o.data.attributes["tag"])


def paint_all(obs, name, px, fn, light=(-0.35, -0.55, 0.8), samples=20):
    """Pack, bake, colour with fn(sheet) and put the finished picture on the parts"""
    cm = pack(obs, px)
    S = bake_sheet(obs, px, light, samples)
    fn(S)
    img = to_image(name + "_paint", S.img)
    print("PICTURE %s: %d px over %.0f cm (%.2f px per cm)" % (name, px, cm, px / cm))
    return painted_material(img, cm)


def export(name, out=None):
    out = out or os.path.join(P.ROOT, "godot", "models", name + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    n = 0
    for o in bpy.data.objects:
        o.select_set(o.type in ("MESH", "EMPTY"))
        if o.type == "MESH":
            n += P.tris([o])
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
    print("TRIANGLES %s %d" % (name, n))
    print("EXPORTED", out)
