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
static var _fonts := {}

static func _font(key: String, files: Array, names: Array, weight: int, italic: bool) -> Font:
	if _fonts.has(key): return _fonts[key]
	var f: Font = null
	for path in files:
		if ResourceLoader.exists(path):
			# each file holds every weight (a "variable font"), so pick the thickness we want
			var v := FontVariation.new()
			v.base_font = load(path)
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
			f = v
			break
	if f == null:
		var s := SystemFont.new()
		s.font_names = PackedStringArray(names)
		s.font_weight = weight
		s.font_italic = italic
		s.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		f = s
	_fonts[key] = f
	return f

## The serif for headings and numbers (demo --display: Fraunces, Georgia). italic for titles.
static func display(italic := true, bold := false) -> Font:
	var key := "display_%s_%s" % [italic, bold]
	var files := ["res://ui/fonts/Fraunces-Italic.ttf"] if italic else ["res://ui/fonts/Fraunces.ttf"]
	return _font(key, files, ["Fraunces", "Georgia", "Times New Roman", "serif"], 700 if bold else 500, italic)

## The rounded sans for everything else (demo --body: Nunito, Trebuchet MS)
static func body(heavy := true) -> Font:
	# (on a Mac, "Avenir Next" always comes out bold and "Avenir" always regular, so each gets its own)
	var names := ["Nunito", "Avenir Next" if heavy else "Avenir", "Trebuchet MS", "Segoe UI", "sans-serif"]
	return _font("body_%s" % heavy, ["res://ui/fonts/Nunito.ttf"], names, 800 if heavy else 400, false)

## The thin geometric letters of the Lagan Studios logo (demo: Josefin Sans, Futura, Century Gothic)
static func logo(light := true) -> Font:
	return _font("logo_%s" % light, ["res://ui/fonts/JosefinSans.ttf"],
		["Josefin Sans", "Futura", "Century Gothic", "Avenir Next", "sans-serif"], 300 if light else 400, false)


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
