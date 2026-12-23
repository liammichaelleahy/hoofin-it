"""Draws the game's menu pieces as pixel art into godot/ui/art/ (paper cards, leather buttons, wood
frames, bars, badges, small icons). One pixel here is shown as 2 points in the game. Boxes are
"nine-patches": the corners stay as drawn and the middle repeats, so one picture fits any size.
scripts/ui/stitch_box.gd draws them and lists each one's margins (PIECES).
  python3 tools/art/ui_kit.py          (needs Pillow and numpy)
Change a colour in the ramps below and run it again to restyle the whole game."""
import os, random
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "ui", "art")
os.makedirs(OUT, exist_ok=True)

def hx(s): s = s.lstrip("#"); return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
INK = hx("2a1626")
# each ramp: deep, low, base, light, glint
PAPER = [hx(c) for c in ("c79c6b", "e2c391", "f8e8c8", "fdf3dc", "fffbef")]
SADDLE = [hx(c) for c in ("5e2028", "8a3426", "b24e2a", "cf6c37", "f0a05a")]
BUCK = [hx(c) for c in ("8c5a3a", "b98350", "e2b87c", "efcd94", "fce6b8")]
WOOD = [hx(c) for c in ("4a2632", "6d3a37", "935440", "b06c48", "d39259")]
TROUGH = [hx(c) for c in ("2a1626", "472a3d", "5b3a4b", "6e4a58", "866070")]
GRASS = [hx(c) for c in ("2c6b4a", "3f9450", "68bd4e", "9bdc5a", "dcf79a")]
GOLD = [hx(c) for c in ("9a4f22", "cf7f24", "f4b532", "ffd75a", "fff3b0")]
RED = [hx(c) for c in ("6d1a34", "9c2836", "cb3c36", "e8623f", "ffa671")]
TEAL = [hx(c) for c in ("1c4a5c", "27717a", "3ba396", "6cccae", "b9f0cf")]
STEEL = [hx(c) for c in ("41405e", "646a88", "98a3b8", "c6d1da", "f2f7f4")]
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

def new(w, h): return np.zeros((h, w, 4), np.uint8)
def save(a, name): Image.fromarray(a).save(os.path.join(OUT, name + ".png")); print(name, a.shape[1], "x", a.shape[0])
def corner(w, h, x, y, cut):
    """is this pixel outside a box whose corners are cut in steps? cut = pixels missing on each row from the edge"""
    dx, dy = min(x, w - 1 - x), min(y, h - 1 - y)
    return dy < len(cut) and dx < cut[dy]
def depth(w, h, x, y, cut):
    """how many pixels in from the edge (0 = the outline), following the cut corners"""
    d = 0
    while d < 12:
        if x - d < 0 or y - d < 0 or x + d >= w or y + d >= h: return d - 1
        for nx, ny in ((x - d, y), (x + d, y), (x, y - d), (x, y + d), (x - d + (d > 1), y - d + (d > 1)), (x + d - (d > 1), y - d + (d > 1)), (x - d + (d > 1), y + d - (d > 1)), (x + d - (d > 1), y + d - (d > 1))):
            if nx < 0 or ny < 0 or nx >= w or ny >= h or corner(w, h, nx, ny, cut): return d - 1
        d += 1
    return d
def put(a, x, y, c):
    if 0 <= y < a.shape[0] and 0 <= x < a.shape[1]: a[y, x] = c

def box(name, w, h, ramp, cut, drop=2, light=1, grain=0, seed=1, bottom=2, dark=INK, shade=True):
    """A raised box: outline, light top and left, dark bottom, a solid shadow under it"""
    rnd = random.Random(seed); a = new(w, h + drop)
    for y in range(h):
        for x in range(w):
            if corner(w, h, x, y, cut): continue
            for k in range(1, drop + 1): put(a, x, y + k, dark)
    for y in range(h):
        for x in range(w):
            if corner(w, h, x, y, cut): continue
            d = depth(w, h, x, y, cut)
            c = ramp[2]
            if d == 0: c = dark
            elif shade and h - 1 - y <= bottom and h - 1 - y >= 1: c = ramp[1] if h - 1 - y > 1 or bottom == 1 else ramp[0]
            elif shade and y <= light: c = ramp[4] if y == 1 else ramp[3]
            elif shade and x <= light: c = ramp[3]
            elif shade and w - 1 - x <= 1: c = ramp[1]
            elif grain and rnd.random() < grain: c = ramp[3] if rnd.random() < .55 else ramp[1]
            a[y, x] = c
    save(a, name); return a

