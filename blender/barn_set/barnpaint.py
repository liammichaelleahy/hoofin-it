"""Painting helpers just for the barn, on top of blender/lib/paint.py.

The barn is built at the GAME's scale: 1 unit in the game = 1 metre here = 100 "cm". So a hay bale is 120 cm long,
and one big pixel on the back wall is 2 cm wide. The kit's own paint() is tuned for tools a few cm across, so
wood() and friends here paint the same way (cool shadows, warm lights, dark creases) with grain that suits boards.
"""
import math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix, Euler

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paint as P

# dark -> light, like the kit's RAMPS. The wall leans grey-violet so a warm hoof stands out in front of it
RAMPS = dict(P.RAMPS, **{
    "wall":      ["#261b30", "#42313f", "#61494f", "#7e6462", "#9c8278", "#c0a998"],
    "wall_cool": ["#221d35", "#3b3448", "#57505f", "#746c78", "#948b90", "#b9b0ac"],
    "wall_warm": ["#2b1a2b", "#4d3038", "#704a43", "#906654", "#ae866a", "#cfae8a"],
    "post":      ["#28192a", "#49302f", "#6d4b38", "#936c47", "#ba925d", "#dfc188"],
    "post_cool": ["#251a30", "#453140", "#6a4d4b", "#8c6a58", "#ae8d70", "#d3b894"],
    "floor":     ["#4a3642", "#74594d", "#9b7e5d", "#bda171", "#d6c08f", "#ebdeb6"],
    "bale":      ["#4c303c", "#79543d", "#a57e47", "#c9a45b", "#e2c783", "#f5e7b6"],
    "bale_green": ["#43343c", "#6f5b3e", "#99854a", "#bda960", "#d9ca88", "#f0e6b8"],
    "galv":      ["#2c3350", "#4d5a78", "#76869f", "#a2b2c2", "#ccd8dd", "#f8faf2"],
    "burlap":    ["#3f2b3a", "#6b4e47", "#987655", "#bf9c6c", "#dcc08d", "#f3e2b6"],
    "stall":     ["#17132b", "#231d3a", "#322a49", "#443a59", "#5a4f6b", "#7a7184"],
    "enamel":    ["#0f1a33", "#173a52", "#206070", "#33888c", "#66b5a6", "#b5e4c8"],
    "stump":     ["#2e1b2c", "#553537", "#835a45", "#ad8259", "#d2ab77", "#f0d5a2"],
})
AX = {"X": (0.1, 1, 1), "Y": (1, 0.1, 1), "Z": (1, 1, 0.1)}


def ramp_node(T, v, ramp):
    n = T.node("ShaderNodeValToRGB")
    cols = RAMPS[ramp]
    el = n.color_ramp.elements
    while len(el) < len(cols):
        el.new(0.5)
    for i, c in enumerate(cols):
        el[i].position = 0.03 + 0.94 * i / (len(cols) - 1)
        el[i].color = P.lin(c)
    T.link(v, n.inputs[0])
    return n.outputs[0]


