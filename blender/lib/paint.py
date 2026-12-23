"""The painting kit: shapes, painted materials, baking and export, shared by every painted model.

Use from a build script (run from the project folder with Blender -b --factory-startup --python ...):

    import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
    import paint as P
    P.reset()
    blade = P.sweep("blade", path, sections, P.paint("steel"))      # shapes are in cm, Z up
    grip  = P.lathe("grip", profile, P.paint("wood", axis="Y"))
    P.finish_model([blade, grip], "loop_knife", px=512, light=(-0.4, -0.3, 0.85))

finish_model unwraps every part into one shared picture at one even scale, paints it (bakes) and writes
godot/models/<name>.glb. What the painter does, everywhere: a base colour that runs through a RAMP
(dark, cool shadows to light, warm highlights), darker in the creases and where parts touch, lighter on
worn edges and on the side facing `light`, plus the material's own grain. The game then draws that
picture in big dithered pixels (godot/look/pix.gdshaderinc), so paint big soft shapes, not fine lines.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

CM = 0.01
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# dark -> light. Shadows lean cool (blue, purple), highlights lean warm: that is what makes few colours look rich
RAMPS = {
    "wood":     ["#2e1626", "#57272a", "#85402c", "#b0622f", "#d58d42", "#f0bd6a"],
    "wood_dark": ["#1c1220", "#37202a", "#573430", "#7a4d38", "#9d6c46", "#c2935f"],
    "steel":    ["#232738", "#454d63", "#6f7a90", "#9ba6b6", "#c9d1d6", "#f7f6ec"],
    "steel_dark": ["#12141f", "#232738", "#394054", "#565f75", "#7e899c", "#b3bcc6"],
    "iron":     ["#15131c", "#2a2630", "#443d45", "#625758", "#87796f", "#b5a48c"],
    "rust":     ["#24141f", "#4a2429", "#7a3a2a", "#a7552d", "#cc7c3d", "#e6ab68"],
    "brass":    ["#3c1f2a", "#6f3d2a", "#a46a2c", "#d49b38", "#f3cc5e", "#fff2ae"],
    "gold":     ["#4a2230", "#8a4a2a", "#c47f27", "#eeb032", "#ffd95c", "#fff6bb"],
    "red":      ["#2c0d26", "#5c1430", "#951f30", "#cb3530", "#ec5f3f", "#ffa06a"],
    "black":    ["#0b0a14", "#171520", "#26232f", "#3a3642", "#565260", "#85808a"],
    "leather":  ["#1f1220", "#3b2027", "#5f342a", "#864e31", "#ad7142", "#d39c62"],
    "leather_tan": ["#33192a", "#64342e", "#955a35", "#c08447", "#deaf6b", "#f5d79c"],
    "denim":    ["#12152e", "#1f2a4e", "#32466f", "#4c6791", "#7390b3", "#a9c1d2"],
    "horn":     ["#2b1a28", "#523531", "#7d583f", "#a88056", "#d0ac78", "#f0d9a8"],
    "coat":     ["#4a4a66", "#7c7a94", "#aaa6b4", "#d2cdce", "#f0ebe4", "#fffcf2"],   # neutral: the game tints it
    "skin_dark": ["#17131f", "#2b242e", "#463a40", "#665553", "#8a766c", "#b39d8b"],
    "cream":    ["#6d4f5c", "#9c7a70", "#c8a88a", "#e8d0a8", "#f9ecc9", "#fffbe9"],
    "straw":    ["#4a2a2a", "#7d4f2c", "#b07c33", "#d9a944", "#f2d06a", "#fdefa6"],
    "rope":     ["#3a2430", "#6b4a3c", "#997250", "#c39d6c", "#e2c792", "#f8ebc4"],
    "stone":    ["#2a2838", "#4a4757", "#6f6a76", "#969094", "#bfb8b2", "#e6dfd2"],
    "marble":   ["#5a5678", "#8d86a2", "#b9b0bf", "#ddd3d3", "#f5ece2", "#fffdf4"],
    "teal":     ["#0e1f35", "#15405a", "#1f6b77", "#34998f", "#6bc7a8", "#b5edc8"],
    "green":    ["#141f2e", "#1f3b3a", "#2f5c40", "#4c8248", "#7dab55", "#bdd47a"],
    "pink":     ["#4a1f45", "#803a5e", "#b85f78", "#e08d94", "#f7bcb2", "#ffe6d6"],
}


# ---------- colours and node helpers ----------

def lin(hex_):
    h = hex_.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c] + [1.0]


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"


class _Tree:
    """Little helper to chain shader maths"""
    def __init__(self, mat):
        self.t = mat.node_tree
        self.coord = self.t.nodes.new("ShaderNodeTexCoord")

    def node(self, kind, **props):
        n = self.t.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def link(self, a, b):
        self.t.links.new(a, b)

    def math(self, op, a, b=None, c=None, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                self.link(v, n.inputs[i])
        return n.outputs[0]

    def mapped(self, scale, source="Object"):
        m = self.node("ShaderNodeMapping")
        m.inputs["Scale"].default_value = scale
        self.link(self.coord.outputs[source], m.inputs["Vector"])
        return m.outputs[0]

    def noise(self, scale, detail=2.0, stretch=(1, 1, 1), rough=0.5, distort=0.0):
        """Soft noise, -0.5 .. 0.5; scale = blobs per cm; stretch < 1 pulls it long that way"""
        n = self.node("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 1.0
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = distort
        self.link(self.mapped([s * scale * 100 for s in stretch]), n.inputs["Vector"])
        return self.math("SUBTRACT", n.outputs[0], 0.5)

    def cells(self, scale, feature="DISTANCE_TO_EDGE"):
        n = self.node("ShaderNodeTexVoronoi", feature=feature)
        n.inputs["Scale"].default_value = 1.0
        self.link(self.mapped([scale * 100] * 3), n.inputs["Vector"])
        return n.outputs[0]


_AXIS = {"X": (0.12, 1, 1), "Y": (1, 0.12, 1), "Z": (1, 1, 0.12)}
# how strongly each material shows: crease (dark in corners), edge (light worn edges), light (painted light), base
_RECIPES = {
    "default": dict(base=0.52, crease=0.55, edge=0.35, light=0.26, grain=0.16),
    "steel":   dict(base=0.46, crease=0.5, edge=0.45, light=0.30, grain=0.20),
    "wood":    dict(base=0.45, crease=0.5, edge=0.28, light=0.18, grain=0.60),
    "hair":    dict(base=0.56, crease=0.6, edge=0.12, light=0.26, grain=0.34),
    "leather": dict(base=0.46, crease=0.6, edge=0.45, light=0.22, grain=0.24),
    "cloth":   dict(base=0.48, crease=0.6, edge=0.3, light=0.22, grain=0.18),
    "plain":   dict(base=0.48, crease=0.5, edge=0.30, light=0.20, grain=0.10),
    "stone":   dict(base=0.55, crease=0.55, edge=0.35, light=0.25, grain=0.3),
}
_KIND = {"wood": "wood", "wood_dark": "wood", "steel": "steel", "steel_dark": "steel", "iron": "steel", "rust": "stone",
         "brass": "steel", "gold": "steel", "red": "plain", "black": "plain", "leather": "leather", "leather_tan": "leather",
         "denim": "cloth", "coat": "hair", "horn": "wood", "stone": "stone", "marble": "stone", "straw": "wood", "rope": "wood"}


def paint(ramp, kind=None, axis="Y", ramp_colors=None, scale=1.0, size=1.0, name=None, **tweak):
    """A painted material. ramp: a RAMPS name (or pass ramp_colors, dark to light). kind: which recipe
    (_RECIPES; guessed from the ramp). axis: the way wood grain or hair runs. scale: bigger = finer
    grain. size: about how thick the part is in cm (sets how far creases and edges reach).
    tweak: base, crease, edge, light, grain (see _RECIPES)."""
    kind = kind or _KIND.get(ramp, "default")
    r = dict(_RECIPES[kind], **tweak)
    m = bpy.data.materials.new(name or "p_%s_%d" % (ramp, len(bpy.data.materials)))
    m.use_nodes = True
    m.node_tree.nodes.clear()
    T = _Tree(m)
    geo = T.node("ShaderNodeNewGeometry")

    v = T.math("ADD", 0.0, r["base"])
    # creases and contact: dark where other surfaces are close
    ao = T.node("ShaderNodeAmbientOcclusion", samples=16)
    ao.inputs["Distance"].default_value = 0.9 * size * CM
    dark = T.math("SUBTRACT", ao.outputs["AO"], 1.0)
    v = T.math("ADD", v, T.math("MULTIPLY", dark, r["crease"]))
    # worn edges: light where the part itself is thin around the point
    ins = T.node("ShaderNodeAmbientOcclusion", samples=16, inside=True, only_local=True)
    ins.inputs["Distance"].default_value = 0.22 * size * CM
    rim = T.math("MULTIPLY", T.math("SUBTRACT", 0.62, ins.outputs["AO"], clamp=True), -1.0)
    wear = T.math("SUBTRACT", ins.outputs["AO"], 0.55, clamp=True)
    wear = T.math("MULTIPLY", wear, T.math("ADD", 0.9, T.noise(0.9 / size, 1.0)))
    v = T.math("ADD", v, T.math("MULTIPLY", wear, r["edge"] * 1.6))
    # the painted light
    dot = T.node("ShaderNodeVectorMath", operation="DOT_PRODUCT")
    T.link(geo.outputs["Normal"], dot.inputs[0])
    dot.inputs[1].default_value = (0, 0, 1)
    dot.name = "PAINT_LIGHT"
    v = T.math("ADD", v, T.math("MULTIPLY", dot.outputs["Value"], r["light"]))
    # the material's own grain
    st = _AXIS[axis]
    if kind == "wood":
        g = T.noise(1.6 * scale, 2.0, st, 0.6, 0.6)
        g2 = T.noise(5.0 * scale, 1.0, tuple(s * (0.5 if s < 1 else 1) for s in st))
        g = T.math("ADD", g, T.math("MULTIPLY", g2, 0.6))
    elif kind == "hair":
        g = T.noise(2.6 * scale, 2.0, tuple(0.09 if s < 1 else 1 for s in st), 0.7)
        g = T.math("ADD", g, T.math("MULTIPLY", T.noise(0.35 * scale, 1.0), 0.6))
    elif kind == "steel":
        g = T.math("ADD", T.noise(0.7 * scale, 2.0), T.math("MULTIPLY", T.noise(4.0 * scale, 1.0, st), 0.7))
    elif kind == "leather":
        cr = T.math("MULTIPLY", T.math("SUBTRACT", 0.10, T.cells(1.3 * scale), clamp=True), -4.0)
        g = T.math("ADD", T.noise(0.5 * scale, 3.0, rough=0.65), cr)
    elif kind == "cloth":
        g = T.math("ADD", T.noise(0.35 * scale, 2.0), T.math("MULTIPLY", T.noise(5.0 * scale, 0.0), 0.7))
    else:
        g = T.noise(0.8 * scale, 3.0, rough=0.65)
    v = T.math("ADD", v, T.math("MULTIPLY", g, r["grain"]), clamp=True)

    cr = T.node("ShaderNodeValToRGB")
    cols = ramp_colors or RAMPS[ramp]
    el = cr.color_ramp.elements
    while len(el) < len(cols):
        el.new(0.5)
    for i, c in enumerate(cols):
        el[i].position = 0.04 + 0.92 * i / (len(cols) - 1)
        el[i].color = lin(c)
    T.link(v, cr.inputs[0])
    em = T.node("ShaderNodeEmission")
    T.link(cr.outputs[0], em.inputs[0])
    out = T.node("ShaderNodeOutputMaterial")
    T.link(em.outputs[0], out.inputs[0])
    m["painted"] = True
    return m


# ---------- shapes (sizes in cm) ----------

def make(bm, name, mat, sharp=38, flat=False):
    """Turn a bmesh (in cm) into an object with one painted material"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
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
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def loft(name, rings, mat, caps=("fan", "fan"), closed=False, bm=None, **kw):
    """Join rings of (x, y, z) points, all the same length. caps: "fan", "flat" or None for each end.
    closed: the last ring joins the first. Pass bm to add to a mesh you're still building."""
    own = bm is None
    bm = bm or bmesh.new()
    vr = [[bm.verts.new(Vector(p)) for p in r] for r in rings]
    n = len(vr[0])
    pairs = list(zip(vr, vr[1:])) + ([(vr[-1], vr[0])] if closed else [])
    for a, b in pairs:
        for k in range(n):
            bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])
    if not closed:
        for ring, how in ((vr[0], caps[0]), (vr[-1], caps[1])):
            if how == "flat":
                bm.faces.new(ring)
            elif how == "fan":
                c = bm.verts.new(sum((v.co for v in ring), Vector()) / n)
                for k in range(n):
                    bm.faces.new([ring[k], ring[(k + 1) % n], c])
    return make(bm, name, mat, **kw) if own else bm


