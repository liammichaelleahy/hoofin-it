extends Control
## Little drawn pictures for the HUD: Old Hollis's portrait and the find icons on the toasts.
## Ported from the demo's inline SVGs (the .hollis portrait and the ICONS table), drawn with
## Godot's 2D drawing so they stay sharp at any size.
## Set `kind` to "hollis" or a FINDS key ("nail", "cap", "coin", "arrow", "earring", "locket", "ring", "nugget").

const INK := Color("3b2f2a")

var kind := "hollis"

func _init(k := "hollis", px := 44.0) -> void:
	kind = k
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	# the SVGs are drawn on a 44 (Hollis) or 32 (finds) unit grid: scale that to our size
	var grid := 44.0 if kind == "hollis" else 32.0
	var s := size.x / grid
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	match kind:
		"hollis": _hollis()
		"coin":
			_disc(Vector2(16, 16), 11, Color("e3b448"), INK, 2)
			_ring(Vector2(16, 16), 6, INK, 1.5)
		"nail":
			_shape([Vector2(10, 7), Vector2(22, 7), Vector2(20, 11), Vector2(12, 11)], Color("8d949c"), INK, 1.6)
			_line(Vector2(16, 11), Vector2(16, 26), INK, 3)
		"cap":
			_disc(Vector2(16, 16), 10, Color("b8402e"), Color(0, 0, 0, 0), 0)
			_dashed_ring(Vector2(16, 16), 10, INK, 2)
			_disc(Vector2(16, 16), 5, Color("e8d6b4"), Color(0, 0, 0, 0), 0)
		"arrow":
			_shape([Vector2(16, 4), Vector2(24, 22), Vector2(16, 28), Vector2(8, 22)], Color("9a9184"), INK, 2)
		"earring":
			_ring(Vector2(16, 11), 5, INK, 2)
			_line(Vector2(16, 16), Vector2(16, 22), INK, 2)
			_disc(Vector2(16, 25), 3.5, Color("7fb3c4"), INK, 1.5)
		"locket":
			_ring(Vector2(16, 6), 3, INK, 1.5)
			_disc(Vector2(16, 19), 9, Color("e0b13c"), INK, 2)
			_ring(Vector2(16, 19), 5, Color("9a7424"), 1.2)
		"ring":
			_ring(Vector2(16, 19), 8, Color("c99a2e"), 3.5)
			_ring(Vector2(16, 19), 8, INK, 1)
			_shape([Vector2(16, 4), Vector2(21, 9), Vector2(16, 13), Vector2(11, 9)], Color("9fd3e6"), INK, 1.5)
		"nugget":
			_shape([Vector2(7, 19), Vector2(11, 10), Vector2(20, 8), Vector2(26, 14), Vector2(24, 23), Vector2(14, 25)], Color("e0b13c"), INK, 2)
			_line(Vector2(12, 13), Vector2(17, 12), Color("fff1b0"), 2)

## Old Hollis: hat brim, red hat, face, squinty eyes, white moustache, a piece of straw
func _hollis() -> void:
	_line(Vector2(4, 16), Vector2(40, 16), INK, 3)
	var crown := _bezier(Vector2(12, 16), Vector2(12, 5), Vector2(32, 5), Vector2(32, 16))
	_shape(crown, Color("a9472a"), INK, 2)
	_disc(Vector2(22, 26), 10, Color("f0c9a0"), INK, 2)
	_line(Vector2(17, 24), Vector2(20, 24), INK, 1.6)
	_line(Vector2(25, 23), Vector2(28, 24), INK, 1.6)
	var tache := _bezier(Vector2(15, 30), Vector2(19, 27), Vector2(25, 27), Vector2(29, 30))
	tache.append_array(_bezier(Vector2(29, 30), Vector2(26, 33), Vector2(18, 33), Vector2(15, 30)))
	_shape(tache, Color("e8e2d6"), INK, 1.5)
	_line(Vector2(27, 32), Vector2(35, 34), Color("c9a96e"), 2)


# ---------- drawing helpers ----------

func _bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2, n := 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		pts.append(a * u * u * u + b * 3 * u * u * t + c * 3 * u * t * t + d * t * t * t)
	return pts

func _shape(pts: PackedVector2Array, fill: Color, edge: Color, w: float) -> void:
	draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, edge, w, true)

func _disc(c: Vector2, r: float, fill: Color, edge: Color, w: float) -> void:
	draw_circle(c, r, fill, true, -1.0, true)
	if w > 0: _ring(c, r, edge, w)

func _ring(c: Vector2, r: float, col: Color, w: float) -> void:
	draw_arc(c, r, 0, TAU, 32, col, w, true)

func _dashed_ring(c: Vector2, r: float, col: Color, w: float) -> void:
	var n := 14
	for i in n:
		var a0 := TAU * i / n
		draw_arc(c, r, a0, a0 + TAU / n * 0.66, 4, col, w, true)

func _line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	draw_line(a, b, col, w, true)
	# round ends, like the SVG's stroke-linecap="round"
	draw_circle(a, w * 0.5, col, true, -1.0, true)
	draw_circle(b, w * 0.5, col, true, -1.0, true)