R2, R3 = [2, 1], [3, 2, 1]
random.seed(4)

# ---- cards: cream paper with a warm worn edge
def paper(name, w=48, h=48, cut=R3, drop=2):
    a = new(w, h + drop); rnd = random.Random(7)
    for y in range(h):
        for x in range(w):
            if corner(w, h, x, y, cut): continue
            for k in range(1, drop + 1): put(a, x, y + k, INK)
    for y in range(h):
        for x in range(w):
            if corner(w, h, x, y, cut): continue
            d = depth(w, h, x, y, cut)
            c = PAPER[2]
            if d == 0: c = INK
            elif d == 1: c = PAPER[4] if (y < h / 2 and y <= x and y <= w - 1 - x) else (PAPER[1] if y > h - 4 or x > w - 3 else PAPER[3])
            elif d == 2 and (y > h - 5 or x > w - 4) and BAYER[y % 4][x % 4] < 8: c = PAPER[1]
            elif 6 <= x < w - 6 and 6 <= y < h - 6 and rnd.random() < .022: c = PAPER[3] if rnd.random() < .6 else tuple((np.array(PAPER[2]) * .5 + np.array(PAPER[1]) * .5).astype(int))
            a[y, x] = c
    save(a, name)
paper("card")

# ---- a menu: a wooden frame with nails, round a sheet of paper
def frame(name, w=72, h=72, edge=9, drop=3):
    a = new(w, h + drop); rnd = random.Random(3)
    cut = [2, 1]
    for y in range(h):
        for x in range(w):
            if not corner(w, h, x, y, cut):
                for k in range(1, drop + 1): put(a, x, y + k, INK)
    for y in range(h):
        for x in range(w):
            if corner(w, h, x, y, cut): continue
            d = min(x, y, w - 1 - x, h - 1 - y)
            if d == 0 or (x + y <= 2) : c = INK
            elif d < edge - 1:
                horizontal = min(y, h - 1 - y) <= min(x, w - 1 - x)
                along, across = (x, min(y, h - 1 - y)) if horizontal else (y, min(x, w - 1 - x))
                top = y < h / 2 if horizontal else x < w / 2
                r = across if top else edge - 1 - across          # light from the upper left
                c = WOOD[2]
                if r == 1: c = WOOD[4]
                elif r == 2: c = WOOD[3]
                elif r >= edge - 2: c = WOOD[1]
                # grain: long streaks that repeat with the tile
                per = (w if horizontal else h) - 2 * 14
                s = ((along - 14) % per)
                for off, ln, row, col in ((3, 12, 4, 1), (22, 9, 3, 3), (30, 13, 5, 1), (12, 7, 5, 3), (36, 6, 3, 1)):
                    if row == across and off <= s < off + ln and 2 < r < edge - 2: c = WOOD[col]
                if abs(min(x, w - 1 - x) - min(y, h - 1 - y)) == 0: c = WOOD[0]          # the mitred corner
            elif d == edge - 1: c = INK
            else:
                c = PAPER[2]
                e = d - edge
                if e == 0: c = PAPER[1] if (y == edge or x == edge) and y != h - 1 - edge else PAPER[4]
                elif e == 1 and y == edge + 1: c = PAPER[1] if BAYER[y % 4][x % 4] < 8 else PAPER[2]
                elif rnd.random() < .02 and 14 <= x < w - 14 and 14 <= y < h - 14: c = PAPER[3] if rnd.random() < .6 else (238, 215, 176, 255)
            a[y, x] = c
    for cx, cy in ((4, 4), (w - 5, 4), (4, h - 5), (w - 5, h - 5)):          # a brass nail in each corner
        for dx, dy, col in ((0, -1, GOLD[4]), (-1, 0, GOLD[3]), (0, 0, GOLD[2]), (1, 0, GOLD[1]), (0, 1, GOLD[1]), (-1, -1, INK), (1, -1, INK), (-1, 1, INK), (1, 1, INK), (0, 2, WOOD[0]), (-2, 0, WOOD[0]), (2, 0, WOOD[0]), (0, -2, WOOD[0])):
            put(a, cx + dx, cy + dy, col)
    save(a, name)
frame("frame")