def ring(c, t, a, b, sides=8, up=(0, 0, 1), turn=0.0, power=2.0):
    """An oval ring round centre c, across direction t: a = half width (sideways), b = half height (up).
    power > 2 squares it off (4 is a rounded box). turn: degrees"""
    t = Vector(t).normalized()
    up = Vector(up)
    s = t.cross(up)
    s = s.normalized() if s.length > 1e-4 else Vector((1, 0, 0))
    u = s.cross(t).normalized()
    out = []
    for k in range(sides):
        q = 2 * math.pi * (k + 0.5) / sides + math.radians(turn)
        cs, sn = math.cos(q), math.sin(q)
        cs = math.copysign(abs(cs) ** (2 / power), cs)
        sn = math.copysign(abs(sn) ** (2 / power), sn)
        out.append(tuple(Vector(c) + s * a * cs + u * b * sn))
    return out


def sweep(name, path, sizes, mat, sides=8, up=(0, 0, 1), caps=("fan", "fan"), power=2.0, turn=0.0, **kw):
    """A tube along path (points); sizes: one (half width, half height) for all, or one per point"""
    path = [Vector(p) for p in path]
    if not isinstance(sizes[0], (tuple, list)):
        sizes = [sizes] * len(path)
    rings = []
    for i, p in enumerate(path):
        t = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        rings.append(ring(p, t, sizes[i][0], sizes[i][1], sides, up, turn, power))
    return loft(name, rings, mat, caps, **kw)


