"""What you see out of the barn window, painted with numbers: sky, a big soft cloud, hills, a paddock and its fence.
One for each day's season (Liam, Dec 29); barn/barn_set.gd VIEWS picks. Just these, in a few seconds:
  Blender -b --factory-startup --python blender/barn_set/view.py
"""
import os
import bpy
import numpy as np

def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)

SUMMER = dict(sky=["#d9f1f2", "#a9dcf0", "#6fbdea", "#4a9fe0"], cloud=["#b9c9e6", "#dbe6f2", "#fbfaf2", "#fffdf2"], far=["#7fb49a", "#93c2a8", "#a9d0b8"],
              trees=[["#2f6a55", "#46885a", "#6cab5c", "#9acb68"]], grass=["#5f9f45", "#79b64c", "#97cb58", "#b4da6a"], tufts=["#6aa648", "#c3e27a"],
              path=["#c79a62", "#d9b277", "#ecd09a"])
LOOKS = {
    "": SUMMER,
    # day 2, spring: blossom on the trees, flowers all over the meadow
    "_spring": dict(SUMMER, sky=["#f3f1e6", "#c9e8ee", "#94d0ec", "#69b4e4"], trees=[["#b0567c", "#d97f9c", "#f3abbb", "#ffdbdc"], ["#c98a9c", "#e8b6be", "#fbdcdc", "#fff4ec"]],
                    grass=["#63ad4c", "#83c455", "#a4d862", "#c6e878"], flowers=["#f7d24a", "#fff6e6", "#ee7fa0", "#a58be0"]),
    # day 3, autumn: every tree a different red or gold, a stubble field, leaves coming down
    "_autumn": dict(SUMMER, sky=["#fbe6bf", "#f0d9b8", "#b9c9cc", "#86aec4"], cloud=["#c0a9ae", "#dfc6b8", "#f7e6cf", "#fff6e2"], far=["#a07c6a", "#b8957a", "#ccb08c"],
                    trees=[["#7a2a26", "#b0402a", "#d9662e", "#f29a48"], ["#93551f", "#c98526", "#ebb23a", "#fbd96a"], ["#5e2a2e", "#8f3530", "#c04e34", "#e27a44"]],
                    grass=["#8f7a34", "#b2943c", "#cfb04c", "#e6cc6c"], tufts=["#a4842f", "#f0dc8a"], falling=["#d9662e", "#ebb23a", "#b0402a"], ground=["#d9662e", "#c98526", "#b0402a"]),
    # day 4, winter: snow on everything, bare trees, more on the way
    "_winter": dict(SUMMER, sky=["#e8edf4", "#cfdcea", "#aec4dc", "#93aecd"], cloud=["#a9b8d0", "#c4d0e2", "#dfe7f0", "#f2f5f8"], far=["#a9bcd4", "#bccbdf", "#d2deec"],
                    trees=None, grass=["#b4c8e0", "#d3e0ef", "#eaf1f8", "#fbfcfd"], tufts=["#c2d2e6", "#ffffff"], path=["#a8bcd8", "#bccde4", "#d3dfee"], snow=True),
    # day 5: evening gold, and far off, over the hills, somewhere you haven't been yet
    "_myth": dict(SUMMER, sky=["#ffe2a8", "#fbb98e", "#d98aa6", "#7f6cb4"], cloud=["#b77aa0", "#e79c9c", "#ffc9a0", "#ffe9bf"], far=["#8f6f9c", "#a884a8", "#c49cb0"],
                  trees=[["#3a4a5e", "#56685e", "#8c8a5c", "#d0b068"]], grass=["#6f7a4a", "#949350", "#bcae5c", "#e6cb74"], tufts=["#7f8448", "#f6df8e"], olympus=True),
}


