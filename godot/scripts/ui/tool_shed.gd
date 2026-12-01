extends Control
## The tool shed: buy better tools. One row per tool line (pick, trimming, hoof care, shoeing)
## showing what you have now, what the next one does, and its price. The price button is the
## dark "primary" leather when you can afford it, faded when you can't, and gone when the line
## is fully upgraded. The barn clock stops while the shed is open (Game.open_tool_shed).
##
## Ported from the demo's #tack dialog, renderTack, openTack and closeTack.

const Look := preload("res://scripts/ui/look.gd")

var rows: VBoxContainer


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
	var card := Look.card()
	var sb = Look.card_box()
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 16; sb.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", sb.done())
	card.custom_minimum_size.x = 520
	center.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	# heading: "Tool shed" and a small Close button
	var head := HBoxContainer.new()
	var title := Look.label("Tool shed", Look.display(), 22, Look.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Look.button("Close", "mini")
	close.pressed.connect(func(): Sfx.play("click"); Game.close_tool_shed())
	head.add_child(close)
	col.add_child(head)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	col.add_child(rows)
	visible = false
	Game.tool_shed_toggled.connect(_on_toggled)
	Game.changed.connect(func(): if visible: render())

func _on_toggled(open: bool) -> void:
	visible = open
	if open: render()

## Fill in the rows (demo: renderTack)
func render() -> void:
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	for line in Game.TOOL_LINES:
		var cur: Dictionary = Game.tool_tier(line)
		var nxt: Dictionary = Game.next_tool(line)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		# the thin rule above each row
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 10)
		var rule := ColorRect.new()
		rule.color = Color(Look.INK, 0.14)
		rule.custom_minimum_size.y = 2
		wrap.add_child(rule)
		wrap.add_child(row)
		var pad := Control.new()
		pad.custom_minimum_size.y = 0
		wrap.add_child(pad)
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
		if not nxt.is_empty():
			var afford: bool = Game.coins >= nxt.price
			var b := Look.button(Game.money(nxt.price), "primary" if afford else "")
			b.custom_minimum_size.x = 92
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.disabled = not afford
			b.tooltip_text = "Buy %s for %s" % [nxt.name, Game.money(nxt.price)]
			b.pressed.connect(func(): Game.buy_tool(line))
			b.set_meta("line", line)
			row.add_child(b)
		rows.add_child(wrap)

## The buy button for a tool line (used by the self-test)
func buy_button(line: String) -> Button:
	for wrap in rows.get_children():
		for c in wrap.get_child(1).get_children():
			if c is Button and c.get_meta("line", "") == line: return c
	return null