# ---- leather buttons (the stitching is drawn by the game, so it always meets at the corners)
def leather(name, ramp, state, w=40, h=24, drop=2):
    rnd = random.Random(11); r = list(ramp)
    if state == "hover": r = [ramp[0], tuple((np.array(ramp[1]) * .6 + np.array(ramp[2]) * .4).astype(int)), ramp[3], ramp[4], tuple((np.array(ramp[4]) * .5 + np.array((255, 255, 240, 255)) * .5).astype(int))]
    if state == "pressed": r = [ramp[0], ramp[1], tuple((np.array(ramp[1]) * .45 + np.array(ramp[2]) * .55).astype(int)), ramp[2], ramp[2]]
    a = new(w, h + drop); cut = R2; down = drop if state == "pressed" else 0
    for y in range(h):
        for x in range(w):
            if not corner(w, h, x, y, cut):
                for k in range(0, drop + 1): put(a, x, y + k, INK)
                if down: a[y, x] = (0, 0, 0, 0) if y < down else a[y, x]
    for y in range(h):
        for x in range(w):
            if corner(w, h, x, y, cut): continue
            d = depth(w, h, x, y, cut); v = h - 1 - y; c = r[2]
            if d == 0: c = INK
            elif state == "pressed":
                c = r[0] if y == 1 else (r[1] if y == 2 or x == 1 else (r[3] if v == 1 else r[2]))
            elif y == 1: c = r[4]
            elif y == 2 or x == 1: c = r[3]
            elif v == 1: c = r[0]
            elif v == 2 or w - 2 == x: c = r[1]
            elif v == 3 and BAYER[y % 4][x % 4] < 6: c = r[1]
            elif y == 3 and BAYER[y % 4][x % 4] < 6: c = r[3]
            elif 8 <= x < w - 8 and 8 <= y < h - 8 and rnd.random() < .05: c = r[1] if rnd.random() < .4 else r[3]
            put(a, x, y + down, c)
    save(a, name)
for kind, ramp in (("primary", SADDLE), ("plain", BUCK)):
    for st in ("normal", "hover", "pressed"): leather("btn_%s_%s" % (kind, st), ramp, st)
GREY = [tuple((np.array(c) * .45 + np.array((196, 176, 158, 255)) * .55).astype(int)) for c in BUCK]
leather("btn_off", GREY, "normal")

# ---- the ring round the button the keyboard is on
a = new(24, 24)
for y in range(24):
    for x in range(24):
        if corner(24, 24, x, y, [3, 2, 1]): continue
        d = depth(24, 24, x, y, [3, 2, 1])
        if d == 0 or d == 1: a[y, x] = GOLD[3] if d == 0 and y < 12 else GOLD[2]
save(a, "focus")

# ---- pressed-in boxes: the name field, a slot behind an icon, a bar's trough
def inset(name, w, h, fill, lip, cut, edge=INK, dark=None):
    a = new(w, h)
    for y in range(h):
        for x in range(w):
            if corner(w, h, x, y, cut): continue
            d = depth(w, h, x, y, cut); c = fill[2]
            if d == 0: c = edge
            elif y == 1: c = fill[0]
            elif y == 2 and h > 10 or x == 1: c = fill[1]
            elif h - 2 == y and lip: c = lip
            a[y, x] = c
    save(a, name)
inset("field", 24, 20, [hx("d9bb8c"), hx("f0dfbd"), hx("fffaf0")], hx("ffffff"), R2)
inset("slot", 24, 24, [hx("d2ab74"), hx("e6c896"), hx("f1dab0")], hx("fdf3dc"), R2)
inset("slot_dark", 24, 24, [hx("2f1a30"), hx("41263f"), hx("553552")], hx("6e4a68"), R2)
inset("trough", 16, 8, [hx("2f1a30"), hx("41263f"), hx("55354a")], None, [1])
def fill(name, ramp):
    a = new(8, 4)
    for x in range(8):
        a[0, x] = ramp[4] if x % 8 not in (7,) else ramp[3]; a[1, x] = ramp[3]; a[2, x] = ramp[2]; a[3, x] = ramp[1]
        if (x + 1) % 8 == 0: a[1, x], a[2, x], a[3, x] = ramp[2], ramp[1], ramp[0]        # a notch every 8 pixels
    save(a, name)
fill("fill_green", GRASS); fill("fill_gold", GOLD); fill("fill_red", RED)

# ---- a coloured name plate (menu titles, "Old Hollis", what kind of find it is)
for n, r in (("plate_red", RED), ("plate_teal", TEAL), ("plate_gold", GOLD), ("plate_wood", WOOD)): box(n, 24, 14, r, [1], drop=1, light=1, bottom=1)

