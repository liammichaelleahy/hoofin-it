extends RefCounted
## Draw: helpers that copy the browser canvas's drawing calls (speckle, gradients, circles,
## curves, text that shrinks to fit), for use inside painter.gd's drawing functions.
## Every function takes the canvas `c` first. Coordinates are canvas pixels, y pointing down.

# ---------- fonts ----------
# The demo used Fraunces (a soft serif) and Nunito (a round sans). If they aren't installed,
# the same fallbacks as the demo's CSS are used: Georgia and Trebuchet MS.
const SERIF := ["Fraunces", "Georgia", "Times New Roman", "serif"]
const SANS := ["Nunito", "Trebuchet MS", "Verdana", "sans-serif"]
static var _fonts := {}

# the painted look's letters, for signs and labels in the 3D: the same poster and plain faces as the menus
const POSTER := preload("res://ui/fonts/AlfaSlabOne.ttf")
const PLAIN := preload("res://ui/fonts/HoofinPlain10.ttf")

## A font like CSS "italic 600 ... Fraunces": family is SERIF or SANS
static func font(family: Array, weight := 400, italic := false) -> Font:
	var key := str(family[0], weight, italic)
	if not _fonts.has(key):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(family)
		f.font_weight = weight
		f.font_italic = italic
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_fonts[key] = f
	return _fonts[key]

