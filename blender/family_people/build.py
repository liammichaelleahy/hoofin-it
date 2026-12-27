"""The family in the ice cream shop (look D, "painted"): the kid, mom and dad, as three .glb files.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 \
        --python blender/family_people/build.py -- kid mom dad        (or just the ones you want)

LOOK=natural (or LOOK=between) in front of that makes the other two versions, family_<name>_natural.glb and
family_<name>_between.glb: narrower heads, small eyes, longer noses and quieter mouths (Liam, Dec 26: "they look a bit
too cartoonish"). REAL below says how far a version goes, 0 = the cartoon one, 1 = all the way.

Everything about a person is in their own function near the bottom (kid(), mom(), dad()): sizes in cm, the
hair chunks, and the painting. The shared pieces (head, hands, shoes, arms) are above.

Each person is a set of parts that hang from each other, so the game can move them (person_painted.gd):
    body > head (with face), upper_l/r > fore_l/r > hand_l/r (and fist_l, a hand closed round a cone)
    thigh_l/r > shin_l/r > foot_l/r
l and r are the person's own left (+X) and right. They face -Y here, which is "toward you" in Godot.

The face is its own picture: three faces stacked (eyes open, blinking, happy); the game slides between them.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import bpy
import numpy as np
from mathutils import Vector

import handpaint as H
import paint as P

LOOK = os.environ.get("LOOK", "")
REAL = {"": 0.0, "between": 0.5, "natural": 1.0}[LOOK]


def real(a, b):
    """A number for the version being made: a in the cartoon one, b in the natural one"""
    if isinstance(a, tuple):
        return tuple(real(x, y) for x, y in zip(a, b))
    return a + (b - a) * REAL


def real_col(a, b):
    return b if REAL >= 1 else a


def slim(obs, kx, ky, y0=0.0):
    """Narrow a finished head: the hair, ears and nose come with it"""
    kx, ky = real(1.0, kx), real(1.0, ky)
    for ob in obs:
        for v in ob.data.vertices:
            v.co.x *= kx
            v.co.y = y0 * H.CM + (v.co.y - y0 * H.CM) * ky


FACE_PX = 288          # the face picture: 288 pixels round the head, and three faces of 96 pixels tall
FACE_PER_CM = 2.7      # face pixels per cm (the bodies use about 1.3)

SKIN_KID = ["#6b2f3f", "#a2524c", "#d07f60", "#efad82", "#fccb9f", "#ffe6c4"]
SKIN_MOM = ["#43203a", "#6d3339", "#985140", "#bf7850", "#dc9f70", "#f3c896"]
SKIN_DAD = ["#5e2c3c", "#924a47", "#c07257", "#e09a72", "#f4bd92", "#ffdeb8"]
HAIR_KID = ["#1f0e1e", "#36191f", "#532b20", "#743f24", "#99602f", "#c98f4c"]
HAIR_MOM = ["#120b1c", "#1b1222", "#291a28", "#3d242a", "#5b352f", "#8a563e"]
HAIR_DAD = ["#3c2230", "#6a4030", "#966038", "#bf8a48", "#deb466", "#f6d993"]
YELLOW = ["#7d3a2c", "#b5641f", "#e09a24", "#f8c437", "#ffde62", "#fff3a8"]
MINT = ["#1d3f52", "#2f6a6c", "#539b88", "#86c9ab", "#b5e5c6", "#e6f9e2"]
CREAM = ["#8a6a78", "#b89a94", "#dcc6ac", "#f3e6cb", "#fdf6e2", "#fffdf4"]
NAVY = ["#12112a", "#1c1f42", "#2c335f", "#434f7e", "#6473a0", "#96a6c6"]
CHECK = ["#300d28", "#5e1230", "#941c30", "#c22e32", "#de4a3c", "#f58a62"]
DENIM_L = ["#16244a", "#274372", "#40689a", "#6490bb", "#93b8d3", "#c7e0ea"]
WHITE = ["#6a6a90", "#9a9cb8", "#c8c9d4", "#ebe8e2", "#fbf8ee", "#ffffff"]
BROWN = ["#1f1020", "#3d2026", "#633628", "#8c5230", "#b67a42", "#dcaa68"]


# ---------- little drawing tools for faces: all measured in cm on the face ----------

def oval(S, cx, cz, rx, rz, p=2.0):
    return np.abs((S.x - cx) / rx) ** p + np.abs((S.z - cz) / rz) ** p < 1


def curve(S, pts, w0, w1=None, w2=None):
    """A brush stroke through 3 points (start, middle, end) whose width goes w0 -> w1 -> w2"""
    w1 = w0 if w1 is None else w1
    w2 = w0 if w2 is None else w2
    a, m, b = [np.array(q, float) for q in pts]
    c = 2 * m - (a + b) / 2
    best = np.full(S.x.shape, 1e9)
    for i in range(33):
        t = i / 32
        q = a * (1 - t) ** 2 + 2 * c * t * (1 - t) + b * t * t
        w = (w0 * (1 - t) + w1 * t if False else np.interp(t, [0, 0.5, 1], [w0, w1, w2])) / 2
        best = np.minimum(best, np.hypot(S.x - q[0], S.z - q[1]) - w)
    return best < 0


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def dither(S, k):
    """True on more and more pixels as k goes 0 -> 1, in a checker pattern"""
    i, j = np.indices(S.x.shape)
    return k > BAYER[i % 4, j % 4] * 0.94 + 0.03


# ---------- the head ----------

class Head:
    """rows: [height above the chin, half width, depth to the front, depth to the back, forward shift, squareness]"""

    def __init__(self, z0, rows, n=16):
        self.z0, self.rows, self.n = z0, rows, n
        self.top = rows[-1][0]

    def at(self, z):
        r = self.rows
        z = min(max(z, r[0][0]), r[-1][0])
        for a, b in zip(r, r[1:]):
            if z <= b[0]:
                t = (z - a[0]) / (b[0] - a[0])
                return [a[i] * (1 - t) + b[i] * t for i in range(6)]
        return list(r[-1])

    def point(self, ang, z, off=0.0):
        """A spot on the head: ang degrees round from the front (+ = their left), z above the chin, off cm out"""
        _, w, f, b, cy, p = self.at(z)
        a = math.radians(ang)
        s, c = math.sin(a), math.cos(a)
        x = math.copysign(abs(s) ** (2 / p), s) * w
        y = -math.copysign(abs(c) ** (2 / p), c) * (f if c > 0 else b) + cy
        mid = self.top * 0.5
        d = Vector((x / w / w, (y - cy) / (f * f if c > 0 else b * b), (z - mid) / (self.top * 0.62) ** 2))
        d.normalize()
        return Vector((x, y, self.z0 + z)) + d * off

    def build(self, tag="face"):
        rings = [H.ringz(self.z0 + z, w, f, b, cy, 0, self.n, p) for z, w, f, b, cy, p in self.rows]
        ob = H.tube("face", rings, tag, kind="plain", size=9.0, sharp=80, crease=0.5, edge=0.0, light=0.2, base=0.56, grain=0.03)
        # the face picture: straight round and straight up, eyes-open face in the top third
        uvl = ob.data.uv_layers["UVMap"].data
        cm = FACE_PX / FACE_PER_CM
        wide = max(uvl[i].uv[0] for i in range(len(uvl)) if uvl[i].uv[0] < 400)
        zlo = self.z0 + self.rows[0][0]
        for poly in ob.data.polygons:
            for i in poly.loop_indices:
                z = ob.data.vertices[ob.data.loops[i].vertex_index].co.z / H.CM - zlo
                u = uvl[i].uv[0]
                if u > 400:           # the flat bit under the chin and on the crown: out of sight
                    u = wide * 0.5 + (u % 500) * 0.02
                uvl[i].uv = (((u - wide / 2) + cm / 2) / cm, 2 / 3 + (z + 0.8) / cm)
        self.ob = ob
        return ob


def cap(name, hd, edge, off, tag, rows=5, n=16, lift=0.0, **kw):
    """The scalp: hair hugging the head down to a hairline. edge(ang) = its height above the chin"""
    rings = []
    top = hd.top
    for j in range(rows + 1):
        t = j / rows
        r = []
        for k in range(n):
            ang = 180 - 360 * k / n
            z = edge(ang)
            zz = z + (top - z) * math.sin(t * math.pi / 2) ** 0.9
            r.append(hd.point(ang, zz, off * (0.55 if j == 0 else 1.0) + lift * t))
        rings.append(r)
    return H.tube(name, rings, tag, caps=(False, True), kind="hair", axis="Z", size=4.0, flat=True, **dict(HAIR, **kw))


HAIR = dict(base=0.40, crease=0.7, edge=0.35, light=0.30, grain=0.16)
CALM_HAIR = dict(HAIR, crease=0.4, edge=0.22, light=0.34, grain=0.04)      # Mom's: smooth, in a few flat tones


def lock(name, hd, tag, a0, z0, a1, z1, wide, thick, out=2.0, tip=3.0, bend=0.5, end=0.12, n=5, steps=4):
    """One chunky lock of hair lying on the head from (a0, z0) to (a1, z1), its tip flicking out by tip cm"""
    path, sizes, ups = [], [], []
    for i in range(steps + 1):
        t = i / steps
        a = a0 + (a1 - a0) * (t ** (1 + bend))
        z = z0 + (z1 - z0) * t
        o = 0.6 + out * math.sin(math.pi * min(1, t * 1.15)) + tip * t ** 2.2
        path.append(hd.point(a, min(z, hd.top), o) + Vector((0, 0, max(0.0, z - hd.top))))
        k = np.interp(t, [0, 0.3, 0.7, 1], [0.75, 1.0, 0.85, end])
        sizes.append((wide * k, thick * np.interp(t, [0, 0.4, 1], [0.8, 1.0, 0.18])))
    mid = path[steps // 2] - Vector((0, 0, hd.z0 + hd.top * 0.5))
    mid.normalize()
    return H.limb(name, path, sizes, tag, n=n, up=mid, p=1.7, flat=True, kind="hair", axis="Z", size=3.0, **HAIR)


def ear(name, hd, sd, z, r, tag="skin"):
    q = hd.point(sd * 92, z, 0.0)
    return H.slab(name, [(r * 0.62 * math.cos(a) + r * 0.1 * math.sin(a), r * math.sin(a)) for a in [math.radians(d) for d in range(0, 360, 45)]],
                  1.5, tag, plane="YZ", at=(q.x + sd * 0.45, q.y + r * 0.2, q.z), rot=(0, 0, sd * -20), bevel=0.45, kind="plain", size=3, light=0.2, base=0.5)


def nose(hd, z, w, h, out, tag="skin"):
    """A small faceted wedge: bridge, tip and two wings"""
    y = hd.point(0, z, 0).y
    yb = hd.point(0, z + h, 0).y
    Z = hd.z0 + z
    rings = [[(-w * 0.35, y + 0.6, Z - h * 0.12), (0, y - out * 0.55, Z - h * 0.16), (w * 0.35, y + 0.6, Z - h * 0.12), (0, y + 1.0, Z - h * 0.1)],
             [(-w * 0.5, y + 0.3, Z + h * 0.12), (0, y - out, Z + h * 0.1), (w * 0.5, y + 0.3, Z + h * 0.12), (0, y + 1.0, Z + h * 0.1)],
             [(-w * 0.3, y + 0.4, Z + h * 0.45), (0, y - out * 0.55, Z + h * 0.5), (w * 0.3, y + 0.4, Z + h * 0.45), (0, y + 1.0, Z + h * 0.5)],
             [(-w * 0.18, yb + 0.5, Z + h), (0, yb + 0.1, Z + h), (w * 0.18, yb + 0.5, Z + h), (0, yb + 1.2, Z + h)]]
    return H.tube("nose", rings, tag, caps=(True, False), kind="plain", size=2.0, sharp=25, base=0.60, light=0.22, crease=0.2, edge=0.0, grain=0.0)


# ---------- the face picture ----------

def paint_face(S, hd, skin, d):
    """Draw the three faces. d: the numbers of this person's face (see kid, mom, dad)"""
    z0 = hd.z0
    S.z = S.z - z0                 # from here on z is the height above the chin
    front = S.y < 1.0
    S.ramp(np.ones(S.x.shape, bool), skin)
    ex, ez, rx, rz = d["eye"]
    # soft planes: warm cheeks, a little shade in the eye sockets, under the lip and along the jaw
    r = np.hypot((np.abs(S.x) - ex * 1.0) / (rx * 1.5), (S.z - ez + 0.2) / (rz * 1.35))
    S.shade(front & dither(S, np.clip(1.25 - r, 0, 1) * d.get("socket", 0.5)), 0.93)
    ch = np.hypot((np.abs(S.x) - ex * 1.28) / 3.2, (S.z - (ez - rz * 1.75)) / 2.2)
    warm = front & dither(S, np.clip(1.35 - ch, 0, 1) * d.get("blush", 0.5))
    S.img[warm] = S.img[warm] * 0.6 + np.array(H._hex(d["blush_col"])) * 0.4
    if "freckles" in d:
        for i, (fx, fz) in enumerate(d["freckles"]):
            S.shade(front & (np.abs(S.x - fx) < 0.22) & (np.abs(S.z - fz) < 0.22), 0.8)
    if d.get("stubble"):
        jaw = np.clip((d["stubble"] - S.z) / 4.0, 0, 1) * np.clip(1 - (np.hypot(S.x / 3.6, (S.z - d["mouth"][1]) / 1.5)), 0.0, 1) * 0
        k = np.clip((d["stubble"] - S.z + np.abs(S.x) * 0.25) / 5.0, 0, 0.8)
        m = dither(S, k) & (S.y < 4) & (np.hypot(S.x / 4.2, (S.z - d["mouth"][1] - 0.1) / 1.7) > 1)
        S.img[m] = S.img[m] * 0.78 + np.array(H._hex(d["stubble_col"])) * 0.22
    base = S.img.copy()
    out = []
    for mode in ("open", "blink", "grin"):
        S.img = base.copy()
        for sd in (-1, 1):
            _eye(S, front, d, sd, mode, skin)
            _brow(S, front, d, sd, mode)
        _mouth(S, front, d, mode, skin)
        out.append(S.img.copy())
    n = S.x.shape[0] // 3
    S.img[2 * n:] = out[0][2 * n:]
    S.img[n:2 * n] = out[1][2 * n:]
    S.img[:n] = out[2][2 * n:]