def mat(ramp, ramp2=None, base=0.5, ao=(14, 0.6), edge=(2.5, 0.25), light=0.12, wood=None, wood_amt=0.4, blotch=(0.02, 0.2),
        cracks=0.0, knots=(), glow=(), low=None, tile=None, extra=None, name=None):
    """A painted material for the set (sizes in cm).
    ramp, ramp2: colours; each object's own colour G (0..1) mixes toward ramp2 and R (0.5 = none) lightens it
    ao: (how far, how strong) corners and contact go dark.  edge: the same for worn light edges
    wood: "X", "Y" or "Z", the way the grain runs.  blotch: (blobs per cm, strength), big soft patches
    cracks: strength of the long dark splits.  knots: [(x, z, size)] on a wall facing you
    glow: [(x, y, z, reach, strength)] painted pools of light (or shade, below 0)
    low: (floor height, reach, strength) darker toward the ground
    tile: (picture, cm it covers, strength, direction to turn it) a picture laid on from every side"""
    m = bpy.data.materials.new(name or "b_%s_%d" % (ramp, len(bpy.data.materials)))
    m.use_nodes = True
    m.node_tree.nodes.clear()
    T = P._Tree(m)
    geo = T.node("ShaderNodeNewGeometry")
    info = T.node("ShaderNodeAttribute", attribute_name="tint")
    sep = T.node("ShaderNodeSeparateColor")
    T.link(info.outputs["Color"], sep.inputs[0])
    v = T.math("ADD", base - 0.5, sep.outputs[0])
    a = T.node("ShaderNodeAmbientOcclusion", samples=8)
    a.inputs["Distance"].default_value = ao[0] * P.CM
    v = T.math("ADD", v, T.math("MULTIPLY", T.math("SUBTRACT", a.outputs["AO"], 1.0), ao[1]))
    if edge[1]:
        e = T.node("ShaderNodeBevel", samples=4)
        e.inputs["Radius"].default_value = edge[0] * P.CM
        d = T.node("ShaderNodeVectorMath", operation="DOT_PRODUCT")
        T.link(e.outputs[0], d.inputs[0]); T.link(geo.outputs["True Normal"], d.inputs[1])
        # rounded-over normal differs from the real one only near an edge; keep the outward corners (where it's open)
        w = T.math("MULTIPLY", T.math("SUBTRACT", 1.0, d.outputs["Value"], clamp=True), T.math("SUBTRACT", a.outputs["AO"], 0.35, clamp=True))
        w = T.math("MULTIPLY", w, T.math("ADD", 1.0, T.math("MULTIPLY", T.noise(0.09, 1.0), 2.4)), clamp=True)
        v = T.math("ADD", v, T.math("MULTIPLY", w, edge[1] * 5.0))
    dot = T.node("ShaderNodeVectorMath", operation="DOT_PRODUCT")
    T.link(geo.outputs["Normal"], dot.inputs[0])
    dot.name = "PAINT_LIGHT"
    v = T.math("ADD", v, T.math("MULTIPLY", dot.outputs["Value"], light))
    pos = T.node("ShaderNodeSeparateXYZ"); T.link(geo.outputs["Position"], pos.inputs[0])
    if wood:
        st = AX[wood]
        g = T.noise(0.10, 2.0, st, 0.6, 0.8)
        # fine streaks about one big pixel wide: the lines you actually see as wood grain
        g = T.math("ADD", g, T.math("MULTIPLY", T.noise(0.24, 0.0, tuple(s * (0.22 if s < 1 else 1) for s in st)), 1.1))
        v = T.math("ADD", v, T.math("MULTIPLY", g, wood_amt))
        if cracks:
            c = T.noise(0.13, 1.0, tuple(s * (0.25 if s < 1 else 1) for s in st), 0.4)
            c = T.math("SUBTRACT", 0.010, T.math("ABSOLUTE", c), clamp=True)
            gate = T.math("SUBTRACT", T.noise(0.035, 0.0), 0.06, clamp=True)
            v = T.math("SUBTRACT", v, T.math("MULTIPLY", T.math("MULTIPLY", c, gate), 260.0 * cracks, clamp=True))
    v = T.math("ADD", v, T.math("MULTIPLY", T.noise(blotch[0], 2.0), blotch[1]))
    for kx, kz, ks in knots:
        dx = T.math("MULTIPLY", T.math("SUBTRACT", pos.outputs[0], kx * P.CM), 1.0 / (ks * P.CM))
        dz = T.math("MULTIPLY", T.math("SUBTRACT", pos.outputs[2], kz * P.CM), 0.55 / (ks * P.CM))
        r = T.math("SQRT", T.math("ADD", T.math("MULTIPLY", dx, dx), T.math("MULTIPLY", dz, dz)))
        k = T.math("MULTIPLY", T.math("SUBTRACT", 1.0, r, clamp=True), 0.55)
        ringy = T.math("MULTIPLY", T.math("SUBTRACT", 0.22, T.math("ABSOLUTE", T.math("SUBTRACT", r, 1.35)), clamp=True), 0.7)
        v = T.math("SUBTRACT", T.math("SUBTRACT", v, k), ringy)
    for gx, gy, gz, reach, amt in glow:
        d = T.node("ShaderNodeVectorMath", operation="DISTANCE")
        T.link(geo.outputs["Position"], d.inputs[0]); d.inputs[1].default_value = (gx * P.CM, gy * P.CM, gz * P.CM)
        k = T.math("SUBTRACT", 1.0, T.math("DIVIDE", d.outputs["Value"], reach * P.CM), clamp=True)
        v = T.math("ADD", v, T.math("MULTIPLY", T.math("MULTIPLY", k, k), amt))
    if low:
        k = T.math("SUBTRACT", 1.0, T.math("DIVIDE", T.math("SUBTRACT", pos.outputs[2], low[0] * P.CM), low[1] * P.CM), clamp=True)
        v = T.math("SUBTRACT", v, T.math("MULTIPLY", T.math("MULTIPLY", k, k), low[2]))
    if tile:
        im = T.node("ShaderNodeTexImage", projection="BOX", projection_blend=0.15)
        im.image = tile[0]
        s = 1.0 / (tile[1] * P.CM)
        T.link(T.mapped((s, s, s)), im.inputs[0])
        v = T.math("ADD", v, T.math("MULTIPLY", T.math("SUBTRACT", im.outputs[0], 0.5), tile[2]))
    if extra:
        v = extra(T, v, pos)
    v = T.math("ADD", v, 0.0, clamp=True)
    col = ramp_node(T, v, ramp)
    if ramp2:
        mx = T.node("ShaderNodeMix", data_type="RGBA")
        T.link(sep.outputs[1], mx.inputs[0]); T.link(col, mx.inputs[6]); T.link(ramp_node(T, v, ramp2), mx.inputs[7])
        col = mx.outputs[2]
    em = T.node("ShaderNodeEmission"); T.link(col, em.inputs[0])
    out = T.node("ShaderNodeOutputMaterial"); T.link(em.outputs[0], out.inputs[0])
    return m


