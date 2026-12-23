"""Turns the photographs of Hollis (build.py) into 48x48 pixel art. Only needs numpy.

Shrinking a picture blurs it to mush at this size, so nothing is blurred here. Every pixel of the small picture
looks at its 10x10 patch of the big one and asks: which part covers most of this patch (hat? skin? moustache?),
and how lit is that part here? The part picks a short row of colours (RAMPS) and the light picks one of them.
Then the eyes, the mouth, the straw and a few sparkles are placed by hand, pixel by pixel (the FEATURES below).
"""
import struct
import zlib

import numpy as np

N = 48                      # the finished picture
K = 10                      # one finished pixel is this many render pixels
BIG = N * K
INK = "#2a1626"

# dark -> light: shadows cool, highlights warm. Few colours, all bold
RAMPS = {
    "hat":   ["#5a1730", "#962a30", "#cd402c", "#ee6a38", "#ffa262"],
    "skin":  ["#7d3a44", "#b9604c", "#e18d60", "#f8b983", "#ffdfb0"],
    "white": ["#7a7694", "#b7b2c6", "#e9e2dd", "#fffbf0"],
    "denim": ["#22305a", "#37598f", "#5a8abb", "#94c0d8"],
    "gold":  ["#a3592a", "#dd9128", "#fac243", "#ffe88c"],
    "band":  [INK, "#63302f"],
}
# part: (its row of colours, what share of it gets each colour, dark to light, dither). The shares are measured on
# the resting face, so "a tenth of the hat is highlight" stays true however the light falls
LOOK = {
    "crown": ("hat", (10, 20, 38, 22, 10), 0.25), "brim": ("hat", (24, 26, 24, 18, 8), 0.0), "band": ("band", (58, 42), 0.0),
    "face": ("skin", (4, 20, 36, 34, 6), 0.0), "nose": ("skin", (0, 14, 22, 34, 30), 0.0), "ear": ("skin", (0, 20, 30, 40, 10), 0.0), "hollow": ("skin", (30, 70), 0.0),
    "neck": ("skin", (60, 40), 0.0),
    "hair": ("white", (16, 26, 34, 24), 0.0), "brow": ("white", (0, 22, 30, 48), 0.0), "tache": ("white", (10, 20, 26, 44), 0.0),
    "shirt": ("denim", (20, 34, 36, 10), 0.0), "collar": ("denim", (0, 14, 62, 24), 0.0), "scarf": ("gold", (16, 34, 36, 14), 0.0),
}
# small parts count for more when they share a patch with a big one, so they don't get eaten
WEIGHT = {"brow": 1.35, "tache": 1.2, "nose": 1.15, "ear": 1.1, "hollow": 1.2, "collar": 1.1}
BAYER = np.array([[0, 2], [3, 1]]) / 4.0 - 0.375


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def shrink(shot):
    """The base picture: part[row, col] (a name or ""), light[row, col] 0..1"""
    names = {v: k for k, v in shot["names"].items()}
    v = 0.68 * shot["lit"] + 0.32 * shot["paint"]
    part = np.full((N, N), "", dtype=object)
    light = np.zeros((N, N))
    for r in range(N):
        for c in range(N):
            sl = (slice(r * K, r * K + K), slice(c * K, c * K + K))
            t = shot["tag"][sl]
            if (t > 0).mean() < 0.5:
                continue
            ids = [i for i in np.unique(t) if i > 0]
            best = max(ids, key=lambda i: (t == i).sum() * WEIGHT.get(names[i], 1.0))
            part[r, c] = names[best]
            light[r, c] = v[sl][t == best].mean()
    trim(part)
    return part, light


def spread(part, light):
    """The light levels where each part changes from one colour to the next"""
    out = {}
    for p, (_, share, _) in LOOK.items():
        m = part == p
        out[p] = np.percentile(light[m], np.clip(np.cumsum(share)[:-1], 0, 100)) if m.any() else np.zeros(len(share) - 1)
        out[p][np.cumsum(share)[:-1] <= 0] = -1
    return out