def _eye(S, front, d, sd, mode, skin):
    ex, ez, rx, rz = d["eye"]
    lash = d["lash"]
    cx = sd * ex
    o = lambda x: cx + sd * x              # x measured outwards from the middle of the eye
    lw = d.get("lash_w", 0.95)
    dark_skin = skin[1]
    if mode == "blink" or (mode == "grin" and d.get("grin_eyes", "arc") == "arc"):
        if mode == "blink":
            S.ramp(front & oval(S, cx, ez, rx * 0.98, rz * 0.9), skin, dv=-0.09)
            S.flat(front & curve(S, [(o(-rx), ez - rz * 0.12), (cx, ez - rz * 0.52), (o(rx * 1.08), ez - rz * 0.05)], lw * 0.7, lw, lw), lash)
        else:
            S.flat(front & curve(S, [(o(-rx * 1.0), ez - rz * 0.42), (o(0.1), ez + rz * 0.52), (o(rx * 1.08), ez - rz * 0.35)], lw * 0.85, lw * 1.2, lw * 0.85), lash)
            S.flat(front & curve(S, [(o(-rx * 0.7), ez - rz * 0.85), (cx, ez - rz * 0.62), (o(rx * 0.8), ez - rz * 0.8)], 0.42), dark_skin, 0.45)
        if d.get("lashes"):
            S.flat(front & curve(S, [(o(rx * 0.95), ez - rz * 0.15), (o(rx * 1.2), ez + rz * 0.02), (o(rx * 1.42), ez + rz * 0.25)], lw * 0.9, lw * 0.6, 0.3), lash)
        return
    squint = 0.62 if mode == "grin" else 1.0
    lid = d.get("lid", 0.78) * squint                # how high the top lid is (1 = wide open)
    tilt = d.get("tilt", 0.06)                       # outer corner higher (+) or lower (-)
    u = (S.x - cx) * sd / rx                          # -1 at the nose side .. 1 outside
    top = ez + rz * (lid * np.sqrt(np.clip(1 - np.abs(u) ** 2.6, 0, 1)) + tilt * u)
    bot = ez - rz * ((0.80 if mode != "grin" else 0.5) * np.sqrt(np.clip(1 - np.abs(u) ** 2.4, 0, 1)) - tilt * u * 0.5)
    white = front & (np.abs(u) < 1) & (S.z < top) & (S.z > bot)
    S.flat(white, "#fbf6ea")
    S.flat(white & (S.z > top - rz * 0.36), "#cfc6d6")
    # the coloured part: big, dark at the top, lighter at the bottom, a dark ring, one highlight
    gx, gz = d.get("look", (0.0, 0.0))
    ix, iz = cx - sd * rx * 0.08 + gx, ez + rz * 0.02 + gz
    ir = d["iris_r"]
    iris = white & oval(S, ix, iz, ir, ir * real(1.22, 1.05), 2.2)
    c = d["iris"]
    S.flat(iris, c[1])
    S.flat(iris & (S.z < iz - ir * 0.25), c[2])
    S.flat(iris & (S.z < iz - ir * 0.72), c[3])
    S.flat(iris & ~oval(S, ix, iz, ir - real(0.38, 0.22), ir * real(1.22, 1.05) - real(0.38, 0.22), 2.2), c[0])
    S.flat(white & oval(S, ix, iz + ir * 0.1, ir * 0.5, ir * 0.68, 2.2), "#1a0f1c")
    hx, hz = ix - ir * 0.42, iz + ir * 0.5
    S.flat(white & (np.abs(S.x - hx) < real(0.58, 0.24)) & (np.abs(S.z - hz) < real(0.62, 0.26)), "#ffffff")
    # lids: a thick dark line on top, a soft one underneath, a crease above
    e = front & (np.abs(u) < 1.03)
    tl = ez + rz * (lid * np.sqrt(np.clip(1 - np.abs(np.clip(u, -1, 1)) ** 2.6, 0, 1)) + tilt * u)
    S.flat(e & (S.z >= tl - 0.15) & (S.z < tl + lw * np.interp(u, [-1.1, -0.4, 0.6, 1.12], [0.35, 0.95, 1.1, 0.55])) & (S.z > ez - rz * 0.12), lash)
    if d.get("lashes"):
        S.flat(front & curve(S, [(o(rx * 0.9), ez + rz * 0.35), (o(rx * 1.18), ez + rz * 0.52), (o(rx * 1.38), ez + rz * 0.86)], lw, lw * 0.7, 0.3), lash)
    bl = ez - rz * (0.80 if mode != "grin" else 0.5) * np.sqrt(np.clip(1 - np.abs(np.clip(u, -1, 1)) ** 2.4, 0, 1)) + rz * tilt * u * 0.5
    S.flat(front & (np.abs(u) < 0.85) & (S.z <= bl) & (S.z > bl - 0.42), dark_skin, 0.55)
    S.flat(front & (np.abs(u) < 0.9) & (S.z > tl + lw * 1.25) & (S.z < tl + lw * 1.25 + 0.4) & (u > -0.7), dark_skin, 0.35)


