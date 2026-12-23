extends Control
## Spending tonight's pint points on mix-ins (full game, Liam, Dec 13). Liam picked A, the freezer
## bins. The other two looks are kept on keys 2 and 3 while the freezer is open (Game.mix_look):
##   A (0) bins:   the freezer door's bins are the choice (kitchen.gd); this only shows the points left
##   B (1) cards:  three cards side by side in the middle of the screen, each with an Add button
##   C (2) recipe: one recipe card at the side, a row per line; tap a row to add
## The perks themselves aren't wired into the barn yet.

const Look := preload("res://scripts/ui/look.gd")
const LINE_PLATE := {"swirl": "red", "crunch": "gold", "special": "teal"}
const NAMES := ["A · Freezer bins", "B · Three cards", "C · Recipe card"]

var open := false          # the freezer is open, so the choice can show
var closed_by_hand := false   # Done was pressed (looks B and C)
var box: Control           # everything drawn for the current look


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.changed.connect(render)
	render()

func set_open(on: bool) -> void:
	open = on
	render()

func set_look(i: int) -> void:
	Game.mix_look = i
	closed_by_hand = false
	render()

func _clear() -> void:
	if box:
		remove_child(box)
		box.queue_free()
		box = null

func render() -> void:
	_clear()
	if not open or Game.mode != "full": return
	box = Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var show_choice := Game.mix_points > 0 and not closed_by_hand
	match Game.mix_look:
		0: _points_tag()
		1: if show_choice: _cards()
		2: if show_choice: _recipe()

func _points_text() -> String:
	if Game.mix_points == 0: return "No points left"
	return "%d point%s to spend" % [Game.mix_points, "" if Game.mix_points == 1 else "s"]

## Pips for a line's levels: gold for the ones you have
func _pips(lv: int, size := 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in 3:
		if Look.painted():
			row.add_child(Look.pic("icon_pip_on" if i < lv else "icon_pip_off"))
			continue
		var p := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Look.GOLD if i < lv else Color(Look.INK, 0.18)
		sb.set_corner_radius_all(size)
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(size, size)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(p)
	return row

func _add(line: Dictionary) -> void:
	if Game.spend_mix(line.id):
		Sfx.play("k_coin")
		var lv: int = Game.mix[line.id]
		Game.toast.emit(line.levels[lv - 1].name + "!")

## A: just the points left, in a small card at the top
func _points_tag() -> void:
	var c := Look.card()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(row)
	row.add_child(Look.pic("icon_pint"))
	row.add_child(Look.label("Tonight's pint · " + _points_text(), Look.body(true), 15, Look.INK))
	for i in Game.mix_points: row.add_child(Look.pic("icon_pip_on"))
	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 14
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(c)
	box.add_child(top)

## B: three cards side by side in the middle
func _cards() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.047, 0.03, 0.4)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(col)
	var head := Look.label("Tonight's pint · " + _points_text(), Look.display(), 26, Color("f6e6c8"))
	if Look.painted():
		head.add_theme_color_override("font_outline_color", Color("2a1626"))
		head.add_theme_constant_override("outline_size", 10)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	for line in Game.MIX_LINES:
		var c := Look.card()
		c.custom_minimum_size = Vector2(250 if Look.painted() else 210, 0)
		if Look.painted(): c.add_theme_stylebox_override("panel", Look.menu_box().pad([30, 28, 30, 28], [16, 8, 16, 8]))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		c.add_child(v)
		if Look.painted(): v.add_child(Look.plate(line.title + " · " + line.perk, LINE_PLATE.get(line.id, "red"), Look.body(true), 13, Look.RUST))
		else: v.add_child(Look.label((line.title + " · " + line.perk).to_upper(), Look.body(true), 12, Look.RUST))
		v.add_child(_pips(Game.mix[line.id]))
		var nxt: Dictionary = Game.mix_next(line)
		var nm := Look.label(nxt.get("name", line.levels[-1].name), Look.display(), 22, Look.INK)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD
		nm.custom_minimum_size.x = 178
		v.add_child(nm)
		v.add_child(Look.label(nxt.get("effect", "All in"), Look.body(true), 14, Look.MUTED))
		var gap := Control.new(); gap.custom_minimum_size.y = 4; gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(gap)
		var b := Look.big_letters(Look.button("Add" if not nxt.is_empty() else "Full", "primary"))
		b.disabled = nxt.is_empty() or Game.mix[line.id] >= Game.mix_cap()
		b.pressed.connect(func(): _add(line))
		v.add_child(b)
		row.add_child(c)
	var done := Look.button("Save the rest for later")
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(func(): Sfx.play("click"); closed_by_hand = true; render())
	col.add_child(done)

## C: one recipe card at the right, a row per line; the whole row is the button
func _recipe() -> void:
	var c := Look.card()
	if Look.painted(): c.add_theme_stylebox_override("panel", Look.menu_box().pad([30, 26, 30, 28], [16, 8, 16, 8]))
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	box.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	c.add_child(v)
	v.add_child(Look.label("My recipe", Look.display(), 26, Look.INK))
	v.add_child(Look.label(_points_text(), Look.body(true), 13, Look.RUST))
	for line in Game.MIX_LINES:
		var rule := ColorRect.new()
		rule.color = Color(Look.INK, 0.14)
		rule.custom_minimum_size = Vector2(0, 2)
		v.add_child(rule)
		var nxt: Dictionary = Game.mix_next(line)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 0)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.add_child(Look.label(line.title, Look.body(true), 13, Look.RUST))
		top.add_child(_pips(Game.mix[line.id], 9))
		info.add_child(top)
		info.add_child(Look.label(nxt.get("name", line.levels[-1].name), Look.display(), 19, Look.INK))
		info.add_child(Look.label(nxt.get("effect", "All in"), Look.body(true), 12, Look.MUTED))
		row.add_child(info)
		var b := Look.button("" if Look.painted() else "+", "primary")
		if Look.painted():
			b.icon = Look.art("icon_plus")
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = "Add"
		b.custom_minimum_size.x = 54 if Look.painted() else 44
		b.custom_minimum_size.y = 54 if Look.painted() else 44
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = nxt.is_empty() or Game.mix[line.id] >= Game.mix_cap()
		b.pressed.connect(func(): _add(line))
		row.add_child(b)
		v.add_child(row)
	var done := Look.button("Later", "mini")
	done.size_flags_horizontal = Control.SIZE_SHRINK_END
	done.pressed.connect(func(): Sfx.play("click"); closed_by_hand = true; render())
	v.add_child(done)
	await get_tree().process_frame
	if is_instance_valid(c):
		c.position = Vector2(size.x - c.size.x - 28, (size.y - c.size.y) / 2)
