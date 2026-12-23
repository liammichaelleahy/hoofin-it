extends Control
## Little drawn pictures for the HUD: Old Hollis's portrait and the find icons on the toasts.
## Ported from the demo's inline SVGs (the .hollis portrait and the ICONS table), drawn with
## Godot's 2D drawing so they stay sharp at any size.
## In the painted-pixel look (Dec 23) these are pixel sprites instead: the finds are shrunk from their own
## 3D models (tools/art/item_sprites.py) and Hollis from his (blender/hollis/), and he moves his mouth
## while he talks: call speak(words).
## Set `kind` to "hollis" or a FINDS key ("nail", "cap", ... "nugget", and the wild and mythical finds).

const INK := Color("3b2f2a")

const Look := preload("res://scripts/ui/look.gd")
# the face that goes with some of his lines (LINES in data/); the rest are neutral
const FACES := {"hurt": "wince", "pink": "wince", "fast": "wince", "frog": "wince", "rare": "surprised", "buy": "happy",
	"horse": "happy", "ending": "proud", "proud": "proud"}

var kind := "hollis"
var paper_px := 44.0
var mood := "neutral"          # Hollis's face: neutral, happy, wince, proud, surprised
var talk_left := 0.0           # seconds he goes on moving his mouth
var clock := 0.0

func _init(k := "hollis", px := 44.0) -> void:
	kind = k
	paper_px = px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	kit_changed()

func kit_changed() -> void:
	var t := _sprite()
	custom_minimum_size = t.get_size() if t else Vector2(paper_px, paper_px)
	set_process(kind == "hollis")

func _sprite() -> Texture2D:
	if not Look.painted(): return null
	if kind != "hollis": return Look.art("item_" + kind)
	var face := mood
	if talk_left > 0.0 and fmod(clock, 0.24) < 0.12: face = "talk"
	elif mood == "neutral" and fmod(clock, 3.7) < 0.14: face = "blink"
	return Look.art("hollis_" + face)

## Hollis says something: his mouth moves for about as long as it takes, and his face fits the words
func speak(words: String, seconds := -1.0) -> void:
	talk_left = seconds if seconds >= 0.0 else minf(2.6, 0.5 + words.length() * 0.035)
	mood = face_for(words)
	queue_redraw()

## The face that goes with a line
static func face_for(words: String) -> String:
	for key in FACES:
		if (Game.LINES.get(key, "") as String) == words: return FACES[key]
	return "neutral"

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	clock += dt
	talk_left = maxf(0.0, talk_left - dt)
	queue_redraw()

