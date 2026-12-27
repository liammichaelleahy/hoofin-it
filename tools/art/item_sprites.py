"""Turns the game's own tool and find models into pixel sprites for the menus (godot/ui/art/item_*.png).
Godot takes a clean picture of each (scenes/sprite_shoot.tscn), then this shrinks it, keeps a few
colours and adds a dark outline.  python3 tools/art/item_sprites.py [folder of pictures already taken]"""
import glob, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "godot", "ui", "art"); GODOT = os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot")
INK = (42, 22, 38, 255)
src = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp()
if len(sys.argv) < 2 or not glob.glob(src + "/*.png"):
    subprocess.run([GODOT, "--path", ROOT + "/godot", "--resolution", "160x120", "res://scenes/sprite_shoot.tscn", "--", "out=" + src], timeout=80, check=True)

def sprite(path, size, colours):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255
    n = size - 2; k = a.shape[0] / n
    pre = a.copy(); pre[..., :3] *= pre[..., 3:]
    g = np.zeros((n, n, 4))
    for y in range(n):
        for x in range(n):
            g[y, x] = pre[int(y * k):int((y + 1) * k), int(x * k):int((x + 1) * k)].mean((0, 1))
    al = g[..., 3]; rgb = g[..., :3] / np.maximum(al[..., None], 1e-4)
    on = al > .4
    rgb = np.clip((rgb - .5) * 1.16 + .47, 0, 1); grey = rgb.mean(2, keepdims=True); rgb = np.clip(grey + (rgb - grey) * 1.18, 0, 1)
    q = Image.fromarray((rgb[on][None] * 255).astype(np.uint8)).quantize(colours, method=Image.Quantize.MEDIANCUT, dither=0).convert("RGB")
    im = np.zeros((size, size, 4), np.uint8); big = np.zeros((size, size), bool); big[1:-1, 1:-1] = on
    tmp = np.zeros((n, n, 4), np.uint8); tmp[on] = np.c_[np.asarray(q)[0], np.full(on.sum(), 255)]
    im[1:-1, 1:-1] = tmp
    edge = np.zeros_like(big); edge[1:] |= big[:-1]; edge[:-1] |= big[1:]; edge[:, 1:] |= big[:, :-1]; edge[:, :-1] |= big[:, 1:]
    im[edge & ~big] = INK
    return Image.fromarray(im)

made = []
for f in sorted(glob.glob(src + "/*.png")):
    n = os.path.basename(f)[:-4]; tool = n.startswith("tool_")
    s = sprite(f, 40 if tool else 26, 18 if tool else 14); s.save(os.path.join(OUT, "item_%s.png" % n.split("_", 1)[1])); made.append(s)
print(len(made), "sprites")
if os.environ.get("SHEET"):
    im = Image.new("RGB", (10 * 44, (len(made) + 9) // 10 * 44), "#f1dab0")
    for i, s in enumerate(made): im.paste(s, (i % 10 * 44 + 2, i // 10 * 44 + 2), s)
    im.resize((im.width * 4, im.height * 4), 0).save(os.environ["SHEET"])
