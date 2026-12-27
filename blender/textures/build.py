"""The painted pictures for things the game shapes itself (the hoof's wall and rim, the horseshoes).
Run:  python3 blender/textures/build.py      (needs numpy and Pillow)
Writes godot/look/tex/*.png. They're painted soft; the game turns them into pixels (scripts/look/pix.gd)."""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "look", "tex")
rnd = np.random.default_rng(11)


def noise(w, h, fx, fy, oct=3):
    """Smooth noise 0..1 that tiles both ways: fx, fy lumps across and down"""
    out = np.zeros((h, w)); amp = 1.0; tot = 0.0
    for o in range(oct):
        gx, gy = max(1, int(fx * 2 ** o)), max(1, int(fy * 2 ** o))
        g = rnd.random((gy, gx))
        x = np.arange(w) / w * gx; y = np.arange(h) / h * gy
        x0 = x.astype(int); y0 = y.astype(int)
        tx = x - x0; ty = y - y0
        tx = tx * tx * (3 - 2 * tx); ty = (ty * ty * (3 - 2 * ty))[:, None]
        a = g[y0 % gy][:, x0 % gx]; b = g[y0 % gy][:, (x0 + 1) % gx]
        c = g[(y0 + 1) % gy][:, x0 % gx]; d = g[(y0 + 1) % gy][:, (x0 + 1) % gx]
        out += amp * ((a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty)
        tot += amp; amp *= 0.5
    return out / tot


def ramp(v, stops):
    """Colours along a ramp: stops are (value, '#hex')"""
    xs = [s[0] for s in stops]
    cs = np.array([[int(s[1][i:i + 2], 16) for i in (1, 3, 5)] for s in stops], float)
    return np.stack([np.interp(v, xs, cs[:, k]) for k in range(3)], -1)


def save(name, rgb):
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def wall():
    """The outside of the hoof: rows run from the ground edge (top) to the hairline (bottom).
    Growth rings run round it, fine tubes run down it; chipped and pale at the ground, waxy by the hair"""
    w, h = 512, 128
    y = np.linspace(0, 1, h)[:, None]
    wob = (noise(w, h, 5, 1, 2) - 0.5) * 0.09
    rings = 0.5 + 0.5 * np.sin((y + wob) * 2 * np.pi * 6.5)
    tubes = noise(w, h, 90, 1, 2)
    v = 0.46 + 0.16 * (rings - 0.5) + 0.26 * (tubes - 0.5) + 0.22 * (noise(w, h, 9, 2) - 0.5)
    v += 0.24 * np.clip(1 - y / 0.12, 0, 1) - 0.20 * np.clip((y - 0.8) / 0.2, 0, 1)     # worn edge, shade under the hair
    chips = noise(w, h, 40, 6, 2)
    v = np.where((y < 0.16) & (chips > 0.63), v - 0.24, v)
    save("wall", ramp(v, [(0.0, "#2c2430"), (0.25, "#4b3b3a"), (0.5, "#7a6250"), (0.75, "#a98d6c"), (1.0, "#dcc59b")]))


def horn():
    """The wall seen end-on, in greys (the game tints it: dark and weathered, or fresh and pale).
    Across is round the hoof, down is from its inner edge to its outer edge: fine layers and radial cracks"""
    w, h = 512, 64
    y = np.linspace(0, 1, h)[:, None]
    v = 0.84 + 0.16 * (noise(w, h, 46, 1, 2) - 0.5) + 0.16 * (noise(w, h, 5, 9, 2) - 0.5)
    v += 0.16 * np.exp(-((y - 0.1) / 0.06) ** 2) - 0.34 * np.clip((y - 0.8) / 0.2, 0, 1)
    v += 0.14 * np.exp(-((y - 0.76) / 0.05) ** 2)
    for i in range(16):
        x = rnd.integers(0, w); n = rnd.integers(12, 40)
        v[h - n:, x:x + 3] -= 0.28
    save("horn", np.repeat((np.clip(v, 0, 1) * 255)[..., None], 3, -1))


def shoe(rusty):
    """A horseshoe unrolled: across is heel to heel, down is outer edge to inner edge.
    Matches the profile in shoes/shoe.gd: outer side 0-0.1, face 0.1-0.9 with the groove at 0.3, inner side 0.9-1"""
    w, h = 1024, 64
    x = np.linspace(0, 1, w)[None, :]; y = np.linspace(0, 1, h)[:, None]
    big = noise(w, h, 26, 2); fine = noise(w, h, 60, 14, 2)
    v = 0.60 + (0.26 if rusty else 0.10) * (big - 0.5) + 0.2 * (fine - 0.5)
    v += 0.24 * np.exp(-((y - 0.12) / 0.022) ** 2) + 0.24 * np.exp(-((y - 0.88) / 0.022) ** 2)     # bright edges
    v -= 0.22 * ((y < 0.09) | (y > 0.91))
    toe = np.clip(1 - np.abs(x - 0.5) / 0.1, 0, 1)
    v += 0.12 * toe * (y > 0.1) * (y < 0.9)                                  # worn shiny at the toe
    for i in range(90 if rusty else 420):                                    # scuffs along it
        r = rnd.integers(8, h - 8); a = rnd.integers(0, w - 90); n = rnd.integers(20, 90)
        v[r:r + (1 if rusty else rnd.integers(1, 3)), a:a + n] += rnd.uniform(-0.10, 0.14)
    # the groove: dark in its bottom, a lit lip on the inner side; it stops short of the toe and heels
    along = np.interp(np.abs(x - 0.5), [0.09, 0.115, 0.4, 0.43], [0, 1, 1, 0])
    v -= 0.42 * along * np.exp(-(np.abs(y - 0.305) / 0.055) ** 6)
    v += 0.2 * along * np.exp(-((y - 0.395) / 0.016) ** 2)
    if rusty:
        steel = ramp(v, [(0.0, "#241c20"), (0.35, "#51434a"), (0.6, "#81747a"), (0.85, "#b3a8a2"), (1.0, "#d8ccb8")])
        rust = ramp(v, [(0.0, "#2a1418"), (0.35, "#5a2c20"), (0.6, "#8c4c2a"), (0.85, "#b97a45"), (1.0, "#dcab70")])
        m = np.clip((noise(w, h, 40, 4, 3) - 0.40 - 0.10 * toe) * 6, 0, 1)[..., None]
        save("shoe_rust", steel * (1 - m) + rust * m)
    else:
        save("shoe_steel", ramp(v, [(0.0, "#28304a"), (0.35, "#5f6e88"), (0.6, "#9aa9bb"), (0.8, "#cfd9e2"), (1.0, "#fdfcf2")]))


os.makedirs(OUT, exist_ok=True)
wall(); horn(); shoe(True); shoe(False)
