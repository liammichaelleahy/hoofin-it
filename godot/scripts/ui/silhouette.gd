extends Control
## A placeholder side-view silhouette of an animal, built from simple shapes (body, legs, neck,
## head, ears, tail, plus horns, beard, udder or leg feathers where the animal has them).
## Each animal is a handful of numbers in SHAPES, so a real drawing can replace it later.
##   id     which animal (an ANIMALS id)
##   fill   0 = a plain dark silhouette, 1 = filled in with colour (wipes up from the hooves)
## Used by the next-animal card (ui/next_animal.gd).

const Look := preload("res://scripts/ui/look.gd")

# Sizes are in "body units" (a Quarter Horse's body is 1.0 long). Facing right, ground at y = 0.
#   bl/bh body length/height · leg, lw leg length/width · nl, na, nw neck length, angle up, width
#   hd, hh, ha head length, height, angle down · ear ear length · tail "horse"/"tuft"/"up"
#   horns "goat"/"cow" · feather 0..1 · beard · udder
#   coat the colour it fills in with · socks the colour of its lower legs, if different
const SHAPES := {
	"quarter": {"bl": 1.0, "bh": 0.42, "leg": 0.55, "lw": 0.075, "nl": 0.36, "na": 60, "nw": 0.26,
		"hd": 0.42, "hh": 0.17, "ha": 52, "ear": 0.1, "tail": "horse", "coat": "b5683a"},
	"pony": {"bl": 0.85, "bh": 0.44, "leg": 0.36, "lw": 0.08, "nl": 0.28, "na": 52, "nw": 0.27,
		"hd": 0.34, "hh": 0.17, "ha": 52, "ear": 0.08, "tail": "horse", "coat": "c9a26b"},
	"donkey": {"bl": 0.85, "bh": 0.4, "leg": 0.45, "lw": 0.07, "nl": 0.26, "na": 42, "nw": 0.24,
		"hd": 0.4, "hh": 0.18, "ha": 48, "ear": 0.26, "tail": "tuft", "coat": "8a7f74"},
	"goat": {"bl": 0.72, "bh": 0.32, "leg": 0.42, "lw": 0.05, "nl": 0.22, "na": 68, "nw": 0.15,
		"hd": 0.26, "hh": 0.12, "ha": 38, "ear": 0.08, "tail": "up", "horns": "goat", "beard": true, "coat": "d9cfbf"},
	"cow": {"bl": 1.15, "bh": 0.48, "leg": 0.4, "lw": 0.085, "nl": 0.2, "na": 30, "nw": 0.32,
		"hd": 0.36, "hh": 0.2, "ha": 42, "ear": 0.07, "tail": "tuft", "horns": "cow", "udder": true, "coat": "3a3330"},
	"draft": {"bl": 1.1, "bh": 0.5, "leg": 0.55, "lw": 0.095, "nl": 0.38, "na": 56, "nw": 0.32,
		"hd": 0.44, "hh": 0.19, "ha": 52, "ear": 0.1, "tail": "horse", "feather": 0.5, "coat": "5a3a28", "socks": "e6dccb"},
	"clyde": {"bl": 1.15, "bh": 0.52, "leg": 0.62, "lw": 0.105, "nl": 0.42, "na": 60, "nw": 0.33,
		"hd": 0.46, "hh": 0.19, "ha": 52, "ear": 0.1, "tail": "horse", "feather": 1.0, "coat": "6b3e26", "socks": "f1ece2"},
}

var id := "quarter":
	set(v): id = v; _build(); queue_redraw()
var fill := 0.0:
	set(v): fill = clampf(v, 0.0, 1.0); queue_redraw()
var ink := Look.INK

var polys: Array[PackedVector2Array] = []    # the shapes, in body units
var socks: Array[bool] = []                  # ... and which of them are lower legs (sock-coloured)
var coat := Color.WHITE
var sock := Color.WHITE
var box := Rect2()                           # their bounds


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if polys.is_empty(): _build()

func _draw() -> void:
	if polys.is_empty(): return
	# fit the animal in our rect, standing on the bottom edge, centred
	var k := minf(size.x / box.size.x, size.y / box.size.y)
	var off := Vector2((size.x - box.size.x * k) * 0.5 - box.position.x * k, size.y - box.end.y * k)
	var tf := Transform2D(0.0, Vector2(k, k), 0.0, off)
	var screen: Array[PackedVector2Array] = []
	for p in polys: screen.append(tf * p)
	if fill > 0.0:            # filled: a thin dark outline around the colour
		for o in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
			for p in screen: _poly(Transform2D(0.0, o) * p, ink)
	for p in screen: _poly(p, ink)
	if fill <= 0.0: return
	# the colour rises from the hooves: clip each shape to the bottom part of the rect
	var top := lerpf(size.y, (off.y + box.position.y * k) - 2.0, fill)
	var clip := PackedVector2Array([Vector2(-50, top), Vector2(size.x + 50, top), Vector2(size.x + 50, size.y + 50), Vector2(-50, size.y + 50)])
	for i in screen.size():
		for part in Geometry2D.intersect_polygons(screen[i], clip): _poly(part, sock if socks[i] else coat)

func _poly(p: PackedVector2Array, c: Color) -> void:
	if p.size() < 3: return
	draw_colored_polygon(p, c)
	var loop := p.duplicate(); loop.append(p[0])
	draw_polyline(loop, c, 1.0, true)        # a soft edge (polygons have no antialiasing)


# ---------- the shapes ----------

