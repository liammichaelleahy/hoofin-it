"""sheet.py out.png cols width img...  : contact sheet with names"""
import sys, os
from PIL import Image, ImageDraw
out, cols, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); fs = sys.argv[4:]
ims = []
for f in fs:
    im = Image.open(f).convert("RGB"); h = round(im.height * w / im.width); ims.append(im.resize((w, h), Image.LANCZOS))
h = max(i.height for i in ims); rows = -(-len(ims) // cols)
s = Image.new("RGB", (cols * w, rows * (h + 16)), "white"); d = ImageDraw.Draw(s)
for k, (f, im) in enumerate(zip(fs, ims)):
    x, y = k % cols * w, k // cols * (h + 16); s.paste(im, (x, y + 16)); d.text((x + 4, y + 2), os.path.basename(f), fill="black")
s.save(out)
