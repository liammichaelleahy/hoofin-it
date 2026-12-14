extends RefCounted
## Textures for the low-poly people (looks B and C, person_lowpoly.gd), painted the PS2 way:
## bold flat colour blocks with the light and shadow painted right in, and faces painted on rather
## than modelled (see docs/character-style-notes.md). Drawn with painter.gd like the other textures.
##
## The face picture wraps round the head (person_kit.gd head_mesh): the face is in the middle
## (x = 256 of 512), the eyes on the middle line (y = 128 of 256). Features are placed in head radii
## (x right of the nose, y up from the eye line) and turned into pixels by _px().

const D = preload("res://scripts/kitchen/draw.gd")

static func rgba(r: int, g: int, b: int, a: float) -> Color:
	return Color8(r, g, b, int(round(a * 255)))

static func shade(c: Color, f: float) -> Color:
	return Color(minf(1.0, c.r * f), minf(1.0, c.g * f), minf(1.0, c.b * f), c.a)

static func alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


# ---------- the face ----------

## Head radii -> pixels on the 512 x 256 face picture. w = the head's half width at the eyes,
## elong = how much taller than wide the head is (both from person_lowpoly.gd).
static func _px(x: float, y: float, w: float, elong: float) -> Vector2:
	var a := asin(clampf(x / w, -1.0, 1.0))
	return Vector2(256.0 + a / TAU * 512.0, (1.0 - y / elong) * 128.0)

