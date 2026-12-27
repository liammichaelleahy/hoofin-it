extends Control
## The full-screen cover: the title screen, the "Prairie Creamery / Opening day" card
## and the end card. Like the demo's #cover,
## it's one screen whose content is swapped, and it fades in and out over 0.55 s.
## It follows the computer's light or dark mode (demo: .cover and its prefers-color-scheme rule).
##
## In the painted-pixel look (Dec 23) Hollis' farm is behind it (title_scene.gd): by day in light mode, by
## moonlight in dark mode, sunrise for Opening day, sunset for The end. The words sit on a framed sign.
##
## Ported from the demo's .cover markup, cover(), endCard() and the title buttons (startBtn,
## skipBtn, endBtn and takeName).

const Look := preload("res://scripts/ui/look.gd")
const SceneScript := preload("res://scripts/ui/title_scene.gd")

signal continue_pressed           # Continue: the saved full-game run
signal start_pressed              # Start: a new run
signal kitchen_pressed
signal ending_pressed
signal viewer_pressed            # the scene viewer (ui/scene_viewer.gd)
signal again_pressed

var dark := true
## The logo's colours, to pick from (Liam, Dec 26): C on the title screen flips them.
## Drawn by tools/art/logo.py (VERSIONS); the first is the one in use.
static var logo_look := 0
const LOGOS := ["Gold on red", "Cream on barn red", "Barn red, gold shoes", "Strawberry and vanilla", "Lantern teal", "Saddle leather", "Neapolitan"]
var pal: Dictionary
var column: VBoxContainer         # the content, centred on the screen
var center: CenterContainer
var paper_bg: ColorRect           # paper look: a plain warm page
var farm: Control                 # painted look: the farm
var sign_col: VBoxContainer       # painted look: inside the framed sign (paper: the same as column)
var again: Callable = show_title  # draws what's on the cover now, for a switch of look
var name_field: LineEdit
var showing := false
var alpha := 0.0
# The title's button layout: 0 = A one row, 1 = B two rows, 2 = C stacked.
# Liam chose C (Dec 1). A and B are kept so keys 1, 2, 3 on the title can still flip between them.
static var title_look := 2
var title_btns: VBoxContainer     # the title's buttons, swapped for the New game question
const TITLE_LOOKS := ["A · one row", "B · two rows", "C · stacked"]
# How Continue looks when there's a save: 0 = Continue on top, Start renamed New game (Liam chose
# this, Dec 1); 1 = Continue on top with the run's details under it, kept on key 5 (key 4 = 0)
static var continue_look := 0
const CONTINUE_LOOKS := ["4 · New game", "5 · details"]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	dark = Look.is_dark()
	pal = Look.palette(dark)
	# the background: paper colour with a soft glow up and to the left
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow: Color = Color(1.0, 0.745, 0.549) if dark else Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	# demo: radial-gradient(ellipse at 30% 20%, glow, transparent 60%) over the paper colour
	mat.shader.code = """
shader_type canvas_item;
uniform vec4 paper : source_color;
uniform vec4 glow : source_color;
uniform float strength;
void fragment() {
	float d = length((UV - vec2(0.3, 0.2)) / vec2(0.7, 0.8)) / sqrt(2.0);
	float k = smoothstep(0.0, 1.0, 1.0 - clamp(d / 0.6, 0.0, 1.0));
	COLOR = vec4(mix(paper.rgb, glow.rgb, strength * k), 1.0);
}
"""
	mat.set_shader_parameter("paper", pal.paper)
	mat.set_shader_parameter("glow", glow)
	mat.set_shader_parameter("strength", 0.07 if dark else 0.35)
	bg.material = mat
	add_child(bg)
	paper_bg = bg
	farm = SceneScript.new()
	add_child(farm)
	center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	column = VBoxContainer.new()
	center.add_child(column)
	sign_col = column
	visible = false
	modulate.a = 0.0


# ---------- fading ----------

## Fade in (or out). The cover blocks clicks while it's up.
func fade(show: bool) -> void:
	showing = show
	if show: visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP if show else Control.MOUSE_FILTER_IGNORE

## Show at once, no fade (the title under the intro)
func snap(show: bool) -> void:
	fade(show)
	alpha = 1.0 if show else 0.0
	modulate.a = alpha
	visible = show

func _process(dt: float) -> void:
	alpha = move_toward(alpha, 1.0 if showing else 0.0, dt / 0.55)
	modulate.a = alpha
	if alpha <= 0.0 and not showing: visible = false


# ---------- content ----------