# ---- a speech bubble and its tail
box("bubble", 32, 24, [hx("c9b6a8"), hx("e9dccb"), hx("fffaf0"), hx("ffffff"), hx("ffffff")], [4, 2, 1, 1], drop=1, bottom=1)
a = new(11, 7)
for y in range(7):
    half = 5 - y + (0 if y < 5 else 0)
    for x in range(11):
        if abs(x - 5) <= max(half, 0) and y < 6: a[y, x] = INK if abs(x - 5) == half else hx("fffaf0")
a[6, 5] = INK
save(a, "bubble_tail")

# ---- a thin dashed rule between rows
a = new(8, 2)
for x in range(5): a[0, x] = hx("c79c6b"); a[1, x] = hx("fffbef")
save(a, "rule")

# ---- small icons, drawn by hand. Letters pick a colour from KEY.
KEY = {".": None, "k": INK, "w": hx("fffbef"), "p": PAPER[2], "q": PAPER[1], "o": GOLD[2], "O": GOLD[3], "d": GOLD[1], "D": GOLD[0], "g": GOLD[4],
       "s": STEEL[2], "S": STEEL[3], "z": STEEL[1], "Z": STEEL[0], "W": STEEL[4], "r": RED[2], "R": RED[3], "m": RED[1], "M": RED[0], "e": GRASS[2], "E": GRASS[3], "f": GRASS[1],
       "t": TEAL[2], "T": TEAL[3], "u": TEAL[1], "b": SADDLE[2], "B": SADDLE[3], "c": SADDLE[1]}