## 512x256: a bold painted face. o = the person (skin, iris, brow, lip, hair, kid, lashes, stubble,
## blush), f = the face layout from person_lowpoly.gd (w, elong, eye sizes, hairline...),
## mode = "open", "blink" or "grin".
static func face(c: CanvasItem, o: Dictionary, f: Dictionary, mode: String) -> void:
	var w: float = f.w; var el: float = f.elong
	var P := func(x: float, y: float) -> Vector2: return _px(x, y, w, el)
	var skin: Color = o.skin
	D.rect(c, 0, 0, 512, 256, skin)
	# painted light: lighter down the middle of the face, a warm shadow round the sides and under the jaw
	D.lin_grad(c, Rect2(0, 0, 512, 256), Vector2(0, 0), Vector2(512, 0), [[0.0, alpha(shade(skin, 0.78), 1.0)], [0.3, alpha(shade(skin, 0.96), 1.0)], [0.5, alpha(shade(skin, 1.04), 1.0)], [0.7, alpha(shade(skin, 0.96), 1.0)], [1.0, alpha(shade(skin, 0.78), 1.0)]])
	var jaw: Vector2 = P.call(0, -0.78)
	D.lin_grad(c, Rect2(0, jaw.y, 512, 256 - jaw.y), Vector2(0, jaw.y), Vector2(0, 256), [[0.0, rgba(80, 30, 15, 0)], [1.0, rgba(80, 30, 15, .4)]])
	var shadow := rgba(110, 45, 25, 0.16)
	# cheeks
	var blush: float = o.get("blush", 0.0)
	for sd: int in [-1, 1]:
		var ck: Vector2 = P.call(sd * 0.52, -0.36)
		if blush > 0:
			D.rad_grad(c, ck.x, ck.y, 1, 15, [[0.0, rgba(232, 100, 100, blush * 0.9)], [1.0, rgba(232, 100, 100, 0)]], 20)
	# the hair painted onto the scalp, so no skin shows between the hair chunks (the hairline)
	var hl := PackedVector2Array()
	for i in 65:
		var u := float(i) / 64.0
		var th := PI + u * TAU
		var t: float = f.edge.call(th) + 0.04
		hl.append(Vector2(u * 512.0, (1.0 - t) * 128.0))
	hl.append(Vector2(512, 0)); hl.append(Vector2(0, 0))
	D.poly(c, hl, shade(o.hair, 0.8))
	# stubble (dad)
	if o.get("stubble", false):
		for sd: int in [-1, 1]:
			var sp: Vector2 = P.call(sd * 0.42, -0.72)
			D.rad_grad(c, sp.x, sp.y, 2, 22, [[0.0, rgba(70, 45, 35, .1)], [1.0, rgba(70, 45, 35, 0)]], 20)
		var mc: Vector2 = P.call(0, -0.78)
		D.rad_grad(c, mc.x, mc.y, 2, 20, [[0.0, rgba(70, 45, 35, .1)], [1.0, rgba(70, 45, 35, 0)]], 20)
	# eyes
	var ey: float = f.eye_y
	var ex: float = f.eye_x
	var erx: float = f.eye_rx; var ery: float = f.eye_ry
	var ink := Color("2a1610")
	var lash: bool = o.get("lashes", false)
	for sd: int in [-1, 1]:
		var e: Vector2 = P.call(sd * ex, ey)
		var rx: float = (P.call(sd * (ex + erx), ey) as Vector2).distance_to(e)
		var ry: float = ery / el * 128.0
		# a soft shadow in the eye socket, under the brow
		D.rad_grad(c, e.x, e.y - ry * 0.4, 2, rx * 1.5, [[0.0, shadow], [1.0, alpha(shadow, 0)]], 24)
		# brow: a thick, tapered stroke, a touch higher on one side
		var bh: float = f.brow_y + (0.03 if sd == 1 else 0.0) + (0.05 if mode == "grin" else 0.0)
		var b0: Vector2 = P.call(sd * (ex - erx * 0.95), bh - 0.03)
		var b1: Vector2 = P.call(sd * ex, bh + f.brow_arch)
		var b2: Vector2 = P.call(sd * (ex + erx * 1.1), bh - 0.06)
		var bt: float = f.brow_w
		var top := D.quad_pts(b0, b1 + Vector2(0, -bt * 0.5), b2, 12)
		var bot := D.quad_pts(b2, b1 + Vector2(0, bt * 0.6), b0 + Vector2(0, bt * 0.9), 12)
		top.append_array(bot)
		D.poly(c, top, o.brow)
		if mode == "blink":
			D.stroke_quad(c, Vector2(e.x - rx, e.y), Vector2(e.x, e.y + ry * 0.7), Vector2(e.x + rx, e.y), ink, maxf(2.5, f.lid_w * 0.8))
			continue
		if mode == "grin":
			# happy eyes: thick upturned arcs
			D.stroke_quad(c, Vector2(e.x - rx, e.y + ry * 0.35), Vector2(e.x, e.y - ry * 1.3), Vector2(e.x + rx, e.y + ry * 0.35), ink, f.lid_w)
			continue
		# the white, an almond (sharper corners for look C)
		var white := PackedVector2Array()
		var pts := 20
		for k in pts * 2:
			var a := float(k) / (pts * 2) * TAU
			var yk := -sin(a)
			var yy := ry * yk * (1.0 if yk < 0 else 0.85)
			white.append(Vector2(e.x + cos(a) * rx, e.y + yy * (1.0 - f.almond * pow(absf(cos(a)), 4.0))))
		D.poly(c, white, Color("fbf6ee"))
		# iris, pupil and a big glint, looking a little toward the middle
		var ir: float = ry * f.iris
		var ic := Vector2(e.x - sd * rx * 0.08, e.y + ry * 0.08)
		D.dot(c, ic.x, ic.y, ir, o.iris)
		D.dot(c, ic.x, ic.y + ir * 0.15, ir * 0.72, shade(o.iris, 0.7))
		D.dot(c, ic.x, ic.y, ir * 0.45, Color("120806"))
		D.dot(c, ic.x - ir * 0.35, ic.y - ir * 0.4, maxf(1.6, ir * 0.3), Color.WHITE)
		# the upper lid: a heavy dark line along the top of the white, flicked out at the corner
		var lid := PackedVector2Array()
		for k in pts + 1:
			var a := PI - float(k) / pts * PI       # from the outer corner over the top
			lid.append(Vector2(e.x + cos(a) * rx * 1.04, e.y - sin(a) * ry * (1.0 - f.almond * pow(absf(cos(a)), 4.0)) - 0.5))
		for k in lid.size() - 1:
			var wk: float = f.lid_w * (0.55 + 0.45 * sin(float(k) / (lid.size() - 1) * PI))
			D.line(c, lid[k].x, lid[k].y, lid[k + 1].x, lid[k + 1].y, ink, wk)
		var outer := Vector2(e.x + sd * rx * 1.04, e.y)
		var flick: float = 1.6 if lash else 1.0
		D.line(c, outer.x, outer.y, outer.x + sd * rx * 0.28 * flick, outer.y - ry * 0.32 * flick, ink, f.lid_w * (0.9 if lash else 0.6))
		if lash:
			D.line(c, outer.x - sd * rx * 0.25, outer.y - ry * 0.75, outer.x + sd * rx * 0.08, outer.y - ry * 1.05, ink, f.lid_w * 0.5)
		# a soft lower line
		D.stroke_quad(c, Vector2(e.x - rx * 0.85, e.y + ry * 0.35), Vector2(e.x, e.y + ry * 1.05), Vector2(e.x + rx * 0.85, e.y + ry * 0.35), rgba(90, 40, 25, .35), 1.5)
	# nose: the shape is modelled, this is its painted shadow
	var nz: Vector2 = P.call(0, f.nose_y)
	D.ellipse(c, nz.x, nz.y, 9, 3.2, rgba(110, 45, 25, .28))
	# mouth
	var m: Vector2 = P.call(0, f.mouth_y)
	var mw: float = (P.call(f.mouth_w, f.mouth_y) as Vector2).x - m.x
	if mode == "grin":
		var lip := D.quad_pts(Vector2(m.x - mw * 1.25, m.y - 4), Vector2(m.x, m.y + mw * 1.35), Vector2(m.x + mw * 1.25, m.y - 4), 16)
		lip.append_array(D.quad_pts(Vector2(m.x + mw * 1.25, m.y - 4), Vector2(m.x, m.y + 1), Vector2(m.x - mw * 1.25, m.y - 4), 16))
		D.poly(c, lip, Color("5c1a18"))
		var teeth := D.quad_pts(Vector2(m.x - mw * 1.0, m.y - 2.5), Vector2(m.x, m.y + 3), Vector2(m.x + mw * 1.0, m.y - 2.5), 12)
		teeth.append_array(D.quad_pts(Vector2(m.x + mw * 0.9, m.y + 0.5), Vector2(m.x, m.y + 4), Vector2(m.x - mw * 0.9, m.y + 0.5), 12))
		D.poly(c, teeth, Color("fbf6ee"))
		D.ellipse(c, m.x, m.y + mw * 0.45, mw * 0.5, mw * 0.18, Color("d0605a"))
		for sd: int in [-1, 1]:
			D.stroke_quad(c, Vector2(m.x + sd * mw * 1.25, m.y - 4), Vector2(m.x + sd * mw * 1.5, m.y - 6), Vector2(m.x + sd * mw * 1.55, m.y - 9), alpha(ink, 0.5), 1.5)
	else:
		var lf: Color = o.get("lipFill", Color("c07a6a"))
		D.ellipse(c, m.x, m.y + 3.2, mw * 0.62, 2.6, alpha(lf, 0.8))
		D.stroke_quad(c, Vector2(m.x - mw, m.y - 1.5), Vector2(m.x, m.y + 3.5), Vector2(m.x + mw, m.y - 1.5), shade(o.lip, 0.75), 2.6)
		for sd: int in [-1, 1]:
			D.dot(c, m.x + sd * mw * 1.05, m.y - 2, 1.3, alpha(ink, 0.45))
	D.speckle(c, 512, 256, 500, [shade(skin, 0.9), shade(skin, 1.06)], 1, 2, .08, .2)


