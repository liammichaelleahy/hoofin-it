extends Control
## The tool shed: buy better tools. One row per tool line (pick, trimming, hoof care, shoeing)
## showing what you have now, what the next one does, and its price. The price button is the
## dark "primary" leather when you can afford it, faded when you can't, and gone when the line
## is fully upgraded. The barn clock stops while the shed is open (Game.open_tool_shed).
## In the painted-pixel look (Dec 23) each tool's own picture hangs in a tray: the one you have on
## the left, the one you could have on the right (ui/art/item_*.png, made from the 3D models).
##
## Ported from the demo's #tack dialog, renderTack, openTack and closeTack.

const Look := preload("res://scripts/ui/look.gd")
const Icon := preload("res://scripts/ui/icon.gd")
const StitchBox := preload("res://scripts/ui/stitch_box.gd")

# the tools whose picture isn't just their name with underscores
const PICTURES := {"Hoof pick": "hoof_pick_wood", "Farrier’s hammer": "rounding_hammer", "Rounding hammer": "iron_hammer",
	"Hammer of Hephaestus": "hephaestus_hammer"}

var menu: Dictionary
var rows: VBoxContainer
var purse: Label                 # how much you have, at the top (painted look)
# the first visit (Liam, Dec 26): Hollis shows you round, with the pick's price glowing; once you've bought
# something he explains that spending doesn't touch the day's goal
var lesson := 0                  # 0 none, 1 what's what, 2 bought: about the goal
var guide: PanelContainer        # his strip at the top
var guide_face: Control
var guide_line: Label
var glow_on: Button              # the price button that glows


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# the dim backdrop (demo: .tack background rgba(18,12,8,.45))
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.047, 0.03, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	menu = Look.menu("Tool shed", "teal")
	center.add_child(menu.root)
	var col: VBoxContainer = menu.col
	# heading: your money (paper: "Tool shed") and a small Close button
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(Look.pic("icon_coin"))
	purse = Look.label("", Look.display(false, true), 20, Look.INK)
	head.add_child(Look.only(purse, 0))
	head.add_child(Look.only(Look.label("Tool shed", Look.display(), 22, Look.INK), 1))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(space)
	var close := Look.button("Close", "mini")
	close.pressed.connect(func(): Sfx.play("click"); Game.close_tool_shed())
	head.add_child(close)
	col.add_child(head)
	_build_guide()
	col.add_child(guide)
	rows = VBoxContainer.new()
	col.add_child(rows)
	visible = false
	Game.tool_shed_toggled.connect(_on_toggled)
	Game.changed.connect(func(): if visible: render())

func _on_toggled(open: bool) -> void:
	visible = open
	lesson = 1 if open and Game.shed_lesson() else 0
	if open:
		render()
		_guide_says()

## Play the first visit again (the scene viewer)
func show_lesson() -> void:
	lesson = 1
	render()
	_guide_says()

