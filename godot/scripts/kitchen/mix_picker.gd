extends Control
## The points tag at the top of the screen while the freezer is open (full game, Liam, Dec 13). You spend
## the points on the freezer door's bins (kitchen.gd); this only shows how many are left.

const Look := preload("res://scripts/ui/look.gd")

var open := false          # the freezer is open, so the tag can show
var box: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.changed.connect(render)
	render()

func set_open(on: bool) -> void:
	open = on
	render()

func render() -> void:
	if box:
		remove_child(box)
		box.queue_free()
		box = null
	if not open or Game.mode != "full": return
	var c := Look.card()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(row)
	row.add_child(Look.pic("icon_pint"))
	var n := Game.mix_points
	row.add_child(Look.label("No points left" if n == 0 else "%d point%s to spend" % [n, "" if n == 1 else "s"], Look.body(true), 15, Look.INK))
	for i in n: row.add_child(Look.pic("icon_pip_on"))
	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 14
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(c)
	add_child(top)
	box = top