# ---------- clothes ----------

## 256x256: a shirt with its shadow painted in. The picture wraps round the torso (front in the
## middle), top of the picture at the neck. o: collar ("crew", "v"), under, placket, pocket, cone, hem
static func shirt(c: CanvasItem, base: Color, o: Dictionary) -> void:
	D.rect(c, 0, 0, 256, 256, base)
	# light from above and in front: lighter chest, darker sides and back, darker toward the hem
	D.lin_grad(c, Rect2(0, 0, 256, 256), Vector2(0, 0), Vector2(256, 0), [[0.0, rgba(20, 10, 30, .34)], [0.28, rgba(20, 10, 30, .1)], [0.5, rgba(255, 250, 235, .1)], [0.72, rgba(20, 10, 30, .1)], [1.0, rgba(20, 10, 30, .34)]])
	D.lin_grad(c, Rect2(0, 0, 256, 256), Vector2(0, 0), Vector2(0, 256), [[0.0, rgba(255, 250, 235, .12)], [0.4, rgba(0, 0, 0, 0)], [1.0, rgba(20, 10, 30, .22)]])
	# folds: a few soft creases from the armpits and at the waist (sides of the body are x = 64 and 192)
	for sd: int in ([-1, 1] if o.get("folds", true) else []):
		var ax := 128.0 + sd * 60.0
		for k in 2:
			var y0 := 44.0 + k * 22.0
			D.stroke_quad(c, Vector2(ax, y0), Vector2(ax - sd * (18 + k * 8), y0 + 22 + k * 8), Vector2(ax - sd * (30 + k * 12), y0 + 40 + k * 14), rgba(20, 10, 30, .07), 9.0 - k * 2)
		D.stroke_quad(c, Vector2(128 + sd * 22, 192), Vector2(128 + sd * 34, 210), Vector2(128 + sd * 30, 232), rgba(20, 10, 30, .07), 8)
	# hem
	if o.get("hem", true):
		D.rect(c, 0, 240, 256, 16, shade(base, 0.82))
		D.rect(c, 0, 238, 256, 2, rgba(20, 10, 30, .2))
	var col: String = o.get("collar", "")
	if col == "crew":
		D.rect(c, 0, 0, 256, 12, shade(base, 0.78))
		D.rect(c, 0, 12, 256, 2, rgba(20, 10, 30, .18))
	elif col == "v":
		D.poly(c, PackedVector2Array([Vector2(98, 0), Vector2(128, 58), Vector2(158, 0)]), shade(base, 0.72))
		D.poly(c, PackedVector2Array([Vector2(106, 0), Vector2(128, 46), Vector2(150, 0)]), o.get("under", Color("f1ebe0")))
	if o.get("placket", false):
		D.rect(c, 121, 0, 14, 256, shade(base, 0.9))
		D.line(c, 121, 0, 121, 256, shade(base, 0.68), 2)
		D.line(c, 135, 0, 135, 256, shade(base, 0.68), 2)
		var b := 46
		while b < 236:
			D.dot(c, 128, b, 3.6, Color("f1ebe0"))
			D.dot(c, 128, b, 1.4, shade(base, 0.6))
			b += 40
		# collar points
		for sd: int in [-1, 1]:
			D.poly(c, PackedVector2Array([Vector2(128 + sd * 4, 2), Vector2(128 + sd * 30, 0), Vector2(128 + sd * 22, 30)]), shade(base, 1.08))
			D.stroke_quad(c, Vector2(128 + sd * 4, 2), Vector2(128 + sd * 14, 18), Vector2(128 + sd * 22, 30), shade(base, 0.6), 1.5)
	if o.get("pocket", false):
		D.rect(c, 148, 62, 26, 28, shade(base, 0.92))
		D.stroke_rect(c, 148, 62, 26, 28, shade(base, 0.62), 2)
		D.rect(c, 148, 62, 26, 7, shade(base, 0.82))
	if o.has("check"):
		# a soft check (dad's shirt): wide darker bands both ways
		var ck: Color = o.check
		for i in 8:
			D.rect(c, i * 32 + 4, 0, 10, 256, alpha(ck, 0.18))
			D.rect(c, 0, i * 32 + 4, 256, 10, alpha(ck, 0.18))
	if o.get("cone", false):
		# a big, bold ice cream cone on the chest
		var px := 128.0; var py := 92.0
		D.poly(c, PackedVector2Array([Vector2(px - 17, py), Vector2(px + 17, py), Vector2(px, py + 42)]), Color("d8a35c"))
		D.line(c, px - 11, py + 5, px + 6, py + 28, Color("a8722f"), 2.5)
		D.line(c, px + 11, py + 5, px - 6, py + 28, Color("a8722f"), 2.5)
		var top := D.ellipse_pts(px, py - 7, 19, 17, PI, TAU, 18)
		top.append(Vector2(px + 19, py)); top.append(Vector2(px - 19, py))
		D.poly(c, top, Color("f2a9b5"))
		D.ellipse(c, px, py - 1, 19, 4, Color("f2a9b5"))
		D.dot(c, px + 3, py - 24, 5, Color("d8384f"))
		D.dot(c, px - 6, py - 13, 3, Color("fbe3e8"))