func _clear() -> void:
	for c in column.get_children():
		column.remove_child(c)
		c.queue_free()
	name_field = null
	var painted := Look.painted()
	pal = Look.palette(dark and not painted)          # the sign is cream paper, day or night
	farm.visible = painted
	paper_bg.visible = not painted
	column.add_theme_constant_override("separation", 16)
	center.anchor_right = 1.0
	center.offset_right = 0.0
	sign_col = column

## The look was switched (F6): draw what's on the cover again
func kit_changed() -> void:
	if not visible: return
	var typed := name_field.text if name_field else ""
	again.call()
	if name_field: name_field.text = typed

## Painted: hang a framed sign with a name plate, in front of the farm at some time of day
func _sign(title: String, colour: String, time: String, width := 0.0) -> void:
	farm.set_time(time)
	var m := Look.menu(title, colour)
	m.card.custom_minimum_size.x = width
	m.root.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if title == "":                    # no plate, so no room for one to overlap
		column.add_theme_constant_override("separation", 14)
		m.title.queue_free()
		m.root.remove_child(m.title)
	column.add_child(m.root)
	sign_col = m.col

## The small coloured line and the big title of a day card. time: which farm is behind it.
func _heading(kicker: String, title: String, time: String) -> void:
	_clear()
	if Look.painted():
		center.anchor_right = 0.47              # on the calm left side, clear of the horse and the barn
		_sign(kicker, "red", time, 440)
		var l := Look.label(title, Look.display(), 64, pal.ink)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# a long shop name goes on two lines, or gets smaller letters
		if Look.width(title, Look.display(), 64) > 450:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_constant_override("line_spacing", -6)
			l.custom_minimum_size.x = 450
		sign_col.add_child(l)
		return
	column.add_child(_kicker(kicker))
	column.add_child(Look.label(title, Look.display(), 64, pal.ink))

## A button at the foot of a card
func _foot(text: String, fn: Callable) -> void:
	var b := Look.big_letters(Look.button(text, "primary", dark))
	b.name = text.replace(" ", "")
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if Look.painted() else Control.SIZE_SHRINK_BEGIN
	if Look.painted(): b.custom_minimum_size = Vector2(260, 54)
	b.pressed.connect(func(): Sfx.play("click"); fn.call())
	sign_col.add_child(b)

func _kicker(text: String) -> Label:
	return Look.label(text, Look.body(true), 15, pal.rust)

func _para(text: String, on_card := false) -> Label:
	var p := Look.label(text, Look.body(false), 26 if on_card and Look.painted() else 17, pal.muted)
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.custom_minimum_size.x = minf(450.0 if on_card and Look.painted() else 440.0, Look.width(text, Look.body(false), 26 if on_card and Look.painted() else 17) + 4)
	if Look.painted(): p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_theme_constant_override("line_spacing", 3)
	return p

## The title screen (demo: #cover at boot)
func show_title() -> void:
	_clear()
	again = show_title
	if Look.painted():
		center.anchor_right = 0.505             # the left half; the barn and the horse have the right
		var logo := Look.pic("logo" + ("_%d" % logo_look if logo_look else ""))
		logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(logo)
		_sign("", "red", "night" if dark else "day", 430)
	else:
		var h1 := Look.label("Hoofin' It", Look.display(), 84, pal.ink)
		h1.add_theme_constant_override("line_spacing", -8)
		column.add_child(h1)
	sign_col.add_child(_para("You've always wanted an ice cream shop.%sClean hooves, save up, open it." % ("\n" if Look.painted() else " ")))
	# the name belongs to a run, so it's asked for when one starts: here when there's no save, and in
	# New game's question when there is (Liam, Dec 26: a name box over Continue made no sense)
	if not Game.has_save(): sign_col.add_child(_name_box())
	sign_col.add_child(_title_buttons())

