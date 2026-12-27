extends RefCounted
## The game's look for text, buttons and cards, in one place, ported from the demo's CSS
## (the :root colours, .card, .btn and the "Saddle stitch" look, and the dark-mode .cover colours).
## Use it with  const Look := preload("res://scripts/ui/look.gd")  and then e.g.
##   Look.theme(false)                  -> the Theme for the in-game HUD (light paper)
##   Look.label("Hi", Look.display(), 22, Look.INK)
##   Look.button("Start", "primary", dark)
##
## Fonts: the demo uses Fraunces (serif, italic headings), Nunito (body) and Josefin Sans (the
## Lagan Studios intro), from Google Fonts. They are bundled in the game: we load
## them from godot/ui/fonts/ (free, SIL Open Font License, the OFL-*.txt files there).
## If a file is missing, it falls back to the same fonts the demo does (Georgia, Trebuchet...).
## Other fonts are being tried (Dec 13): see FONT_SETS below and ui/font_switch.gd (F2).
##
## Two looks (Dec 23): "painted pixels", the default, to match the 3D (pictures in ui/art/, drawn by
## tools/art/ui_kit.py), and "paper", the look before it. F6 flips between them (set_kit). Every box
## knows both (stitch_box.gd); anything that belongs to only one is marked with only().

const StitchBox := preload("res://scripts/ui/stitch_box.gd")

# ---------- the two looks ----------
const KITS := ["Painted pixels", "Paper"]

## Which look is on: 0 painted pixels, 1 paper
static func kit() -> int:
	return StitchBox.kit

static func painted() -> bool:
	return StitchBox.kit == 0

## Switch the look of everything under `root`. (font_switch.gd changes the fonts with it.)
static func set_kit(n: int, root: Node = null) -> void:
	StitchBox.kit = posmod(n, KITS.size())
	StitchBox.refresh_all()
	if root: _rekit(root)

static func _rekit(n: Node) -> void:
	if n is Control:
		if n.has_meta("only_kit"): n.visible = n.get_meta("only_kit") == kit()
		if n.has_meta("two_tone"): n.add_theme_color_override("font_color", n.get_meta("two_tone")[kit()])
		if n.has_meta("btn_look"): style_button.callv([n] + n.get_meta("btn_look"))
		if n.has_meta("btn_big"): big_letters(n)
		if n.has_meta("btn_pic"): _button_pic(n)
		if n.has_method("kit_changed"): n.call("kit_changed")
		n.queue_redraw()
	for c in n.get_children(): _rekit(c)

## Mark a control as belonging to one look only (0 painted, 1 paper): it hides in the other
static func only(c: Control, which: int) -> Control:
	c.set_meta("only_kit", which)
	c.visible = which == kit()
	return c

## Give a label one colour in the painted look and another in the paper one
static func two_tone(l: Control, painted_col: Color, paper_col: Color) -> Control:
	l.set_meta("two_tone", [painted_col, paper_col])
	l.add_theme_color_override("font_color", [painted_col, paper_col][kit()])
	return l


# ---------- colours (demo :root) ----------
const PAPER := Color("f5ecd9")
const PAPER_2 := Color("eadbbd")
const INK := Color("3b2f2a")
const MUTED := Color("6b5a4e")
const RUST := Color("a9472a")
const SAGE := Color("5f7a51")
const GOLD := Color("b8862b")
const ICE := Color("4f7fa8")
const NIGHT := Color("120c08")

# the warm dark version of the title screen and day cards (demo: .cover in dark mode)
const DARK := {"paper": Color("1a130f"), "paper_2": Color("2a1f18"), "ink": Color("f1e6d2"), "muted": Color("bba893"), "rust": Color("d9693f")}
const LIGHT := {"paper": PAPER, "paper_2": PAPER_2, "ink": INK, "muted": MUTED, "rust": RUST}

## The colour set for a screen that follows the device's light or dark mode
static func palette(dark: bool) -> Dictionary:
	return DARK if dark else LIGHT

## Is the computer in dark mode? (the title screen and day cards follow it)
static func is_dark() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--light": return false
		if a == "--dark": return true
	return DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()


