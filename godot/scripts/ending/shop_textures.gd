extends RefCounted
## Ending textures: the shop and its people, redrawn from the demo's canvas drawings (see
## scripts/kitchen/painter.gd for how drawing becomes a texture).
## Ports of brickTex, shopWallTex, shopTileTex, signTex, awningTex, openSignTex, menuTex, waffleTex,
## and the flavour tag. Sizes are in each comment.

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
