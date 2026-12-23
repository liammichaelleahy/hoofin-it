"""What you see out of the barn window, painted with numbers: sky, a big soft cloud, hills, a paddock and its fence"""
import bpy
import numpy as np

def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)

def paint(path, w=640, h=600):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32); x /= w; y = 1 - y / h           # 0..1, y up
    rng = np.random.default_rng(2)
    img = np.zeros((h, w, 3), np.float32)
    def ramp(cols, t):
        t = np.clip(t, 0, 1) * (len(cols) - 1); i = np.minimum(t.astype(int), len(cols) - 2); f = (t - i)[..., None]
        c = np.array([rgb(c) for c in cols]); return c[i] * (1 - f) + c[i + 1] * f
    def put(mask, col): m = np.clip(mask, 0, 1)[..., None]; img[:] = img * (1 - m) + col * m
    img[:] = ramp(["#d9f1f2", "#a9dcf0", "#6fbdea", "#4a9fe0"], (y - 0.3) / 0.65)
    def cloud(cx, cy, s, seed):
        r = np.random.default_rng(seed); d = np.full((h, w), 9.0, np.float32)
        for k in range(9):
            px = cx + s * r.uniform(-1, 1); q = s * (0.42 - 0.24 * abs(px - cx) / s) * r.uniform(.8, 1.15)
            d = np.minimum(d, np.hypot(x - px, (y - cy - q * .55) * 1.05) / q)
        body = (d < 1) & (y > cy - s * .04)
        t = (y - cy) / (s * .75) + .25 * (1 - d) - .25 * (x - cx) / s
        put(body.astype(np.float32), ramp(["#b9c9e6", "#dbe6f2", "#fbfaf2", "#fffdf2"], t))
    cloud(.66, .66, .24, 5); cloud(.16, .82, .17, 9); cloud(.98, .90, .13, 4)
    hill = lambda a, b, c, d: a + b * np.sin(x * c + d)
    far = hill(.42, .045, 5.2, .4) + .015 * np.sin(x * 17)
    put((y < far).astype(np.float32), ramp(["#7fb49a", "#93c2a8", "#a9d0b8"], (y - far + .12) / .12))
    mid = hill(.335, .035, 6.5, 3.2)
    for tx, ts in ((.08, .07), (.16, .055), (.80, .085), (.90, .06), (.71, .045)):          # round trees along the hill
        ty = .335 + .035 * np.sin(tx * 6.5 + 3.2) + ts * .8
        d = np.hypot(x - tx, (y - ty) * .9) / ts + .045 * np.sin(np.arctan2(y - ty, x - tx) * 5 + tx * 30) + .03 * np.sin(np.arctan2(y - ty, x - tx) * 11)
        put(((np.abs(x - tx) < ts * .13) & (y < ty) & (y > ty - ts * 1.5)).astype(np.float32), rgb("#6a4a48"))
        put((d < 1).astype(np.float32), ramp(["#2f6a55", "#46885a", "#6cab5c", "#9acb68"], .5 + (y - ty) / ts * .4 - (x - tx) / ts * .3))
    near = lambda q: .335 + .035 * np.sin(q * 6.5 + 3.2)
    g = ramp(["#5f9f45", "#79b64c", "#97cb58", "#b4da6a"], (y / np.maximum(mid, .01)) + .12 * np.sin(x * 9 + y * 14))
    put((y < mid).astype(np.float32), g)
    for k in range(160):                                                                       # grass tufts
        gx, gy = rng.random(), rng.random() * .3; s = .006 + .012 * (.3 - gy)
        put(((np.abs(x - gx) < s) & (np.abs(y - gy) < s * 1.3)).astype(np.float32) * .6, rgb("#6aa648" if k % 2 else "#c3e27a"))
    path_w = .02 + (.31 - y) * .28; pc = .42 + .10 * np.sin(y * 13)
    put(((np.abs(x - pc) < path_w) & (y < .30)).astype(np.float32) * .85, ramp(["#c79a62", "#d9b277", "#ecd09a"], y / .3))
    def rail(y0, y1, th, col, x0=-.1, x1=1.1):
        ln = y0 + (y1 - y0) * x; put(((np.abs(y - ln) < th) & (x > x0) & (x < x1)).astype(np.float32), rgb(col))
    for off in (.0, .062):                                                                    # the paddock fence
        rail(.150 + off - .006, .205 + off - .006, .016, "#a99a96"); rail(.150 + off, .205 + off, .0125, "#f7efe0")
    for px in (.05, .27, .49, .70, .90):
        b = .15 + .055 * px; put(((np.abs(x - px) < .017) & (y > b - .075) & (y < b + .105)).astype(np.float32), rgb("#fff8ea"))
        put(((np.abs(x - px - .012) < .006) & (y > b - .075) & (y < b + .105)).astype(np.float32), rgb("#b3a4a0"))
    im = bpy.data.images.new("view", w, h, alpha=False); a = np.ones((h, w, 4), np.float32); a[..., :3] = img[::-1]
    im.pixels.foreach_set(a.ravel()); im.filepath_raw = path; im.file_format = "PNG"; im.save()
    print("VIEW", path)
