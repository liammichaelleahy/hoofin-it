extends RefCounted
## Ending textures: the shop and its people, redrawn from the demo's canvas drawings (see
## scripts/kitchen/painter.gd for how drawing becomes a texture).
## Ports of brickTex, shopWallTex, shopTileTex, signTex, awningTex, openSignTex, menuTex, waffleTex,
## the flavour tag, faceTex, fabricTex, denimTex and hairTex2. Sizes are in each comment.

const D = preload("res://scripts/kitchen/draw.gd")
const KT = preload("res://scripts/kitchen/kitchen_textures.gd")

static func rgba(r: int, g: int, b: int, a: float) -> Color:
	return Color8(r, g, b, int(round(a * 255)))

## A colour made lighter or darker (demo: shadeHex)
static func shade(c: Color, f: float) -> Color:
	return Color(minf(1.0, c.r * f), minf(1.0, c.g * f), minf(1.0, c.b * f), c.a)


# ---------- the building ----------

## 1024x200: the sign over the door with your shop's name (demo: signTex)
static func sign(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 1024, 200, Color("7a2e2e"))
	D.stroke_rect(c, 12, 12, 1000, 176, Color("e9c46a"), 8)
	var bn := KT.brand_name()
	var f := D.POSTER
	D.text(c, f, D.fit_size(f, bn, 900, 96, 30), bn, 512, 118, Color("f6eadb"))
	D.text(c, D.PLAIN, 60, "Homemade ice cream", 512, 168, Color("e9c46a"))

## 256x128: the OPEN sign in the door's window (demo: openSignTex)
static func open_sign(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 256, 128, Color("f6eadb"))
	D.stroke_rect(c, 8, 8, 240, 112, Color("7a2e2e"), 10)
	D.text(c, D.POSTER, 60, "Open", 128, 86, Color("7a2e2e"))

## 512x640: the chalk menu board, your flavour on top (demo: menuTex)
static func menu(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 512, 640, Color("2b3a36"))
	D.speckle(c, 512, 640, 500, [Color.WHITE], 2, 5, .015, .04)          # old chalk dust
	D.text(c, D.POSTER, 66, "Flavors", 256, 108, Color("f6eadb"))
	D.line(c, 90, 136, 422, 136, Color("e9c46a"), 4)
	var own := KT.flavor_name() if KT.mix_names().size() < 3 else "The works"
	var rows := [[own, "$5"], ["Chocolate", "$4"], ["Strawberry", "$4"], ["Mint Chip", "$4"]]
	var dots := [Color("fbe6b0"), Color("8a5638"), Color("f4a2b0"), Color("a8e0c4")]
	for i in rows.size():
		var col := Color("f7cf70") if i == 0 else Color("f6eadb")
		var f := D.PLAIN
		var y := 216 + i * 92
		D.dot(c, 52, y - 13, 15, dots[i])
		D.text(c, f, D.fit_size(f, rows[i][0], 310, 72, 32), rows[i][0], 84, y, col, "left")
		D.text(c, D.PLAIN, 72, rows[i][1], 472, y, col, "right")
	D.text(c, D.PLAIN, 56, "Cone or cup", 256, 596, Color("c9a96e"))

## 256x72: the little card naming the flavour in front of its tub
static func flavor_card(c: CanvasItem, fl: String) -> void:
	D.rect(c, 0, 0, 256, 72, Color("fbf1df"))
	D.stroke_rect(c, 4, 4, 248, 64, Color("7a2e2e"), 5)
	D.text(c, D.POSTER, D.fit_size(D.POSTER, fl, 222, 32, 14), fl, 128, 48, Color("7a2e2e"))

## 512x192: your flavour's card, bigger and gold-edged, a line for each mix-in
static func your_card(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 512, 192, Color("fbf1df"))
	D.stroke_rect(c, 7, 7, 498, 178, Color("e0a83e"), 10)
	KT.flavor_block(c, 256, 96, 460, 158, 72, Color("7a2e2e"), D.POSTER if KT.flavor_lines().size() < 3 else D.PLAIN)


# ---------- people ----------