ICONS = {
"coin": """
....kkkkkk....
..kkgOOOOokk..
.kgOooDDooodk.
.kOooDDDDoodk.
kgooDDoooooodk
kOooDDoooooodk
kOoooDDDDooodk
kOoooooDDoooDk
kOoooooDDoooDk
kOooDDDDDoooDk
.koooDDDoooDk.
.kdoooDDoodDk.
..kkddddDDkk..
....kkkkkk....""",
"shoe": """
..kkk....kkk..
.kSWk....kWSk.
.kSsk....kSsk.
kSksk....kSksk
kSssk....kSssk
kSksk....kSksk
kSssk....kSszk
kWksk....kskzk
kSsssk..kssszk
.kSksskksskzk.
.kSsssssssszk.
..kSskssksz k.
...kkzzzzkk...
.....kkkk.....""",
"play": """
..kk........
..kwkk......
..kwwwkk....
..kwwwwwkk..
..kwwwwwwwk.
..kwwwwwwqk.
..kwwwwqkk..
..kwwqkk....
..kqkk......
..kk........""",
"sound": """
.....kk.......
....kwk...kk..
...kwwk.k..kk.
kkkwwwk.kk..kk
kwwwwwk..kk.kk
kwwwwwk..kk.kk
kqqwwwk..kk.kk
kkkqwwk.kk..kk
...kqwk.k..kk.
....kqk...kk..
.....kk.......""",
"mute": """
.....kk.......
....kwk.......
...kwwk.kk..kk
kkkwwwk.kkkkkk
kwwwwwk..kkkk.
kwwwwwk...kk..
kqqwwwk..kkkk.
kkkqwwk.kkkkkk
...kqwk.kk..kk
....kqk.......
.....kk.......""",
"full": """
kkkkkk..kkkkkk
kwwwk....kwwwk
kwwk......kwwk
kwkwk....kwkwk
kk.kwk..kwk.kk
....k....k....
....k....k....
kk.kwk..kwk.kk
kwkwk....kwkwk
kwwk......kwwk
kwwwk....kwwwk
kkkkkk..kkkkkk""",
"home": """
......kk......
.....kwwk.....
....kwwwwk....
...kwwwwwwk...
..kwwwwwwwwk..
.kwwwwwwwwwwk.
kkkwwwwwwwwkkk
..kwwkkkkwwk..
..kwwkqqkwwk..
..kwwkqqkwwk..
..kqqkqqkqqk..
..kkkkkkkkkk..""",
"talk": """
..kkkkkkkkkk..
.kwwwwwwwwwwk.
kwwwwwwwwwwwwk
kwwkkwkkwkkwwk
kwwkkwkkwkkwwk
kwwwwwwwwwwwwk
kqwwwwwwwwwwqk
.kqqwwwqqqqqk.
..kkkwwkkkkk..
...kwqk.......
...kkk........""",
"menu": """
kkkkkkkkkkkk
kwwwwwwwwwwk
kkkkkkkkkkkk
............
kkkkkkkkkkkk
kwwwwwwwwwwk
kkkkkkkkkkkk
............
kkkkkkkkkkkk
kwwwwwwwwwwk
kkkkkkkkkkkk""",
"tools": """
.kkkkkk.......
kSWSSSSkk.....
kSsssssSWk....
kzzssszzzk....
.kkkbBkkk.....
....kbBk......
....kbBk......
.....kbBk.....
.....kbBk.....
......kbBk....
......kbBk....
.......kbbk...
.......kcck...
........kk....""",
"letter": """
.....kkkk.....
....kwwwwk....
....kwwwwk....
...kwwkkwwk...
...kwwkkwwk...
..kwwk..kwwk..
..kwwkkkkwwk..
.kwwwwwwwwwwk.
.kwwkkkkkkwwk.
kqqk......kqqk
kkkk......kkkk""",
"pint": """
..kkkkkkkkkk..
.kRRRrrrrrmmk.
.kkkkkkkkkkkk.
..kwRwRwRwrk..
..kwRwRwRwrk..
..kwwwwwwwqk..
..kwrrrrrrqk..
..kwwrrrrwqk..
...kwwrrwqk...
...kwwwwwqk...
...kwRwRwrk...
...kkkkkkkk...""",
"pip_on": """
..kkkk..
.kgOOok.
kgOOoodk
kOOooodk
kOoooddk
kooodddk
.koddDk.
..kkkk..""",
"pip_off": """
..kkkk..
.kZZzzk.
kZZzzzzk
kZzzzzzk
kZzzzzzk
kzzzzzzk
.kzzzzk.
..kkkk..""",
"dot": """
..kkkk..
.kRRrrk.
kRwRrrmk
kRRrrrmk
krrrrrmk
krrrrmmk
.krmmmk.
..kkkk..""",
"more": """
kkkkkkkkkk
kRRrrrrrmk
.kRrrrrmk.
..kRrrmk..
...krmk...
....kk....""",
"tick": """
..........kk
.........kEk
........kEEk
kk.....kEek.
kEk...kEek..
kEEk.kEek...
.kEEkEek....
..kEEek.....
...kek......
....k.......""",
"plus": """
...kkkkk...
...kwwwk...
...kwwwk...
kkkkwwwkkkk
kwwwwwwwwwk
kwwwwwwwwwk
kwwwwwwwwwk
kkkkwwwkkkk
...kwwwk...
...kwwwk...
...kkkkk...""",
}
# the two hoof care pots, which have no 3D model
ITEMS = {"hoof_hardener": """
.......kkkkkkkk.......
.......kSSssszk.......
.......kSssszzk.......
.......kkkkkkkk.......
........kSsszk........
......kkkSsszkkk......
.....kWSsssssszzk.....
....kWSssssssssszk....
....kSssssssssszzk....
....kwwwwwwwwwwwqk....
....kwwwtttttwwwqk....
....kwwttkkkttwwqk....
....kwwtk...ktwwqk....
....kwwtk.w.ktwwqk....
....kwwtk.w.ktwwqk....
....kwwttkwkttwwqk....
....kwwwttttuwwwqk....
....kwwwwwwwwwwwqk....
....ktttttttttttuk....
....kSsssssssssszk....
....kSssssssssszzk....
....kzsssssssszzZk....
.....kkkkkkkkkkkk.....""", "tough_hoof_balm": """
......kkkkkkkkkkkk......
...kkkggOOOOOOOoodkkk...
..kgOOOOOoooooooooddDk..
.kOOoookkkkkkkkkkooodDk.
.kOoookwwwwwwwwwwkoodDk.
.kdoookwwrrwwrrwwkodDDk.
.kkdddkwwrrwwrrwwkdDDkk.
.kRkkkkwwrrwwrrwwkkkkmk.
.kRRRrkkwwrrrrwwkkrrmmk.
.kRRrrrrkkkkkkkkrrrrmmk.
.kRrrrrrrrrrrrrrrrrrmmk.
.kRwwwwwwwwwwwwwwwwqmmk.
.kRwrrwrrrwrrwwrrrwqmmk.
.kRwwwwwwwwwwwwwwwwqmmk.
.kRrrrrrrrrrrrrrrrrrmMk.
.kmrrrrrrrrrrrrrrrrmMMk.
..kkmmmmmmmmmmmmmmMMkk..
....kkkkkkkkkkkkkkkk...."""}
ICONS.update({"@" + k: v for k, v in ITEMS.items()})
for n, art in ICONS.items():
    rows = [r.replace(" ", "z") for r in art.strip("\n").split("\n")]
    w = max(map(len, rows)); a = new(w, len(rows))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if KEY[ch]: a[y, x] = KEY[ch]
    save(a, "item_" + n[1:] if n[0] == "@" else "icon_" + n)
