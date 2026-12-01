@tool
extends StyleBox
## A box style for buttons and cards (a Godot "StyleBox": it tells a button or panel how to
## draw its background). Ports the demo's CSS for the Saddle stitch buttons and the paper cards:
## - a soft blurry drop shadow (cards) and a hard shadow straight below (buttons and cards)
## - the fill with a border and rounded corners
## - optional dashed "stitching" running just inside the edge, like tack-room leather
## Set the fields, then call done() once.

var bg := Color.WHITE
var border := Color.BLACK
var border_w := 2
var radii := [6, 6, 6, 6]            # top-left, top-right, bottom-right, bottom-left
var shadow := Color(0, 0, 0, 0)      # hard shadow under the box
var shadow_y := 3.0
var soft := Color(0, 0, 0, 0)        # blurry drop shadow (cards)
var stitch := Color(0, 0, 0, 0)      # dashed stitching colour (alpha 0 = none)
var stitch_inset := 6.0              # how far inside the edge the stitching runs
var stitch_w := 1.5
var dash := 4.5
var gap := 3.0
var push := 0.0                      # pressed buttons sink this many pixels

var _soft_box: StyleBoxFlat
var _shadow_box: StyleBoxFlat
var _body: StyleBoxFlat


## Build the inner flat boxes from the fields. Call after setting them.
func done() -> StyleBox:
	_body = _flat(bg, border, border_w)
	_shadow_box = _flat(shadow, Color(0, 0, 0, 0), 0) if shadow.a > 0 else null
	_soft_box = null
	if soft.a > 0:
		_soft_box = _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0)
		_soft_box.draw_center = false
		_soft_box.shadow_color = soft
		_soft_box.shadow_size = 14
		_soft_box.shadow_offset = Vector2(0, 10)
	emit_changed()
	return self

func _flat(fill: Color, edge: Color, w: int) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = fill
	f.border_color = edge
	f.set_border_width_all(w)
	f.corner_radius_top_left = radii[0]
	f.corner_radius_top_right = radii[1]
	f.corner_radius_bottom_right = radii[2]
	f.corner_radius_bottom_left = radii[3]
	f.anti_aliasing = true
	return f

func _draw(ci: RID, rect: Rect2) -> void:
	if _body == null: done()
	rect.position.y += push
	if _soft_box: _soft_box.draw(ci, rect)
	if _shadow_box: _shadow_box.draw(ci, Rect2(rect.position + Vector2(0, shadow_y - push), rect.size))
	_body.draw(ci, rect)
	if stitch.a > 0: _draw_stitches(ci, rect.grow(-stitch_inset))

## Dashed lines round the inside of the box (CSS: outline dashed, outline-offset negative)
func _draw_stitches(ci: RID, r: Rect2) -> void:
	if r.size.x < 4 or r.size.y < 4: return
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var length := a.distance_to(b)
		var dir := (b - a) / length
		# spread the dashes so each side starts and ends on a dash
		var n := maxi(1, int(round((length + gap) / (dash + gap))))
		var step := (length + gap) / n
		var d := step - gap
		for k in n:
			var s := a + dir * (k * step)
			RenderingServer.canvas_item_add_line(ci, s, s + dir * d, stitch, stitch_w, true)