def paint(path, look="", w=640, h=600):
    L = LOOKS[look]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32); x /= w; y = 1 - y / h           # 0..1, y up
    rng = np.random.default_rng(2)
    img = np.zeros((h, w, 3), np.float32)
    def ramp(cols, t):
        t = np.clip(t, 0, 1) * (len(cols) - 1); i = np.minimum(t.astype(int), len(cols) - 2); f = (t - i)[..., None]
        c = np.array([rgb(c) for c in cols]); return c[i] * (1 - f) + c[i + 1] * f
    def put(mask, col): m = np.clip(mask, 0, 1)[..., None]; img[:] = img * (1 - m) + col * m
    img[:] = ramp(L["sky"], (y - 0.3) / 0.65)
    def cloud(cx, cy, s, seed):
        r = np.random.default_rng(seed); d = np.full((h, w), 9.0, np.float32)
        for k in range(9):
            px = cx + s * r.uniform(-1, 1); q = s * (0.42 - 0.24 * abs(px - cx) / s) * r.uniform(.8, 1.15)
            d = np.minimum(d, np.hypot(x - px, (y - cy - q * .55) * 1.05) / q)
        body = (d < 1) & (y > cy - s * .04)
        t = (y - cy) / (s * .75) + .25 * (1 - d) - .25 * (x - cx) / s
        put(body.astype(np.float32), ramp(L["cloud"], t))
    if L.get("olympus"):                                                                       # one great mountain, a white temple on it
        for px, py, s1, s2, flat in ((.60, .81, 1.2, 1.4, .07), (.40, .66, 1.0, 1.0, 0), (.82, .64, 1.0, 1.1, 0)):
            off = np.maximum(0, np.abs(x - px) - flat); edge = py - off * np.where(x < px, s1, s2) - .014 * np.abs(np.sin(x * 46 + px * 9))
            lit = ramp(["#6f5a96", "#8d6ea2", "#b98aac"], .5 + (px - x) * 5 + (y - py) * 1.5)
            put((y < edge).astype(np.float32), lit); put(((y < edge) & (y > py - .085 - .02 * np.sin(x * 60))).astype(np.float32), ramp(["#d8a8c0", "#fbd9c4", "#fff0d8"], .5 + (px - x) * 8))
        tx, ty = .60, .795
        box = lambda x0, x1, y0, y1, c: put(((x > tx + x0) & (x < tx + x1) & (y > ty + y0) & (y < ty + y1)).astype(np.float32), rgb(c))
        box(-.075, .075, 0, .014, "#fff3d8"); box(-.062, .062, .014, .062, "#c98aa8")
        for q in np.linspace(-.054, .054, 5): box(q - .007, q + .007, .014, .062, "#fff8e6")
        put((y < ty + .102 - np.abs(x - tx) * .42) & (y > ty + .062) & (np.abs(x - tx) < .078), rgb("#fff3d8"))
        for q in ((.12, .93), (.27, .86), (.90, .95), (.80, .88), (.45, .95)): put((np.abs(x - q[0]) + np.abs(y - q[1]) < .011).astype(np.float32), rgb("#fff6d0"))
        cloud(.44, .56, .17, 5); cloud(.84, .55, .15, 9)
    else: cloud(.66, .66, .24, 5); cloud(.16, .82, .17, 9); cloud(.98, .90, .13, 4)
    hill = lambda a, b, c, d: a + b * np.sin(x * c + d)
    far = hill(.42, .045, 5.2, .4) + .015 * np.sin(x * 17)
    put((y < far).astype(np.float32), ramp(L["far"], (y - far + .12) / .12))
    mid = hill(.335, .035, 6.5, 3.2)
    def bare(tx, y0, s):                                                                        # a winter tree: trunk and branches, snow along them
        def limb(x0, y0, a, ln, th, deep):
            x1, y1 = x0 + np.cos(a) * ln, y0 + np.sin(a) * ln
            t = np.clip(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / ln ** 2, 0, 1); d = np.hypot(x - x0 - t * (x1 - x0), y - y0 - t * (y1 - y0))
            put((d < th).astype(np.float32), rgb("#5c4c5e")); put(((d < th) & (y > y0 + t * (y1 - y0) + th * .25)).astype(np.float32), rgb("#f4f8fc"))
            if deep:
                for q in (-.55, .1, .6): limb(x1, y1, a + q, ln * .66, th * .72, deep - 1)
        limb(tx, y0, 1.57, s * .8, .0085, 2)
    for i, (tx, ts) in enumerate(((.08, .07), (.16, .055), (.80, .085), (.90, .06), (.71, .045))):          # round trees along the hill
        if L["trees"] is None: bare(tx, .335 + .035 * np.sin(tx * 6.5 + 3.2) - .02, ts * 1.25); continue
        ty = .335 + .035 * np.sin(tx * 6.5 + 3.2) + ts * .8
        d = np.hypot(x - tx, (y - ty) * .9) / ts + .045 * np.sin(np.arctan2(y - ty, x - tx) * 5 + tx * 30) + .03 * np.sin(np.arctan2(y - ty, x - tx) * 11)
        put(((np.abs(x - tx) < ts * .13) & (y < ty) & (y > ty - ts * 1.5)).astype(np.float32), rgb("#6a4a48"))
        put((d < 1).astype(np.float32), ramp(L["trees"][i % len(L["trees"])], .5 + (y - ty) / ts * .4 - (x - tx) / ts * .3))
    near = lambda q: .335 + .035 * np.sin(q * 6.5 + 3.2)
    g = ramp(L["grass"], (y / np.maximum(mid, .01)) + .12 * np.sin(x * 9 + y * 14))
    put((y < mid).astype(np.float32), g)
    for k in range(160):                                                                       # grass tufts
        gx, gy = rng.random(), rng.random() * .3; s = .006 + .012 * (.3 - gy)
        put(((np.abs(x - gx) < s) & (np.abs(y - gy) < s * 1.3)).astype(np.float32) * .6, rgb(L["tufts"][k % 2]))
    path_w = .02 + (.31 - y) * .28; pc = .42 + .10 * np.sin(y * 13)
    put(((np.abs(x - pc) < path_w) & (y < .30)).astype(np.float32) * .85, ramp(L["path"], y / .3))
    for key, n, top in (("flowers", 150, .30), ("ground", 60, .28)):
        for k in range(n if key in L else 0):
            gx, gy = rng.random(), rng.random() * top; s = .005 + .009 * (top - gy) / top
            put((np.hypot(x - gx, y - gy) < s).astype(np.float32), rgb(L[key][k % len(L[key])]))
    def rail(y0, y1, th, col, x0=-.1, x1=1.1):
        ln = y0 + (y1 - y0) * x; put(((np.abs(y - ln) < th) & (x > x0) & (x < x1)).astype(np.float32), rgb(col))
    for off in (.0, .062):                                                                    # the paddock fence
        rail(.150 + off - .006, .205 + off - .006, .016, "#a99a96"); rail(.150 + off, .205 + off, .0125, "#f7efe0")
    for px in (.05, .27, .49, .70, .90):
        b = .15 + .055 * px; put(((np.abs(x - px) < .017) & (y > b - .075) & (y < b + .105)).astype(np.float32), rgb("#fff8ea"))
        put(((np.abs(x - px - .012) < .006) & (y > b - .075) & (y < b + .105)).astype(np.float32), rgb("#b3a4a0"))
    if L.get("snow"):                                                                           # snow lying on the rails and posts, and coming down
        for off in (.0, .062): rail(.150 + off + .0135, .205 + off + .0135, .0065, "#ffffff")
        for px in (.05, .27, .49, .70, .90):
            b = .15 + .055 * px + .105; put(((x - px) / .024) ** 2 + ((y - b) / .016) ** 2 < 1, rgb("#ffffff"))
        for k in range(120):
            gx, gy = rng.random(), rng.random(); put((np.hypot(x - gx, y - gy) < rng.uniform(.004, .0085)).astype(np.float32), rgb("#ffffff"))
    for k in range(26 if "falling" in L else 0):
        gx, gy, a = rng.random(), .25 + .7 * rng.random(), rng.random() * 3
        u, v = (x - gx) * np.cos(a) + (y - gy) * np.sin(a), (y - gy) * np.cos(a) - (x - gx) * np.sin(a)
        put(((u / .014) ** 2 + (v / .007) ** 2 < 1).astype(np.float32), rgb(L["falling"][k % 3]))
    im = bpy.data.images.new("view", w, h, alpha=False); a = np.ones((h, w, 4), np.float32); a[..., :3] = img[::-1]
    im.pixels.foreach_set(a.ravel()); im.filepath_raw = path; im.file_format = "PNG"; im.save()
    print("VIEW", path)


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    for name in LOOKS: paint(os.path.join(root, "godot", "models", "barn_view%s.png" % name), name)