def _brow(S, front, d, sd, mode):
    ex, ez, rx, rz = d["eye"]
    z, w, arch, slope = d["brow"]
    up = {"open": d.get("brow_up", (0, 0))[0 if sd < 0 else 1], "blink": -0.15, "grin": 0.75}[mode]
    cx = sd * ex
    o = lambda x: cx + sd * x
    zz = z + up
    m = front & curve(S, [(o(-rx * 0.95), zz - slope * 0.5), (o(rx * 0.1), zz + arch), (o(rx * 1.25), zz + slope)], w, w * 1.05, w * 0.45)
    S.flat(m, d["brow_col"][1])
    S.flat(m & (S.z > zz + arch * 0.4 + w * 0.12), d["brow_col"][2])


def _mouth(S, front, d, mode, skin):
    x0, z, w = d["mouth"]
    line, lip = d["mouth_col"]
    if mode != "grin":
        a, b = d.get("smile", (0.7, 1.1))      # how far each corner turns up
        S.flat(front & curve(S, [(x0 - w, z + a), (x0, z - 0.35), (x0 + w, z + b)], 0.45, 0.62, 0.55), line)
        S.flat(front & (np.hypot(S.x - (x0 + w * 1.06), S.z - z - b - 0.1) < 0.42), line, real(0.8, 0.0))     # the dimple at the corner
        if d.get("lips"):
            under = np.interp(S.x, [x0 - w, x0, x0 + w], [z + a, z - 0.35, z + b])
            S.flat(front & curve(S, [(x0 - w * 0.62, z - 0.1), (x0, z - 1.0), (x0 + w * 0.62, z + 0.1)], 0.6, 1.15, 0.6) & (S.z < under), lip)
            S.flat(front & curve(S, [(x0 - w * 0.6, z + 0.55), (x0, z + 0.25), (x0 + w * 0.6, z + 0.75)], 0.5, 0.75, 0.5) & (S.z > under), lip, 0.8)
            S.flat(front & curve(S, [(x0 - w, z + a), (x0, z - 0.35), (x0 + w, z + b)], 0.45, 0.5, 0.5), line)
        else:
            S.flat(front & curve(S, [(x0 - w * 0.4, z - 1.5), (x0, z - 1.75), (x0 + w * 0.4, z - 1.5)], 0.42), skin[2], 0.7)
        return
    # a big open smile: dark inside, teeth on top, tongue at the bottom
    W, dp = w * 1.32, d.get("grin_deep", 3.6)
    u = (S.x - x0) / W
    top = z + 0.9 - 0.15 * (1 - u ** 2) + 0.35 * np.abs(u)
    bot = top - dp * np.sqrt(np.clip(1 - np.abs(u) ** 2.2, 0, 1))
    m = front & (np.abs(u) < 1) & (S.z < top) & (S.z > bot)
    S.flat(m, "#5a1a2a")
    S.flat(m & (S.z > top - dp * 0.36), "#fffaf0")
    if d.get("gap"):
        S.flat(m & (S.z > top - dp * 0.36) & (np.abs(S.x - x0) < 0.2), "#5a1a2a")
    S.flat(m & (np.hypot((S.x - x0) / (W * 0.6), (S.z - (z + 0.9 - dp)) / (dp * 0.42)) < 1), "#d9596a")
    edge = front & (np.abs(u) < 1.05) & ~m & (((np.abs(S.z - top) < 0.42)) | (np.abs(S.z - bot) < 0.45)) & (S.z > bot - 0.45)
    S.flat(edge, line, real(1.0, 0.75))
    for sd in (-1, 1):
        S.flat(front & (np.hypot(S.x - x0 - sd * W * 1.04, S.z - z - 1.25) < 0.5), line, real(0.85, 0.0))


# ---------- bodies ----------

SKINP = dict(kind="plain", base=0.56, crease=0.16, edge=0.10, light=0.24, grain=0.0, sharp=45)
CLOTH = dict(kind="cloth", base=0.50, crease=0.65, edge=0.28, light=0.28, grain=0.045, sharp=32)
TROUSERS = dict(CLOTH, crease=0.14)


def torso_fn(rows):
    """Turn body rows [z, w, f, b, cy] into a function giving a spot on the body (ang from the front, z, off)"""
    def at(ang, z, off=0.0, p=2.4):
        r = rows
        z = min(max(z, r[0][0]), r[-1][0])
        for a, b in zip(r, r[1:]):
            if z <= b[0]:
                t = (z - a[0]) / (b[0] - a[0])
                _, w, f, bk, cy = [a[i] * (1 - t) + b[i] * t for i in range(5)]
                break
        a = math.radians(ang)
        s, c = math.sin(a), math.cos(a)
        x = math.copysign(abs(s) ** (2 / p), s) * (w + off)
        y = cy - math.copysign(abs(c) ** (2 / p), c) * ((f if c > 0 else bk) + off)
        return Vector((x, y, z))
    return at


def body(name, rows, tag, n=12, p=2.4, caps=(False, True), **kw):
    return H.tube(name, [H.ringz(z, w, f, b, cy, 0, n, p) for z, w, f, b, cy in rows], tag, caps=caps, **dict(CLOTH, size=8.0, **kw))


def ringy(y, w, z0, z1, cx, n=8, p=2.6):
    """A ring standing upright across the foot: half width w, from z0 up to z1"""
    out = []
    for k in range(n):
        a = 2 * math.pi * (k + 0.5) / n
        s, c = math.sin(a), math.cos(a)
        s = math.copysign(abs(s) ** (2 / p), s)
        c = math.copysign(abs(c) ** (2 / p), c)
        out.append((cx + s * w, y, (z0 + z1) / 2 - c * (z1 - z0) / 2))
    return out


def shoe(name, cx, cy, up, sole, sole_h, tags, out=0.0):
    """up, sole: rows [y, half width, bottom, top] from heel (+y) to toe (-y). out: toes turned out (cm)"""
    lean = lambda y: out * max(0.0, -y) / 14
    a = H.tube(name, [ringy(cy + y, w, z0, z1, cx + lean(y)) for y, w, z0, z1 in up], tags[0], size=4, **{k: v for k, v in CLOTH.items()})
    b = H.tube(name + "_sole", [ringy(cy + y, w, 0, sole_h * (1.0 if y > -9 else 1.12), cx + lean(y), p=4.0) for y, w in sole], tags[1], size=3, kind="plain",
               base=0.56, light=0.2, crease=0.35, edge=0.2, grain=0.05, sharp=30)
    return [a, b]


def hand(name, w, sd, s, tag="skin", curl=1.0):
    """A relaxed hand hanging from the wrist w, palm toward the body, thumb forward. s = size (1 = 17 cm long)"""
    inn = -sd                       # toward the body
    x, y, z = w
    obs = [H.limb(name, [(x, y, z + 1.6 * s), (x, y, z - 0.6 * s), (x + inn * 0.3 * s, y - 0.1 * s, z - 4 * s), (x + inn * 0.7 * s, y, z - 8.2 * s)],
                  [(1.7 * s, 2.3 * s), (1.75 * s, 2.7 * s), (2.0 * s, 4.2 * s), (1.65 * s, 4.1 * s)], tag, n=8, p=2.8, size=3.5, **SKINP)]
    for i in range(4):
        fy = (-3.05 + 2.03 * i) * s
        ln = [7.2, 8.0, 7.5, 6.0][i] * s
        c = (0.30 + 0.09 * i) * curl
        q = Vector((x + inn * 0.7 * s, y + fy, z - 7.4 * s))
        path, a = [q], 0.10
        for seg in (0.4, 0.34, 0.26):
            q = q + Vector((inn * math.sin(a + c * 0.5), 0.04 * (i - 1.5), -math.cos(a + c * 0.5))) * ln * seg
            a += c
            path.append(q)
        r = [1.22, 1.24, 1.14, 1.0][i] * s
        obs.append(H.limb(name + "_f%d" % i, path, [(r, r), (r * 1.02, r * 1.0), (r * 0.95, r * 0.92), (r * 0.55, r * 0.6)], tag, n=5, size=2.0, **SKINP))
    obs.append(H.limb(name + "_t", [(x + inn * 0.2 * s, y - 1.8 * s, z - 1.6 * s), (x + inn * 1.0 * s, y - 4.6 * s, z - 3.6 * s), (x + inn * 1.7 * s, y - 5.6 * s, z - 6.4 * s), (x + inn * 1.9 * s, y - 5.5 * s, z - 8.4 * s)],
                      [(1.5 * s, 1.7 * s), (1.5 * s, 1.55 * s), (1.25 * s, 1.35 * s), (0.6 * s, 0.75 * s)], tag, n=6, size=2.0, **SKINP))
    return H.join(name, obs)


# (a fist sits in its own shade, so it is painted lighter to match the arm)
FISTP = dict(SKINP, base=0.70, crease=0.07, edge=0.05, light=0.14)