## Hollis's strip: his portrait and what he has to say
func _build_guide() -> void:
	guide = PanelContainer.new()
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide.add_theme_stylebox_override("panel", Look.piece_box("slot", [12, 8, 14, 8]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	guide.add_child(row)
	guide_face = Icon.new("hollis", 44)
	guide_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(guide_face)
	guide_line = Look.label("", Look.speech(), 18, Look.INK)
	guide_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(guide_line)

func _guide_says() -> void:
	guide.visible = lesson > 0
	if lesson == 0: return
	var first: Dictionary = Game.next_tool("pick")
	var text: String = Game.rules.SHED_LESSON[lesson - 1]
	if lesson == 1:
		if first.is_empty() or Game.coins < first.price: text = text.get_slice(" Start with", 0)
		else: text = text % String(first.name).to_lower()
	guide_line.text = text
	guide_face.speak(text)

## Bought during his lesson: on to the part about the goal
func _bought() -> void:
	if lesson != 1: return
	lesson = 2
	render()
	_guide_says()

func _process(_dt: float) -> void:
	if visible and is_instance_valid(glow_on): glow_on.queue_redraw()

## The gold ring that steps out and back round the button to press
func _draw_glow(b: Button) -> void:
	var out := 2.0 + 2.0 * roundf(0.5 - 0.5 * cos(Time.get_ticks_msec() / 1000.0 * TAU))
	StitchBox.draw_piece(b.get_canvas_item(), "focus", Vector2(-out, -out), ((b.size + Vector2(out * 2, out * 2 + 2)) / 2.0).ceil())

## Fill in the rows (demo: renderTack)
func render() -> void:
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	purse.text = Game.money(Game.coins)
	var big := Look.painted()
	menu.card.custom_minimum_size.x = 920 if big else 520
	menu.col.add_theme_constant_override("separation", 6 if big else 12)
	rows.add_theme_constant_override("separation", 0)
	for line in Game.TOOL_LINES:
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 6 if big else 10)
		wrap.add_child(_rule())
		var row := _painted_row(line) if big else _paper_row(line)
		row.name = "Row"
		wrap.add_child(row)
		var pad := Control.new()
		wrap.add_child(pad)
		rows.add_child(wrap)

## The thin line above each row
func _rule() -> Control:
	if Look.painted():
		var t := TextureRect.new()
		t.texture = Look.art("rule")
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.stretch_mode = TextureRect.STRETCH_TILE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return t
	var rule := ColorRect.new()
	rule.color = Color(Look.INK, 0.14)
	rule.custom_minimum_size.y = 2
	return rule

## The button that buys the next tool on a line
func _price(line: String, nxt: Dictionary) -> Button:
	var afford: bool = Game.coins >= nxt.price
	var b := Look.button(Game.money(nxt.price), "primary" if afford else "")
	Look.big_letters(b)
	b.custom_minimum_size.x = 140 if Look.painted() else 92
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not afford
	b.tooltip_text = "Buy %s for %s" % [nxt.name, Game.money(nxt.price)]
	b.pressed.connect(func(): if Game.buy_tool(line): _bought())
	if lesson == 1 and line == "pick" and afford:
		glow_on = b
		b.draw.connect(_draw_glow.bind(b))
	b.set_meta("line", line)
	return b


# ---------- painted ----------

## [tray: what you have] name, level pips  >  [tray: the next one] name, what it does  [price]
func _painted_row(line: String) -> HBoxContainer:
	var tiers: Array = Game.TOOLS[line].tiers
	var lv: int = Game.owned(line)                # the best you own, even if you're using an older one
	var nxt: Dictionary = Game.next_tool(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 92
	row.add_child(_tray(tiers[lv].name, "slot"))
	var have := _words(Game.TOOLS[line].title, tiers[lv].name, 236)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	var gap := Control.new()                 # air between a name's tails and the dots
	gap.custom_minimum_size.y = 4
	have.add_child(gap)
	for i in tiers.size(): pips.add_child(Look.pic("icon_pip_on" if i <= lv else "icon_pip_off"))
	have.add_child(pips)
	row.add_child(have)
	if nxt.is_empty():
		var done := HBoxContainer.new()
		done.add_theme_constant_override("separation", 10)
		done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		done.add_child(Look.pic("icon_tick"))
		var l := Look.label("Fully upgraded", Look.body(true), 15, Look.MUTED)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		done.add_child(l)
		row.add_child(done)
		return row
	row.add_child(_tray(nxt.name, "slot_dark"))
	var what := VBoxContainer.new()
	what.add_theme_constant_override("separation", 0)
	what.alignment = BoxContainer.ALIGNMENT_CENTER
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var next_name := Look.label("Next: " + nxt.name, Look.body(true), 15, Look.RUST)
	next_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.add_child(next_name)
	var eff := Look.label(nxt.effect, Look.body(false), 14, Look.MUTED)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.add_child(eff)
	row.add_child(what)
	row.add_child(_price(line, nxt))
	return row

func _words(top: String, big: String, w: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.x = w
	v.add_child(Look.label(top, Look.body(true), 13, Look.MUTED))
	var l := Look.label(big, Look.display(false, true), 18, Look.INK)
	if Look.width(big, Look.display(false, true), 18) > w:          # a long name goes on two lines
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", -4)
	v.add_child(l)
	return v

## A tool's picture in a little tray
func _tray(tool_name: String, piece: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Look.piece_box(piece, [4, 4, 4, 4]))
	p.custom_minimum_size = Vector2(88, 88)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var file: String = PICTURES.get(tool_name, tool_name.to_lower().replace(" ", "_"))
	var t := Look.pic("item_" + file)
	if t.texture: p.add_child(t)
	return p


# ---------- paper ----------

func _paper_row(line: String) -> HBoxContainer:
	var cur: Dictionary = Game.TOOLS[line].tiers[Game.owned(line)]
	var nxt: Dictionary = Game.next_tool(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(Look.label(Game.TOOLS[line].title, Look.body(true), 13, Look.MUTED))
	info.add_child(Look.label(cur.name, Look.display(false, true), 19, Look.INK))
	var next_l := RichTextLabel.new()
	next_l.bbcode_enabled = true
	next_l.fit_content = true
	next_l.scroll_active = false
	next_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_l.add_theme_font_override("normal_font", Look.body(false))
	next_l.add_theme_font_override("bold_font", Look.body(true))
	next_l.add_theme_font_size_override("normal_font_size", 14)
	next_l.add_theme_font_size_override("bold_font_size", 14)
	next_l.add_theme_color_override("default_color", Look.MUTED)
	if nxt.is_empty():
		next_l.text = "Fully upgraded."
	else:
		var eff: String = nxt.effect
		next_l.text = "[b]%s[/b]: %s" % [nxt.name, eff.left(1).to_lower() + eff.substr(1)]
	info.add_child(next_l)
	row.add_child(info)
	if not nxt.is_empty(): row.add_child(_price(line, nxt))
	return row

## The buy button for a tool line (used by the self-test)
func buy_button(line: String) -> Button:
	for wrap in rows.get_children():
		for c in wrap.get_node("Row").get_children():
			if c is Button and c.get_meta("line", "") == line: return c
	return null