static func width(f: Font, text: String, size: int) -> float:
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## fillText: align is "left", "center" or "right" around x; y is the text's baseline
static func text(c: CanvasItem, f: Font, size: int, s: String, x: float, y: float, col: Color, align := "center") -> void:
	var w := width(f, s, size)
	var x0 := x - w / 2.0 if align == "center" else (x - w if align == "right" else x)
	c.draw_string(f, Vector2(x0, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

## The demo's fitFont: the biggest size (stepping down by 2) at which the text fits maxW
static func fit_size(f: Font, s: String, max_w: float, size: int, min_size: int) -> int:
	var sz := size
	while true:
		if width(f, s, sz) <= max_w: break
		sz -= 2
		if sz <= min_size: break
	return sz

## The demo's stackText: centred on (cx, cy); when one line would have to shrink a lot it splits the
## words onto evenly balanced lines instead (up to max_lines), and shrinks only as much as needed.
static func stack_text(c: CanvasItem, s: String, cx: float, cy: float, max_w: float, size: int, min_size: int, f: Font, col: Color, max_lines: int, lh: float) -> void:
	var words := Array(s.split(" ", false))
	if words.is_empty(): return
	var best := {}
	var max_n := mini(max_lines, words.size())
	for n in range(1, max_n + 1):
		var rows := _rows_for(words, n, f, size)
		var sz := min_size
		for t in range(size, min_size - 1, -1):
			var fits := true
			for r in rows:
				if width(f, r, t) > max_w: fits = false; break
			if fits: sz = t; break
		best = {"rows": rows, "sz": sz}
		if sz >= size * 0.8: break
	var step: float = best.sz * lh * 1.05
	var y0: float = cy - (best.rows.size() - 1) * step / 2.0 + best.sz * 0.35
	for i in best.rows.size():
		text(c, f, best.sz, best.rows[i], cx, y0 + i * step, col)

# split words into n lines, trying every set of break points and keeping the best-balanced one
static func _rows_for(words: Array, n: int, f: Font, size: int) -> Array:
	if n <= 1: return [" ".join(words)]
	var result := {"best": [], "score": 1e9}
	_pick(words, 0, n, [], f, size, result)
	return result.best

static func _pick(words: Array, start: int, left: int, acc: Array, f: Font, size: int, result: Dictionary) -> void:
	if left == 1:
		var rows := acc.duplicate()
		rows.append(" ".join(words.slice(start)))
		var mx := 0.0; var mn := 1e9
		for r in rows:
			var w := width(f, r, size)
			mx = maxf(mx, w); mn = minf(mn, w)
		var score := mx + (mx - mn) * 0.25
		if score < result.score:
			result.score = score; result.best = rows
		return
	for e in range(start + 1, words.size() - (left - 1) + 1):
		var acc2 := acc.duplicate()
		acc2.append(" ".join(words.slice(start, e)))
		_pick(words, e, left - 1, acc2, f, size, result)


# ---------- shapes ----------

## fillRect with a colour (alpha blends like the canvas)
static func rect(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(x, y, w, h), col)

## strokeRect
static func stroke_rect(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color, lw: float) -> void:
	c.draw_rect(Rect2(x, y, w, h), col, false, lw)

## The demo's speckle(): n tiny squares of random size, place and see-through-ness
static func speckle(c: CanvasItem, w: float, h: float, n: int, cols: Array, s0: float, s1: float, a0: float, a1: float) -> void:
	if cols.is_empty(): return
	for i in n:
		var col: Color = cols[i % cols.size()]
		col.a = randf_range(a0, a1)
		var r := randf_range(s0, s1)
		c.draw_rect(Rect2(randf_range(0, w), randf_range(0, h), r, r), col)

## A filled circle (canvas arc + fill)
static func dot(c: CanvasItem, x: float, y: float, r: float, col: Color) -> void:
	c.draw_circle(Vector2(x, y), r, col, true, -1.0, true)

## A circle outline
static func ring(c: CanvasItem, x: float, y: float, r: float, col: Color, lw: float) -> void:
	c.draw_arc(Vector2(x, y), r, 0, TAU, maxi(24, int(r)), col, lw, true)

## A straight line
static func line(c: CanvasItem, x0: float, y0: float, x1: float, y1: float, col: Color, lw: float) -> void:
	c.draw_line(Vector2(x0, y0), Vector2(x1, y1), col, lw, true)

## Points along a quadraticCurveTo, for stroking or filling
static func quad_pts(p0: Vector2, ctrl: Vector2, p1: Vector2, steps := 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		pts.append(p0 * (1 - t) * (1 - t) + ctrl * 2 * (1 - t) * t + p1 * t * t)
	return pts

static func stroke_quad(c: CanvasItem, p0: Vector2, ctrl: Vector2, p1: Vector2, col: Color, lw: float, round_caps := true) -> void:
	var pts := quad_pts(p0, ctrl, p1)
	c.draw_polyline(pts, col, lw, true)
	if round_caps:
		c.draw_circle(p0, lw / 2, col, true, -1.0, true); c.draw_circle(p1, lw / 2, col, true, -1.0, true)

## Points around an ellipse from angle a0 to a1 (canvas ellipse())
static func ellipse_pts(cx: float, cy: float, rx: float, ry: float, a0 := 0.0, a1 := TAU, steps := 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps + 1:
		var a := a0 + (a1 - a0) * float(i) / steps
		pts.append(Vector2(cx + rx * cos(a), cy + ry * sin(a)))
	return pts

static func ellipse(c: CanvasItem, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var pts := ellipse_pts(cx, cy, rx, ry)
	pts.remove_at(pts.size() - 1)
	c.draw_colored_polygon(pts, col)

static func stroke_ellipse(c: CanvasItem, cx: float, cy: float, rx: float, ry: float, a0: float, a1: float, col: Color, lw: float) -> void:
	c.draw_polyline(ellipse_pts(cx, cy, rx, ry, a0, a1), col, lw, true)

## A filled shape from a list of points (canvas moveTo/lineTo + fill)
static func poly(c: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3:
		c.draw_colored_polygon(pts, col)


# ---------- gradients ----------

## A colour at position t along gradient stops [[t, Color], ...]
static func stop_color(stops: Array, t: float) -> Color:
	if t <= stops[0][0]: return stops[0][1]
	for i in range(1, stops.size()):
		if t <= stops[i][0]:
			var a: Array = stops[i - 1]; var b: Array = stops[i]
			return (a[1] as Color).lerp(b[1], (t - a[0]) / maxf(1e-6, b[0] - a[0]))
	return stops[-1][1]

## createLinearGradient from (x0,y0) to (x1,y1), filled over a rectangle (only straight up/down or across)
static func lin_grad(c: CanvasItem, r: Rect2, from: Vector2, to: Vector2, stops: Array) -> void:
	var vertical := absf(to.y - from.y) > absf(to.x - from.x)
	var a0 := from.y if vertical else from.x
	var a1 := to.y if vertical else to.x
	# cut the rectangle into strips at each stop, each strip shaded from one colour to the next
	var cuts := [r.position.y if vertical else r.position.x]
	for s in stops:
		var p: float = a0 + (a1 - a0) * s[0]
		if p > cuts[-1] and p < (r.end.y if vertical else r.end.x): cuts.append(p)
	cuts.append(r.end.y if vertical else r.end.x)
	for i in cuts.size() - 1:
		var p0: float = cuts[i]; var p1: float = cuts[i + 1]
		var c0 := stop_color(stops, (p0 - a0) / (a1 - a0)); var c1 := stop_color(stops, (p1 - a0) / (a1 - a0))
		if vertical:
			c.draw_polygon(PackedVector2Array([Vector2(r.position.x, p0), Vector2(r.end.x, p0), Vector2(r.end.x, p1), Vector2(r.position.x, p1)]),
				PackedColorArray([c0, c0, c1, c1]))
		else:
			c.draw_polygon(PackedVector2Array([Vector2(p0, r.position.y), Vector2(p1, r.position.y), Vector2(p1, r.end.y), Vector2(p0, r.end.y)]),
				PackedColorArray([c0, c1, c1, c0]))

## createRadialGradient centred on (x, y) out to radius r1 (inner radius r0), drawn as rings
static func rad_grad(c: CanvasItem, x: float, y: float, r0: float, r1: float, stops: Array, seg := 40) -> void:
	var radii := [0.0, r0]
	for s in stops: radii.append(r0 + (r1 - r0) * s[0])
	var steps := 24
	for i in steps + 1: radii.append(r0 + (r1 - r0) * float(i) / steps)
	radii.sort()
	for i in radii.size() - 1:
		var ra: float = radii[i]; var rb: float = radii[i + 1]
		if rb - ra < 0.01: continue
		var ca := stop_color(stops, (ra - r0) / maxf(1e-6, r1 - r0)) if ra >= r0 else stop_color(stops, 0.0)
		var cb := stop_color(stops, (rb - r0) / maxf(1e-6, r1 - r0))
		for sgi in seg:
			var t0 := TAU * sgi / seg; var t1 := TAU * (sgi + 1) / seg
			var d0 := Vector2(cos(t0), sin(t0)); var d1 := Vector2(cos(t1), sin(t1))
			var o := Vector2(x, y)
			c.draw_polygon(PackedVector2Array([o + d0 * ra, o + d1 * ra, o + d1 * rb, o + d0 * rb]), PackedColorArray([ca, ca, cb, cb]))
