"""Turns build.py's passes into the title screen's pixel art: godot/ui/art/title_<time>_<sky|clouds|land>.png

For every finished pixel: vote on which thing it is (so edges stay crisp, never blended), work out how light it is
at that time of day, add the paint (planks, shingles, straw, grass), pick a colour from that thing's short ramp,
then draw outlines round the things that matter and stamp the small hand-drawn bits (eye, flowers, hens).
Needs Pillow and numpy (PYTHON=/path/to/python build.sh picks which Python to use). Colours to play with are all in the PAINT section.
"""
import json
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.environ.get("TITLE_WORK", "/tmp/title_scene")
OUT = os.path.join(HERE, "..", "..", "godot", "ui", "art")
W, H, S = 640, 360, 4
FPX, HORIZON, EYE = 1000.0, 186.0, 300.0
TIMES = ("day", "night", "dawn", "dusk")

BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16 - 0.5
DITHER = np.tile(BAYER, (H // 4, W // 4))
YY, XX = np.mgrid[0:H, 0:W]


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


# ---------------------------------------------------------------- PAINT

# daylight ramps, dark (cool) to light (warm)
RAMPS = {
    "red":    ["#4f1638", "#821d3a", "#b82a35", "#dc4137", "#f26a48"],
    "white":  ["#5f5a8a", "#978fb8", "#cfc4d4", "#fff4dc"],
    "roof":   ["#352b58", "#4b437a", "#66639c", "#8b90c0", "#b4bfdc"],
    "grass":  ["#1d5a4c", "#2c7c48", "#55a53f", "#7cbf3f", "#aeda4b"],
    "grass1": ["#1f6655", "#2f8850", "#4fa84a", "#7bc24c", "#a5d85c"],
    "grass2": ["#2f7f70", "#439a68", "#62b364", "#8bcb6c"],
    "grass3": ["#4595a0", "#5dae9c", "#7cc49a"],
    "leaf":   ["#174648", "#1f6146", "#348540", "#66ad3c", "#a8d448"],
    "dirt":   ["#8a5048", "#b87a54", "#dba66c", "#f5d093"],
    "straw":  ["#7d422f", "#c07c2e", "#ecb23a", "#ffe071"],
    "wood":   ["#452338", "#733d38", "#a6643f", "#d3985c"],
    "coat":   ["#4a1830", "#7c2a2a", "#ac4526", "#d86c2e", "#f49a4c"],
    "mane":   ["#7d422f", "#c98a3e", "#f4c763", "#fff0b0"],
    "muzzle": ["#6d3a4c", "#a8646a", "#d9968c"],
    "plum":   ["#2b1a3c", "#472a50", "#6c4062", "#9a6276"],
    "teal":   ["#1b4f63", "#2f938d", "#86dcb8"],
    "metal":  ["#5f6b9c", "#92a3c8", "#c6d3e2", "#f3f4ea"],
    "blue1":  ["#4d8fb0", "#62a6bd", "#7dbcc6"],
    "blue2":  ["#7fb4da", "#98c8e4"],
    "gold":   ["#8a4a2a", "#e0982c", "#ffd95c", "#fff6bb"],
    "flame":  ["#f0a030", "#ffd95c", "#fff6bb"],
    "glass":  ["#2b2f5c", "#3f5688", "#86b8d8"],
    "water":  ["#2f6fa8", "#6fb8dc", "#d8f2f0"],
    "iron":   ["#2b2440", "#4a4262", "#857ea0"],
    "stone":  ["#4f4a78", "#7a7499", "#a89fb4", "#d3c8cc"],
}
# where tinting the daylight colours isn't enough, the colours picked by hand
PICKED = {
    ("night", "coat"):  ["#2c1638", "#4f2248", "#7e3749", "#b25c48", "#dc9562"],
    ("night", "mane"):  ["#4a3560", "#8a6a74", "#c9a87e", "#f0dfb0"],
    ("night", "straw"): ["#43325a", "#76605f", "#ab9064", "#dcc682"],
    ("night", "dirt"):  ["#3a3563", "#554e7e", "#746b96", "#9a90ae"],
    ("night", "grass"): ["#123050", "#1a4660", "#2a686c", "#377a72", "#64a886"],
    ("night", "leaf"):  ["#0f2348", "#163a58", "#205464", "#34746c", "#62a084"],
    ("dusk", "grass"):  ["#38305a", "#55684c", "#75854a", "#a19e48", "#e6c456"],
    ("dusk", "leaf"):   ["#33324f", "#45584c", "#687c48", "#a49c46", "#ecc85a"],
    ("dawn", "grass"):  ["#2a5560", "#3c7d5a", "#78aa56", "#9dc05c", "#e2e084"],
    ("night", "white"): ["#2c3476", "#5064b0", "#93a8dc", "#dfe8f8"],
    ("night", "muzzle"): ["#3c2a58", "#6a4a72", "#93708c"],
    ("night", "blue1"): ["#223a72", "#29457f", "#31528c"],
    ("night", "blue2"): ["#33508a", "#3b5a94"],
    ("night", "red"):   ["#2a1040", "#4a1844", "#74264c", "#a03a52", "#c85a5e"],
    ("night", "metal"): ["#2e3c80", "#4a60a4", "#7088c0", "#b0c0e4"],
    ("night", "iron"):  ["#36438a", "#5464a6", "#8a9acc"],
    ("night", "grass1"): ["#14364f", "#1c4c5e", "#255f68", "#33726e", "#4f8c7a"],
    ("dusk", "straw"):  ["#7a3a3c", "#bb6a34", "#ee9c3e", "#ffd068"],
    ("night", "wood"):  ["#2a1c48", "#4a3258", "#785064", "#a87a70"],
    ("warm", "grass"):  ["#2f3a48", "#56603e", "#8a8440", "#bca04a", "#e4c866"],
}
# which ramp each thing wears, and how much lighter or darker than plain it sits
WEAR = {
    "meadow": ("grass", 0.0), "hill1": ("grass1", 0.02), "hill2": ("grass2", 0), "hill3": ("grass3", 0), "blue1": ("blue1", 0), "blue2": ("blue2", 0), "plank": ("red", 0.02), "side": ("red", 0.10), "stone": ("stone", 0),
    "inner": ("plum", 0.0), "strawfloor": ("straw", -0.05), "beam": ("wood", 0), "bale": ("straw", 0.05), "trim": ("white", 0.14), "doorleaf": ("red", -0.06),
    "iron": ("iron", 0), "rope": ("straw", 0.05), "gold": ("gold", 0.10), "roof": ("roof", 0), "roofcap": ("roof", 0.15), "louvre": ("plum", 0.1),
    "roof2": ("roof", 0), "glass": ("glass", 0), "teal": ("teal", 0), "flame": ("flame", 0), "trough": ("wood", 0.1), "water": ("water", 0.1),
    "silo": ("metal", 0), "silohoop": ("metal", -0.25), "dome": ("roof", 0.1), "mill": ("metal", -0.15), "vane": ("metal", 0.1), "red": ("red", 0.05),
    "coat": ("coat", 0.11), "muzzle": ("muzzle", 0), "blaze": ("white", 0.3), "sock": ("white", 0.18), "hoof": ("plum", 0.15), "ear": ("coat", 0),
    "mane": ("mane", 0.05), "tail": ("mane", 0.05), "fence": ("white", 0.26), "trunk": ("wood", -0.05), "leaf": ("leaf", 0),
}
# each time of day: how strong the sky's and the sun's light are, and what they do to a colour in shadow and in light
LIGHT = {
    "day":   dict(sky=0.36, sun=0.62, lamp=0.12, dark=(1, 1, 1), light=(1, 1, 1), sat=1.0, haze="#a9d6ea", hz=0.10),
    "night": dict(sky=0.30, sun=0.52, lamp=1.0, dark=(0.36, 0.40, 0.66), light=(0.50, 0.66, 0.90), add=(0.0, 0.015, 0.10), ground=0.04, sat=1.05, haze="#2f4a8c", hz=0.35),
    "dawn":  dict(sky=0.40, sun=0.72, lamp=0.30, dark=(0.84, 0.74, 1.02), light=(1.06, 0.90, 0.82), ground=0.08, sat=0.98, haze="#f7b7b0", hz=0.38),
    "dusk":  dict(sky=0.30, sun=0.80, lamp=0.75, dark=(0.70, 0.50, 0.72), light=(1.10, 0.78, 0.50), add=(0.05, 0.0, 0.06), ground=0.12, sat=1.05, haze="#e8785c", hz=0.38),
}
WARM = dict(dark=(0.80, 0.52, 0.62), light=(1.06, 0.93, 0.70))        # what lamplight does to a colour
LAND_COLOURS = 48

# sky colours top to bottom, and the disc in it: (x, y, radius)
SKY = {
    "day":   dict(bands=["#2f7fd6", "#3f93e2", "#57a8ea", "#75bdf0", "#97d0f3", "#b9e1f3", "#d8eeee", "#f3f5e0"], reach=200),
    "night": dict(bands=["#141a4c", "#1a2560", "#213374", "#2a4488", "#36599b", "#4871ab", "#6089b6"], reach=190,
                  disc=(338, 58, 15), disc_cols=["#fff8dc", "#e6e2d0", "#b9c3dc"], halo="#3d5c9e", stars=["#fff8dc", "#9fb8e6"]),
    "dawn":  dict(bands=["#5b6fc0", "#7d80cc", "#a48fd0", "#cb9fcc", "#eab0bf", "#fbc3ac", "#ffd9a0", "#ffecb0"], reach=182,
                  disc=(214, 146, 22), disc_cols=["#fffbe0", "#fff3b8"], halo="#fff3c4"),
    "dusk":  dict(bands=["#3b2a6e", "#5a3380", "#85408a", "#b34e84", "#db6272", "#f37f5c", "#fda352", "#ffc862"], reach=182,
                  disc=(336, 138, 24), disc_cols=["#fff6bb", "#ffe684"], halo="#ffd878"),
}
CLOUDS = {      # shadow to light, and where the light comes from (right, up, toward us)
    "day":   (["#93b4de", "#b9d0ec", "#dfe9f4", "#fffaf0"], (-0.55, 0.75, 0.45)),
    "night": (["#26376f", "#324a86", "#46639d", "#6f8cbc"], (0.10, 0.85, 0.35)),
    "dawn":  (["#a582c0", "#d795b8", "#f8b6a8", "#ffe2b4"], (-0.35, -0.35, 0.80)),
    "dusk":  (["#6a3a80", "#a34a80", "#e0686a", "#ffab62"], (0.05, -0.75, 0.55)),
}

# ---------------------------------------------------------------- reading the passes

INFO = json.load(open(os.path.join(WORK, "info.json")))
TAG = INFO["tags"]
GROUP = {n: i + 1 for i, n in enumerate(INFO["groups"])}
SPOT = INFO["spots"]


def blocks(a):
    """(H*S, W*S, ...) to (H, W, S*S, ...)"""
    a = a.reshape(H, S, W, S, *a.shape[2:])
    return np.moveaxis(a, 1, 2).reshape(H, W, S * S, *a.shape[4:])


def load(n):
    return np.load(os.path.join(WORK, n + ".npy")).astype(np.float32)


def noise(a, b, seed=0):
    r = np.random.RandomState(seed).rand(64, 64)
    ai, bi = np.floor(a).astype(int), np.floor(b).astype(int)
    fa, fb = a - ai, b - bi
    fa, fb = fa * fa * (3 - 2 * fa), fb * fb * (3 - 2 * fb)
    g = lambda i, j: r[i % 64, j % 64]
    return (g(ai, bi) * (1 - fa) + g(ai + 1, bi) * fa) * (1 - fb) + (g(ai, bi + 1) * (1 - fa) + g(ai + 1, bi + 1) * fa) * fb


def hash2(i, j, seed=0):
    r = np.random.RandomState(seed + 100).rand(97, 89)
    return r[np.asarray(i).astype(int) % 97, np.asarray(j).astype(int) % 89]


class Scene:
    pass


def read():
    """Vote for what each finished pixel is, and average the light over just that thing"""
    q = Scene()
    ids = blocks(load("id"))
    tag = np.rint(ids[..., 0]).astype(int)
    grp = np.rint(ids[..., 1]).astype(int)
    dep = ids[..., 2]
    tag[ids[..., 3] < 0.5] = 0
    grp[tag == 0] = 0
    # thin things would lose every vote: give them a louder voice
    loud = np.ones(max(TAG.values()) + 1)
    for n, k in {"mill": 2.6, "vane": 1.5, "iron": 1.9, "rope": 2.2, "trim": 1.25, "fence": 1.35, "silohoop": 1.2, "ear": 1.3, "beam": 1.2}.items():
        loud[TAG[n]] = k
    key = grp * 100 + tag
    vote = np.zeros(key.shape)
    for k in range(S * S):
        vote += (key == key[..., k:k + 1]) * 1.0
    vote *= loud[tag]
    win = vote.argmax(-1)[..., None]
    q.tag = np.take_along_axis(tag, win, -1)[..., 0]
    q.grp = np.take_along_axis(grp, win, -1)[..., 0]
    same = (key == np.take_along_axis(key, win, -1)).astype(np.float32)
    n = same.sum(-1)
    avg = lambda a: (a * same).sum(-1) / n
    q.dep = avg(dep) * 100                     # cm
    lp = blocks(load("lp")) * 100
    q.lp = [avg(lp[..., i]) for i in range(3)]
    nor = blocks(load("nor"))
    q.nor = [avg(nor[..., i]) for i in range(3)]
    for p in ("sky", "sun_day", "sun_night", "sun_dawn", "sun_dusk", "lamp_door", "lamp_lantern"):
        setattr(q, p, calm(avg(blocks(load(p)[..., 0])), q.grp * 100 + q.tag))
    q.on = q.tag > 0
    f = is_(q, "fence")
    for p in ("sun_day", "sun_night", "sun_dawn", "sun_dusk"):
        a = getattr(q, p)
        for _ in range(3):
            a = np.where(f, calm(a, q.tag), a)
        setattr(q, p, a)
    return q


def calm(a, key):
    """Average the light with its neighbours on the same thing, so a shadow's edge isn't speckled"""
    a = np.nan_to_num(a)
    tot, n = a * 2, np.full(a.shape, 2.0)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            if dx or dy:
                m = shift(key, dx, dy, -1) == key
                tot += shift(a, dx, dy) * m
                n += m
    return tot / n


def tidy(level, key):
    """A lone pixel whose neighbours all agree on another shade joins them"""
    nb = [np.where(shift(key, dx, dy, -1) == key, shift(level, dx, dy, -1), -1) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    out = level.copy()
    for k in range(6):
        votes = sum((b == k) * 1 for b in nb)
        has = sum((b >= 0) * 1 for b in nb)
        m = (level != k) & (votes >= 3) & (votes >= has - 1) & ~sum((b == level) for b in nb).astype(bool)
        out[m] = k
    return out


def is_(q, *names):
    return np.isin(q.tag, [TAG[n] for n in names if n in TAG])


def shift(a, dx, dy, fill=0):
    """The neighbour dx to the right and dy down of every pixel"""
    b = np.full_like(a, fill)
    ys, yd = slice(max(dy, 0), H + min(dy, 0)), slice(max(-dy, 0), H + min(-dy, 0))
    xs, xd = slice(max(dx, 0), W + min(dx, 0)), slice(max(-dx, 0), W + min(-dx, 0))
    b[yd, xd] = a[ys, xs]
    return b


def groove(cell, where, dx=1, dy=0):
    """The last pixel of every board, row or brick: where the next pixel belongs to another one"""
    return where & shift(where, dx, dy, False) & (cell != shift(cell, dx, dy))


# ---------------------------------------------------------------- the paint on each thing

LANE = [(1400, 120), (1720, 205), (2000, 320), (2300, 425), (2700, 530), (3200, 605), (3800, 655), (4500, 690), (5200, 715), (5700, 740), (6000, 790), (6400, 800)]   # (how far, x) in cm


def lane_x(y):
    return np.interp(y, [a for a, _ in LANE], [b for _, b in LANE])


def paint(q, t):
    """How much lighter or darker the paint itself makes each pixel (dv), and changes of ramp (as_)"""
    x, y, z = q.lp
    dv = np.zeros((H, W))
    as_ = {}
    soft = np.zeros((H, W), bool)          # big soft slopes: these may dither
    barn = q.grp == GROUP["barn"]

    m = is_(q, "plank")
    c = np.floor((x + 1000) / 36)
    dv[m] += (hash2(c, 0 * c, 1)[m] - 0.5) * 0.16
    dv[groove(c, m)] -= 0.20
    m = is_(q, "doorleaf")
    c = np.floor((x + 1000) / 37)
    dv[groove(c, m)] -= 0.18
    m = is_(q, "side")
    c = np.floor(y / 62)
    dv[m] += (hash2(c, 0 * c, 2)[m] - 0.5) * 0.12
    dv[groove(c, m)] -= 0.18
    m = is_(q, "inner")
    c = np.floor((x + 1000) / 46)
    dv[groove(c, m)] -= 0.16

    m = is_(q, "roof") & barn
    up = np.where(np.abs(x) > 303, (z - 340) / 0.93, 430 + (300 - np.abs(x)) / 0.86)
    row = np.floor(up / 46)
    dv[groove(row, m, 0, 1)] -= 0.17
    col = np.floor(y / 74 + 0.5 * (row % 2))
    dv[m] += (hash2(row, col, 3)[m] > 0.80) * 0.13 - (hash2(row, col, 4)[m] > 0.86) * 0.12

    m = is_(q, "stone")
    row = np.floor(z / 21)
    col = np.floor((x + y + 1000) / 44 + 0.5 * (row % 2))
    dv[m] += (hash2(row, col, 5)[m] - 0.5) * 0.42

    m = is_(q, "bale")
    c = hash2(XX // 3 + YY * 7, YY, 6)
    dv[m] += (c[m] > 0.80) * 0.16 - (c[m] < 0.17) * 0.20
    m = is_(q, "strawfloor")
    dv[m] += (c[m] > 0.7) * 0.14 - (c[m] < 0.2) * 0.16

    # locks of hair
    m = is_(q, "mane")
    dv[groove(np.floor((x - 0.45 * z) / 10.5), m)] -= 0.24
    m = is_(q, "tail")
    dv[groove(np.floor((x + 0.05 * z) / 7.5), m)] -= 0.20

    m = is_(q, "silo")
    ang = np.floor(np.degrees(np.arctan2(y, x)) / 18)
    row = np.floor(z / 90)
    dv[m] += (hash2(row, ang, 7)[m] > 0.82) * -0.13

    m = is_(q, "leaf")
    n = noise(XX / 3.1 + q.grp * 9, YY / 2.3, 8)
    dv[m] += (n[m] - 0.5) * 0.36

    # the meadow: broad light and dark patches lying flat on the ground, then the lane with its two wheel tracks
    calm = np.clip((XX - 150) / 200.0, 0.5, 1)
    for name, k, a, b in (("meadow", 0.40, 520, 620), ("hill1", 0.30, 900, 700), ("hill2", 0.24, 1700, 1500), ("hill3", 0.2, 3000, 2600)):
        m = is_(q, name)
        if name != "meadow":
            soft |= m
        n = noise(x / a + 40, y / b + 40, 9) * 0.65 + noise(x / a * 3 + 40, y / b * 2.7 + 40, 10) * 0.35
        dv[m] += ((n - 0.5) * k * calm)[m]
    m = is_(q, "meadow")
    dv[m] += (((noise(XX / 1.7 + 40, YY / 4.5, 14) - 0.5) * 0.13) * np.interp(YY, [215, 280], [0.2, 1]))[m]     # patches end in blades of grass
    dv[m] += np.interp(YY, [205, 250, 300, 360], [0.05, 0.03, -0.02, -0.10])[m] + LIGHT[t].get("ground", 0)
    off = np.abs(x - lane_x(y))
    wob = noise(y / 140, x * 0 + 3, 11) - 0.5
    lane = m & (y < 6500) & (off < 122 + 34 * wob + 40 * np.clip((y - 5300) / 700, 0, 1))
    as_["dirt"] = lane
    dv[lane] = ((noise(x / 70 + 40, y / 190, 12) - 0.5) * 0.20 + 0.04 - 0.21 * (np.abs(off - 64) < 21 + 14 * wob))[lane]
    mid = lane & (off < 15 + 22 * (noise(y / 70, x * 0 + 9, 13) - 0.5)) & (y < 5200)
    as_["grass"] = mid
    dv[mid] = -0.08
    edge = m & ~lane & (y < 6500) & (off < 146 + 34 * wob)
    dv[edge] -= 0.13
    return dv, as_, soft, lane


# ---------------------------------------------------------------- colours at a time of day

def graded(ramp, t, warm=False):
    L = dict(LIGHT[t])
    if warm:
        L.update(WARM)
    t_ = "warm" if warm else t
    if (t_, ramp) in PICKED:
        return np.array([rgb(c) for c in PICKED[t_, ramp]])
    if ramp == "flame":                         # fire makes its own light
        return np.array([rgb(c) for c in RAMPS[ramp]])
    cols = np.array([rgb(c) for c in RAMPS[ramp]])
    k = np.linspace(0, 1, len(cols))[:, None]
    tint = np.array(L["dark"]) * (1 - k) + np.array(L["light"]) * k
    g = cols.mean(1, keepdims=True)
    cols = g + (cols - g) * L["sat"]
    add = 0 if warm else np.array(L.get("add", (0, 0, 0)))
    return np.clip(cols * tint + add, 0, 1)


def lab(c):
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    m = c @ np.array([[0.4122, 0.2119, 0.0883], [0.5363, 0.6807, 0.2817], [0.0514, 0.1074, 0.6300]])
    m = np.cbrt(m)
    return m @ np.array([[0.2105, 1.9780, 0.0259], [0.7936, -2.4286, 0.7828], [-0.0041, 0.4506, -0.8087]])


def limit(img, on, most):
    """Merge the closest colours until only `most` are left"""
    px = np.rint(img[on] * 255).astype(int)
    cols, idx, cnt = np.unique(px, axis=0, return_inverse=True, return_counts=True)
    idx = idx.ravel()
    to = np.arange(len(cols))
    L = lab(cols / 255.0) * np.array([1, 1.4, 1.4])
    cnt = cnt.astype(float)
    live = list(range(len(cols)))
    while len(live) > most:
        a = L[live]
        d = ((a[:, None] - a[None]) ** 2).sum(-1)
        c = np.minimum.outer(cnt[live], cnt[live]) ** 0.35
        d = d * c
        np.fill_diagonal(d, 1e9)
        i, j = np.unravel_index(d.argmin(), d.shape)
        i, j = live[i], live[j]
        if cnt[i] < cnt[j]:
            i, j = j, i
        to[to == j] = i
        cnt[i] += cnt[j]
        live.remove(j)
    out = img.copy()
    out[on] = cols[to[idx]] / 255.0
    return out, len(live)


def land(q, t):
    L = LIGHT[t]
    dv, as_, soft, lane = paint(q, t)
    inside = is_(q, "inner", "strawfloor") | (is_(q, "beam", "bale") & (q.grp == GROUP["barn"]) & (q.lp[1] > 20))
    lamp = L["lamp"] * (q.lamp_door + 1.2 * q.lamp_lantern)
    lamp = np.where(inside, np.maximum(L["lamp"], 0.8) * q.lamp_door * 0.9, lamp)
    lamp = 1 - np.exp(-1.1 * lamp)
    base = L["sky"] * q.sky + L["sun"] * getattr(q, "sun_" + t)
    ground = is_(q, "meadow")
    lamp[ground] = np.clip(lamp[ground] * 1.7, 0, 0.75)
    # light spills out of the open door and runs down the lane
    wx, wy = q.lp[0] - 790, q.lp[1] - 6000
    along, across = -(wx * 0.10 + wy * 0.995), wx * 0.995 - wy * 0.10
    spill = np.exp(-(np.maximum(along, 0) / 2700) ** 2) * np.exp(-(across / (170 + 0.04 * np.maximum(along, 0))) ** 4) * (along > -60)
    lamp = np.where(ground, np.maximum(lamp, 0.85 * L["lamp"] * spill), lamp)
    need = 0.24 + 0.45 * base + np.where(ground, DITHER * 0.16, 0)
    warm = lamp > need
    v = base + lamp * 0.9 + dv
    fade = warm & ~inside & (L["lamp"] > 0.5)         # lamplight dies away in steps, not at a hard bright edge
    v[fade] = np.maximum(base, 0.32 + 1.05 * (lamp - need))[fade] + dv[fade]
    img = np.zeros((H, W, 3))
    level = np.zeros((H, W), int)
    ramp_of = np.empty((H, W), object)
    for name, (ramp, off) in WEAR.items():
        ramp_of[is_(q, name)] = ramp
        v[is_(q, name)] += off
    for ramp, m in as_.items():
        ramp_of[m] = ramp
    v[is_(q, "flame")] = 0.9
    glass = is_(q, "glass")
    if L["lamp"] > 0.5:
        ramp_of[glass] = "flame"
        v[glass] = 0.45
        warm |= glass
    else:
        v[glass] = 0.25 + 0.55 * (((XX + YY)[glass] % 9) < 2)
    soft_ = soft & ~np.isin(ramp_of, ["dirt", "grass"])
    far = np.clip((q.dep - 9000) / 40000, 0, 1) * L["hz"] * 1.6
    haze = rgb(L["haze"])
    for ramp in RAMPS:
        n = len(RAMPS[ramp])
        for w in (False, True):
            m = q.on & (ramp_of == ramp) & (warm == w)
            if not m.any():
                continue
            i = np.floor(np.clip(v + np.where(soft_, DITHER * 0.42 / n, 0), 0, 0.999) * n).astype(int)
            level[m] = i[m]
    level = np.where(soft_, level, tidy(level, q.grp * 100 + q.tag))
    for ramp in RAMPS:
        for w in (False, True):
            m = q.on & (ramp_of == ramp) & (warm == w)
            if m.any():
                img[m] = graded(ramp, t, w)[level[m]]
    # outlines: a dark edge where one thing stands in front of another
    def darker(m, by):
        for ramp in RAMPS:
            for w in (False, True):
                k = m & (ramp_of == ramp) & (warm == w)
                if k.any():
                    img[k] = graded(ramp, t, w)[np.maximum(level[k] - by, 0)]
    focal = np.isin(q.grp, [GROUP[g] for g in ("barn", "horse", "bales", "trough", "bucket", "silo")]) & ~is_(q, "flame")
    d = np.where(q.on, q.dep, 1e7)
    for dx, dy, by in ((-1, 0, 1), (0, -1, 1), (1, 0, 9), (0, 1, 9)):
        nd = shift(d, dx, dy, 1e7)
        edge = focal & (shift(q.grp, dx, dy) != q.grp) & (nd > d + 20)
        darker(edge, by)
    horse = q.grp == GROUP["horse"]
    for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        edge = horse & shift(horse, dx, dy, False) & (shift(d, dx, dy, 1e7) < d - 14)
        darker(edge, 9)
    # distance: far things fade into the sky's colour
    steps = np.rint(far * 6) / 6
    img = img * (1 - steps[..., None]) + haze * steps[..., None]
    return img


# ---------------------------------------------------------------- sky and clouds

def sky(t):
    K = SKY[t]
    cols = np.array([rgb(c) for c in K["bands"]])
    n = len(cols)
    p = np.clip(YY / K["reach"], 0, 0.9999) ** 1.05 * n
    if "disc" in K and t != "night":            # the glow gathers round a low sun
        x, y, r = K["disc"]
        d = np.hypot((XX - x) / 1.9, YY - y)
        p = p + 1.7 * np.exp(-(d / 70) ** 2)
    i = np.clip(np.floor(p + DITHER * 0.62), 0, n - 1).astype(int)
    img = cols[i]
    if "stars" in K:
        rng = np.random.RandomState(12)
        for k in range(120):
            sx, sy = rng.randint(4, W - 4), int(rng.rand() ** 1.4 * 150) + 3
            if np.hypot(sx - K["disc"][0], sy - K["disc"][1]) < 34:
                continue
            c = rgb(K["stars"][0 if k % 3 == 0 else 1])
            img[sy, sx] = c
            if k % 15 == 0:
                for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    img[sy + b, sx + a] = rgb(K["stars"][1])
    if "disc" in K:
        x, y, r = K["disc"]
        d = np.hypot(XX - x + 0.5, YY - y + 0.5)
        if t == "night":
            h = d < r * 1.75 + DITHER * 9
            img[h] = rgb(K["halo"])
        else:
            img[d < r * 1.35 + DITHER * 5] = rgb(K["halo"])
        c = [rgb(k) for k in K["disc_cols"]]
        img[d < r] = c[0]
        if t == "night":
            img[(d < r) & (np.hypot(XX - x + 5, YY - y + 4) > r)] = c[1]
            for cx, cy, cr in ((-4, -3, 3.6), (5, 4, 2.7), (4, -7, 1.9), (-5, 6, 1.9)):
                img[np.hypot(XX - x - cx + 0.5, YY - y - cy + 0.5) < cr] = c[1]
        else:
            img[(d < r) & (d > r - 3)] = c[1]
    return img


# one cloud: puffs (x, y, radius) round its middle, flat along the bottom
CUMULUS = [
    [(-34, 0, 12), (-20, -7, 16), (0, -14, 21), (20, -8, 17), (36, 0, 12), (8, -1, 17), (-10, 0, 15)],
    [(-22, 0, 9), (-10, -6, 12), (6, -9, 14), (20, -2, 10), (4, 0, 12)],
    [(-46, 0, 10), (-32, -6, 14), (-14, -16, 19), (8, -21, 23), (28, -11, 18), (46, -3, 13), (0, -2, 19), (-22, -1, 14), (24, 0, 14)],
    [(-13, 0, 6), (-3, -4, 9), (9, -1, 7)],
]
LAYOUT = {      # (which cloud, x, y of its flat bottom, size)
    "day":   [(2, 330, 66, 0.95), (0, 95, 104, 0.9), (1, 560, 52, 1.1), (3, 215, 58, 1.2), (3, 465, 100, 1.1), (1, 20, 48, 0.8), (3, 612, 112, 1.0)],
    "night": [(1, 200, 112, 1.1), (0, 500, 66, 0.8), (3, 400, 112, 1.2), (3, 60, 70, 1.1), (3, 612, 104, 1.1)],
    "dawn":  [(0, 380, 60, 1.0), (1, 80, 92, 1.1), (2, 560, 70, 0.8), (3, 230, 52, 1.4), (3, 470, 106, 1.2), (3, 10, 44, 1.1)],
    "dusk":  [(2, 190, 78, 0.85), (0, 520, 66, 1.0), (1, 330, 60, 1.0), (3, 60, 58, 1.3), (3, 430, 100, 1.2), (3, 625, 108, 1.2)],
}


def clouds(t):
    cols, light = CLOUDS[t]
    cols = [rgb(c) for c in cols]
    light = np.array(light) / np.linalg.norm(light)
    img, a = np.zeros((H, W, 3)), np.zeros((H, W), bool)
    for kind, cx, cy, size in LAYOUT[t]:
        best = np.full((H, W), -1e9)
        val = np.zeros((H, W))
        puffs = CUMULUS[kind]
        tall = max(-py + r for _, py, r in puffs) * size
        for px, py, r in puffs:
            r = r * size
            dx = (XX - cx - px * size + W / 2) % W - W / 2 + 0.5        # wraps round the edge
            dy = YY - cy - py * size + 0.5
            zz = r * r - dx * dx - dy * dy
            m = (zz > 0) & (YY < cy)
            zd = np.sqrt(np.maximum(zz, 0)) + r * 0.25
            n = (dx * light[0] - dy * light[1] + np.sqrt(np.maximum(zz, 0)) * light[2]) / r
            take = m & (zd > best)
            best[take] = zd[take]
            val[take] = n[take]
        m = best > -1e8
        h = (cy - YY) / tall                                            # lighter to the top (or to a low sun: the belly)
        lift = (h - 0.45) * (0.5 if light[1] > 0 else -0.35)
        i = np.clip(np.floor((val * 0.55 + 0.36 + lift + DITHER * 0.07) * 4), 0, 3).astype(int)
        for k in range(4):
            img[m & (i == k)] = cols[k]
        a |= m
    return img, a


# ---------------------------------------------------------------- small hand-drawn bits (letters are ramp steps)

def stamp(img, t, x, y, rows, key, q=None, depth=None, warm=False):
    """Draw rows of letters with their bottom middle at x, y. key: letter -> (ramp, step). Hides behind nearer things"""
    x0, y0 = int(round(x)) - len(rows[0]) // 2, int(round(y)) - len(rows) + 1
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            px, py = x0 + i, y0 + j
            if ch == "." or not (0 <= px < W and 0 <= py < H):
                continue
            if depth is not None and q.on[py, px] and q.dep[py, px] < depth - 90:
                continue
            ramp, step = key[ch]
            img[py, px] = graded(ramp, t, warm)[step]
            q.stamped[py, px] = True


TUFTS = [["..b..", "b.b.a", "ab.ba", "abaa."], [".b...", ".b.b.", "aab.b", ".aaba"], ["b.b", "aba"], ["..b.b..", "b.b.b.a", "ab.abba", ".abaab."]]
GRASS_KEY = {"a": ("grass", 1), "b": ("grass", 3), "c": ("grass", 4), "d": ("grass", 0)}
FLOWERS = {
    "daisy": [".w.", "wyw", ".w.", ".g."], "poppy": ["rR.", "rrR", ".r.", ".g."], "butter": ["yY", "yy", ".g"], "bell": ["v.", "vV", ".g", ".g"],
}
FLOWER_KEY = {"w": ("white", 3), "y": ("gold", 1), "Y": ("gold", 2), "g": ("grass", 0), "r": ("red", 2), "R": ("red", 4), "v": ("roof", 2), "V": ("roof", 4)}
HEN = [[".......rr.", "......wwr.", "w.....wdwy", "ww....wwr.", "wwwwwwww..", "wwwwwwwww.", ".wsswwwws.", "..ssssss..", "....y.y...", "...yy.yy.."],
       ["...........", "...........", "........ww.", ".......www.", "ww.wwwwwww.", ".wwwwwwws..", "rwwwsswws..", "wdwwssss...", "ywr..y.y...", "...........y"[:11]]]
SHOE = ["kggk...kggk", "kgYk...kYgk", ".kgYk.kYgk.", ".kgYk.kYgk.", "kgYk...kYgk", "kgYk...kYgk", "kgYk...kYgk", "kgYYk.kYYgk", ".kgYYYYYgk.", "..kgggggk..", "...kkkkk..."]
SHOE_KEY = {"k": ("gold", 0), "g": ("gold", 1), "Y": ("gold", 2)}
LANTERN = ["...i...", "..iii..", ".tTTtt.", "tTTTttt", ".dfFfd.", ".dFFFd.", ".dFFFd.", ".dfFfd.", "tTTTttt", ".ttttt."]
LANTERN_KEY = {"i": ("iron", 0), "t": ("teal", 0), "T": ("teal", 1), "d": ("teal", 0), "f": ("flame", 1), "F": ("flame", 2)}
HEN_KEY = {"w": ("white", 3), "s": ("white", 2), "r": ("red", 3), "y": ("gold", 1), "d": ("plum", 0)}


BLOOMS = {      # bigger flowers for the front edge
    "daisy": [".www.", "wwyww", "wyYyw", "wwyww", ".sws."], "poppy": [".RRr.", "RRrrr", "RrdRr", ".rrr.", "....."],
    "butter": [".YY.", "YYyY", "yYYy", ".yy."], "bell": [".V.", "VVv", "VvV", ".Vv", "vV."],
}
BLOOM_KEY = {"w": ("white", 3), "s": ("white", 2), "y": ("gold", 1), "Y": ("gold", 2), "r": ("red", 2), "R": ("red", 4), "d": ("plum", 0), "v": ("roof", 2), "V": ("roof", 4)}


def blade(img, q, t, x, y, tall, lean, step, fat=2):
    """One curved blade of grass, thick at the foot"""
    c = graded("grass", t)[step]
    for j in range(tall):
        k = j / tall
        cx = int(round(x + lean * k * k))
        for i in range(fat if k < 0.55 else 1):
            if 0 <= cx + i < W and 0 <= y - j < H:
                img[y - j, cx + i] = c
                q.stamped[y - j, cx + i] = True


def foreground(img, q, t):
    """Taller grass and bigger flowers along the bottom edge: full in the right corner, low on the calm left"""
    rng = np.random.RandomState(21)
    def tall_at(x):
        lane = 420 < x < 560
        return 0 if lane else np.interp(x, [0, 60, 200, 330, 419, 561, 600, 640], [13, 8, 6, 8, 6, 9, 20, 30])
    for step, k in ((0, 1.0), (1, 0.85), (2, 0.6)):
        for x in range(-2, W, 2 if step < 2 else 5):
            h = tall_at(x) * k * rng.uniform(0.55, 1.15)
            shade = step + (1 if x < 300 else 0)          # softer on the calm side
            if h > 2:
                blade(img, q, t, x + rng.randint(0, 2), H - 1, int(h), rng.uniform(-6, 6), shade)
    for x, y, kind in ((624, 330, "daisy"), (607, 338, "daisy"), (633, 341, "poppy"), (590, 344, "poppy"), (614, 349, "butter"), (596, 331, "bell"),
                       (577, 349, "daisy"), (380, 349, "daisy"), (394, 352, "butter"), (352, 351, "poppy"), (340, 347, "poppy"), (318, 351, "daisy"),
                       (206, 351, "butter"), (222, 353, "butter"), (120, 350, "daisy"), (134, 353, "daisy"), (40, 346, "bell"), (28, 350, "bell"), (10, 344, "butter")):
        for j in range(y, H):
            img[j, x] = graded("grass", t)[1]
            q.stamped[j, x] = True
        stamp(img, t, x, y, BLOOMS[kind], BLOOM_KEY, q)


def details(img, q, t):
    L = LIGHT[t]
    q.stamped = np.zeros((H, W), bool)
    _, _, _, lane = paint(q, t)
    grass = is_(q, "meadow") & ~lane
    rng = np.random.RandomState(5)
    marks = []
    for k in range(230):                    # tufts, thicker toward us
        y = int(222 + 136 * rng.rand() ** 0.8)
        x = rng.randint(4, W - 4)
        if XX[0, x] < 300 and rng.rand() < 0.45:
            continue
        marks.append((y, x, "tuft"))
    for cx, cy, kind, n, spread in ((612, 338, "daisy", 9, 26), (560, 312, "poppy", 7, 22), (300, 344, "poppy", 8, 30), (352, 332, "daisy", 7, 22),
                                    (230, 326, "butter", 8, 34), (600, 296, "butter", 6, 20), (70, 340, "butter", 7, 40), (150, 346, "daisy", 6, 36),
                                    (404, 318, "bell", 6, 16), (24, 300, "bell", 5, 22), (270, 300, "daisy", 4, 16)):
        for _ in range(n):
            marks.append((int(cy + rng.randn() * spread * 0.28), int(cx + rng.randn() * spread * 0.7), kind))
    for y, x, kind in sorted(marks):
        if not (0 <= x < W and 205 < y < H) or not grass[y, x]:
            continue
        z = q.dep[y, x]
        if kind == "tuft":
            s = TUFTS[2] if y < 262 else TUFTS[rng.randint(0, 4)]
            stamp(img, t, x, y, s, GRASS_KEY, q, z)
        else:
            stamp(img, t, x, y, FLOWERS[kind], FLOWER_KEY, q, z)
    for x, y, k in ((455, 262, 0), (480, 271, 1)):
        stamp(img, t, x, y, HEN[k], HEN_KEY, q)
    stamp(img, t, SPOT["horseshoe"][0], SPOT["horseshoe"][1] + 5, SHOE, SHOE_KEY, q, warm=L["lamp"] > 0.5)
    stamp(img, t, SPOT["lantern"][0], SPOT["lantern"][1] + 4, LANTERN, LANTERN_KEY, q, warm=L["lamp"] > 0.5)
    stamp(img, t, SPOT["inside"][0], SPOT["inside"][1] + 6, LANTERN[1:], LANTERN_KEY, q, warm=True)
    foreground(img, q, t)
    # the eye: a dark almond with one bright spot, and the nostril
    ex, ey, _ = SPOT["eye"]
    stamp(img, t, ex, ey + 1, ["ddd.", "dwdd", "dddd", ".dd."], {"d": ("plum", 0), "w": ("white", 3)}, q)
    nx, ny, _ = SPOT["nostril"]
    stamp(img, t, nx, ny + 1, ["d", "d"], {"d": ("plum", 1)}, q)


# ---------------------------------------------------------------- putting it together

def save(name, img, a=None):
    px = np.rint(np.clip(img, 0, 1) * 255).astype(np.uint8)
    if a is not None:
        px = np.dstack([px, np.where(a, 255, 0).astype(np.uint8)])
        px[~a] = 0
    Image.fromarray(px).save(os.path.join(OUT, name + ".png"), optimize=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    q = read()
    sheet = Image.new("RGB", (W * 4, H * 4))
    for k, t in enumerate(TIMES):
        s = sky(t)
        c, ca = clouds(t)
        g = land(q, t)
        details(g, q, t)
        g, n = limit(g, q.on | q.stamped, LAND_COLOURS)
        ga = q.on | q.stamped
        save("title_%s_sky" % t, s)
        save("title_%s_clouds" % t, c, ca)
        save("title_%s_land" % t, g, ga)
        full = s.copy()
        full[ca] = c[ca]
        full[ga] = g[ga]
        im = Image.fromarray(np.rint(np.clip(full, 0, 1) * 255).astype(np.uint8))
        im.save(os.path.join(WORK, "full_%s.png" % t))
        sheet.paste(im.resize((W * 2, H * 2), Image.NEAREST), ((k % 2) * W * 2, (k // 2) * H * 2))
        print(t, "land colours", n, " sky colours", len(np.unique(np.rint(s * 255).reshape(-1, 3), axis=0)))
    sheet.save(os.path.join(HERE, "preview.png"), optimize=True)


main()