## 512x256: a painted face for a sphere head; the face sits at x=128, eyes on the middle line.
## mode: "open", "blink" or "grin" (demo: faceTex)
static func face(c: CanvasItem, o: Dictionary, mode: String) -> void:
	var cx := 128.0
	var skin: Color = o.skin
	D.rect(c, 0, 0, 512, 256, skin)
	D.speckle(c, 512, 256, 900, [shade(skin, 0.9), shade(skin, 1.08)], 1, 2, .15, .35)
	D.lin_grad(c, Rect2(0, 150, 512, 106), Vector2(0, 150), Vector2(0, 256), [[0.0, rgba(60, 25, 10, 0)], [1.0, rgba(60, 25, 10, .22)]])
	for sd: int in [-1, 1]:
		var ex := cx + sd * 23; var ey := 126.0
		D.rad_grad(c, ex, ey, 2, 16, [[0.0, rgba(90, 40, 20, .18)], [1.0, rgba(90, 40, 20, 0)]], 24)
		if o.get("blush", 0.0) > 0:
			D.rad_grad(c, cx + sd * 30, 150, 1, 13, [[0.0, rgba(230, 110, 110, o.blush)], [1.0, rgba(230, 110, 110, 0)]], 24)
		# eyebrow
		D.stroke_quad(c, Vector2(ex + sd * 9, ey - 11), Vector2(ex, ey - 16 - (2 if mode == "grin" else 0)), Vector2(ex + sd * 10, ey - 11), o.brow, 3.0 if o.get("kid", false) else 3.5)
		if mode == "blink":
			D.stroke_quad(c, Vector2(ex - 8, ey), Vector2(ex, ey + 3), Vector2(ex + 8, ey), shade(skin, 0.55), 2, false)
		elif mode == "grin":
			D.stroke_quad(c, Vector2(ex - 8, ey + 2), Vector2(ex, ey - 6), Vector2(ex + 8, ey + 2), Color("2a1a12"), 2.5, false)
		else:
			D.ellipse(c, ex, ey, 8.5, 5, Color("fbf7f0"))
			D.dot(c, ex + sd * -0.5, ey + 0.3, 4.3, o.iris)
			D.dot(c, ex + sd * -0.5, ey + 0.3, 2, Color("120a06"))
			D.dot(c, ex + sd * -0.5 - 1.4, ey - 1.2, 1.1, Color.WHITE)
			var lash: bool = o.get("lashes", false)
			D.stroke_ellipse(c, ex, ey, 8.8, 5.2, PI * 1.05, PI * 1.95, Color("2a1a12"), 2.4 if lash else 1.6)
			if lash: D.line(c, ex + sd * 8.5, ey - 1, ex + sd * 11, ey - 3.5, Color("2a1a12"), 2.4)
			D.stroke_ellipse(c, ex, ey + 1, 8.5, 5.5, PI * 0.15, PI * 0.85, rgba(90, 45, 25, .35), 1)
	# nose shadow and mouth
	D.ellipse(c, cx, 148, 7, 3, rgba(90, 40, 20, .18))
	if mode == "grin":
		var lip := D.quad_pts(Vector2(cx - 16, 160), Vector2(cx, 182), Vector2(cx + 16, 160))
		lip.append_array(D.quad_pts(Vector2(cx + 16, 160), Vector2(cx, 166), Vector2(cx - 16, 160)))
		D.poly(c, lip, Color("5a1e1a"))
		var teeth := D.quad_pts(Vector2(cx - 12, 162), Vector2(cx, 168), Vector2(cx + 12, 162))
		teeth.append_array(D.quad_pts(Vector2(cx + 10, 165), Vector2(cx, 169), Vector2(cx - 10, 165)))
		D.poly(c, teeth, Color("fbf7f0"))
	else:
		D.stroke_quad(c, Vector2(cx - 11, 161), Vector2(cx, 168), Vector2(cx + 11, 161), o.lip, 3)
		var lf: Color = o.get("lipFill", Color("c07a6a"))
		lf.a = 0.55
		D.ellipse(c, cx, 166, 8, 2.5, lf)
	if o.get("stubble", false):
		D.ellipse(c, cx, 175, 34, 22, rgba(60, 40, 30, .12))