def fist(name, w, sd, s, r, tag="skin"):
    """A hand closed round a cone standing along the thumb side (-Y here; the game tips the arm so that's up).
    r: how thick the held thing is at the little finger and at the first finger"""
    inn = -sd
    x, y, z = w
    pc = Vector((x + inn * (1.5 * s + (r[0] + r[1]) / 2), y, z - 6.6 * s))       # the middle of what's held
    obs = [H.limb(name, [(x, y, z + 1.6 * s), (x, y, z - 0.6 * s), (x - inn * 0.1 * s, y, z - 4 * s), (x + inn * 0.1 * s, y, z - 8.4 * s)],
                  [(1.7 * s, 2.3 * s), (1.8 * s, 2.8 * s), (1.9 * s, 4.1 * s), (1.5 * s, 4.0 * s)], tag, n=8, p=2.8, size=3.5, **FISTP)]
    for i in range(4):
        fy = (-3.0 + 2.0 * i) * s
        rr = r[1] + (r[0] - r[1]) * i / 3 + 1.0 * s
        path = []
        for a in (15, -35, -85, -135, -180, -222):
            t = math.radians(a)
            path.append(Vector((pc.x - inn * math.cos(t) * rr, y + fy, pc.z + math.sin(t) * rr)))
        q = 1.26 * s
        obs.append(H.limb(name + "_f%d" % i, path, [(q, q), (q * 1.05, q * 1.05), (q, q), (q, q), (q * 0.92, q * 0.92), (q * 0.6, q * 0.6)], tag, n=8, up=(0, -1, 0), size=2.0, **FISTP))
    rt = r[1] + 1.1 * s
    path = [Vector((x + inn * 0.2 * s, y - 1.8 * s, z - 1.4 * s))]
    for a, dy in ((70, -4.2), (120, -4.9), (165, -5.1), (195, -4.9)):
        t = math.radians(a)
        path.append(Vector((pc.x - inn * math.cos(t) * rt, y + dy * s, pc.z + math.sin(t) * rt)))
    obs.append(H.limb(name + "_t", path, [(1.6 * s, 1.6 * s), (1.45 * s, 1.5 * s), (1.3 * s, 1.35 * s), (1.2 * s, 1.25 * s), (0.7 * s, 0.7 * s)], tag, n=6, size=2.0, **FISTP))
    ob = H.join(name, obs)
    return ob, pc


def finish(name, hd, face, fd, skin, body_obs, tree, fn, px=1024):
    """Paint and write the file. tree: [(part, its turning point, what it hangs from), ...] in order"""
    face_cm = FACE_PX / FACE_PER_CM
    S = H.bake_sheet([face], FACE_PX, light=(-0.4, -0.6, 0.7), samples=32, margin=8)
    paint_face(S, hd, skin, fd)
    fm = H.painted_material(H.to_image(name + "_face", S.img), face_cm)
    bm = H.paint_all(body_obs, name, px, fn)
    H.put_material([face], fm)
    H.put_material(body_obs, bm)
    by = {}
    for ob, at, par in tree:
        if isinstance(ob, str):
            by[ob] = H.empty(ob, at, by.get(par))
        else:
            H.pivot(ob, at, by.get(par))
            by[ob.name] = ob
    H.export("family_" + name + ("_" + LOOK if LOOK else ""))


# =====================================================================
#   the three people
# =====================================================================