# ---------- pictures drawn stroke by stroke ----------

def straw_picture(name, w, h, n, length, width, angle, seed, wrap=False, bg=0.3, tone=(0.4, 0.9), mask=None):
    """A heap of straw seen from above, as a grey picture (0..1). angle: a function giving each stalk's angle.
    mask(x, y) in 0..1: how likely a stalk lies there (the floor is thin where it's trampled)"""
    rng = np.random.default_rng(seed)
    img = np.full((h, w), bg, dtype=np.float32) if np.isscalar(bg) else bg.astype(np.float32).copy()
    for i in range(n):
        cx, cy = rng.random() * w, rng.random() * h
        depth = i / n
        if mask is not None and rng.random() > mask(cx / w, cy / h):
            continue
        L = rng.uniform(*length) / 2; W = rng.uniform(*width) / 2; a = angle(rng)
        dx, dy = math.cos(a), math.sin(a)
        bend = rng.uniform(-0.12, 0.12) / L
        ex, ey = abs(dx) * L + W + 4, abs(dy) * L + W + 4
        x0, x1, y0, y1 = int(cx - ex), int(cx + ex) + 1, int(cy - ey), int(cy + ey) + 1
        ys, xs = np.mgrid[y0:y1, x0:x1]
        u = (xs - cx) * dx + (ys - cy) * dy
        s = -(xs - cx) * dy + (ys - cy) * dx + bend * u * u
        if wrap:
            ix, iy = xs % w, ys % h; ok = np.ones_like(xs, bool)
        else:
            ix, iy = np.clip(xs, 0, w - 1), np.clip(ys, 0, h - 1); ok = (xs == ix) & (ys == iy)
        inside = ok & (np.abs(u) < L) & (np.abs(s) < W)
        shade = ok & (np.abs(u - 1) < L) & (np.abs(s - W * 1.1) < W * 1.5) & ~inside
        img[iy[shade], ix[shade]] *= 0.86
        t = rng.uniform(*tone) * (0.72 + 0.28 * depth)
        img[iy[inside], ix[inside]] = (t - 0.13 * (s[inside] / W) + 0.06 * (u[inside] / L))
    im = bpy.data.images.new(name, w, h, alpha=False, float_buffer=True, is_data=True)
    px = np.ones((h, w, 4), np.float32); px[..., :3] = np.clip(img, 0, 1)[..., None]
    im.pixels.foreach_set(px.ravel()); im.update()
    return im


def soft_noise(w, h, cells, seed):
    """Big soft blobs, 0..1, w x h, by smoothly stretching a small grid of random numbers"""
    rng = np.random.default_rng(seed)
    g = rng.random((cells[1] + 2, cells[0] + 2))
    y = np.linspace(0, cells[1], h); x = np.linspace(0, cells[0], w)
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = y - yi, x - xi
    fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None, :]
    a = g[np.ix_(yi, xi)] * (1 - fx) + g[np.ix_(yi, xi + 1)] * fx
    b = g[np.ix_(yi + 1, xi)] * (1 - fx) + g[np.ix_(yi + 1, xi + 1)] * fx
    return a * (1 - fy) + b * fy


# ---------- shapes ----------

def tint(ob, tone=0.5, hue=0.0):
    ob.color = (tone, hue, 0, 1)
    return ob