func _build() -> void:
	polys.clear(); socks.clear()
	var s: Dictionary = SHAPES.get(id, SHAPES.quarter)
	coat = Color(s.coat)
	sock = Color(s.get("socks", s.coat))
	var bl: float = s.bl; var bh: float = s.bh; var leg: float = s.leg; var lw: float = s.lw
	var body_c := Vector2(0, -(leg + bh * 0.5 - 0.04))
	_add(_ellipse(body_c, bl * 0.5, bh * 0.5, 0.0, 3.0))
	# legs: a near and a far one at each end, a little apart
	var belly := body_c.y + bh * 0.25
	var f: float = s.get("feather", 0.0)
	for x in [bl * 0.4, bl * 0.25, -bl * 0.27, -bl * 0.41]:
		_add(_bar(Vector2(x, belly), Vector2(x, -leg * 0.3), lw * 1.5, lw))
		_add(_bar(Vector2(x, -leg * 0.32), Vector2(x, 0), lw, lw * (1.15 + 1.6 * f)), true)
	# neck, rising forward out of the chest
	var na := deg_to_rad(float(s.na))
	var base := Vector2(bl * 0.33, body_c.y - bh * 0.05)
	var top := base + Vector2(cos(na), -sin(na)) * float(s.nl)
	var hh: float = s.hh
	_add(_bar(base, top, s.nw, hh * 1.05))
	# head: tapering from the poll down to the muzzle
	var ha := deg_to_rad(float(s.ha))
	var hdir := Vector2(cos(ha), sin(ha))
	var muzzle: Vector2 = top + hdir * float(s.hd)
	_add(_capsule(top, muzzle, hh * 0.55, hh * 0.38))
	# ears: up and a little back from the poll
	var e: float = s.ear
	var poll: Vector2 = top + Vector2(-hh * 0.15, -hh * 0.35)
	_add(PackedVector2Array([poll + Vector2(-0.05, 0.03), poll + Vector2(-0.02 - e * 0.3, -e), poll + Vector2(0.035, 0.01)]))
	match s.get("horns", ""):
		"goat":       # sweep up and back
			_add(PackedVector2Array([poll + Vector2(0.0, 0.02), poll + Vector2(-0.04, -0.12),
				poll + Vector2(-0.13, -0.17), poll + Vector2(-0.08, -0.1), poll + Vector2(-0.04, 0.03)]))
		"cow":        # short, out and forward
			_add(PackedVector2Array([poll + Vector2(0.01, 0.02), poll + Vector2(0.05, -0.07),
				poll + Vector2(0.11, -0.09), poll + Vector2(0.07, -0.04), poll + Vector2(0.06, 0.03)]))
	if s.get("beard", false):
		var chin: Vector2 = muzzle - hdir * float(s.hd) * 0.25 + hdir.orthogonal() * -hh * 0.3
		_add(PackedVector2Array([chin + Vector2(-0.035, -0.01), chin + Vector2(0.025, -0.01), chin + Vector2(-0.02, 0.1)]))
	if s.get("udder", false):
		_add(_ellipse(Vector2(-bl * 0.16, body_c.y + bh * 0.45), bl * 0.09, bh * 0.14, 0.0))
	# tail
	var rump := Vector2(-bl * 0.47, body_c.y - bh * 0.3)
	match s.get("tail", "horse"):
		"horse":      # a full tail falling from the rump
			_add(_capsule(rump, rump + Vector2(-0.1, leg * 0.8), 0.045, 0.07))
		"tuft":       # a thin tail with a brush on the end
			var end := rump + Vector2(-0.04, leg * 0.75)
			_add(_bar(rump, end, 0.03, 0.025))
			_add(_ellipse(end + Vector2(0, 0.04), 0.035, 0.07, 0.0))
		"up":         # a short flag
			_add(PackedVector2Array([rump + Vector2(0.03, 0.03), rump + Vector2(-0.06, -0.09), rump + Vector2(0.03, -0.03)]))
	# bounds
	var lo := Vector2(INF, INF); var hi := -lo
	for p in polys:
		for v in p: lo = lo.min(v); hi = hi.max(v)
	box = Rect2(lo, hi - lo)

func _add(p: PackedVector2Array, is_sock := false) -> void:
	polys.append(p); socks.append(is_sock)

## A rounded bar from a to b: radius ra at a, rb at b
func _capsule(a: Vector2, b: Vector2, ra: float, rb: float) -> PackedVector2Array:
	var d := (b - a).angle()
	var out := PackedVector2Array()
	for i in 13: out.append(b + Vector2.from_angle(d - PI / 2 + PI * i / 12.0) * rb)
	for i in 13: out.append(a + Vector2.from_angle(d + PI / 2 + PI * i / 12.0) * ra)
	return out

## A rounded box: a superellipse (p = 2 is an ellipse, bigger is boxier), turned by rot
func _ellipse(c: Vector2, rx: float, ry: float, rot: float, p := 2.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		var x := signf(cos(a)) * pow(absf(cos(a)), 2.0 / p) * rx
		var y := signf(sin(a)) * pow(absf(sin(a)), 2.0 / p) * ry
		out.append(c + Vector2(x, y).rotated(rot))
	return out

## A tapered bar from a to b, wa wide at a and wb wide at b
func _bar(a: Vector2, b: Vector2, wa: float, wb: float) -> PackedVector2Array:
	var n := (b - a).normalized().orthogonal()
	return PackedVector2Array([a + n * wa * 0.5, b + n * wb * 0.5, b - n * wb * 0.5, a - n * wa * 0.5])