## "Your shop's name" and its box
func _name_box() -> Control:
	var field := VBoxContainer.new()
	field.add_theme_constant_override("separation", 6)
	field.add_child(Look.label("Your shop's name", Look.body(true), 15, pal.ink))
	name_field = LineEdit.new()
	name_field.placeholder_text = "Prairie Creamery"
	name_field.max_length = 22
	name_field.custom_minimum_size = Vector2(360, 46)
	name_field.size_flags_horizontal = Control.SIZE_FILL if Look.painted() else Control.SIZE_SHRINK_BEGIN
	name_field.add_theme_font_override("font", Look.display())
	name_field.add_theme_font_size_override("font_size", 22)
	name_field.add_theme_color_override("font_color", pal.ink)
	name_field.add_theme_color_override("caret_color", pal.ink)
	name_field.add_theme_color_override("font_placeholder_color", Color("8f7d6c") if dark else Color("9b8a7c"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("241a14") if dark else Color("fffaf0")
	box.border_color = Color("8a7663") if dark else pal.ink
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.content_margin_left = 14; box.content_margin_right = 14
	box.anti_aliasing = true
	if Look.painted():
		var inset := Look.piece_box("field", [16, 6, 16, 6])
		name_field.add_theme_font_override("font", Look.body())
		name_field.add_theme_font_size_override("font_size", 22)
		for st in ["normal", "read_only"]: name_field.add_theme_stylebox_override(st, inset)
	else:
		for st in ["normal", "read_only"]: name_field.add_theme_stylebox_override(st, box)
	name_field.add_theme_stylebox_override("focus", Look.focus_box())
	name_field.text_submitted.connect(func(_t): _new_game())
	field.add_child(name_field)
	return field

## The title's buttons, in the look being tried (see title_look)
func _title_buttons() -> Control:
	var save: Dictionary = Game.read_save()
	var start := Look.big_letters(Look.button("Start", "primary", dark))
	start.name = "Start"
	start.pressed.connect(func(): Sfx.play("click"); _new_game())
	var wrap := VBoxContainer.new()
	wrap.name = "TitleButtons"
	title_btns = wrap
	wrap.add_theme_constant_override("separation", 12)
	var gap_above := MarginContainer.new()
	gap_above.add_theme_constant_override("margin_top", 6)     # demo: .btns margin-top 6px
	gap_above.add_child(wrap)
	match title_look:
		0:  # A: everything on one row, like today
			var row := _row(10)
			row.add_child(start)
			for b in _testing_buttons(""): row.add_child(b)
			wrap.add_child(row)
		1:  # B: Start, then a small testing row
			var row := _row(10)
			row.add_child(start)
			wrap.add_child(row)
			wrap.add_child(_testing_row())
		_:  # C: wide stacked buttons as wide as the name box, then the testing row
			if not save.is_empty():
				_add_continue(wrap, save, start)
			start.custom_minimum_size = Vector2(360, 54 if Look.painted() else 50)
			start.size_flags_horizontal = Control.SIZE_FILL if Look.painted() else Control.SIZE_SHRINK_BEGIN
			wrap.add_child(start)
			wrap.add_child(_testing_row())
	return gap_above

## Continue (only when there's a save) above Start, in the look being tried (continue_look)
func _add_continue(wrap: VBoxContainer, save: Dictionary, start: Button) -> void:
	var cont := Look.big_letters(Look.button("Continue", "primary", dark))
	cont.name = "Continue"
	cont.custom_minimum_size = Vector2(360, 54 if Look.painted() else 50)
	cont.size_flags_horizontal = Control.SIZE_FILL if Look.painted() else Control.SIZE_SHRINK_BEGIN
	cont.pressed.connect(func(): Sfx.play("click"); continue_pressed.emit())
	wrap.add_child(cont)
	# Start steps back to a plain button under Continue
	Look.style_button(start, "", dark)
	Look.big_letters(start)
	if continue_look == 0:
		start.text = "New game"
	else:
		var info := "%s · Day %d · %s" % [str(save.brand), int(save.day), Game.money(int(save.coins))]
		var lab := Look.label(info, Look.body(false), 14, pal.muted)
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_top", -4)
		m.add_theme_constant_override("margin_bottom", 4)
		m.add_child(lab)
		wrap.add_child(m)
	cont.grab_focus.call_deferred()

## Start / New game. With a save, ask first: starting over replaces the save on day 1.
func _new_game() -> void:
	if not Game.has_save():
		_take_name()
		start_pressed.emit()
		return
	if not is_instance_valid(title_btns) or title_btns.has_node("NewGameAsk"): return
	for c in title_btns.get_children(): c.visible = false
	var ask := VBoxContainer.new()
	ask.name = "NewGameAsk"
	ask.add_theme_constant_override("separation", 12)
	ask.add_child(Look.label("Start over? Your saved run will be lost.", Look.body(false), 15, pal.muted))
	ask.add_child(_name_box())
	var over := Look.big_letters(Look.button("Start over", "primary", dark))
	var keep := Look.big_letters(Look.button("Keep my save", "", dark))
	over.name = "StartOver"; keep.name = "KeepSave"
	for b in [over, keep]:
		b.custom_minimum_size = Vector2(360, 54 if Look.painted() else 50)
		b.size_flags_horizontal = Control.SIZE_FILL if Look.painted() else Control.SIZE_SHRINK_BEGIN
		ask.add_child(b)
	over.pressed.connect(func(): Sfx.play("click"); _take_name(); start_pressed.emit())
	keep.pressed.connect(func(): Sfx.play("click"); show_title())
	title_btns.add_child(ask)
	keep.grab_focus.call_deferred()      # Enter keeps the save, the safe choice

func _row(gap: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	return r

## Kitchen and Ending: shortcuts for testing, removed before release
func _testing_buttons(kind: String) -> Array:
	var kitchen := Look.button("Kitchen", kind, dark)
	var ending := Look.button("Ending", kind, dark)
	kitchen.name = "Kitchen"; ending.name = "Ending"
	kitchen.pressed.connect(func(): Sfx.play("click"); _take_name(); kitchen_pressed.emit())
	ending.pressed.connect(func(): Sfx.play("click"); _take_name(); ending_pressed.emit())
	return [kitchen, ending]

func _testing_row() -> HBoxContainer:
	var row := _row(8)
	var lab := Look.label("Testing", Look.body(false), 13, pal.muted)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lab)
	var view := Look.button("Scene viewer", "mini", dark)
	view.name = "SceneViewer"
	view.pressed.connect(func(): Sfx.play("click"); viewer_pressed.emit())
	row.add_child(view)
	for b in _testing_buttons("mini"): row.add_child(b)
	return row

## Keys 1, 2, 3 switch the title's button look (testing)
func _unhandled_key_input(e: InputEvent) -> void:
	if not (showing and again == show_title and e is InputEventKey and e.pressed): return
	if name_field and name_field.has_focus(): return
	if e.keycode == KEY_C:
		logo_look = (logo_look + 1) % LOGOS.size()
		show_title()
		get_viewport().set_input_as_handled()
		return
	var k: int = e.keycode - KEY_1
	var c: int = e.keycode - KEY_4
	if c >= 0 and c < CONTINUE_LOOKS.size() and c != continue_look:
		continue_look = c
	elif k >= 0 and k < TITLE_LOOKS.size() and k != title_look:
		title_look = k
	else:
		return
	kit_changed()          # draws the title again, keeping what's been typed
	get_viewport().set_input_as_handled()

## The shop's name from the field: spaces tidied, at most 22 letters (demo: takeName).
## With no field showing (there's a save), the test shortcuts use the saved shop's name.
func _take_name() -> void:
	if name_field == null:
		Game.brand = str(Game.read_save().get("brand", "Prairie Creamery"))
		return
	var v := name_field.text.strip_edges()
	var re := RegEx.create_from_string("\\s+")
	v = re.sub(v, " ", true).left(22)
	Game.brand = v if v != "" else "Prairie Creamery"

## A day card: small coloured line, big italic title, optional line under it (demo: cover())
func show_card(kicker: String, title: String, body: String) -> void:
	again = show_card.bind(kicker, title, body)
	var time := "dawn" if title == "Opening day" else "day"
	_heading(kicker, title, time)
	if body != "": sign_col.add_child(_para(body, true))
	fade(true)

## A card with a choice: kicker, title, a line, and a button for each option (the golden nail).
## options: [{"label", "fn", "primary"}]; the first is focused.
func show_choice(kicker: String, title: String, body: String, options: Array) -> void:
	again = show_choice.bind(kicker, title, body, options)
	_heading(kicker, title, "dusk")
	if body != "": sign_col.add_child(_para(body, true))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	var first: Button = null
	for o in options:
		var b := Look.big_letters(Look.button(o.label, "primary" if o.get("primary", false) else "", dark))
		b.name = String(o.label).replace(" ", "")
		b.custom_minimum_size = Vector2(360, 54 if Look.painted() else 50)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var fn: Callable = o.fn
		b.pressed.connect(func(): Sfx.play("click"); fn.call())
		col.add_child(b)
		if first == null: first = b
	sign_col.add_child(col)
	fade(true)
	if first: first.grab_focus.call_deferred()

## The Olympus ending's last card (after the constellation)
func show_olympus() -> void:
	again = show_olympus
	_last_card("You rose to Olympus.", "The Farrier shines among the stars. Thanks for playing.", "night")

## The end: "<shop> is open. Thanks for playing." and Play again (demo: endCard)
func show_end() -> void:
	again = show_end
	_last_card(Game.brand + " is open.", "Thanks for playing.", "dusk")

func _last_card(title: String, body: String, time: String) -> void:
	_heading("The end", title, time)
	sign_col.add_child(_para(body, true))
	_foot("Play again", func(): again_pressed.emit())
	fade(true)
