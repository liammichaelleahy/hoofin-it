extends CanvasLayer
## The ending's flat things on top of the 3D: speech bubbles over people's heads, and the
## "Opening day" card at the start and "The end" card at the finish.
## Ported from the demo's showBubble, clearBubbles, the bubble part of updateShop, cover() and
## endCard(), with the look of its CSS (.bubble, .cover).

const Look := preload("res://scripts/ui/look.gd")
const D = preload("res://scripts/kitchen/draw.gd")

const PAPER := Color("f5ecd9")
const INK := Color("3b2f2a")
const MUTED := Color("6b5a4e")
const RUST := Color("a9472a")
const BUBBLE := Color("fffaf0")

var bubbles := []          # {root, panel, person, dy, age}
var cover: ColorRect

## The little triangle under a bubble, pointing at the speaker
class _Tail extends Control:
	func _draw() -> void:
		if Look.painted():
			texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			draw_texture(Look.art("bubble_tail"), Vector2(-11, -13))
			return
		var pts := PackedVector2Array([Vector2(-9, -2), Vector2(9, -2), Vector2(0, 9)])
		draw_colored_polygon(pts, Color("fffaf0"))
		draw_line(Vector2(-9, -1), Vector2(0, 9), Color("3b2f2a"), 2, true)
		draw_line(Vector2(9, -1), Vector2(0, 9), Color("3b2f2a"), 2, true)

func _ready() -> void:
	layer = 5

## A speech bubble over a person's head (demo: showBubble). small = the smaller, lighter text.
func bubble(person: Node3D, text: String, dy := 0.25, small := false) -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = BUBBLE
	sb.border_color = INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	sb.shadow_color = Color(20 / 255.0, 12 / 255.0, 6 / 255.0, 0.5)
	sb.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", Look.piece_box("bubble", [16, 8, 16, 10]) if Look.painted() else sb)
	var lab := Label.new()
	lab.text = text
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var size := 13 if small else 15
	var f := D.font(D.SANS, 600 if small else 700)
	if Look.painted():
		var ft := Look.fit("body", 15 if small else 26)
		f = ft[0]; size = ft[1]
	lab.add_theme_font_override("font", f)
	lab.add_theme_font_size_override("font_size", size)
	lab.add_theme_color_override("font_color", INK)
	var max_w := minf(440.0 if Look.painted() else 260.0, get_viewport().get_visible_rect().size.x * 0.7) - 24
	lab.custom_minimum_size.x = minf(max_w, D.width(f, text, size) + 2)
	panel.add_child(lab)
	root.add_child(panel)
	var tail := _Tail.new()
	root.add_child(tail)
	root.modulate.a = 0.0
	bubbles.append({"root": root, "panel": panel, "person": person, "dy": dy, "age": 0.0})

## Remove all the bubbles (demo: clearBubbles)
func clear_bubbles() -> void:
	for b in bubbles: b.root.queue_free()
	bubbles = []

## Keep each bubble over its speaker's head; they pop in over a third of a second
func update_bubbles(cam: Camera3D, dt: float) -> void:
	for b in bubbles:
		b.age += dt
		var k := minf(1.0, b.age / 0.35)
		var person: Node3D = b.person
		var wp := person.to_global(Vector3(0, person.head_top + b.dy, 0))
		var behind := cam.is_position_behind(wp)
		b.root.visible = not behind
		var sp := cam.unproject_position(wp)
		var panel: PanelContainer = b.panel
		b.root.position = sp + Vector2(0, 8 * (1 - k))
		panel.position = Vector2(-panel.size.x / 2, -panel.size.y - 9)
		# keep the whole bubble on the screen: below the coins and the Menu button's row, and off the sides
		var scr := get_viewport().get_visible_rect().size
		b.root.position.y = maxf(b.root.position.y, panel.size.y + 9 + 12)
		b.root.position.x = clampf(b.root.position.x, panel.size.x / 2 + 12, maxf(panel.size.x / 2 + 12, scr.x - panel.size.x / 2 - 12))
		b.root.modulate.a = k
		if Look.painted(): b.root.position = b.root.position.round(); panel.position = panel.position.round()
	# two bubbles that would overlap slide apart sideways, the left speaker's to the left
	if bubbles.size() == 2:
		var l: Dictionary = bubbles[0]; var r: Dictionary = bubbles[1]
		if l.root.position.x > r.root.position.x: var swap := l; l = r; r = swap
		var over: float = l.root.position.x + l.panel.size.x / 2 + 10 - (r.root.position.x - r.panel.size.x / 2)
		if over > 0.0:
			l.root.position.x -= over / 2
			r.root.position.x += over / 2


# ---------- the full-screen cards ----------

## Show a paper card over everything: a small label, a big title, a line of text and a button
## (demo: cover() and endCard()). Any part can be left empty.
func show_cover(kicker: String, title: String, body := "", button := "", fn := Callable()) -> void:
	if cover: cover.queue_free()
	cover = ColorRect.new()
	cover.color = PAPER
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.custom_minimum_size.x = 420
	center.add_child(box)
	if kicker != "":
		box.add_child(_label(kicker.to_upper(), D.font(D.SANS, 800), 12, RUST))
	if title != "":
		box.add_child(_label(title, D.font(D.SERIF, 500, true), 56, INK))
	if body != "":
		box.add_child(_label(body, D.font(D.SANS, 400), 17, MUTED))
	if button != "":
		var b := Button.new()
		b.text = button
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_theme_font_override("font", D.font(D.SANS, 800))
		b.add_theme_font_size_override("font_size", 15)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = RUST.darkened(0.1) if st == "pressed" else RUST
			sb.border_color = INK
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(999)
			sb.content_margin_left = 18; sb.content_margin_right = 18
			sb.shadow_color = INK; sb.shadow_offset = Vector2(0, 1 if st == "pressed" else 3)
			b.add_theme_stylebox_override(st, sb)
		for cs in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(cs, PAPER)
		if fn.is_valid(): b.pressed.connect(fn)
		box.add_child(b)

func _label(text: String, f: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

## Fade the card away (the demo's .cover.hide: 0.55 seconds)
func hide_cover() -> void:
	if not cover: return
	var c := cover
	cover = null
	var t := create_tween()
	t.tween_property(c, "modulate:a", 0.0, 0.55)
	t.tween_callback(c.queue_free)
