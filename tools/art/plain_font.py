"""Makes the painted menus' two reading fonts, both exactly on the menus' pixel grid (a pixel = 2 points):
  HoofinPlain7.ttf   drawn by hand below: capitals 7 pixels tall. The game shows it at size 20.
  HoofinPlain10.ttf  Jersey 10 (SIL Open Font License) resized so that its own pixels are 2 points, at size 40.
  python3 tools/art/plain_font.py       (needs fonttools)
Each letter is rows from the top, split by '/': '#' is ink. 7 rows down to the line, up to 2 more below it."""
import os
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
import importlib.util

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "ui", "fonts")
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixel_font.py")).read()
U = 100
_ns = {"U": U}; exec(src[src.index("def outline"):src.index("for PX in")], _ns); outline = _ns["outline"]

G = {
"A": " ### /#   #/#   #/#####/#   #/#   #/#   #", "B": "#### /#   #/#   #/#### /#   #/#   #/#### ",
"C": " ### /#   #/#    /#    /#    /#   #/ ### ", "D": "#### /#   #/#   #/#   #/#   #/#   #/#### ",
"E": "####/#   /#   /### /#   /#   /####", "F": "####/#   /#   /### /#   /#   /#   ",
"G": " ### /#   #/#    /#  ##/#   #/#   #/ ### ", "H": "#   #/#   #/#   #/#####/#   #/#   #/#   #",
"I": "###/ # / # / # / # / # /###", "J": "  ##/   #/   #/   #/   #/#  #/ ## ",
"K": "#   #/#  # /# #  /##   /# #  /#  # /#   #", "L": "#   /#   /#   /#   /#   /#   /####",
"M": "#   #/## ##/# # #/# # #/#   #/#   #/#   #", "N": "#   #/##  #/# # #/# # #/#  ##/#   #/#   #",
"O": " ### /#   #/#   #/#   #/#   #/#   #/ ### ", "P": "#### /#   #/#   #/#### /#    /#    /#    ",
"Q": " ### /#   #/#   #/#   #/# # #/#  # / ## #", "R": "#### /#   #/#   #/#### /# #  /#  # /#   #",
"S": " ####/#    /#    / ### /    #/    #/#### ", "T": "#####/  #  /  #  /  #  /  #  /  #  /  #  ",
"U": "#   #/#   #/#   #/#   #/#   #/#   #/ ### ", "V": "#   #/#   #/#   #/#   #/ # # / # # /  #  ",
"W": "#   #/#   #/#   #/# # #/# # #/## ##/#   #", "X": "#   #/#   #/ # # /  #  / # # /#   #/#   #",
"Y": "#   #/#   #/ # # /  #  /  #  /  #  /  #  ", "Z": "#####/    #/   # /  #  / #   /#    /#####",
"a": "//" " ## /   #/ ###/#  #/ ###", "b": "#   /#   /### /#  #/#  #/#  #/### ",
"c": "//" " ###/#   /#   /#   / ###", "d": "   #/   #/ ###/#  #/#  #/#  #/ ###",
"e": "//" " ## /#  #/####/#   / ###", "f": " ##/#  /###/#  /#  /#  /#  ",
"g": "//" " ###/#  #/#  #/#  #/ ###/   #/ ## ", "h": "#   /#   /### /#  #/#  #/#  #/#  #",
"i": "#/ /#/#/#/#/#", "j": "  #/   /  #/  #/  #/  #/  #/  #/## ",
"k": "#   /#   /#  #/# # /##  /# # /#  #", "l": "# /# /# /# /# /# /##",
"m": "//" "#### /# # #/# # #/# # #/# # #", "n": "//" "### /#  #/#  #/#  #/#  #",
"o": "//" " ## /#  #/#  #/#  #/ ## ", "p": "//" "### /#  #/#  #/#  #/### /#   /#   ",
"q": "//" " ###/#  #/#  #/#  #/ ###/   #/   #", "r": "//" "# #/## /#  /#  /#  ",
"s": "//" " ###/#   / ## /   #/### ", "t": " # / # /###/ # / # / # / ##",
"u": "//" "#  #/#  #/#  #/#  #/ ###", "v": "//" "#   #/#   #/ # # / # # /  #  ",
"w": "//" "# # #/# # #/# # #/# # #/ # # ", "x": "//" "#   #/ # # /  #  / # # /#   #",
"y": "//" "#  #/#  #/#  #/#  #/ ###/   #/ ## ", "z": "//" "####/   #/ ## /#   /####",
"0": " ### /#   #/#  ##/# # #/##  #/#   #/ ### ", "1": " # /## / # / # / # / # /###",
"2": " ### /#   #/    #/   # /  #  / #   /#####", "3": " ### /#   #/    #/  ## /    #/#   #/ ### ",
"4": "   # /  ## / # # /#  # /#####/   # /   # ", "5": "#####/#    /#### /    #/    #/#   #/ ### ",
"6": " ### /#    /#    /#### /#   #/#   #/ ### ", "7": "#####/    #/   # /   # /  #  /  #  /  #  ",
"8": " ### /#   #/#   #/ ### /#   #/#   #/ ### ", "9": " ### /#   #/#   #/ ####/    #/    #/ ### ",
".": "//////#", ",": "/////" " #/ #/# ", "!": "#/#/#/#/#/ /#", "?": " ### /#   #/    #/   # /  #  /     /  #  ",
":": "//#/ / / /#", ";": "//" " #/  /  /  / #/# ", "'": "#/#", "\"": "# #/# #", "-": "////###", "+": "//" "  #  /  #  /#####/  #  /  #  ",
"=": "///####/    /####", "_": "///////#####", "/": "   #/   #/  # /  # / #  / #  /#   ", "\\": "#   /#   / #  / #  /  # /  # /   #",
"(": " #/# /# /# /# /# / #", ")": "# / #/ #/ #/ #/ #/# ", "[": "##/# /# /# /# /# /##", "]": "##/ #/ #/ #/ #/ #/##",
"{": " ##/ # / # /#  / # / # / ##", "}": "## / # / # /  #/ # / # /## ", "<": "//" "  #/ # /#  / # /  #", ">": "//" "#  / # /  #/ # /#  ",
"$": "  #  / ####/# #  / ### /  # #/#### /  #  ", "%": "#   #/#  # /   # /  #  / #   / #  #/#   #", "&": " ##  /#  # /# #  / #   /# # #/#  # / ## #",
"#": " # # / # # /#####/ # # /#####/ # # / # # ", "*": "/# #/ # /# #", "@": " ### /#   #/# ###/# # #/# ###/#    / ### ", "^": " # /# #", "~": "///" " # #/# # ", "|": "#/#/#/#/#/#/#/#/#", "`": "# / #",
"\u00b7": "///##/##", "\u00d7": "//" "#   #/ # # /  #  / # # /#   #", "\u2019": "#/#", "\u2018": "#/#", "\u201c": "# #/# #", "\u201d": "# #/# #",
"\u2026": "//////# # #", "\u2013": "////####", "\u2014": "////######", "\u00e9": "   #/  # / ## /#  #/####/#   / ###", "\u00f1": " # #/# # /### /#  #/#  #/#  #/#  #", "\u20ac": "  ###/ #   /#### / #   /#### / #   /  ###",
}

