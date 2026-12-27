@tool
extends StyleBox
## A box style for buttons and cards (a Godot "StyleBox": it tells a button or panel how to
## draw its background). It knows both of the game's menu looks and draws whichever is on (`kit`):
##   0  painted pixels (Dec 23): a picture from ui/art/ (tools/art/ui_kit.py draws them), its corners
##      kept as drawn and its middle repeated, plus leather stitching. One picture pixel is 2 points.
##   1  paper, the look before: flat boxes with an ink border, ported from the demo's CSS
## Set the fields, then call done() once.

const PX := 2.0                      # points on screen for each pixel in the pictures
# each picture: how many pixels of [left, top, right, bottom] to keep as drawn, and the solid
# shadow that hangs below the box
const PIECES := {
	"card": [6, 6, 6, 6, 2], "frame": [14, 14, 14, 14, 3], "bubble": [6, 6, 6, 6, 1],
	"btn_primary_normal": [8, 8, 8, 8, 2], "btn_primary_hover": [8, 8, 8, 8, 2], "btn_primary_pressed": [8, 8, 8, 8, 2],
	"btn_plain_normal": [8, 8, 8, 8, 2], "btn_plain_hover": [8, 8, 8, 8, 2], "btn_plain_pressed": [8, 8, 8, 8, 2],
	"btn_off": [8, 8, 8, 8, 2], "focus": [6, 6, 6, 6, 0], "field": [5, 5, 5, 5, 0],
	"slot": [5, 5, 5, 5, 0], "slot_dark": [5, 5, 5, 5, 0], "trough": [3, 3, 3, 3, 0],
	"plate_red": [4, 4, 4, 4, 1], "plate_teal": [4, 4, 4, 4, 1], "plate_gold": [4, 4, 4, 4, 1], "plate_wood": [4, 4, 4, 4, 1],
}
static var kit := 0                  # which look is on (Look.set_kit changes it)
static var _pics := {}               # the pictures, kept loaded (a box only holds their number)
static var _made: Array[WeakRef] = []        # every box, so a switch can reach them all

# painted pixels
var piece := ""                      # which picture; "" = this box only shows in the paper look
var grow_px := 0                     # draw it this many pixels bigger all round (the focus ring)
var thread := Color(0, 0, 0, 0)      # leather stitching (alpha 0 = none)
var thread_inset := 4                # how many pixels inside the edge it runs
var sink := 0.0                      # a pressed button's stitching and words move down this many points

# paper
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
var ring := false                    # just a gold outline (the focus ring)

var pads := [[16, 8, 16, 8], [16, 8, 16, 8]]     # [left, top, right, bottom] around what's inside, for each look

var _soft_box: StyleBoxFlat
var _shadow_box: StyleBoxFlat
var _body: StyleBoxFlat

func _init() -> void:
	_made.append(weakref(self))

## The room around what's inside: [left, top, right, bottom] in the painted look, then in the paper one
func pad(painted: Array, paper: Array) -> StyleBox:
	pads = [painted, paper]
	return done()

## Build the inner flat boxes from the fields. Call after setting them.
func done() -> StyleBox:
	var p: Array = pads[kit]
	content_margin_left = p[0]; content_margin_top = p[1]; content_margin_right = p[2]; content_margin_bottom = p[3]
	_body = _flat(bg, border, border_w)
	if ring:
		_body.draw_center = false
		_body.set_expand_margin_all(5)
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

## The look was switched: every box takes its new margins and is drawn again
static func refresh_all() -> void:
	var still: Array[WeakRef] = []
	for w in _made:
		var b = w.get_ref()
		if b:
			b.done()
			still.append(w)
	_made = still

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
	if kit == 0:
		if piece != "": _draw_painted(ci, rect)
		return
	rect.position.y += push
	if _soft_box: _soft_box.draw(ci, rect)
	if _shadow_box: _shadow_box.draw(ci, Rect2(rect.position + Vector2(0, shadow_y - push), rect.size))
	_body.draw(ci, rect)
	if stitch.a > 0: _draw_stitches(ci, rect.grow(-stitch_inset))


# ---------- painted pixels ----------

func _draw_painted(ci: RID, rect: Rect2) -> void:
	rect = rect.grow(grow_px * PX)
	var size := (rect.size / PX).ceil()           # in picture pixels
	draw_piece(ci, piece, rect.position, size)
	if thread.a > 0: _draw_thread(ci, rect.position + Vector2(0, sink), size)

static func picture(name: String) -> Texture2D:
	if not _pics.has(name): _pics[name] = load("res://ui/art/%s.png" % name)
	return _pics[name]

## Draw one of the pictures at a spot, `size` picture-pixels big (its shadow hangs below that)
static func draw_piece(ci: RID, name: String, at: Vector2, size: Vector2) -> void:
	var tex := picture(name)
	var m: Array = PIECES[name]
	RenderingServer.canvas_item_set_default_texture_filter(ci, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D(0, Vector2(PX, PX), 0, at.round()))
	RenderingServer.canvas_item_add_nine_patch(ci, Rect2(Vector2.ZERO, size + Vector2(0, m[4])), Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(), Vector2(m[0], m[1]), Vector2(m[2], m[3] + m[4]),
		RenderingServer.NINE_PATCH_TILE, RenderingServer.NINE_PATCH_TILE)
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)

## Saddle stitching: dashes of 3 pixels with 2 between, each with a dark needle hole's shadow under it
func _draw_thread(ci: RID, at: Vector2, size: Vector2) -> void:
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D(0, Vector2(PX, PX), 0, at.round()))
	var i := thread_inset
	var dark := Color(0.16, 0.06, 0.12, 0.42)
	for side in 4:
		var flat := side < 2                      # top and bottom, then left and right
		var length := int(size.x if flat else size.y) - 2 * i - (2 if flat else 4)
		var n := (length + 2) / 5
		if n < 1: continue
		var from := i + (1 if flat else 2) + (length - (n * 5 - 2)) / 2
		var across := i if side % 2 == 0 else int(size.y if flat else size.x) - 1 - i
		for k in n:
			var r := Rect2(from + k * 5, across, 3, 1) if flat else Rect2(across, from + k * 5, 1, 3)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position + (Vector2(0, 1) if flat else Vector2(1, 0)), r.size), dark)
			RenderingServer.canvas_item_add_rect(ci, r, thread)
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)


# ---------- paper ----------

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
