"""keepsake_boards.py <folder of pictures and PLACE logs> <out folder>
Puts together the pictures from the game's --keepsake-boards (barn/keepsakes.gd): three boards for each animal.
  <id>_1.jpg  the animal leaning in, its face, its hoof
  <id>_2.jpg  the keepsake by itself, from two sides
  <id>_3.jpg  the barn without the hoof and with it, the keepsake circled"""
import sys, os, glob, re
from PIL import Image, ImageDraw, ImageFont
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
W, GAP, BAR = 1200, 10, 44
FONT = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Bold.ttf", 28)
place = {}
for f in glob.glob(os.path.join(src, "*.txt")):
    for m in re.finditer(r"PLACE (\w+) (\S+) (\S+) (\S+) (\S+)", open(f).read()):
        place[m[1]] = [float(v) for v in m.groups()[1:]]

def pic(name, w, h, ring=None):
    """One picture filling w x h, trimmed evenly round the edges, the keepsake circled"""
    im = Image.open(os.path.join(src, name + ".png")).convert("RGB")
    k = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    if ring:
        x0, y0, x1, y1 = ring[0] * im.width, ring[1] * im.height, ring[2] * im.width, ring[3] * im.height
        cx, cy, r = (x0 + x1) / 2, (y0 + y1) / 2, max(x1 - x0, y1 - y0) * 0.62 + 12
        d = ImageDraw.Draw(im)
        d.ellipse((cx - r - 3, cy - r - 3, cx + r + 3, cy + r + 3), outline="#3b1c26", width=11)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline="#ffe14d", width=5)
    x, y = (im.width - w) // 2, (im.height - h) // 2
    return im.crop((x, y, x + w, y + h))

def board(rows, to):
    """rows: lists of (label, picture)"""
    h = sum(r[0][1].height + BAR for r in rows) + GAP * (len(rows) - 1)
    b = Image.new("RGB", (W, h), "white"); d = ImageDraw.Draw(b); y = 0
    for r in rows:
        x = 0
        for label, im in r:
            d.text((x + 4, y + 5), label, fill="#3b2a24", font=FONT)
            b.paste(im, (x, y + BAR)); x += im.width + GAP
        y += r[0][1].height + BAR + GAP
    b.save(to, quality=86)

half = (W - GAP) // 2
for k in sorted(place):
    p = os.path.join(out, k)
    board([[("The animal, leaning in", pic(k + "_animal", W, 675))],
           [("Its face", pic(k + "_face", half, 496)), ("Its hoof", pic(k + "_hoof", half, 496))]], p + "_1.jpg")
    board([[("The keepsake by itself", pic(k + "_thing0", half, 496)), ("Turned", pic(k + "_thing1", half, 496))]], p + "_2.jpg")
    board([[("In the barn, no hoof", pic(k + "_without", W, 675, place[k]))],
           [("In the barn, with the hoof", pic(k + "_with", W, 675, place[k]))]], p + "_3.jpg")
# the ideas to pick from (--keepsake-options): one board each, by itself from two sides and in the barn
ideas = {m[1]: [float(v) for v in m.groups()[1:]] for f in glob.glob(os.path.join(src, "*.txt")) for m in re.finditer(r"IDEA (\w+) (\S+) (\S+) (\S+) (\S+)", open(f).read())}
for k in sorted(ideas):
    board([[("By itself", pic(k + "_thing0", half, 496)), ("Turned", pic(k + "_thing1", half, 496))], [("In the barn", pic(k + "_with", W, 675, ideas[k]))]], os.path.join(out, k) + ".jpg")
print(len(place), "animals", len(ideas), "ideas")