def kid():
    """Round: a big round head, a round belly, chunky sneakers. 132 cm, about three and a half heads tall"""
    H.reset()
    hd = Head(82.5, [
        [0.0, 5.4, 6.2, 3.5, -2.2, 2.2], [1.7, 9.6, 10.0, 7.2, -1.2, 2.3], [5.4, 14.0, 13.4, 11.6, -0.4, 2.4], [10.0, 17.0, 15.2, 14.6, 0, 2.4],
        [15.0, 17.6, 14.7, 16.2, 0, 2.4], [20.0, 17.6, 14.4, 17.0, 0, 2.4], [25.0, 17.0, 14.6, 17.0, 0, 2.3], [30.0, 15.0, 13.0, 15.6, 0, 2.2],
        [34.0, 11.2, 10.0, 12.2, 0, 2.1], [37.0, 5.0, 4.6, 5.6, 0, 2.0]])
    face = hd.build()
    # --- hair: a tousled mop, chunks swept to their left from a whorl at the back of the crown
    edge = lambda a: float(np.interp(abs(a), [0, 35, 60, 80, 100, 180], [25.0, 24.5, 21, 14.0, 7.0, 3.0]))
    hair = [cap("hair", hd, edge, 2.0, "hair")]
    L = lambda *a, **k: hair.append(lock("lock%d" % len(hair), hd, "hair", *a, **k))
    # under layer: sides and back
    L(-60, 34, -70, 13.5, 6.2, 2.4, out=2.2, tip=1.8)
    L(-95, 34, -98, 6, 6.6, 2.6, out=2.2, tip=2.4)
    L(72, 34, 80, 10, 6.4, 2.6, out=2.2, tip=2.0)
    L(105, 34, 108, 4, 6.6, 2.6, out=2.2, tip=2.4)
    L(-132, 34, -134, 0.5, 7.4, 2.8, out=2.4, tip=2.8)
    L(140, 34, 142, 0.5, 7.4, 2.8, out=2.4, tip=2.8)
    L(180, 34, 176, -1.5, 7.6, 2.8, out=2.4, tip=3.0)
    # fringe: big overlapping wedges falling from high on their left, over to their right and back
    L(60, 37, -50, 22.4, 7.0, 2.6, out=3.0, tip=1.2)
    L(50, 37.5, -14, 23.0, 7.0, 2.8, out=3.8, tip=2.0)
    L(30, 37.5, 17, 24.0, 6.4, 2.8, out=4.0, tip=2.4)
    L(60, 37, 46, 20.5, 6.2, 2.6, out=3.0, tip=2.0)
    # the crown, laid over the roots of the others, and two cowlicks
    L(170, 33, -50, 36.5, 7.0, 2.2, out=2.6, tip=0.8, bend=0.0, end=0.5)
    L(150, 34, 70, 36.0, 7.0, 2.2, out=2.6, tip=0.8, bend=0.0, end=0.5)
    L(-160, 36, -168, 25, 6.4, 2.6, out=3.4, tip=6.5)
    L(150, 36, 146, 27, 5.6, 2.4, out=3.6, tip=6.0)
    head_parts = hair + [ear("ear_l", hd, 1, 12.6, 3.9), ear("ear_r", hd, -1, 12.6, 3.9), nose(hd, real(10.7, 10.4), real(3.5, 3.9), real(3.2, 4.6), real(1.6, 2.0))]
    head = H.join("head", head_parts)
    slim([face, head], 0.80, 0.88)
    # --- body
    rows = [[40.0, 15.6, 12.6, 11.4, 0], [43.0, 16.2, 14.0, 11.8, 0], [49.0, 16.2, 14.8, 11.2, 0], [56.0, 15.2, 13.6, 10.4, 0], [63.0, 14.2, 11.2, 10.0, 0],
            [70.0, 14.2, 9.8, 9.6, 0], [75.0, 12.8, 8.4, 8.8, 0.2], [78.6, 9.0, 6.8, 7.4, 0.6], [80.2, 6.6, 5.6, 6.4, 0.8]]
    parts = [H.tube("body", [H.ringz(41.5, 14.4, 11.8, 10.2)] + [H.ringz(z, w, f, b, cy) for z, w, f, b, cy in rows], "tee", **dict(CLOTH, size=8.0))]
    parts.append(H.tube("collar", [H.ringz(78.6, 7.8, 7.0, 7.4, 0.6), H.ringz(81.4, 7.2, 6.4, 7.2, 0.8), H.ringz(81.6, 5.6, 4.8, 5.6, 0.8), H.ringz(79.3, 5.4, 4.6, 5.4, 0.8)], "trim", caps=(False, False), **dict(CLOTH, size=3.0)))
    parts.append(H.tube("neck", [H.ringz(76, 5.6, 5.2, 5.4, 0.6), H.ringz(81, 5.0, 4.6, 5.0, 0.4), H.ringz(88, 5.0, 4.6, 5.0, 0.4)], "skin", size=6.0, **dict(SKINP, crease=0.5)))
    parts.append(H.tube("seat", [H.ringz(35.5, 9.0, 7.0, 7.4), H.ringz(39.0, 13.4, 9.8, 10.0), H.ringz(46.0, 13.8, 10.6, 10.0)], "denim", **dict(CLOTH, size=8.0)))
    bod = H.join("body", parts)
    # --- legs
    tree = [("root", (0, 0, 0), None), (bod, (0, 0, 44), "root")]
    allb = [bod]
    for sd, n in ((1, "l"), (-1, "r")):
        x = sd * 7.8
        th = H.join("thigh_" + n, [
            H.tube("short_" + n, [H.ringz(28.6, 6.6, 7.2, 7.2, 0, x), H.ringz(26.4, 8.6, 9.2, 9.0, 0, x), H.ringz(29.6, 8.8, 9.4, 9.2, 0, x), H.ringz(36.0, 8.0, 8.8, 9.0, 0, x), H.ringz(45.0, 6.6, 8.0, 8.4, 0, x)], "denim", **dict(CLOTH, size=5.0)),
            H.tube("leg_" + n, [H.ringz(23.5, 4.4, 4.7, 4.5, 0, x), H.ringz(26.0, 4.9, 5.2, 4.8, 0, x), H.ringz(33.0, 5.6, 5.8, 5.8, 0, x)], "skin", size=4.0, **SKINP)])
        sh = H.join("shin_" + n, [
            H.tube("calf_" + n, [H.ringz(8.0, 3.3, 3.3, 3.6, 0, x), H.ringz(13.0, 3.7, 3.7, 4.8, 0, x), H.ringz(19.0, 4.5, 4.3, 5.5, 0, x), H.ringz(25.5, 4.7, 5.0, 4.6, 0, x), H.ringz(27.0, 3.6, 3.8, 3.6, 0, x)], "skin", size=4.0, **SKINP),
            H.tube("sock_" + n, [H.ringz(7.0, 4.2, 4.3, 4.5, 0, x), H.ringz(13.2, 4.5, 4.6, 5.1, 0, x), H.ringz(14.8, 5.2, 5.3, 5.9, 0, x), H.ringz(15.4, 4.0, 4.0, 4.6, 0, x)], "sock", caps=(False, False), size=3.0, **CLOTH)])
        up = [[7.4, 3.4, 2.0, 8.2], [6.2, 4.9, 2.0, 10.6], [1.4, 5.3, 2.0, 11.2], [-3.4, 5.5, 2.0, 9.8], [-8.6, 6.3, 2.0, 7.9], [-14.0, 6.2, 2.0, 7.0], [-17.6, 4.0, 2.0, 4.8]]
        sole = [[8.4, 4.0], [7.2, 5.5], [-3.0, 5.8], [-9.0, 6.8], [-15.0, 6.6], [-18.8, 4.4]]
        ft = H.join("foot_" + n, shoe("foot_" + n, x, 0.6, up, sole, 3.2, ("shoe", "sole"), out=sd * 1.6))
        allb += [th, sh, ft]
        tree += [(th, (x, 0, 44), "root"), (sh, (x, 0, 25), "thigh_" + n), (ft, (x, 0, 9), "shin_" + n)]
    # --- arms
    for sd, n in ((1, "l"), (-1, "r")):
        x = sd * 13.0
        ax = lambda z, w, d, dx=0.0: H.ringz(z, w, d, d, 0.4, x + sd * dx, n=8)
        ua = H.join("upper_" + n, [
            H.tube("sleeve_" + n, [ax(63.2, 4.6, 4.9, 0.6), ax(61.4, 5.9, 6.3, 0.8), ax(63.6, 6.0, 6.4, 0.6), ax(69.0, 5.4, 5.9, 0.2), ax(73.0, 4.8, 5.4, -0.3), ax(75.6, 3.6, 4.2, -1.2), ax(77.0, 1.8, 2.2, -2.4)], "tee", **dict(CLOTH, size=4.0)),
            H.tube("arm_" + n, [ax(54.4, 3.0, 3.1), ax(57.0, 3.5, 3.6), ax(66, 3.9, 4.0)], "skin", size=4.0, **SKINP)])
        fa = H.tube("fore_" + n, [ax(39.6, 2.6, 3.0), ax(43.0, 2.9, 3.2), ax(50.4, 3.9, 4.0), ax(55.4, 3.5, 3.6), ax(57.6, 2.4, 2.6)], "skin", size=4.0, **SKINP)
        w = (x, 0.4, 40.4)
        hn = hand("hand_" + n, w, sd, 1.0)
        allb += [ua, fa, hn]
        tree += [(ua, (x, 0.4, 72.0), "body"), (fa, (x, 0.4, 55.5), "upper_" + n), (hn, w, "fore_" + n)]
        if sd > 0:
            fs, pc = fist("fist_l", w, sd, 1.0, (1.5, 3.2))
            allb.append(fs)
            tree += [(fs, w, "fore_l"), ("grip_l", tuple(pc), "fist_l")]
    tree += [(head, (0, 0.4, 83.0), "body"), (face, (0, 0.4, 83.0), "head"), ("head_top", (0, 0, 128), "head")]
    allb.append(head)

    def paint(S):
        S.ramp(S.is_("skin"), SKIN_KID)
        S.ramp(S.is_("hair"), HAIR_KID)
        hair_shine(S, hd, 27.0, 2.2, 0.32)
        t = S.is_("tee")
        S.ramp(t, YELLOW)
        S.ramp(S.is_("trim") | (t & (S.z < 42.4) & (np.abs(S.x) < 17)), ORANGE)
        S.ramp(t & (S.z < 63.4) & (S.z > 60) & (np.abs(S.x) > 6.4) & (np.hypot(np.abs(S.x) - 13.6, S.y) < 7.6) & (S.tag > 0) & (np.hypot(np.abs(S.x) - 13.6, S.y - 0.4) > 5.2) & (np.abs(S.x) > 15.4 - 0.0 * S.y), ORANGE)
        cone_print(S, t & (S.y < -2), 0.0, 62.0)
        d = S.is_("denim")
        S.ramp(d, DENIM_L)
        S.ramp(d & (S.z < 29.4), DENIM_L, dv=0.16)
        S.shade(d & (np.abs(S.z - 29.8) < 0.45), 0.72)
        S.ramp(S.is_("sock"), WHITE)
        S.ramp(S.is_("sock") & (np.abs(S.z - 13.4) < 0.7), CHECK, dv=0.05)
        sneaker(S, 7.8, CHECK)

    fd = {"eye": real((6.3, 15.2, 3.2, 4.0), (5.0, 15.6, 2.15, 1.75)), "iris_r": real(2.6, 1.25), "iris": ["#1d3048", "#2b5a80", "#4688ae", "#8ccbd6"], "lash": "#2d1622", "lash_w": real(1.05, 0.6),
          "lid": real(0.72, 0.78), "tilt": 0.05, "look": real((0.0, 0.25), (0.0, 0.1)), "brow": real((20.7, 1.5, 0.8, -0.3), (19.0, 0.95, 0.5, -0.35)), "brow_up": real((-0.2, 0.8), (0.0, 0.2)), "brow_col": HAIR_KID,
          "mouth": real((0.3, 6.0, 2.9), (0.1, 5.9, 2.5)), "smile": real((0.9, 1.7), (0.45, 0.65)), "mouth_col": real_col(("#7c2c36", "#d77a6a"), ("#8a4038", "#c9705e")), "grin_deep": real(4.6, 2.7), "gap": True,
          "grin_eyes": "arc" if REAL == 0 else "open", "blush": real(0.8, 0.35), "blush_col": "#f0705a", "socket": real(0.0, 0.4),
          "freckles": [(-6.6, 10.0), (-8.2, 9.5), (-5.1, 9.2), (6.4, 9.9), (8.0, 9.4), (5.0, 9.2)] if REAL < 1 else []}
    finish("kid", hd, face, fd, SKIN_KID, allb, tree, paint)


ORANGE = ["#6d2a2c", "#a3461f", "#cf6d22", "#ee9430", "#ffb84c", "#ffdc86"]


def hair_shine(S, hd, z, w, amt=0.4):
    """The painted band of shine round the hair, broken up lock by lock"""
    h = S.is_("hair")
    a = np.degrees(np.arctan2(S.x, -S.y))
    wob = H.noise2(a / 7.0 + 40, S.z * 0 + 3.3, 5) * 5 - 2.5
    k = np.clip(1 - np.abs(S.z - hd.z0 - z - wob) / w, 0, 1)
    m = h & (k > 0)
    S.img[m] = np.clip(S.img[m] * (1 + (amt * k[m])[:, None]) + (0.05 * k[m])[:, None] * np.array([1.0, 0.75, 0.5]), 0, 1)


def cone_print(S, on, cx, cz):
    """The ice cream cone on the kid's tee"""
    x, z = S.x - cx, S.z - cz
    out = 0.75
    wedge = lambda g: on & (z < 0.4 + g) & (np.abs(x) < 3.4 + g * 1.1 + z * 0.42) & (z > -8.2 - g * 1.5)
    ball = lambda g: on & (np.hypot(x / 1.08, z - 2.6) < 3.9 + g) & (z > -0.9 - g)
    S.flat(wedge(out) | ball(out), "#8a3b30")
    S.flat(wedge(0), "#e0a052")
    S.flat(wedge(0) & ((((x + z) % 2.6) < 0.75) | (((x - z) % 2.6) < 0.75)), "#b06c30")
    b = ball(0)
    S.flat(b, "#f79db0")
    S.flat(b & (np.hypot(x + 1.2, z - 4.0) < 1.5), "#ffd3d8")
    S.flat(b & (z < 0.7) & (np.abs(x) > 1.0), "#d96c8c")
    S.flat(on & (np.hypot(x - 0.7, z - 6.9) < 1.25), "#c9243e")


def sneaker(S, cx, ramp):
    s = S.is_("shoe")
    S.ramp(s, WHITE)
    ax = np.abs(S.x) - cx
    S.ramp(s & (S.y < -11.6), WHITE, dv=-0.08)
    S.ramp(s & (S.y > 4.2), ramp)
    S.ramp(s & (np.abs(S.y + 1.5 + S.z * 0.35) < 1.1) & (S.z < 7.4), ramp)
    S.ramp(s & (S.z > 9.4), ramp, dv=-0.1)
    lace = s & (np.abs(ax) < 2.6) & (S.y < -1.0) & (S.y > -9.4)
    S.flat(lace & ((S.y % 2.3) < 0.9), "#b9b4c4")
    S.ramp(S.is_("sole"), WHITE)
    S.ramp(S.is_("sole") & (np.abs(S.z - 1.2) < 0.45), ramp)