def small():
    glyphs, metrics, cmap = {}, {}, {}
    pen = TTGlyphPen(None); glyphs[".notdef"] = pen.glyph(); metrics[".notdef"] = (5 * U, 0)
    glyphs["space"] = TTGlyphPen(None).glyph(); metrics["space"] = (4 * U, 0); cmap[32] = "space"; cmap[0xA0] = "space"
    for ch, art in G.items():
        rows = art.split("/") if ch not in ("/",) else art.split("/")
        on = {(x, 6 - y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "#"}
        name = "u%04X" % ord(ch); pen = TTGlyphPen(None); outline(on, pen)
        glyphs[name] = pen.glyph(); metrics[name] = ((max(x for x, _ in on) + 2) * U, 0); cmap[ord(ch)] = name
    fb = FontBuilder(10 * U, isTTF=True)
    fb.setupGlyphOrder(list(glyphs)); fb.setupCharacterMap(cmap); fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({k: (a, getattr(glyphs[k], "xMin", 0)) for k, (a, _) in metrics.items()})
    up, down = 9 * U, 2 * U       # capitals sit in the middle of the line, so words sit in the middle of buttons
    fb.setupHorizontalHeader(ascent=up, descent=-down)
    fb.setupNameTable({"familyName": "Hoofin Plain 7", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=up, sTypoDescender=-down, usWinAscent=up, usWinDescent=down); fb.setupPost()
    fb.save(os.path.join(ROOT, "HoofinPlain7.ttf")); print("HoofinPlain7.ttf", len(cmap), "characters")

def medium():
    f = TTFont(os.path.join(ROOT, "Jersey10.ttf"))
    f["head"].unitsPerEm = 1500                    # its pixels are 75 units: at size 40 each is 2 points
    for t, a, d in (("hhea", "ascent", "descent"), ("OS/2", "sTypoAscender", "sTypoDescender")):
        setattr(f[t], a, 900); setattr(f[t], d, -225)
    f["hhea"].lineGap = 0; f["OS/2"].sTypoLineGap = 0; f["OS/2"].usWinAscent = 900; f["OS/2"].usWinDescent = 225
    for n in f["name"].names:
        if n.nameID in (1, 4, 6, 16): n.string = "HoofinPlain10" if n.nameID == 6 else "Hoofin Plain 10"
    f.save(os.path.join(ROOT, "HoofinPlain10.ttf")); print("HoofinPlain10.ttf")

small(); medium()
