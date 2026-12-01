extends Control
## The Lagan Studios intro: a tower buoy springs up through the waterline, the water swells and
## ripples out, the light on top blinks, a rope runs down to the name. Then it fades to the title.
## White on black in dark mode, black on white in light mode. Click, tap, Esc, Enter or Space skips.
##
## Ported from the demo's intro (the inline SVG and its frame() function). Everything is drawn on
## the same 1280 x 720 "stage" as the SVG, scaled to fit the window like the demo's fit().

const Look := preload("res://scripts/ui/look.gd")

signal finished

const CX := 640.0          # the buoy's middle
const W := 330.0           # the waterline
const T0 := 0.8            # the buoy starts rising
const END := 4.9           # the intro ends
const TL := Vector2(588, 300)    # corners of the buoy's float
const BL := Vector2(598, 366)
const TR := Vector2(692, 300)
const BR := Vector2(682, 366)

var bg := Color.BLACK
var fg := Color.WHITE
var t := 0.0
var emerged := false
var t_emerged := 0.0
var swell_at_emerge := 0.0
var done := false
var fade := 1.0            # 1 while playing, down to 0 as it fades out

# what this frame draws, worked out in _process
var dy := 210.0
var tilt := 0.0
var line_pts := PackedVector2Array()
var mask_pts := PackedVector2Array()
var rope_p := 0.0
var name_p := 0.0
var sub_p := 0.0
var rays_on := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dark := Look.is_dark()
	bg = Color.BLACK if dark else Color.WHITE
	fg = Color.WHITE if dark else Color.BLACK
	_step()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed: skip()
	elif e is InputEventScreenTouch and e.pressed: skip()

## Fade out now (demo: finish)
func skip() -> void:
	if done: return
	done = true
	finished.emit()

func _process(dt: float) -> void:
	if done:
		fade = move_toward(fade, 0.0, dt / 0.5)
		modulate.a = fade
		if fade <= 0.0: queue_free()
		return
	t += minf(dt, 0.05)
	_step()
	queue_redraw()
	if t >= END: skip()


# ---------- the animation (demo: frame) ----------