# ---------- fonts ----------
# Font sets being tried (Liam, Dec 13: "the text needs to reflect the PS1/PS2 low-polygon style
# better"). A is today's fonts and stays the default. F2 (or the pause menu's Fonts button, or
# -- --font=3 on the command line) switches; see scripts/ui/font_switch.gd. Every font is free
# (SIL Open Font License), from Google Fonts' GitHub, with its OFL-*.txt next to it in ui/fonts/.
#
# Each set says, for "display" (big words, numbers and Hollis's lines), "body" (everything else)
# and "logo" (the Lagan Studios intro; every set keeps Josefin Sans for now):
#   file    the font file in ui/fonts/
#   italic  a separate file for italic headings (only Fraunces has one; the others stay upright)
#   bold    a second file for heavy text, for a font that comes in separate thicknesses
#   wght    for a font that holds every thickness (a "variable font"): [normal, heavy]
#   scale   how much bigger or smaller than the sizes the code asks for, to even out fonts that
#           run big or small (font_switch.gd applies it)
#   names   fonts on the computer to fall back on if the file is missing
# and "crisp": true draws the letters with hard pixel edges (no smoothing), for the pixel fonts.
const _LOGO := {"file": "JosefinSans.ttf", "wght": [300, 400], "names": ["Josefin Sans", "Futura", "Century Gothic", "Avenir Next", "sans-serif"]}
const FONT_SETS := [
	{"name": "A · Fraunces + Nunito (today's)",
		"display": {"file": "Fraunces.ttf", "italic": "Fraunces-Italic.ttf", "wght": [500, 700], "names": ["Fraunces", "Georgia", "Times New Roman", "serif"]},
		"body": {"file": "Nunito.ttf", "wght": [400, 800], "names": ["Nunito", "Avenir Next", "Trebuchet MS", "Segoe UI", "sans-serif"]},
		"logo": _LOGO},
	# B: a chunky, slightly condensed cartoon title face over a soft rounded sans, the Jak and
	# Daxter / Crash / Spyro platformer feel
	{"name": "B · Lilita One + Fredoka (platformer)",
		"display": {"file": "LilitaOne.ttf", "scale": 1.0},
		"body": {"file": "Fredoka.ttf", "wght": [450, 600]},
		"logo": _LOGO},
	# C: a heavy slab like a wood-type ranch poster, over a clean, slightly rounded sans
	{"name": "C · Alfa Slab One + Rubik (ranch poster)",
		"display": {"file": "AlfaSlabOne.ttf", "scale": 0.9},
		"body": {"file": "Rubik.ttf", "wght": [400, 650]},
		"logo": _LOGO},
	# D: pixel fonts with hard edges, like a PS1 menu
	{"name": "D · Jersey 10 + Pixelify Sans (pixel)", "crisp": true,
		"display": {"file": "Jersey10.ttf", "scale": 1.3},
		"body": {"file": "PixelifySans.ttf", "wght": [500, 700], "scale": 1.05},
		"logo": _LOGO},
	# E: round, bubbly and heavy, a friendlier take on B
	{"name": "E · Titan One + Baloo 2 (bubbly)",
		"display": {"file": "TitanOne.ttf", "scale": 0.92},
		"body": {"file": "Baloo2.ttf", "wght": [500, 750]},
		"logo": _LOGO},
	# F: an all-capitals sign face (late-90s arcade and racing menus) over a soft rounded sans
	{"name": "F · Bungee + Sniglet (arcade sign)",
		"display": {"file": "Bungee.ttf", "scale": 0.82},
		"body": {"file": "Sniglet.ttf", "bold": "Sniglet-ExtraBold.ttf"},
		"logo": _LOGO},
	# G: goes with the painted-pixel look (Dec 23). Alfa Slab One, C's ranch poster face, redrawn as
	# pixels (tools/art/pixel_font.py), and two plain ones for reading (tools/art/plain_font.py). Pixel letters only look right at
	# certain sizes, so "steps" says which file and size to use for each size the code asks for:
	# [up to this size, file, size]. All of them land on the same 2-point pixels as the boxes.
	{"name": "G · Hoofin' Slab + Plain (painted pixels)", "crisp": true,
		"display": {"file": "HoofinSlab17.ttf", "steps": [[17, "HoofinPlain7.ttf", 20], [23, "HoofinSlab14.ttf", 28], [49, "HoofinSlab17.ttf", 34], [999, "HoofinSlab28.ttf", 56]]},
		"body": {"file": "HoofinPlain7.ttf", "steps": [[19, "HoofinPlain7.ttf", 20], [999, "HoofinPlain10.ttf", 40]]},
		"speech": {"file": "HoofinPlain7.ttf", "steps": [[19, "HoofinPlain7.ttf", 20], [999, "HoofinPlain10.ttf", 40]]},
		"logo": _LOGO},
]
const PAINTED_FONTS := 6          # the set that goes with the painted look
const FONT_DIR := "res://ui/fonts/"

