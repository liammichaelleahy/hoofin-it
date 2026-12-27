"""Makes godot/ui/fonts/HoofinSlab11, 14, 17 and 28.ttf: Alfa Slab One (a wood-type ranch poster face, free
under the SIL Open Font License) redrawn as pixels, for the game's headings and numbers. The number is
how many pixels tall it is, and the game shows it at twice that (28, 34, 56), so its pixels are the
same size as the menu pieces'. Every pixel is a real square in the font, so it never blurs.
  python3 tools/art/pixel_font.py        (needs Pillow and fonttools)
Fix a letter by hand in FIX[(size, letter)]: rows of '#' and '.', top row first."""
import os
from PIL import Image, ImageDraw, ImageFont
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "ui", "fonts")
SRC = os.path.join(ROOT, "AlfaSlabOne.ttf")
U, BIG = 100, 16                    # font units a pixel, oversampling
CHARS = [chr(c) for c in range(32, 127)] + list("\u00b7\u00d7\u2019\u2018\u201c\u201d\u2026\u2013\u2014\u00e9\u00e8\u00f1\u00e1\u00ed\u00f3\u00fa\u00fc\u00e7\u00a1\u00bf\u00c9")
FIX = {}
have = TTFont(SRC).getBestCmap()


def pixels(ch, src, ASC):
    ROWS = ASC + ASC // 2
    w = max(1, round(src.getlength(ch) / BIG))
    im = Image.new("L", ((w + 6) * BIG, ROWS * BIG), 0)
    ImageDraw.Draw(im).text((3 * BIG, ASC * BIG), ch, font=src, fill=255, anchor="ls")
    im = im.resize((w + 6, ROWS), Image.BOX)
    on = {(x - 3, ASC - 1 - y) for y in range(ROWS) for x in range(w + 6) if im.getpixel((x, y)) > 122}
    return on, w


def outline(on, pen):
    """Trace the edge of the filled pixels as closed loops (outer ones clockwise, holes the other way)"""
    nxt = {}
    for x, y in on:
        for a, b, out in (((x, y), (x, y + 1), (x - 1, y)), ((x, y + 1), (x + 1, y + 1), (x, y + 1)),
                          ((x + 1, y + 1), (x + 1, y), (x + 1, y)), ((x + 1, y), (x, y), (x, y - 1))):
            if out not in on:
                nxt.setdefault(a, []).append(b)
    while nxt:
        start = next(iter(nxt)); p = start; loop = [p]; came = None
        while True:
            opts = nxt[p]
            q = opts[0]
            if len(opts) > 1 and came:            # two loops touch at a corner: turn right, so they stay apart
                right = (came[1], -came[0])
                q = next((o for o in opts if (o[0] - p[0], o[1] - p[1]) == right), opts[0])
            opts.remove(q)
            if not opts: del nxt[p]
            came = (q[0] - p[0], q[1] - p[1]); p = q
            if p == start: break
            loop.append(p)
        pts = [c for i, c in enumerate(loop) if (loop[i - 1][0] - c[0]) * (loop[(i + 1) % len(loop)][1] - c[1]) != (loop[i - 1][1] - c[1]) * (loop[(i + 1) % len(loop)][0] - c[0])]
        pen.moveTo((pts[0][0] * U, pts[0][1] * U))
        for c in pts[1:]: pen.lineTo((c[0] * U, c[1] * U))
        pen.closePath()


for PX in (11, 14, 17, 28):
    src = ImageFont.truetype(SRC, PX * BIG)
    glyphs, metrics, cmap = {}, {}, {}
    pen = TTGlyphPen(None); glyphs[".notdef"] = pen.glyph(); metrics[".notdef"] = (8 * U, 0)
    for ch in CHARS:
        if ord(ch) not in have: print("no", ch); continue
        on, w = pixels(ch, src, PX + 1)
        if (PX, ch) in FIX:
            rows = FIX[(PX, ch)]; on = {(x, len(rows) - 1 - y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "#"}
        if on:                                       # one clear pixel each side, so letters never touch
            left = min(x for x, _ in on); on = {(x - left, y) for x, y in on}
            w = max(x for x, _ in on) + 2
        else: w = 5
        name = "u%04X" % ord(ch); pen = TTGlyphPen(None); outline(on, pen)
        glyphs[name] = pen.glyph(); metrics[name] = (w * U, 0); cmap[ord(ch)] = name
    fb = FontBuilder(PX * U, isTTF=True)
    fb.setupGlyphOrder(list(glyphs)); fb.setupCharacterMap(cmap); fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({k: (a, glyphs[k].xMin if hasattr(glyphs[k], "xMin") else 0) for k, (a, _) in metrics.items()})
    fb.setupHorizontalHeader(ascent=(PX - 1) * U, descent=-(PX // 4) * U)
    fb.setupNameTable({"familyName": "Hoofin Slab %d" % PX, "styleName": "Regular", "copyright": "Pixel version of Alfa Slab One, Copyright 2016 The Alfa Slab One Authors. SIL Open Font License 1.1."})
    fb.setupOS2(sTypoAscender=(PX - 1) * U, sTypoDescender=-(PX // 4) * U, usWinAscent=(PX - 1) * U, usWinDescent=(PX // 4) * U); fb.setupPost()
    fb.save(os.path.join(ROOT, "HoofinSlab%d.ttf" % PX)); print("HoofinSlab%d.ttf" % PX, len(cmap), "characters")