def colour(part, light, sp):
    img = np.zeros((N, N, 4), np.uint8)
    step = np.full((N, N), -1)
    for r in range(N):
        for c in range(N):
            p = part[r, c]
            if p:
                step[r, c] = int((light[r, c] + BAYER[r % 2, c % 2] * LOOK[p][2] * 0.1 >= sp[p]).sum())
    # tidy: a lone pixel with no neighbour of its own shade joins the shade around it
    for _ in range(2):
        for r in range(1, N - 1):
            for c in range(1, N - 1):
                p = part[r, c]
                if not p or LOOK[p][2] > 0:
                    continue
                near = [step[r + i, c + j] for i, j in ((0, 1), (0, -1), (1, 0), (-1, 0)) if part[r + i, c + j] == p]
                if near and step[r, c] not in near:
                    step[r, c] = int(np.median(near))
    for r in range(N):
        for c in range(N):
            if part[r, c]:
                img[r, c] = rgb(RAMPS[LOOK[part[r, c]][0]][step[r, c]]) + (255,)
    return img, step


# where one part lies on another, the one underneath gets a dark line: (under, over, which sides of `over`, shade)
CREASES = [
    ("face", "hair", "RB", 1), ("face", "nose", "RB", 1), ("face", "tache", "B", 0), ("face", "tache", "LR", 1), ("face", "brow", "B", 1),
    ("tache", "nose", "B", 1), ("shirt", "collar", "LRB", 0), ("collar", "scarf", "LRB", 0), ("shirt", "scarf", "LRB", 0), ("scarf", "face", "B", 0),
    ("hair", "ear", "LB", 0), ("crown", "band", "T", 1),
]
SIDES = {"R": (0, -1), "L": (0, 1), "B": (-1, 0), "T": (1, 0)}     # from the pixel underneath to the part on top


def creases(img, part):
    for under, over, sides, shade in CREASES:
        for r in range(1, N - 1):
            for c in range(1, N - 1):
                if part[r, c] == under and any(part[r + SIDES[q][0], c + SIDES[q][1]] == over for q in sides):
                    img[r, c] = rgb(RAMPS[LOOK[under][0]][shade]) + (255,)


def trim(part):
    """Shave off single pixels that stick out of the outline"""
    solid = np.pad(part != "", 1)
    n = solid[:-2, 1:-1].astype(int) + solid[2:, 1:-1] + solid[1:-1, :-2] + solid[1:-1, 2:]
    part[(part != "") & (n < 2)] = ""
    m = np.pad(part == "tache", 1)      # and the same for the moustache's edge, against his face
    n = m[:-2, 1:-1].astype(int) + m[2:, 1:-1] + m[1:-1, :-2] + m[1:-1, 2:]
    part[(part == "tache") & (n < 2)] = "face"


def outline(img):
    solid = img[..., 3] > 0
    grown = solid.copy()
    grown[1:] |= solid[:-1]; grown[:-1] |= solid[1:]
    grown[:, 1:] |= solid[:, :-1]; grown[:, :-1] |= solid[:, 1:]
    img[grown & ~solid] = rgb(INK) + (255,)