func _draw() -> void:
	var t := _sprite()
	if t:
		draw_texture(t, ((size - t.get_size()) * 0.5).round())
		return
	# the SVGs are drawn on a 44 (Hollis) or 32 (finds) unit grid: scale that to our size
	var grid := 44.0 if kind == "hollis" else 32.0
	var s := size.x / grid
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	match kind:
		"hollis": _hollis()
		"coin":
			_disc(Vector2(16, 16), 11, Color("e3b448"), INK, 2)
			_ring(Vector2(16, 16), 6, INK, 1.5)
		"goldnail":
			_disc(Vector2(16, 16), 13, Color(1.0, 0.85, 0.4, 0.35), Color(0, 0, 0, 0), 0)
			_shape([Vector2(9, 6), Vector2(23, 6), Vector2(21, 11), Vector2(11, 11)], Color("e8b93a"), INK, 1.6)
			_shape([Vector2(14, 11), Vector2(18, 11), Vector2(17, 24), Vector2(16, 28), Vector2(15, 24)], Color("e8b93a"), INK, 1.6)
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
		# the wild animals' finds (day 3)
		"pinecone":
			_shape([Vector2(16, 4), Vector2(23, 13), Vector2(21, 25), Vector2(16, 29), Vector2(11, 25), Vector2(9, 13)], Color("8a5a32"), INK, 2)
			_line(Vector2(11, 14), Vector2(21, 18), INK, 1.2); _line(Vector2(21, 14), Vector2(11, 18), INK, 1.2)
			_line(Vector2(11, 21), Vector2(21, 24), INK, 1.2); _line(Vector2(21, 21), Vector2(11, 24), INK, 1.2)
		"pebble":
			_shape([Vector2(6, 18), Vector2(10, 11), Vector2(20, 9), Vector2(27, 14), Vector2(25, 22), Vector2(13, 24)], Color("9aa0a6"), INK, 2)
		"tooth":
			_shape([Vector2(11, 6), Vector2(21, 6), Vector2(19, 18), Vector2(16, 28), Vector2(13, 18)], Color("efe7d3"), INK, 2)
		"compass":
			_disc(Vector2(16, 17), 11, Color("c79a44"), INK, 2)
			_disc(Vector2(16, 17), 7.5, Color("f2ead8"), INK, 1)
			_shape([Vector2(16, 10), Vector2(18, 17), Vector2(14, 17)], Color("b8402e"), INK, 0.8)
			_ring(Vector2(16, 4), 2.5, INK, 1.5)
		"bell":
			_ring(Vector2(16, 6), 3, INK, 1.5)
			_disc(Vector2(16, 18), 10, Color("e0b13c"), INK, 2)
			_line(Vector2(9, 20), Vector2(23, 20), INK, 2)
		"knife":
			_shape([Vector2(14, 4), Vector2(20, 4), Vector2(19, 17), Vector2(13, 17)], Color("c9ced4"), INK, 1.6)
			_shape([Vector2(12, 17), Vector2(20, 17), Vector2(19, 28), Vector2(13, 28)], Color("7a4c2a"), INK, 1.6)
		"spur":
			_ring(Vector2(16, 13), 9, Color("c9ced4"), 3)
			_ring(Vector2(16, 13), 9, INK, 1)
			_disc(Vector2(16, 26), 4, Color("c9ced4"), INK, 1.5)
		"pannugget":
			_shape([Vector2(4, 20), Vector2(9, 8), Vector2(21, 5), Vector2(28, 13), Vector2(26, 25), Vector2(12, 27)], Color("e0b13c"), INK, 2)
			_line(Vector2(10, 12), Vector2(17, 10), Color("fff1b0"), 2)
		# the mythical animals' finds (day 4)
		"seaglass":
			_shape([Vector2(7, 17), Vector2(12, 8), Vector2(23, 10), Vector2(26, 19), Vector2(17, 25)], Color("8fd0b4"), INK, 2)
		"olivepit":
			var pit := PackedVector2Array()
			for i in 16: pit.append(Vector2(16, 16) + Vector2(cos(TAU * i / 16) * 6, sin(TAU * i / 16) * 10))
			_shape(pit, Color("7a5536"), INK, 2)
		"drachma":
			_disc(Vector2(16, 16), 11, Color("b07a40"), INK, 2)
			_line(Vector2(12, 11), Vector2(20, 21), INK, 1.5)
		"feather":
			_shape([Vector2(22, 4), Vector2(25, 12), Vector2(14, 25), Vector2(9, 22)], Color("e9c25a"), INK, 1.8)
			_line(Vector2(22, 6), Vector2(6, 28), INK, 1.5)
		"pearl":
			_disc(Vector2(16, 16), 9, Color("f4efe6"), INK, 2)
			_disc(Vector2(13, 13), 2.5, Color("ffffff"), Color(0, 0, 0, 0), 0)
		"laurel":
			_ring(Vector2(16, 17), 10, Color("6f8f3a"), 3.5)
			for i in 6:
				var a := PI * 0.75 + i * PI * 0.3
				_disc(Vector2(16, 17) + Vector2(cos(a), sin(a)) * 10, 2.5, Color("8fb04a"), INK, 1)
		"gemstone":
			_shape([Vector2(9, 11), Vector2(13, 6), Vector2(19, 6), Vector2(23, 11), Vector2(16, 27)], Color("b85ad6"), INK, 2)
			_line(Vector2(9, 11), Vector2(23, 11), INK, 1.2)
		"fleece":
			for c in [Vector2(11, 14), Vector2(20, 12), Vector2(16, 20), Vector2(23, 20), Vector2(9, 21)]:
				_disc(c, 6, Color("e9c25a"), INK, 1.5)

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