static var font_set := PAINTED_FONTS   # which of FONT_SETS is on
static var crisp_all := false     # the "No smoothing" text effect: hard pixel edges on every set
static var _fonts := {}           # key -> the FontVariation handed out (the same object for good)
static var _args := {}            # key -> [role, italic, heavy], to set it up again on a switch
static var _roles := {}           # FontVariation -> role, so font_switch.gd knows what a label uses
static var _crisp := {}           # file -> a copy of it with smoothing off

## One of the game's fonts. The same object is handed out every time, and a switch of font set
## changes what's inside it, so every label already using it changes too.
static func _font(key: String, role: String, italic: bool, heavy: bool) -> Font:
	if _fonts.has(key): return _fonts[key]
	var v := FontVariation.new()
	_fonts[key] = v
	_args[key] = [role, italic, heavy]
	_roles[v] = role
	_set_up(v, role, italic, heavy)
	return v

## Fill a font with the current set's choice for its role
static func _set_up(v: FontVariation, role: String, italic: bool, heavy: bool) -> void:
	var fs: Dictionary = FONT_SETS[font_set]
	var spec: Dictionary = fs.get(role, fs.display)        # only G has its own "speech"
	var file: String = spec.file
	if italic and spec.has("italic"): file = spec.italic
	if heavy and spec.has("bold"): file = spec.bold
	var path := FONT_DIR + file
	var wght: Array = spec.get("wght", [])
	var weight: int = wght[1 if heavy else 0] if wght.size() == 2 else (700 if heavy else 400)
	# change it quietly, then tell the labels once at the end (asked in between, the font is half-changed)
	v.set_block_signals(true)
	if ResourceLoader.exists(path):
		var base: Font = _crisp_copy(path) if (fs.get("crisp", false) or crisp_all) else load(path)
		# a variable font holds every thickness, so pick the one we want
		var axes := {TextServerManager.get_primary_interface().name_to_tag("wght"): weight} if wght.size() == 2 else {}
		if base == v.base_font and axes == v.variation_opentype:
			v.set_block_signals(false)
			return                              # no change for this one (the logo, in every set)
		v.base_font = base
		v.variation_opentype = axes
	else:
		# the file is missing: a font on the computer instead (demo: Georgia, Trebuchet...)
		var s := SystemFont.new()
		s.font_names = PackedStringArray(spec.get("names", ["sans-serif"]))
		s.font_weight = weight
		s.font_italic = italic
		s.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		v.base_font = s
		v.variation_opentype = {}
	v.set_block_signals(false)
	v.emit_changed()

## A copy of a font file drawn with hard pixel edges: no smoothing, no in-between positions
static func _crisp_copy(path: String) -> Font:
	if not _crisp.has(path):
		var f: FontFile = load(path).duplicate()
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_crisp[path] = f
	return _crisp[path]

## Switch to another font set (0 = A). Labels already on screen change at once; font_switch.gd
## evens out the sizes and adds the text effects.
static func use_font_set(n: int, crisp := crisp_all) -> void:
	font_set = posmod(n, FONT_SETS.size())
	crisp_all = crisp
	for key in _fonts:
		var a: Array = _args[key]
		_set_up(_fonts[key], a[0], a[1], a[2])

## "display", "body" or "logo" if this is one of the game's fonts, else ""
static func role_of(f: Font) -> String:
	return _roles.get(f, "")