## 256x256: woven shirt cloth, darker at the sides, with a collar, buttons, pocket, a stripe or a
## little ice-cream-cone print (o: collar "crew"/"v", under, placket, pocket, stripe, cone) (demo: fabricTex)
static func fabric(c: CanvasItem, base: Color, o: Dictionary) -> void:
	D.rect(c, 0, 0, 256, 256, base)
	var i := 0
	while i < 256:
		D.rect(c, 0, i, 256, 1, rgba(255, 255, 255, .035) if i % 4 else rgba(0, 0, 0, .04))
		i += 2
	D.speckle(c, 256, 256, 1800, [Color.BLACK, Color.WHITE], 1, 1.5, .03, .08)
	# folds: darker at the sides of the body (the front is the middle of the picture)
	D.lin_grad(c, Rect2(0, 0, 256, 256), Vector2(0, 0), Vector2(256, 0), [[0.0, rgba(0, 0, 0, .28)], [.25, rgba(0, 0, 0, 0)], [.75, rgba(0, 0, 0, 0)], [1.0, rgba(0, 0, 0, .28)]])
	for f in 7:
		var fx := randf_range(70, 190)
		D.stroke_quad(c, Vector2(fx, randf_range(90, 200)), Vector2(fx + randf_range(-10, 10), randf_range(200, 230)), Vector2(fx + randf_range(-6, 6), 256), rgba(0, 0, 0, .06), randf_range(2, 5), false)
	if o.get("collar", "") == "crew":
		D.rect(c, 0, 0, 256, 10, shade(base, 0.8))
	if o.get("collar", "") == "v":
		D.poly(c, PackedVector2Array([Vector2(104, 0), Vector2(128, 44), Vector2(152, 0)]), shade(base, 0.7))
		D.poly(c, PackedVector2Array([Vector2(110, 0), Vector2(128, 36), Vector2(146, 0)]), o.get("under", Color("f1ebe0")))
	if o.get("placket", false):
		D.line(c, 124, 30, 124, 256, shade(base, 0.75), 2)
		D.line(c, 132, 30, 132, 256, shade(base, 0.75), 2)
		var b := 60
		while b < 250:
			D.dot(c, 128, b, 3.2, Color("f1ebe0"))
			b += 42
		D.poly(c, PackedVector2Array([Vector2(96, 0), Vector2(126, 34), Vector2(110, 40), Vector2(88, 4)]), shade(base, 0.85))
		D.poly(c, PackedVector2Array([Vector2(160, 0), Vector2(130, 34), Vector2(146, 40), Vector2(168, 4)]), shade(base, 0.85))
	if o.get("pocket", false):
		D.stroke_rect(c, 146, 78, 26, 28, shade(base, 0.7), 1.5)
		D.line(c, 146, 84, 172, 84, shade(base, 0.7), 1.5)
	if o.has("stripe"):
		D.rect(c, 0, 128, 256, 16, o.stripe)
		D.rect(c, 0, 150, 256, 6, o.stripe)
	if o.get("cone", false):
		var px := 128.0; var py := 100.0
		D.poly(c, PackedVector2Array([Vector2(px - 12, py), Vector2(px + 12, py), Vector2(px, py + 30)]), Color("d8a35c"))
		D.line(c, px - 8, py + 4, px + 4, py + 20, Color("a8722f"), 1.5)
		D.line(c, px + 8, py + 4, px - 4, py + 20, Color("a8722f"), 1.5)
		var top := D.ellipse_pts(px, py - 6, 13, 13, PI, TAU, 16)
		top.append(Vector2(px + 13, py)); top.append(Vector2(px - 13, py))
		D.poly(c, top, Color("f2a9b5"))
		D.dot(c, px + 2, py - 18, 3.5, Color("e45a7a"))

## 128x256: denim with a twill and gold stitching down the seams (demo: denimTex)
static func denim(c: CanvasItem, base: Color) -> void:
	D.rect(c, 0, 0, 128, 256, base)
	var i := -256
	while i < 256:
		D.line(c, i, 0, i + 256, 256, rgba(255, 255, 255, .06), 1)
		i += 3
	D.speckle(c, 128, 256, 900, [Color.WHITE, Color.BLACK], 1, 1.5, .04, .1)
	c.draw_dashed_line(Vector2(30, 0), Vector2(30, 256), rgba(214, 168, 90, .55), 1, 3)
	c.draw_dashed_line(Vector2(98, 0), Vector2(98, 256), rgba(214, 168, 90, .55), 1, 3)
	D.lin_grad(c, Rect2(0, 0, 128, 256), Vector2(0, 0), Vector2(128, 0), [[0.0, rgba(0, 0, 0, .25)], [.5, rgba(0, 0, 0, 0)], [1.0, rgba(0, 0, 0, .25)]])

## 128x128: strands of hair (demo: hairTex2)
static func hair(c: CanvasItem, base: Color) -> void:
	D.rect(c, 0, 0, 128, 128, base)
	for i in 500:
		var col := rgba(255, 255, 255, .12) if randf() < .5 else rgba(0, 0, 0, .2)
		var px := randf_range(0, 128); var py := randf_range(-10, 128)
		D.stroke_quad(c, Vector2(px, py), Vector2(px + randf_range(-3, 3), py + 8), Vector2(px + randf_range(-4, 4), py + randf_range(12, 24)), col, randf_range(.6, 1.4), false)