def arms(tree, allb, x, zs, ze, zw, y, upper, fore, hs, extra=None, n=8, curl=1.0):
    """Both arms. upper(sd, ring) and fore(sd, ring) give the pieces; ring(z, w, d, out) makes one slice"""
    for sd, side in ((1, "l"), (-1, "r")):
        ring = lambda z, w, d, dx=0.0: H.ringz(z, w, d, d, y, sd * (x + dx), n=n)
        ua = H.join("upper_" + side, upper(sd, ring))
        fa = H.join("fore_" + side, fore(sd, ring))
        w = (sd * x, y, zw)
        hn = hand("hand_" + side, w, sd, hs, curl=curl)
        allb += [ua, fa, hn]
        tree += [(ua, (sd * x, y, zs), "body"), (fa, (sd * x, y, ze), "upper_" + side), (hn, w, "fore_" + side)]


def legs(tree, allb, x, zh, zk, za, thigh, shin, foot):
    for sd, side in ((1, "l"), (-1, "r")):
        ring = lambda z, w, f, b=None, cy=0.0: H.ringz(z, w, f, b or f, cy, sd * x, n=10)
        th, sh, ft = H.join("thigh_" + side, thigh(sd, ring)), H.join("shin_" + side, shin(sd, ring)), H.join("foot_" + side, foot(sd))
        allb += [th, sh, ft]
        tree += [(th, (sd * x, 0, zh), "root"), (sh, (sd * x, 0, zk), "thigh_" + side), (ft, (sd * x, 0, za), "shin_" + side)]


def strip(name, T, pts, w, d, tag, off=0.2, **kw):
    """A raised band (a cardigan edge, a shirt front) laid on the body through (ang, z) points"""
    path = [T(a, z, off) for a, z in pts]
    return H.limb(name, path, (w, d), tag, n=4, turn=0, p=6, up=(0, -1, 0.15), **dict(CLOTH, size=2.0, **kw))


def mom():
    """Tapered: narrow shoulders and waist, long legs, a great fall of dark hair. 166 cm"""
    rough_hair = dict(HAIR)
    HAIR.update(CALM_HAIR)
    H.reset()
    hd = Head(133.0, [
        [0.0, 3.2, 4.4, 2.6, -3.0, 2.1], [1.3, 5.8, 7.0, 5.0, -1.9, 2.2], [4.4, 9.2, 9.9, 8.6, -0.7, 2.3], [8.4, 11.9, 11.4, 11.2, 0, 2.35],
        [12.4, 12.8, 11.0, 12.6, 0, 2.4], [16.4, 12.9, 10.8, 13.2, 0, 2.4], [20.8, 12.4, 10.9, 13.2, 0, 2.3], [24.8, 10.6, 9.6, 11.8, 0, 2.2],
        [28.0, 7.6, 7.0, 8.6, 0, 2.1], [30.0, 3.4, 3.2, 4.0, 0, 2.0]])
    face = hd.build()
    edge = lambda a: float(np.interp(a, [-180, -100, -72, -45, 0, 25, 50, 75, 100, 180], [2, 5, 15, 19, 22.5, 23.5, 21, 15, 4, 2]))
    hair = [cap("hair", hd, edge, 1.9, "hair")]
    L = lambda *a, **k: hair.append(lock("lock%d" % len(hair), hd, "hair", *a, **k))
    V = lambda x, y, z: Vector((x, y, z))
    long = lambda path, sizes, up, n=6: hair.append(H.limb("long%d" % len(hair), path, sizes, "hair", n=n, up=up, p=1.9, flat=True, axis="Z", **dict(HAIR, size=5.0, kind="hair")))
    # the long fall down the back
    long([V(0, 5, 160), V(0, 11.5, 152), V(0, 13.6, 141), V(0.5, 12.6, 130), V(1.0, 12.6, 119), V(1.5, 11.4, 109)],
         [(9.0, 4.0), (13.2, 5.2), (14.8, 5.4), (14.6, 5.0), (12.6, 4.2), (6.0, 1.6)], (0, 1, 0), n=8)
    for sd in (-1, 1):
        long([V(sd * 9.0, 6, 157), V(sd * 13.4, 7.0, 147), V(sd * 14.8, 7.4, 135), V(sd * 14.4, 8.8, 122), V(sd * 11.5, 9.2, 111)],
             [(4.6, 3.0), (6.0, 3.4), (6.0, 3.4), (5.2, 2.8), (1.4, 0.8)], (sd, 0.4, 0))
    # the lock in front of their right shoulder, in an S; on their left the hair is tucked behind the ear
    long([V(-3.5, -5.5, 161.5), V(-11.2, -6.6, 154), V(-14.6, -4.6, 143), V(-14.0, -6.0, 133), V(-12.6, -9.0, 125), V(-10.6, -10.8, 118.5)],
         [(3.4, 1.8), (4.9, 2.5), (4.6, 2.6), (4.1, 2.5), (3.0, 1.9), (0.7, 0.5)], (-0.75, -0.65, 0.1))
    # the big sweep over the forehead from the parting on their left
    L(34, 29.5, -44, 19.6, 4.8, 2.2, out=2.8, tip=1.0, end=0.3)
    L(28, 29.8, -72, 15.6, 5.2, 2.2, out=2.2, tip=1.2, end=0.3)
    L(26, 29.5, 72, 14.0, 4.8, 2.0, out=2.2, tip=0.6, end=0.35)
    L(40, 29, 104, 9.0, 5.2, 2.2, out=2.2, tip=0.4, end=0.4)
    L(20, 30, -120, 14.0, 7.0, 2.2, out=1.8, tip=0.8, end=0.5)
    L(24, 30, 150, 14.0, 7.0, 2.2, out=1.8, tip=0.8, end=0.5)
    parts = hair + [ear("ear_l", hd, 1, 10.2, 2.9), nose(hd, real(8.0, 7.9), real(2.9, 3.5), real(3.4, 5.0), real(1.6, 2.3))]
    e = hd.point(92, 6.6, 1.0)
    parts.append(H.box("earring", (1.0, 1.6, 2.2), "gold", at=(e.x + 0.3, e.y, e.z), bevel=0.4, size=1.0))
    head = H.join("head", parts)
    slim([face, head], 0.82, 0.90)
    rows = [[82.0, 17.6, 12.0, 13.2, 0.4], [86.0, 18.2, 12.6, 14.0, 0.4], [92.0, 16.8, 11.6, 13.0, 0.3], [99.0, 13.4, 9.8, 9.8, 0], [104.5, 12.0, 9.2, 8.6, 0], [110.0, 13.2, 11.0, 9.0, 0],
            [115.5, 14.8, 13.2, 9.4, 0], [120.5, 15.2, 11.0, 9.4, 0], [125.0, 14.0, 8.4, 8.8, 0.2], [128.6, 9.8, 6.4, 7.4, 0.6], [131.0, 5.8, 5.0, 5.8, 1.0]]
    T = torso_fn(rows)
    bp = [H.tube("body", [H.ringz(83.0, 16.4, 11.0, 12.2, 0.4)] + [H.ringz(z, w, f, b, cy) for z, w, f, b, cy in rows], "cardigan", **dict(CLOTH, size=8.0))]
    bp.append(H.tube("neck", [H.ringz(124, 5.2, 4.8, 5.0, 0.8, n=10), H.ringz(130, 4.3, 4.0, 4.4, 0.8, n=10), H.ringz(138, 4.3, 4.0, 4.4, 0.8, n=10)], "skin", size=6.0, **dict(SKINP, crease=0.5)))
    bp.append(H.tube("seat", [H.ringz(75.5, 8.5, 6.6, 7.4), H.ringz(80.0, 15.0, 9.4, 11.0), H.ringz(88.0, 15.2, 9.8, 10.6)], "navy", **dict(CLOTH, size=8.0)))
    for sd in (-1, 1):
        bp.append(strip("edge%d" % sd, T, [(sd * 100, 130.2), (sd * 62, 127.6), (sd * 34, 122.0), (sd * 14, 115.5), (sd * 3.5, 110.0)], 1.35, 0.75, "edge"))
    bp.append(strip("front", T, [(0, 111.0), (0, 104.5), (0, 98), (0, 90), (0, 82.4)], 1.5, 0.7, "edge"))
    for z in (108.0, 101.5, 95.0, 88.5):
        q = T(0, z, 1.1)
        bp.append(H.lathe("button", [(1.0, 0), (1.0, 0.5), (0.5, 0.7)], "button", n=6, at=(q.x, q.y, q.z), rot=(90, 0, 0), size=1.0))
    bod = H.join("body", bp)
    allb, tree = [bod], [("root", (0, 0, 0), None), (bod, (0, 0, 88), "root")]
    legs(tree, allb, 8.2, 86, 47, 8,
         lambda sd, r: [H.tube("t", [r(44, 4.6, 4.8), r(47, 5.7, 5.9), r(56, 6.9, 7.1), r(68, 8.4, 8.8), r(80, 9.2, 9.8, 10.8), r(89, 7.6, 8.8, 9.8)], "navy", **dict(TROUSERS, size=6.0))],
         lambda sd, r: [H.tube("s", [r(9.6, 4.4, 4.6), r(8.8, 5.2, 5.6), r(20, 4.9, 4.9, 5.4), r(34, 5.3, 5.0, 6.4), r(47, 5.3, 5.6, 5.4), r(50, 4.2, 4.4)], "navy", **dict(TROUSERS, size=6.0)),
                        H.tube("ankle", [r(4, 3.0, 3.2), r(11, 3.0, 3.2)], "skin", size=4.0, **SKINP)],
         lambda sd: shoe("f", sd * 8.2, 0.4, [[6.0, 2.8, 1.2, 6.0], [5.0, 3.6, 1.2, 7.2], [1.6, 3.8, 1.2, 5.4], [-3.0, 3.9, 1.2, 4.8], [-9.0, 4.5, 1.2, 5.0], [-13.6, 4.2, 1.2, 4.2], [-16.6, 2.4, 1.2, 2.8]],
                         [[6.8, 3.0], [5.6, 4.0], [-3.0, 4.1], [-9.0, 4.9], [-14.2, 4.5], [-17.6, 2.6]], 1.9, ("shoe", "sole"), out=sd * 1.8))
    arms(tree, allb, 14.2, 122.5, 98.5, 76.5, 0.4,
         lambda sd, r: [H.tube("u", [r(95.6, 3.0, 3.1), r(98.6, 3.8, 3.9), r(106, 4.1, 4.4), r(116, 4.4, 5.0, -0.1), r(122, 4.3, 5.0, -0.4), r(125.6, 3.2, 4.0, -1.2), r(127.2, 1.6, 2.0, -2.4)], "cardigan", **dict(CLOTH, size=4.0, crease=0.1))],
         lambda sd, r: [H.tube("e", [r(77.2, 2.6, 2.9), r(80.4, 3.0, 3.3), r(90, 3.7, 3.9), r(98.6, 3.8, 3.9), r(101, 2.6, 2.8)], "cardigan", **dict(CLOTH, size=4.0, crease=0.1)),
                        H.tube("cuff", [r(77.4, 2.8, 3.0), r(76.6, 3.4, 3.7), r(80.4, 3.6, 3.9), r(81.0, 2.9, 3.2)], "edge", caps=(True, False), **dict(CLOTH, size=2.5))], 0.96, curl=0.8)
    tree += [(head, (0, 0.8, 134.0), "body"), (face, (0, 0.8, 134.0), "head"), ("head_top", (0, 0, 165), "head")]
    allb.append(head)

    def paint(S):
        S.ramp(S.is_("skin"), SKIN_MOM)
        S.ramp(S.is_("hair"), HAIR_MOM)
        hair_shine(S, hd, 22.5, 1.8, 0.4)
        c = S.is_("cardigan")
        S.ramp(c, MINT)
        ribs = c & (S.z < 86.5) & (np.abs(S.x) < 17.5) & (S.z > 80)
        S.ramp(ribs, MINT, dv=-0.09 + 0.05 * ((np.arctan2(S.x, S.y) * 14 % 2.0) < 1.0))
        vee = c & (S.y < -1.5) & (np.abs(S.x) < np.interp(S.z, [110, 115.5, 122, 127.6, 131], [0.2, 3.6, 7.0, 9.4, 10]))
        S.ramp(vee, CREAM)
        neckline = vee & (S.z > 123.8 + 0.03 * S.x ** 2)
        S.ramp(neckline, SKIN_MOM, dv=-0.17)                 # (it faces up to the lamps, so it's painted darker than the face)
        S.shade(vee & (np.abs(S.z - 123.4 - 0.03 * S.x ** 2) < 0.6), 0.86)
        S.ramp(S.is_("edge"), MINT, dv=-0.14)
        S.ramp(S.is_("button"), CREAM, dv=0.05)
        S.ramp(S.is_("gold"), "gold", dv=0.08)
        S.ramp(S.is_("navy"), NAVY)
        S.ramp(S.is_("shoe"), "leather")
        S.ramp(S.is_("sole"), "wood_dark", dv=-0.1)

    fd = {"eye": real((5.0, 12.3, 2.65, 2.95), (4.3, 13.1, 2.0, 1.45)), "iris_r": real(1.95, 1.08), "iris": ["#2a1218", "#5a2c1e", "#8a4c28", "#c08444"], "lash": "#1c0e1a", "lash_w": real(1.0, 0.62), "lashes": REAL < 1,
          "lid": real(0.66, 0.76), "tilt": real(0.16, 0.10), "look": real((0.1, 0.15), (0.0, 0.1)), "brow": real((17.3, 1.15, 0.9, 0.1), (16.3, 0.75, 0.6, -0.15)), "brow_up": real((0.4, -0.1), (0.1, 0.0)), "brow_col": HAIR_MOM,
          "mouth": real((0.1, 5.0, 2.4), (0.0, 4.7, 2.35)), "smile": real((0.9, 1.3), (0.4, 0.55)), "mouth_col": real_col(("#6a1f34", "#c0505a"), ("#6a2f34", "#a9564e")), "lips": True, "grin_deep": real(2.9, 2.1), "grin_eyes": "open",
          "blush": real(0.45, 0.2), "blush_col": "#c85a50", "socket": real(0.35, 0.5)}
    finish("mom", hd, face, fd, SKIN_MOM, allb, tree, paint)
    HAIR.update(rough_hair)