def plank(name, x0, x1, z0, z1, y, thick, m, rng, wobble=0.5, chip=None, bevel=0.9, step=60, lean=0.0, drop_back=True):
    """A thick upright board whose front is at y (toward you is -Y). chip: "top" or "bottom" breaks a corner off"""
    n = max(1, int((z1 - z0) / step))
    zs = [z0 + (z1 - z0) * i / n for i in range(n + 1)]
    left = [[x0 + rng.uniform(-wobble, wobble), z] for z in zs]
    right = [[x1 + rng.uniform(-wobble, wobble), z] for z in zs]
    left[0][1] += rng.uniform(-1, 1); right[-1][1] += rng.uniform(-1, 1)
    out = right + left[::-1]
    if chip:
        w = x1 - x0; s = 1 if chip == "bottom" else -1; ez = z0 if chip == "bottom" else z1
        pts = [[x0 + w * 0.62, ez], [x0 + w * 0.5, ez + s * 7], [x0 + w * 0.3, ez + s * 9], [x0 + w * 0.22, ez + s * 19], [x0, ez + s * 24]]
        out = (right + left[::-1][:-1] + pts[::-1]) if chip == "bottom" else (right[:-1] + [right[-1]] + pts + left[::-1][1:])
    ob = P.prism(name, out, thick, m, plane="XZ", at=(0, y + thick / 2, 0), bevel=bevel)
    if lean:
        ob.data.transform(Matrix.Translation((x0 * .01, y * .01, 0)) @ Matrix.Rotation(math.radians(lean), 4, "Z") @ Matrix.Translation((-x0 * .01, -y * .01, 0)))
    return drop_backs(ob) if drop_back else ob


def drop_backs(ob, limit=0.5):
    """Throw away the faces turned away from you: nobody can see them, and they'd waste space in the picture"""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.y > limit], context="FACES")
    bm.to_mesh(ob.data); bm.free()
    return ob


def beam(name, a, b, w, h, m, bevel=2.0, up=(0, 0, 1), cuts=3, rng=None, wob=0.6):
    """A squared timber from a to b, w wide and h tall, corners cut back, its sides not quite straight"""
    a, b = Vector(a), Vector(b); t = (b - a).normalized(); up = Vector(up)
    if abs(t.dot(up)) > 0.98: up = Vector((0, 1, 0))      # a standing timber: w is across, h is its depth
    s = t.cross(up).normalized(); u = s.cross(t).normalized()
    rings = []
    for i in range(cuts + 1):
        c = a.lerp(b, i / cuts); r = []
        k = (rng.uniform(-wob, wob), rng.uniform(-wob, wob)) if rng else (0, 0)
        hw, hh = w / 2 + k[0], h / 2 + k[1]
        for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
            p1 = (sx * hw, sy * (hh - bevel)); p2 = (sx * (hw - bevel), sy * hh)
            for q in ((p1, p2) if sx * sy > 0 else (p2, p1)):
                r.append(tuple(c + s * q[0] + u * q[1]))
        rings.append(r)
    return P.loft(name, rings, m, ("flat", "flat"))


def move(ob, at=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """Turn (degrees) then shift (cm) a finished shape"""
    ob.data.transform(Matrix.Translation(Vector(at) * P.CM) @ Euler([math.radians(r) for r in rot]).to_matrix().to_4x4() @ Matrix.Scale(scale, 4))
    return ob


# ---------- bake and write ----------

def finish(groups, name, px, light, uv=True, samples=16, margin=0.008, angle=50, cm=None):
    """Paint every part into one picture, join each group into one object and write godot/models/<name>.glb.
    groups: {object name: [parts]}. uv=False keeps the parts' own unwrap (then give cm: how wide the picture is)"""
    # each part's own tone and hue go into its points, then each group becomes one object: painting one big
    # object is ten times quicker than painting hundreds of small ones
    for g, parts in groups.items():
        for o in parts:
            c = o.data.color_attributes.new("tint", "FLOAT_COLOR", "POINT")
            c.data.foreach_set("color", list(o.color) * len(o.data.vertices))
        groups[g] = [P.join(g, parts)]
    obs = [o for g in groups.values() for o in g]
    if uv:
        cm = P.unwrap(obs, margin=margin, angle=angle)
    print("PICTURE %s is %.0f cm wide: %.0f cells at 50 per unit" % (name, cm, cm * 0.5))
    img = P.bake(obs, name, px, light, samples)
    m = bpy.data.materials.new(("painted_%.2f" % cm).replace(".", "_"))
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img
    m.node_tree.links.new(t.outputs[0], p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = 0.85
    img.pack()
    dbg = os.environ.get("BARN_DEBUG")
    if dbg:
        img.filepath_raw = os.path.join(dbg, name + "_paint.png"); img.file_format = "PNG"; img.save()
    return obs, m


def write(groups, m, name):
    out = os.path.join(P.ROOT, "godot", "models", name + ".glb")
    done = []
    for g, parts in groups.items():
        for o in parts:
            for c in list(o.data.color_attributes): o.data.color_attributes.remove(c)
            o.data.materials.clear(); o.data.materials.append(m)
            for q in o.data.polygons:
                q.material_index = 0
        done.append(P.join(g, parts))
    bpy.ops.object.select_all(action="DESELECT")
    for o in done:
        o.select_set(True)
        print("PART %-14s %5d triangles" % (o.name, P.tris([o])))
    print("WROTE %s: %d triangles" % (name, P.tris(done)))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