## How much the current set scales a role's sizes (see FONT_SETS)
static func size_scale(role: String) -> float:
	var spec: Dictionary = FONT_SETS[font_set].get(role, FONT_SETS[font_set].display)
	return float(spec.get("scale", 1.0))

## The font and size to really use for a role at the size the code asked for: [font or null, size].
## (null = keep the role's own font; only a set with "steps" swaps the file by size)
static func fit(role: String, size: int) -> Array:
	var spec: Dictionary = FONT_SETS[font_set].get(role, FONT_SETS[font_set].display)
	for st in spec.get("steps", []):
		if size <= st[0]: return [_crisp_copy(FONT_DIR + st[1]), st[2]]
	return [null, maxi(1, roundi(size * float(spec.get("scale", 1.0))))]

static func is_step_font(f: Font) -> bool:
	return f in _crisp.values()

## How wide some text will be in one of the game's fonts at the size the code asks for
static func width(text: String, font: Font, size: int) -> float:
	var ft := fit(role_of(font), size)
	return (ft[0] if ft[0] else font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, ft[1]).x

## The serif for headings and numbers (demo --display: Fraunces, Georgia). italic for titles.
static func display(italic := true, bold := false) -> Font:
	return _font("display_%s_%s" % [italic, bold], "display", italic, bold)

## Words people say (Hollis, the hint bubble): the heading face, but plain reading letters in the painted look
static func speech() -> Font:
	return _font("speech", "speech", true, false)

## The rounded sans for everything else (demo --body: Nunito, Trebuchet MS)
static func body(heavy := true) -> Font:
	return _font("body_%s" % heavy, "body", false, heavy)

## The thin geometric letters of the Lagan Studios logo (demo: Josefin Sans, Futura, Century Gothic)
static func logo(light := true) -> Font:
	return _font("logo_%s" % light, "logo", false, not light)


# ---------- boxes ----------

## A paper card (demo: .card). Change the room inside with .pad([left, top, right, bottom], [the same, paper look])
static func card_box(dark := false) -> StitchBox:
	var p := palette(dark)
	var b := StitchBox.new()
	b.piece = "card"
	b.bg = p.paper
	b.border = p.ink
	b.radii = [12, 9, 13, 10]
	b.shadow = Color(0.08, 0.05, 0.02, 0.6)
	b.soft = Color(0, 0, 0, 0.35)
	b.pad([16, 10, 16, 10], [16, 8, 16, 8])
	return b

## A menu's box: in the painted look, a wooden frame round the paper
static func menu_box() -> StitchBox:
	var b := card_box()
	b.piece = "frame"
	b.pad([36, 40, 36, 32], [18, 16, 18, 18])
	return b

## Any one of the painted pieces as a box (nothing shows in the paper look unless you set its colours)
static func piece_box(piece: String, painted_pad: Array, paper_pad := [0, 0, 0, 0]) -> StitchBox:
	var b := StitchBox.new()
	b.piece = piece
	b.bg = Color(0, 0, 0, 0); b.border = Color(0, 0, 0, 0); b.border_w = 0
	b.pad(painted_pad, paper_pad)
	return b

## Saddle-stitch button colours: kind is "", "primary" or "mini"; dark = on the dark title screen
static func _button_colors(kind: String, dark: bool) -> Dictionary:
	if painted():         # the same leathers on light and dark; the pictures hold the rest of the colours
		if kind == "primary": return {"text": Color("fff3da"), "stitch": Color("ffdf9e"), "bg": SAGE, "border": INK, "shadow": INK}
		return {"text": Color("3a1a2a"), "stitch": Color("fff0c8"), "bg": SAGE, "border": INK, "shadow": INK}
	if kind == "primary":
		if dark: return {"bg": Color("9a5a30"), "border": Color("e0b98a"), "text": Color("fbecd2"), "stitch": Color(0.965, 0.902, 0.784, 0.6), "shadow": Color("3e2312")}
		return {"bg": Color("7a4524"), "border": Color("3e2312"), "text": Color("f6e6c8"), "stitch": Color(0.965, 0.902, 0.784, 0.6), "shadow": Color("3e2312")}
	if dark: return {"bg": Color("2e221a"), "border": Color("8a6a4c"), "text": Color("f1e6d2"), "stitch": Color(0.784, 0.647, 0.471, 0.5), "shadow": Color.BLACK}
	return {"bg": Color("e3cfa8"), "border": Color("5a3b24"), "text": Color("3b2414"), "stitch": Color(0.353, 0.231, 0.141, 0.55), "shadow": Color("5a3b24")}