static func _smooth(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

## Turn a point of the buoy by its tilt and lift it by dy (demo: place)
func _place(p: Vector2) -> Vector2:
	var rad := deg_to_rad(tilt)
	var x := p.x - CX
	var y := p.y - W
	return Vector2(CX + x * cos(rad) - y * sin(rad), W + x * sin(rad) + y * cos(rad) + dy)

var _swell := 0.0
## The height of the water at x: gentle waves, the swell over the rising buoy, and once it's up,
## a ripple running outward (demo: surface)
func _surface(x: float) -> float:
	var y := W + 2.2 * sin(x / 70.0 + t * 1.5) + 1.3 * sin(x / 37.0 - t * 1.1)
	var dx := (x - CX) / 110.0
	y -= _swell * exp(-dx * dx)
	if emerged:
		var s2 := t - t_emerged
		var r := absf(x - CX)
		var front := 260.0 * s2
		var env := _smooth((front - r) / 80.0) * exp(-s2 / 1.8) * exp(-r / 600.0)
		y += 10.0 * env * sin((r - front) * TAU / 120.0)
	return y

## Where a side of the float crosses the water, or null if its top is still under (demo: contact)
func _contact(top: Vector2, foot: Vector2):
	var under := func(u: float) -> bool:
		var p := top.lerp(foot, u)
		return p.y - _surface(p.x) >= 0.0
	if under.call(0.0): return null
	if not under.call(1.0): return foot
	var lo := 0.0
	var hi := 1.0
	for i in 14:
		var mid := (lo + hi) * 0.5
		if under.call(mid): hi = mid
		else: lo = mid
	return top.lerp(foot, (lo + hi) * 0.5)

func _step() -> void:
	dy = 210.0
	tilt = 0.0
	if t > T0:
		var s := t - T0
		var settle := 1.0 - exp(-s)
		dy = 210.0 * exp(-4.4 * s) * cos(5.5 * s) + 3.0 * sin(1.7 * s) * settle
		tilt = 3.0 * exp(-1.5 * s) * sin(4.0 * s) + 1.2 * sin(1.1 * s) * settle
	var tl := _place(TL)
	var bl := _place(BL)
	var tr := _place(TR)
	var br := _place(BR)
	var depth := maxf(0.0, (300.0 + dy) - W)
	_swell = swell_at_emerge * exp(-(t - t_emerged) / 0.35) if emerged else 16.0 * exp(-(depth / 70.0) * (depth / 70.0))
	var cl = _contact(tl, bl)
	var cr = _contact(tr, br)
	if cl != null and cr != null and not emerged:
		emerged = true
		t_emerged = t
		swell_at_emerge = _swell
	line_pts = PackedVector2Array()
	mask_pts = PackedVector2Array()
	if cl == null or cr == null:
		var x := -8.0
		while x <= 1288.0:
			line_pts.append(Vector2(x, _surface(x)))
			x += 8.0
		mask_pts = line_pts.duplicate()
	else:
		# the waterline runs up one side of the float, across its top and down the other
		var x := -8.0
		while x < cl.x - 2.0:
			line_pts.append(Vector2(x, _surface(x)))
			x += 8.0
		mask_pts = line_pts.duplicate()
		line_pts.append(cl); line_pts.append(tl); line_pts.append(tr); line_pts.append(cr)
		mask_pts.append(cl); mask_pts.append(cr)
		x = ceilf((cr.x + 2.0) / 8.0) * 8.0
		while x <= 1288.0:
			var p := Vector2(x, _surface(x))
			line_pts.append(p)
			mask_pts.append(p)
			x += 8.0
	# everything under the water is hidden: the mask runs along the surface and down off the stage
	mask_pts.append(Vector2(1288, 760))
	mask_pts.append(Vector2(-8, 760))
	var since := t - t_emerged if emerged else -1.0
	rope_p = _smooth((since - 0.5) / 0.9) if since > 0 else 0.0
	name_p = _smooth((since - 1.3) / 0.6) if since > 0 else 0.0
	sub_p = _smooth((since - 1.7) / 0.6) if since > 0 else 0.0
	rays_on = since > 1.0 and fmod(since - 1.0, 1.6) < 0.5


# ---------- drawing ----------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), bg)
	# fit the 1280 x 720 stage in the window, centred (demo: fit)
	var sc := minf(size.x / 760.0, size.y / 720.0)
	var origin := size * 0.5 - Vector2(640, 360) * sc
	var stage_a := clampf(t / 0.4, 0.0, 1.0)
	var ink := Color(fg, stage_a)
	draw_set_transform(origin, 0.0, Vector2(sc, sc))

	_draw_buoy(ink)
	# hide what's under the water
	draw_colored_polygon(mask_pts, bg)
	# the waterline fades out toward both edges (demo: lg1-fade mask)
	var cols := PackedColorArray()
	for p in line_pts:
		var u := p.x / 1280.0
		var a := clampf(minf(u / 0.2, (1.0 - u) / 0.2), 0.0, 1.0)
		cols.append(Color(fg, a * stage_a))
	draw_polyline_colors(line_pts, cols, 4.0, true)
	# the rope from the buoy down to the name, drawn on as it goes
	if rope_p > 0.0:
		var a := Vector2(CX + tilt * 1.5, 344.0 + dy * 0.5)
		var rope := _bezier(a, Vector2(630.0 + tilt, 384), Vector2(650, 424), Vector2(640, 464), 40)
		draw_polyline(_first_part(rope, 140.0 * rope_p), ink, 2.5, true)

	# the name, in spaced-out thin capitals
	draw_set_transform(Vector2.ZERO)
	_spaced_text("LAGAN", 68.0, 0.42, 482.0 + 10.0 * (1.0 - name_p), Color(fg, stage_a * name_p), sc, origin, Look.logo(true))
	_spaced_text("STUDIOS", 19.0, 0.62, 568.0, Color(fg, stage_a * sub_p), sc, origin, Look.logo(false))

## The buoy itself (the SVG's #lgBuoy group), tilted and lifted
func _draw_buoy(ink: Color) -> void:
	var seg := func(a: Vector2, b: Vector2, w: float) -> void:
		var pa := _place(a)
		var pb := _place(b)
		draw_line(pa, pb, ink, w, true)
		draw_circle(pa, w * 0.5, ink, true, -1.0, true)
		draw_circle(pb, w * 0.5, ink, true, -1.0, true)
	seg.call(Vector2(591, 318), Vector2(689, 318), 4.0)
	seg.call(Vector2(612, 300), Vector2(630, 236), 4.0)
	seg.call(Vector2(668, 300), Vector2(650, 236), 4.0)
	seg.call(Vector2(620.4, 270), Vector2(659.6, 270), 4.0)
	seg.call(Vector2(620.4, 270), Vector2(668, 300), 2.5)
	seg.call(Vector2(659.6, 270), Vector2(612, 300), 2.5)
	seg.call(Vector2(624, 236), Vector2(656, 236), 4.0)
	# the lamp housing: a small rounded box
	var box := PackedVector2Array()
	for p in [Vector2(632, 217), Vector2(635, 214), Vector2(645, 214), Vector2(648, 217), Vector2(648, 236), Vector2(632, 236), Vector2(632, 217)]:
		box.append(_place(p))
	draw_polyline(box, ink, 4.0, true)
	seg.call(Vector2(628, 214), Vector2(652, 214), 4.0)
	draw_circle(_place(Vector2(640, 203)), 5.0, ink, true, -1.0, true)
	if rays_on:
		seg.call(Vector2(640, 190), Vector2(640, 180), 3.0)
		seg.call(Vector2(627, 195), Vector2(619, 188), 3.0)
		seg.call(Vector2(653, 195), Vector2(661, 188), 3.0)

func _bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / n
		var v := 1.0 - u
		pts.append(a * v * v * v + b * 3 * v * v * u + c * 3 * v * u * u + d * u * u * u)
	return pts

## The first `length` units of a line (the SVG's stroke-dashoffset trick for drawing it on)
func _first_part(pts: PackedVector2Array, length: float) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	var left := length
	for i in range(1, pts.size()):
		var d := pts[i - 1].distance_to(pts[i])
		if d >= left:
			out.append(pts[i - 1].lerp(pts[i], left / d))
			return out
		out.append(pts[i])
		left -= d
	return out

## Centred text with letter spacing (CSS letter-spacing in em). Drawn at the real pixel size
## so it stays sharp when the stage is scaled.
func _spaced_text(text: String, px: float, spacing_em: float, stage_y: float, col: Color, sc: float, origin: Vector2, font: Font) -> void:
	if col.a <= 0.001: return
	var fs := maxi(1, roundi(px * sc))
	var gap := spacing_em * px * sc
	var widths := []
	var total := 0.0
	for ch in text:
		var cw := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		widths.append(cw)
		total += cw
	total += gap * (text.length() - 1)
	var x := origin.x + 640.0 * sc - total * 0.5
	var baseline := origin.y + stage_y * sc + font.get_ascent(fs)
	for i in text.length():
		draw_string(font, Vector2(x, baseline), text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		x += widths[i] + gap