## 128x256: trousers (or shorts) with the shadow painted in; denim gets gold seams down the sides
static func pants(c: CanvasItem, base: Color, denim: bool) -> void:
	D.rect(c, 0, 0, 128, 256, base)
	if denim:
		var i := -256
		while i < 256:
			D.line(c, i, 0, i + 256, 256, rgba(255, 255, 255, .05), 1)
			i += 4
		D.lin_grad(c, Rect2(40, 0, 48, 256), Vector2(40, 0), Vector2(88, 0), [[0.0, rgba(255, 255, 255, 0)], [0.5, rgba(255, 255, 255, .12)], [1.0, rgba(255, 255, 255, 0)]])
	D.lin_grad(c, Rect2(0, 0, 128, 256), Vector2(0, 0), Vector2(128, 0), [[0.0, rgba(10, 10, 30, .38)], [0.3, rgba(10, 10, 30, .08)], [0.5, rgba(0, 0, 0, 0)], [0.7, rgba(10, 10, 30, .08)], [1.0, rgba(10, 10, 30, .38)]])
	D.lin_grad(c, Rect2(0, 0, 128, 256), Vector2(0, 0), Vector2(0, 256), [[0.0, rgba(0, 0, 0, 0)], [1.0, rgba(10, 10, 30, .18)]])
	if denim:
		for sx in [32.0, 96.0]:
			c.draw_dashed_line(Vector2(sx, 0), Vector2(sx, 256), rgba(222, 170, 80, .8), 1.5, 4)
	# a couple of bold creases
	for k in 3:
		var y := 70.0 + k * 50.0
		D.stroke_quad(c, Vector2(44, y), Vector2(64, y + 8), Vector2(84, y), rgba(10, 10, 30, .14), 3)

