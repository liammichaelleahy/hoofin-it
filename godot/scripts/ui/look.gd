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

const StitchBox := preload("res://scripts/ui/stitch_box.gd")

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
]
const FONT_DIR := "res://ui/fonts/"

static var font_set := 0          # which of FONT_SETS is on (0 = A, today's)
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
	var spec: Dictionary = fs[role]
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
	var spec: Dictionary = FONT_SETS[font_set].get(role, {})
	return float(spec.get("scale", 1.0))

## The serif for headings and numbers (demo --display: Fraunces, Georgia). italic for titles.
static func display(italic := true, bold := false) -> Font:
	return _font("display_%s_%s" % [italic, bold], "display", italic, bold)

## The rounded sans for everything else (demo --body: Nunito, Trebuchet MS)
static func body(heavy := true) -> Font:
	return _font("body_%s" % heavy, "body", false, heavy)

## The thin geometric letters of the Lagan Studios logo (demo: Josefin Sans, Futura, Century Gothic)
static func logo(light := true) -> Font:
	return _font("logo_%s" % light, "logo", false, not light)


# ---------- boxes ----------

## A paper card (demo: .card): paper fill, 2px ink border, slightly uneven corners, shadows
static func card_box(dark := false) -> StyleBox:
	var p := palette(dark)
	var b := StitchBox.new()
	b.bg = p.paper
	b.border = p.ink
	b.radii = [12, 9, 13, 10]
	b.shadow = Color(0.08, 0.05, 0.02, 0.6)
	b.soft = Color(0, 0, 0, 0.35)
	b.content_margin_left = 16; b.content_margin_right = 16
	b.content_margin_top = 8; b.content_margin_bottom = 8
	return b.done()

## Saddle-stitch button colours: kind is "", "primary" or "mini"; dark = on the dark title screen
static func _button_colors(kind: String, dark: bool) -> Dictionary:
	if kind == "primary":
		if dark: return {"bg": Color("9a5a30"), "border": Color("e0b98a"), "text": Color("fbecd2"), "stitch": Color(0.965, 0.902, 0.784, 0.6), "shadow": Color("3e2312")}
		return {"bg": Color("7a4524"), "border": Color("3e2312"), "text": Color("f6e6c8"), "stitch": Color(0.965, 0.902, 0.784, 0.6), "shadow": Color("3e2312")}
	if dark: return {"bg": Color("2e221a"), "border": Color("8a6a4c"), "text": Color("f1e6d2"), "stitch": Color(0.784, 0.647, 0.471, 0.5), "shadow": Color.BLACK}
	return {"bg": Color("e3cfa8"), "border": Color("5a3b24"), "text": Color("3b2414"), "stitch": Color(0.353, 0.231, 0.141, 0.55), "shadow": Color("5a3b24")}

## One state of a button: "normal", "hover", "pressed" or "disabled"
static func button_box(kind: String, dark: bool, state := "normal") -> StyleBox:
	var c := _button_colors(kind, dark)
	var b := StitchBox.new()
	b.bg = c.bg
	b.border = c.border
	b.stitch = c.stitch
	b.radii = [6, 6, 6, 6]
	var mini := kind == "mini"
	b.border_w = 2
	b.stitch_inset = 5.0 if mini else 6.0
	b.stitch_w = 1.0 if mini else 1.5
	b.shadow = Color(0, 0, 0, 0) if mini else c.shadow
	b.content_margin_left = 12 if mini else 18
	b.content_margin_right = b.content_margin_left
	b.content_margin_top = 4; b.content_margin_bottom = 4
	match state:
		"hover": b.bg = c.bg.lightened(0.07)
		"pressed":
			b.push = 0.0 if mini else 2.0
			b.shadow_y = 3.0
		"disabled":
			for k in ["bg", "border", "stitch", "shadow"]:
				var col: Color = b.get(k)
				col.a *= 0.45
				b.set(k, col)
	return b.done()

## The keyboard-focus ring (demo: 3px gold outline, 2px out)
static func focus_box() -> StyleBox:
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = GOLD
	f.set_border_width_all(3)
	f.set_corner_radius_all(9)
	f.set_expand_margin_all(5)
	return f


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

## Give a button the saddle-stitch look. kind: "" (plain), "primary" (the main action) or "mini"
static func style_button(btn: Button, kind := "", dark := false) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		btn.add_theme_stylebox_override(state, button_box(kind, dark, state))
	btn.add_theme_stylebox_override("hover_pressed", button_box(kind, dark, "pressed"))
	btn.add_theme_stylebox_override("focus", focus_box())
	var c := _button_colors(kind, dark)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(k, c.text)
	var dis: Color = c.text
	dis.a = 0.45
	btn.add_theme_color_override("font_disabled_color", dis)
	btn.add_theme_font_override("font", body(true))
	btn.add_theme_font_size_override("font_size", 12 if kind == "mini" else 15)
	btn.custom_minimum_size.y = 32 if kind == "mini" else 44
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## A new saddle-stitch button
static func button(text: String, kind := "", dark := false) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, kind, dark)
	return b

## A paper card that sizes itself to what's inside it
static func card(dark := false) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", card_box(dark))
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c

## A thin rule line (demo: border between the brand and the savings)
static func vrule(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(2, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