def lathe(name, profile, mat, sides=12, axis="Y", centre=(0, 0, 0), **kw):
    """Spin [(along, radius), ...] round an axis"""
    ax = {"X": Vector((1, 0, 0)), "Y": Vector((0, 1, 0)), "Z": Vector((0, 0, 1))}[axis]
    up = Vector((0, 0, 1)) if axis != "Z" else Vector((0, 1, 0))
    c = Vector(centre)
    return loft(name, [ring(c + ax * d, ax, max(r, 1e-3), max(r, 1e-3), sides, up) for d, r in profile], mat, **kw)


def box(name, size, mat, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, taper=(1, 1), **kw):
    """A box, its edges cut back by bevel (cm). taper: how much the top (+Z) shrinks across X and Y"""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        k = (taper if v.co.z > 0 else (1, 1))
        v.co = Vector((v.co.x * size[0] * k[0], v.co.y * size[1] * k[1], v.co.z * size[2]))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=bevel, segments=1, affect="EDGES", profile=0.5)
    m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ \
        Matrix.Rotation(math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
    bm.transform(m)
    return make(bm, name, mat, **kw)


def prism(name, outline, depth, mat, plane="YZ", at=(0, 0, 0), bevel=0.0, **kw):
    """A flat outline [(a, b), ...] given thickness `depth`, centred. plane: which two axes a and b are"""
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
    f0 = bm.faces.new(lay[0]); f1 = bm.faces.new(list(reversed(lay[1])))
    for k in range(n):
        bm.faces.new([lay[0][k], lay[0][(k + 1) % n], lay[1][(k + 1) % n], lay[1][k]])
    if bevel > 0:
        edges = list({e for f in (f0, f1) for e in f.edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", profile=0.5)
    bm.normal_update()                  # without this an inward-curving outline (a star, a horseshoe) fills in solid
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return make(bm, name, mat, **kw)


def join(name, obs):
    """Several objects into one named part (each keeps its own paint)"""
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    obs[0].data.name = name
    return obs[0]


# ---------- checks ----------

def tris(obs):
    return sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)


def gap(a, b):
    """How far apart two parts are, in cm (0 = they touch or cross)"""
    dg = bpy.context.evaluated_depsgraph_get()
    ta, tb = BVHTree.FromObject(a, dg), BVHTree.FromObject(b, dg)
    if ta.overlap(tb):
        return 0.0
    ia = b.matrix_world.inverted() @ a.matrix_world
    ib = ia.inverted()
    best = min((tb.find_nearest(ia @ v.co)[3] for v in a.data.vertices), default=1e9)
    return min(best, min((ta.find_nearest(ib @ v.co)[3] for v in b.data.vertices), default=1e9)) / CM


def report(obs, joints=()):
    """Sizes, triangles and the gap at each joint [(part, part), ...]; returns True if nothing floats"""
    by = {o.name: o for o in obs}
    for o in obs:
        s = o.dimensions / CM
        print("PART %-18s %6.2f x %6.2f x %6.2f cm  %5d triangles" % (o.name, s.x, s.y, s.z, tris([o])))
    print("TRIANGLES", tris(obs))
    ok = True
    for a, b in joints:
        g = gap(by[a], by[b])
        if g > 0.1:
            ok = False
        print("JOINT %s -> %s gap %.3f cm%s" % (a, b, g, "" if g <= 0.1 else "  <-- FLOATS"))
    print("JOINTS", "OK" if ok else "PROBLEM")
    return ok


# ---------- unwrap, paint, export ----------

def unwrap(obs, margin=0.012, angle=50):
    """Every part's surface laid flat in one shared square, all at the same scale. Returns how many cm
    of real surface the square's side covers."""
    for o in obs:
        if o.data.users > 1:
            o.data = o.data.copy()
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=0.0, area_weight=0.6)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    # with hundreds of small pieces the gaps between them can eat the whole picture: shrink the gap until they don't
    for _ in range(6):
        bpy.ops.uv.pack_islands(rotate=True, rotate_method="AXIS_ALIGNED", margin_method="FRACTION", margin=margin)
        bpy.ops.object.mode_set(mode="OBJECT")
        side, used = _uv_use(obs)
        if used > 0.42 or margin < 0.0015:
            break
        margin *= 0.5 if used > 0.2 else 0.2          # (each try is slow: take a big step when far off)
        bpy.ops.object.mode_set(mode="EDIT")
    print("UNWRAP uses %.0f%% of the picture" % (used * 100))
    return side


def _uv_use(obs):
    """How many cm the picture's side covers, and how much of the picture is used"""
    a3 = a2 = 0.0
    for o in obs:
        uv = o.data.uv_layers[0].data
        for p in o.data.polygons:
            a3 += p.area
            c = [uv[i].uv for i in p.loop_indices]
            a2 += abs(sum(c[i].x * c[(i + 1) % len(c)].y - c[(i + 1) % len(c)].x * c[i].y for i in range(len(c)))) / 2
    return math.sqrt(a3 / max(a2, 1e-9)) / CM, a2


def bake(obs, name, px=512, light=(-0.35, -0.3, 0.9), samples=24, extra=()):
    """Paint every part into one picture. extra: other objects that only cast shade (not painted)"""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.view_settings.view_transform = "Standard"
    img = bpy.data.images.new("%s_paint" % name, px, px, alpha=False)
    ld = Vector(light).normalized()
    mats = {m for o in obs for m in o.data.materials if m}
    for m in mats:
        n = m.node_tree.nodes.get("PAINT_LIGHT")
        if n:
            n.inputs[1].default_value = ld
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = img
        m.node_tree.nodes.active = t
        t.select = True
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    # Blender grows each part's border over the parts it painted before, so grow the borders here instead, once
    # every part is in: start from a colour no paint uses, and fill only what is still that colour
    img.generated_color = (1, 0, 1, 1)
    sc.render.bake.margin = 0
    sc.render.bake.use_clear = False
    bpy.ops.object.bake(type="EMIT")
    _grow(img, px, max(4, px // 64))
    return img


def _grow(img, px, steps):
    import numpy as np
    a = np.empty(px * px * 4, np.float32)
    img.pixels.foreach_get(a)
    a = a.reshape(px, px, 4)
    empty = (a[..., 0] > 0.995) & (a[..., 1] < 0.005) & (a[..., 2] > 0.995)
    for _ in range(steps):
        if not empty.any():
            break
        was = empty.copy()
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            take = empty & ~np.roll(was, d, ax)
            a[take] = np.roll(a, d, ax)[take]
            empty &= ~take
    a[empty] = (0.3, 0.28, 0.3, 1)
    img.pixels.foreach_set(a.ravel())
    img.update()


def paint_group(obs, name, px=512, light=(-0.35, -0.3, 0.9), extra=(), samples=24, angle=50, tag="", cm=None):
    """Unwrap and paint these parts into one picture of their own. tag: a name the game can look for in
    the material's name (painted_12_34__coat), to tint one group of a model and not another. cm: pass how
    many cm the picture's side covers if you've already laid the parts out flat yourself"""
    cm = cm or unwrap(obs, angle=angle)
    img = bake(obs, name + tag, px, light, samples, extra)
    m = bpy.data.materials.new(("painted_%.2f" % cm).replace(".", "_") + ("__" + tag if tag else ""))
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.links.new(t.outputs[0], p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = 0.8
    p.inputs["Metallic"].default_value = 0.0
    img.pack()
    print("PAINTED %s%s  picture %d px over %.1f cm" % (name, " " + tag if tag else "", px, cm))
    return m


def use_paint(obs, m):
    """Wear the finished picture (after every group is baked: baking needs the paint materials)"""
    for o in obs:
        o.data.materials.clear()
        o.data.materials.append(m)
        for poly in o.data.polygons:
            poly.material_index = 0


def export(obs, name, out=None):
    out = out or os.path.join(ROOT, "godot", "models", name + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    keep = set(obs)
    for o in obs:                       # empties and parents they hang from go along
        q = o.parent
        while q:
            keep.add(q); q = q.parent
    for o in bpy.data.objects:
        o.select_set(o in keep or o.get("export", False))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
    print("EXPORTED", out)


def finish_model(obs, name, px=512, light=(-0.35, -0.3, 0.9), joints=(), extra=(), samples=24, out=None, angle=50):
    """Check, unwrap, paint and write godot/models/<name>.glb. Objects keep their names and places."""
    report(obs, joints)
    m = paint_group(obs, name, px, light, extra, samples, angle)
    use_paint(obs, m)
    export(obs, name, out)
    return m


# ---------- colours added for the hand tools (Dec 23): act 3's bronze and silver, gritty discs, steam and storm ----------
RAMPS.update({
    "bronze":   ["#2a1730", "#5a2c2c", "#8f4e2c", "#c07a35", "#e6ab55", "#ffe3a0"],
    "silver":   ["#2c3050", "#59638a", "#8d9bbb", "#bfcbdc", "#e6edf0", "#fffef6"],
    "copper":   ["#30122c", "#692a2e", "#a5482f", "#d9713f", "#f5a266", "#ffdba8"],
    "grit":     ["#5a2a1c", "#96511d", "#d08a22", "#f0b936", "#ffdf6a", "#fff7b8"],
    "ice":      ["#22406e", "#3a75a5", "#66abc9", "#9cd6e2", "#d0f1ef", "#fbfff6"],
    "storm":    ["#1b1c52", "#2f43a0", "#3f7fe0", "#69bcff", "#b4ebff", "#fffff0"],
    "ember":    ["#3a0d1e", "#8a1f1c", "#d8481c", "#ff8a26", "#ffc94f", "#fff6b0"],
})
_KIND.update({"bronze": "steel", "silver": "steel", "copper": "steel", "grit": "stone", "ice": "plain", "storm": "plain",
              "ember": "plain"})