def dad():
    """Square: a big square jaw, broad shoulders, sturdy arms and boots. 180 cm"""
    H.reset()
    hd = Head(145.5, [
        [0.0, 6.6, 6.2, 3.4, -2.8, 3.0], [1.8, 9.6, 9.2, 6.4, -1.6, 3.0], [5.6, 11.8, 11.4, 10.4, -0.5, 2.8], [10.0, 13.2, 12.3, 12.8, 0, 2.6],
        [14.4, 13.6, 11.7, 13.8, 0, 2.6], [18.8, 13.6, 11.5, 14.2, 0, 2.6], [23.4, 13.0, 11.7, 14.0, 0, 2.5], [27.6, 11.2, 10.2, 12.4, 0, 2.4],
        [31.0, 7.8, 7.2, 8.8, 0, 2.2], [33.0, 3.6, 3.4, 4.2, 0, 2.0]])
    face = hd.build()
    edge = lambda a: float(np.interp(abs(a), [0, 40, 58, 72, 88, 104, 130, 180], [25.0, 25.5, 22, 15, 8.5, 9.0, 4, 2.5]))
    hair = [cap("hair", hd, edge, 1.3, "hair")]
    L = lambda *a, **k: hair.append(lock("lock%d" % len(hair), hd, "hair", *a, **k))
    # short sides, combed back
    for sd in (-1, 1):
        L(sd * 58, 25, sd * 96, 14.5, 4.6, 1.5, out=1.0, tip=1.2)
        L(sd * 62, 30, sd * 118, 19.0, 5.6, 1.7, out=1.4, tip=1.4)
        L(sd * 128, 28, sd * 134, 6.0, 6.0, 1.6, out=1.2, tip=0.8)
    L(180, 29, 180, 4.0, 6.6, 1.7, out=1.2, tip=0.8)
    # the quiff: big chunks up and over from the forehead
    V = Vector
    top = hd.z0
    def tuft(x0, x1, w, h, y0=-10.4):
        p = [V((x0, y0 + 0.6, top + 23.6)), V((x0 * 1.05 + (x1 - x0) * 0.2, y0 - 2.4, top + 28.0)), V((x0 + (x1 - x0) * 0.5, y0 - 0.6, top + 32.0 + h)), V((x0 + (x1 - x0) * 0.8, y0 + 6.0, top + 34.2 + h)), V((x1, y0 + 14.0, top + 33.6 + h * 0.4))]
        hair.append(H.limb("tuft%d" % len(hair), p, [(w * 0.75, 1.5), (w, 2.4), (w * 1.05, 2.7), (w * 0.9, 2.3), (w * 0.3, 0.7)], "hair", n=6, up=(0, -0.8, 0.6), p=1.8, flat=True, **dict(HAIR, size=3.5)))
    tuft(7.6, 5.0, 3.6, -1.6, -8.6)
    tuft(3.6, -0.4, 4.0, 0.6)
    tuft(-1.6, -5.4, 4.2, 1.0)
    tuft(-6.8, -10.0, 3.8, -1.4, -8.8)
    L(150, 32, 175, 21, 7.0, 2.0, out=2.4, tip=2.0)
    L(-150, 32, -170, 21, 7.0, 2.0, out=2.4, tip=2.0)
    parts = hair + [ear("ear_l", hd, 1, 11.4, 3.3), ear("ear_r", hd, -1, 11.4, 3.3), nose(hd, real(8.4, 8.4), real(3.9, 4.3), real(4.8, 5.8), real(2.4, 2.9))]
    head = H.join("head", parts)
    slim([face, head], 0.86, 0.92)
    rows = [[94.0, 15.8, 10.8, 11.0, 0], [98.0, 16.6, 12.0, 11.4, 0], [104.0, 17.2, 12.8, 11.6, 0], [113.0, 19.2, 13.0, 12.2, 0], [122.0, 21.6, 13.4, 12.8, 0], [130.0, 22.4, 12.2, 12.6, 0],
            [136.0, 20.6, 9.8, 11.2, 0.4], [140.6, 14.0, 7.8, 9.2, 0.8], [143.6, 8.0, 6.4, 7.4, 1.2]]
    T = torso_fn(rows)
    bp = [body("body", rows, "shirt", caps=(False, True), crease=0.45)]
    bp.append(H.tube("neck", [H.ringz(136, 7.4, 6.8, 7.4, 0.8, n=10), H.ringz(142, 6.8, 6.4, 7.0, 0.8, n=10), H.ringz(152, 6.6, 6.2, 6.8, 0.8, n=10)], "skin", size=6.0, **dict(SKINP, crease=0.5)))
    bp.append(H.tube("belt", [H.ringz(93.2, 16.2, 11.4, 11.6), H.ringz(93.2, 17.0, 12.2, 12.2), H.ringz(97.4, 17.0, 12.4, 12.2), H.ringz(97.4, 16.0, 11.4, 11.2)], "belt", caps=(False, False), **dict(CLOTH, size=2.5, kind="leather")))
    bp.append(H.box("buckle", (5.4, 1.4, 4.6), "steel", at=(0, -12.8, 95.3), bevel=0.7, size=1.5))
    bp.append(H.tube("seat", [H.ringz(78.5, 9.0, 7.4, 8.2), H.ringz(84.0, 15.6, 10.4, 11.4), H.ringz(90.0, 16.4, 11.4, 11.8), H.ringz(95.0, 16.2, 11.4, 11.4)], "jeans", **dict(CLOTH, size=8.0)))
    bp.append(strip("placket", T, [(0, 97.6), (0, 105), (0, 113), (0, 122), (0, 130), (0, 135.4)], 1.9, 0.6, "placket"))
    for z in (102.0, 110.0, 118.0, 126.0):
        q = T(0, z, 0.9)
        bp.append(H.lathe("button", [(0.95, 0), (0.95, 0.5), (0.5, 0.7)], "button", n=6, at=(q.x, q.y, q.z), rot=(90, 0, 0), size=1.0))
    # the collar: a band round the neck and two big points
    bp.append(H.tube("band", [H.ringz(139.6, 9.6, 7.6, 9.0, 1.0), H.ringz(145.4, 8.2, 7.2, 8.6, 1.2), H.ringz(145.6, 7.0, 6.2, 7.4, 1.2), H.ringz(140.6, 6.8, 6.0, 7.0, 1.2)], "collar", caps=(False, False), **dict(CLOTH, size=3.0)))
    for sd in (-1, 1):
        bp.append(H.slab("point", [(sd * 0.8, 3.2), (sd * 7.6, 4.4), (sd * 8.4, -0.6), (sd * 4.6, -6.0)][::sd], 1.3, "collar", at=(0, -7.7, 140.2), rot=(-24, 0, sd * 14), bevel=0.4, **dict(CLOTH, size=2.0)))
    bod = H.join("body", bp)
    allb, tree = [bod], [("root", (0, 0, 0), None), (bod, (0, 0, 92), "root")]
    legs(tree, allb, 8.8, 90, 49, 10,
         lambda sd, r: [H.tube("t", [r(45.5, 6.0, 6.2), r(49, 7.0, 7.2), r(60, 7.6, 8.0), r(74, 8.6, 9.4), r(84, 9.0, 10.2, 10.8), r(92, 7.4, 9.0, 9.8)], "jeans", **dict(TROUSERS, size=6.0))],
         lambda sd, r: [H.tube("s", [r(9.2, 5.6, 6.0), r(8.4, 7.2, 7.8), r(12.6, 7.3, 7.9), r(13.0, 6.5, 7.0), r(30, 6.6, 6.6, 7.4), r(49, 6.9, 7.1, 7.0), r(52.5, 5.4, 5.6)], "jeans", **dict(TROUSERS, size=6.0))],
         lambda sd: shoe("f", sd * 8.8, 0.6, [[8.8, 4.0, 2.4, 9.6], [7.4, 5.4, 2.4, 12.0], [1.4, 5.7, 2.4, 12.4], [-4.0, 5.8, 2.4, 9.8], [-10.6, 6.6, 2.4, 8.2], [-17.4, 6.4, 2.4, 7.4], [-21.6, 3.8, 2.4, 5.0]],
                         [[9.8, 4.4], [8.4, 6.0], [-4.0, 6.1], [-11.0, 7.2], [-18.4, 6.9], [-22.8, 4.4]], 3.4, ("boot", "sole"), out=sd * 2.4))
    arms(tree, allb, 21.0, 133.0, 107.0, 82.5, 0.4,
         lambda sd, r: [H.tube("u", [r(108.4, 5.6, 5.9), r(116, 6.2, 6.6), r(125, 6.6, 7.4, -0.2), r(132, 6.2, 7.4, -0.8), r(136.6, 4.6, 6.0, -2.0), r(139.0, 2.4, 3.4, -4.0)], "sleeve", caps=(False, True), **dict(CLOTH, size=5.0, crease=0.3)),
                        H.tube("roll", [r(107.6, 4.9, 5.1), r(106.8, 6.5, 6.8), r(111.6, 6.8, 7.1), r(112.2, 6.0, 6.3)], "roll", caps=(True, False), **dict(CLOTH, size=3.0)),
                        H.tube("el", [r(103.6, 3.9, 4.1), r(107, 4.8, 5.0), r(110, 4.8, 5.0)], "skin", size=4.0, **SKINP)],
         lambda sd, r: [H.tube("e", [r(81.6, 3.2, 3.8), r(85.4, 3.5, 4.0), r(97.0, 5.1, 5.4, 0.1), r(103.0, 5.2, 5.5, 0.1), r(107.4, 4.7, 4.9), r(110.4, 3.4, 3.6)], "skin", size=4.0, **SKINP)], real(1.24, 1.12))
    tree += [(head, (0, 0.8, 147.0), "body"), (face, (0, 0.8, 147.0), "head"), ("head_top", (0, 0, 181), "head")]
    allb.append(head)

    def paint(S):
        S.ramp(S.is_("skin"), SKIN_DAD)
        S.ramp(S.is_("hair"), HAIR_DAD)
        hair_shine(S, hd, 30.0, 2.4, 0.3)
        # the check: wide darker bands both ways, dark where they cross, and a thin light line between
        sh = S.is_("shirt", "sleeve", "roll", "placket", "collar")
        ang = np.arctan2(S.y - 0.4, np.abs(S.x) - 21.0) * 6.6
        across = np.where(S.is_("sleeve", "roll"), ang, np.where(np.abs(S.x) > 16.5, S.y + 1.0, S.x + 1.6))
        a, b = across % 7.4 < 3.0, S.z % 7.4 < 3.0
        S.ramp(sh, CHECK, dv=-0.15 * a - 0.15 * b + 0.03)
        S.flat(sh & ((np.abs(across % 7.4 - 5.2) < 0.42) | (np.abs(S.z % 7.4 - 5.2) < 0.42)), "#f7c08a", 0.33)
        S.ramp(S.is_("collar", "roll", "placket"), CHECK, dv=0.04 - 0.12 * (S.z % 7.4 < 3.0))
        q = S.is_("shirt") & (S.y < 0) & (np.abs(S.x - 11.2) < 4.6) & (np.abs(S.z - 121.0) < 5.2)
        S.shade(q & ((np.abs(S.x - 11.2) > 3.9) | (S.z < 116.6) | (np.abs(S.z - 123.4) < 0.5)), 0.7)
        S.ramp(S.is_("button"), CREAM, dv=0.05)
        S.ramp(S.is_("belt"), "leather", dv=-0.05)
        S.ramp(S.is_("steel"), "brass", dv=0.05)
        j = S.is_("jeans")
        S.ramp(j, "denim", dv=0.05)
        S.ramp(j & (S.z < 12.8), "denim", dv=0.24)
        S.ramp(j & (S.y < -5) & (np.hypot(np.abs(S.x) - 8.8, (S.z - 52) / 1.9) < 4.4), "denim", dv=0.14)
        S.flat(j & (S.z > 40) & (np.abs(np.hypot(np.abs(S.x) - 17.0, S.z - 93.0) - 7.4) < 0.5) & (S.y < 0), "#d9a45a", 0.8)
        S.ramp(S.is_("boot"), BROWN)
        S.flat(S.is_("boot") & (np.abs(np.abs(S.x) - 9.0) < 2.7) & (S.y < -0.4) & (S.y > -9) & ((S.y % 2.8) < 1.0), "#e6c89a")
        S.ramp(S.is_("sole"), "wood_dark", dv=-0.12)

    fd = {"eye": real((5.2, 13.6, 2.4, 2.6), (4.7, 14.4, 1.95, 1.3)), "iris_r": real(1.75, 1.0), "iris": ["#1d3326", "#3d6a3e", "#5f9450", "#a6cb72"], "lash": "#2c1822", "lash_w": real(0.95, 0.6),
          "lid": real(0.66, 0.72), "tilt": -0.04, "look": real((-0.1, 0.1), (0.0, 0.05)), "brow": real((18.2, 1.85, 0.8, -0.3), (17.2, 1.2, 0.45, -0.4)), "brow_up": real((0.0, 0.8), (0.0, 0.15)), "brow_col": ["#5a3426", "#7a4a2c", "#a06a38"],
          "mouth": real((0.2, 4.6, 3.1), (0.1, 4.7, 2.8)), "smile": real((0.8, 1.5), (0.35, 0.5)), "mouth_col": real_col(("#7a3034", "#c87a66"), ("#7d4238", "#b8705a")), "grin_deep": real(3.4, 2.3), "grin_eyes": "arc" if REAL == 0 else "open",
          "blush": real(0.35, 0.15), "blush_col": "#e0705a", "socket": real(0.3, 0.5), "stubble": real(6.4, 7.4), "stubble_col": "#8a5a4a"}
    finish("dad", hd, face, fd, SKIN_DAD, allb, tree, paint)


if __name__ == "__main__":
    who = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["kid", "mom", "dad"]
    for w in who:
        {"kid": kid, "mom": mom, "dad": dad}[w]()