## 128x128: hair as solid chunks: a few bold strand lines and one shiny band across
static func hair(c: CanvasItem, base: Color) -> void:
	D.rect(c, 0, 0, 128, 128, base)
	D.lin_grad(c, Rect2(0, 0, 128, 128), Vector2(0, 0), Vector2(0, 128), [[0.0, alpha(shade(base, 1.15), 1)], [0.55, alpha(base, 1)], [1.0, alpha(shade(base, 0.62), 1)]])
	D.rect(c, 0, 30, 128, 12, alpha(shade(base, 1.6).lerp(Color.WHITE, 0.15), 0.55))
	D.rect(c, 0, 34, 128, 4, alpha(shade(base, 1.9).lerp(Color.WHITE, 0.25), 0.5))
	for i in 10:
		var x := i * 12.8 + 4
		D.line(c, x, 0, x + 3, 128, alpha(shade(base, 0.6), 0.28), 2.5)
	for i in 10:
		var x := i * 12.7 + 6
		D.line(c, x, 20, x + 1, 60, alpha(shade(base, 1.5), 0.25), 1.2)

## 64x64: skin with a soft painted light (arms, legs, hands)
static func skin(c: CanvasItem, base: Color) -> void:
	D.rect(c, 0, 0, 64, 64, base)
	D.lin_grad(c, Rect2(0, 0, 64, 64), Vector2(0, 0), Vector2(64, 0), [[0.0, alpha(shade(base, 0.8), 1)], [0.5, alpha(shade(base, 1.03), 1)], [1.0, alpha(shade(base, 0.8), 1)]])