def write_png(path, img):
    h, w = img.shape[:2]
    raw = b"".join(b"\0" + img[r].tobytes() for r in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


# the finished moods: (which pose, which drawn face)
MOODS = {"neutral": "neutral", "talk": "neutral", "blink": "neutral", "happy": "happy", "wince": "wince", "proud": "proud", "surprised": "surprised"}


# ---------- drawn by hand ----------

# one letter per colour
PEN = {"I": INK, "w": "#fffbf0", "v": "#b7b2c6", "V": "#7a7694", "s": "#94c0d8", "b": "#5a8abb", "B": "#37598f", "0": "#7d3a44", "1": "#b9604c", "2": "#e18d60",
       "3": "#f8b983", "4": "#ffdfb0", "r": "#ee8462", "m": "#5a1730", "t": "#cd402c", "G": "#ffe88c", "g": "#fac243", "o": "#dd9128", "d": "#a3592a"}

STRAW = ["..............G.",
         "............G.G.",
         "............gg..",
         "..........G.g...",
         "..........go....",
         "......gggg......",
         "...ggg..........",
         "gggVVV.........."]
BUCKLE = ["Gg", "go"]
NOSE = ["....w..",
        "1......",
        "1.rrr1.",
        ".1rr1.."]
BLUSH = ["rrr.", ".rrr"]

# mood: [((row, column) of the top left corner, rows of pixels)]. A dot leaves the picture alone
FEATURES = {
    "neutral": [
        ((24, 18), ["..IIIII.", "1IwsIIw.", "..wBBIw.", "1..111.."]),
        ((24, 31), [".IIIII", ".wsIIw", ".wBBIw", "..111."]),
        ((28, 25), NOSE), ((29, 19), BLUSH), ((13, 30), BUCKLE), ((29, 31), STRAW),
    ],
    "happy": [
        ((24, 19), ["..IIIII..", ".II222II.", "1I.....I.", "...rrr..."]),
        ((24, 33), [".III.", "I222I", "I...I"]),
        ((35, 24), ["mmmmmmmmm", "mwwwwwwwm", ".mmtttmm.", "..mmmmm.."]),
        ((28, 26), NOSE), ((28, 20), BLUSH), ((13, 31), BUCKLE), ((28, 32), STRAW),
    ],
    "wince": [
        ((27, 18), ["1.II....", "...III..", ".....II.", "...III..", "1.II...."]),
        ((26, 32), ["...II", ".II..", "I....", ".II..", "...II"]),
        ((36, 24), ["mmmmmmmmm", "mwvwvwvwm", ".mmmmmmm."]),
        ((29, 25), NOSE), ((15, 30), BUCKLE), ((30, 32), STRAW),
    ],
    "proud": [
        ((24, 19), ["...IIII..", "1.IwsIwI.", ".1.wBBw1.", "...1111..", "..rrrr..."]),
        ((24, 32), ["..III.", ".IwsIw", ".1wBB1", "..111.", "..rr.."]),
        ((36, 23), ["m.......mm", ".mmmmmmmm.", "..rrrr...."]),
        ((29, 26), NOSE), ((30, 20), BLUSH), ((14, 33), BUCKLE), ((30, 32), STRAW),
    ],
    "surprised": [
        ((23, 18), ["...IIII..", "..wwwwww.", ".1wwsIww1", ".1wwIBww1", "..wwwwww.", "...1111.."]),
        ((23, 31), ["..III.", ".wwwww", ".wsIw1", ".wIBw1", "..www.", "..111."]),
        ((36, 26), [".mmm.", "mmmmm", ".mtm."]),
        ((29, 25), NOSE), ((14, 30), BUCKLE), ((30, 31), STRAW),
    ],
}
FEATURES["talk"] = FEATURES["neutral"] + [((35, 24), ["..mmmmm.", ".mmmmmm.", "..mttm..", "...22..."])]
FEATURES["blink"] = FEATURES["neutral"] + [((24, 18), ["..33333.", ".I33333I", "..IIIII.", "1......."]), ((24, 31), [".22222", ".I222I", ".2III2", "......"])]


def features(img, mood):
    for (r0, c0), rows in FEATURES[mood]:
        for i, row in enumerate(rows):
            for j, ch in enumerate(row):
                if ch != "." and r0 + i < N and c0 + j < N:
                    img[r0 + i, c0 + j] = rgb(PEN[ch]) + (255,)


def preview(pics, path):
    """Every mood at 4x and at 2x, on cream and on dark"""
    gap, rows = 12, []
    w = len(pics) * (N * 4 + gap) + gap
    for bg in ("#f7ead0", "#2a1f33"):
        for k in (4, 2):
            strip = np.zeros((N * k + gap * 2, w, 4), np.uint8)
            strip[:] = rgb(bg) + (255,)
            for i, p in enumerate(pics):
                big = p.repeat(k, 0).repeat(k, 1)
                x = gap + i * (N * 4 + gap)
                spot = strip[gap:gap + N * k, x:x + N * k]
                spot[big[..., 3] > 0] = big[big[..., 3] > 0]
            rows.append(strip)
    write_png(path, np.vstack(rows))


def make_all(shots, out_dir, preview_path):
    import os
    os.makedirs(out_dir, exist_ok=True)
    sp = spread(*shrink(shots["neutral"]))
    pics = []
    for mood, pose in MOODS.items():
        part, light = shrink(shots[pose])
        img, _ = colour(part, light, sp)
        creases(img, part)
        features(img, mood)
        outline(img)
        pics.append(img)
        write_png(os.path.join(out_dir, "hollis_%s.png" % mood), img)
    preview(pics, preview_path)
    used = {tuple(q) for p in pics for q in p.reshape(-1, 4) if q[3]}
    print("COLOURS %d" % len(used))