## One state of a button: "normal", "hover", "pressed" or "disabled"
static func button_box(kind: String, dark: bool, state := "normal") -> StyleBox:
	var c := _button_colors(kind, dark)
	var b := StitchBox.new()
	b.piece = "btn_off" if state == "disabled" else "btn_%s_%s" % ["primary" if kind == "primary" else "plain", state]
	b.thread = Color(c.stitch, 0.2 if state == "disabled" else 1.0)
	b.thread_inset = 3 if kind == "mini" else 4
	b.bg = c.bg
	b.border = c.border
	b.stitch = c.stitch
	b.radii = [6, 6, 6, 6]
	var mini := kind == "mini"
	b.border_w = 2
	b.stitch_inset = 5.0 if mini else 6.0
	b.stitch_w = 1.0 if mini else 1.5
	b.shadow = Color(0, 0, 0, 0) if mini else c.shadow
	var side := 12 if mini else 18
	var down := 0
	match state:
		"hover": b.bg = c.bg.lightened(0.07)
		"pressed":
			down = 4
			b.sink = 4.0
			b.push = 0.0 if mini else 2.0
			b.shadow_y = 3.0
		"disabled":
			for k in ["bg", "border", "stitch", "shadow"]:
				var col: Color = b.get(k)
				col.a *= 0.45
				b.set(k, col)
	return b.pad([side + 4, 4 + down, side + 4, 4 - down], [side, 4, side, 4])

## The keyboard-focus ring (demo: 3px gold outline, 2px out)
static func focus_box() -> StyleBox:
	var f := StitchBox.new()
	f.piece = "focus"
	f.grow_px = 2
	f.ring = true
	f.border = GOLD
	f.border_w = 3
	f.radii = [9, 9, 9, 9]
	return f.pad([0, 0, 0, 0], [0, 0, 0, 0])


# ---------- widgets ----------

## A label with a font, size and colour
static func label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Words straight on top of the 3D: a thick plum edge in the painted look, so they read on anything
static func outline(l: Label) -> Label:
	if painted():
		l.add_theme_color_override("font_outline_color", Color("2a1626"))
		l.add_theme_constant_override("outline_size", 10)
	return l

## Give a button the saddle-stitch look. kind: "" (plain), "primary" (the main action) or "mini"
static func style_button(btn: Button, kind := "", dark := false) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		btn.add_theme_stylebox_override(state, button_box(kind, dark, state))
	btn.add_theme_stylebox_override("hover_pressed", button_box(kind, dark, "pressed"))
	if not btn.has_theme_stylebox_override("focus"): btn.add_theme_stylebox_override("focus", focus_box())
	var c := _button_colors(kind, dark)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(k, c.text)
	var dis: Color = c.text
	dis.a = 0.62 if painted() else 0.45
	btn.add_theme_color_override("font_disabled_color", dis)
	btn.add_theme_font_override("font", body(true))
	btn.add_theme_font_size_override("font_size", 12 if kind == "mini" else 15)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.set_meta("btn_look", [kind, dark])
	btn.custom_minimum_size.y = (38 if painted() else 32) if kind == "mini" else 44
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## A new saddle-stitch button
static func button(text: String, kind := "", dark := false) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, kind, dark)
	return b

## Give a button the big poster letters in the painted look (the title's buttons, prices)
static func big_letters(b: Button) -> Button:
	b.set_meta("btn_big", true)
	if painted():
		b.add_theme_font_override("font", display(false, true))
		b.add_theme_font_size_override("font_size", 18)
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 54)      # room for them inside the stitches
	return b

## A paper card that sizes itself to what's inside it
static func card(dark := false) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", card_box(dark))
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c

# ---------- pictures ----------
static var _twice := {}

## A picture from ui/art/ at twice its size, so its pixels are the same 2 points as everything else's
static func art(name: String) -> Texture2D:
	if not _twice.has(name):
		var path := "res://ui/art/%s.png" % name
		if not ResourceLoader.exists(path): return null
		var img: Image = load(path).get_image()
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		_twice[name] = ImageTexture.create_from_image(img)
	return _twice[name]

## A small picture to put in a row (only in the painted look, unless told otherwise)
static func pic(name: String, both := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = art(name)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not both: only(t, 0)
	return t

## Put a picture on a button, before its words (painted look only)
static func button_pic(b: Button, name: String) -> Button:
	b.set_meta("btn_pic", name)
	b.add_theme_constant_override("h_separation", 10)
	for st in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(st, Color.WHITE)
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.5))
	_button_pic(b)
	return b

static func _button_pic(b: Button) -> void:
	b.icon = art(b.get_meta("btn_pic")) if painted() else null

## A coloured name plate with light words on it. colour: "red", "teal", "gold" or "wood".
## In the paper look it's just the words, in `paper_col`.
static func plate(text: String, colour: String, font: Font, size: int, paper_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var big := size > 17
	p.add_theme_stylebox_override("panel", piece_box("plate_" + colour, [18, 4, 18, 6] if big else [8, 0, 8, 3]))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l := label(text, font, size, paper_col)
	l.name = "Words"
	two_tone(l, Color("3a1a2a") if colour == "gold" else Color("fff3da"), paper_col)
	p.add_child(l)
	return p

## A menu: the framed card, its title plate across the top edge, and the column its rows go in.
## Returns {"root" (add this), "card", "col", "title"}.
static func menu(title: String, colour := "red") -> Dictionary:
	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", -26)
	var top := plate(title, colour, display(), 24, INK)
	top.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top.z_index = 1
	only(top, 0)
	root.add_child(top)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", menu_box())
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	return {"root": root, "card": card, "col": col, "title": top}

## Draw a progress bar over a whole control: a sunken trough and a glossy fill, notched every 8
## pixels. fill: "green", "gold" or "red". flash (0 to 1) turns it gold (a level-up).
static func draw_bar(c: Control, frac: float, fill := "green", flash := 0.0) -> void:
	frac = clampf(frac, 0.0, 1.0)
	if not painted():
		_draw_paper_bar(c, frac, flash)
		return
	var size := (c.size / 2.0).floor()
	StitchBox.draw_piece(c.get_canvas_item(), "trough", Vector2.ZERO, size)
	var w := roundi((size.x - 4) * frac)
	if frac > 0.002: w = maxi(w, 1)
	if w <= 0: return
	var h := size.y - 4                       # inside the outline and the shade along its top
	var tex: Texture2D = StitchBox.picture("fill_" + ("gold" if flash > 0.35 else fill))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	var x := 0
	while x < w:                              # the fill's four rows, stretched to the bar's height
		var run := mini(8, w - x)
		c.draw_texture_rect_region(tex, Rect2(2 + x, 2, run, h), Rect2(0, 0, run, 4))
		x += 8
	c.draw_rect(Rect2(2 + w - 1, 2, 1, h), Color(1, 1, 1, 0.45))
	c.draw_set_transform(Vector2.ZERO)

static func _draw_paper_bar(c: Control, frac: float, flash: float) -> void:
	var r := Rect2(Vector2(0, (c.size.y - 10) * 0.5), Vector2(c.size.x, 10))
	var trough := StyleBoxFlat.new()
	trough.bg_color = PAPER_2
	trough.border_color = INK
	trough.set_border_width_all(2)
	trough.set_corner_radius_all(5)
	trough.draw(c.get_canvas_item(), r)
	if frac <= 0.002: return
	var f := StyleBoxFlat.new()
	f.bg_color = SAGE.lerp(GOLD.lightened(0.25), flash)
	f.set_corner_radius_all(3)
	var inner := r.grow(-2)
	inner.size.x *= frac
	f.draw(c.get_canvas_item(), inner)

## A thin rule line (demo: border between the brand and the savings)
static func vrule(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(2, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
