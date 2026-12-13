extends RefCounted
## Kitchen textures: the demo's canvas drawings, redrawn with Godot's 2D drawing (see painter.gd).
## Each function draws one texture onto canvas `c`; the size it expects is in its comment.
## Ports of tileTex, paperWallTex, cabinetTex, butcherTex, nightTex, frostTex, linerTex, stripeTex,
## pintLabelTex, lidTopTex, binLabel, glowTex, softDot, plus brandName, flavorName and pintTitle.

const D = preload("res://scripts/kitchen/draw.gd")

const INK := Color("3b2f2a")
const RED := Color("7a2e2e")
const CREAM := Color("f3e8d4")

static func rgba(r: int, g: int, b: int, a: float) -> Color:
	return Color8(r, g, b, int(round(a * 255)))


# ---------- names on the pint ----------

## The shop's name, typed on the title screen (demo: brandName)
static func brand_name() -> String:
	return Game.brand if Game.brand != "" else "Prairie Creamery"

## The flavour, from the recipes you've bought (demo: flavorName)
static func flavor_name() -> String:
	var mix := []
	if Game.mode == "full":
		for line in Game.MIX_LINES:
			var lv: int = Game.mix[line.id]
			if lv > 0: mix.append(String(line.levels[lv - 1].name).capitalize())
		if mix.is_empty(): return "Vanilla Bean"
		if mix.size() == 1: return "Vanilla " + mix[0]
		return ", ".join(mix.slice(0, -1)) + " & " + mix[-1]
	if Game.up.get("dough", false): mix.append("Cookie Dough")
	if Game.up.get("caramel", false): mix.append("Caramel")
	if Game.up.get("honey", false): mix.append("Honeycomb")
	if Game.up.get("marsh", false): mix.append("Marshmallow")
	if mix.is_empty(): return "Vanilla Bean"
	if mix.size() == 1: return "Vanilla " + mix[0]
	return ", ".join(mix.slice(0, -1)) + " & " + mix[-1]

static func pint_title() -> String:
	return brand_name() + " · " + flavor_name()


# ---------- the room ----------

## 256x256: red and cream checker floor (demo: tileTex)
static func tile(c: CanvasItem) -> void:
	var s := 64
	for i in 4:
		for j in 4:
			D.rect(c, i * s, j * s, s, s, Color("d8cdb6") if (i + j) % 2 else Color("8c4a33"))
	D.speckle(c, 256, 256, 2500, [Color.BLACK, Color.WHITE], 1, 2, .03, .08)
	for k in 5:
		D.line(c, k * s, 0, k * s, 256, Color("4a3f36"), 2)
		D.line(c, 0, k * s, 256, k * s, Color("4a3f36"), 2)

## 256x256: sage wallpaper with faint stripes and little flowers (demo: paperWallTex)
static func paper_wall(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 256, 256, Color("5f6b56"))
	for i in 8:
		D.rect(c, i * 32, 0, 32, 256, rgba(255, 255, 255, .06) if i % 2 else rgba(0, 0, 0, .05))
	var y := 16
	while y < 256:
		var xx := 16 + (16 if y % 80 else 0)
		while xx < 256:
			D.dot(c, xx, y, 3, rgba(230, 214, 170, .35))
			D.dot(c, xx, y, 1.4, rgba(169, 71, 42, .35))
			xx += 32
		y += 40
	D.speckle(c, 256, 256, 1500, [Color.BLACK], 1, 2, .03, .08)

## 256x256: green cabinet door with a panel and a knob (demo: cabinetTex)
static func cabinet(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 256, 256, Color("55654d"))
	D.stroke_rect(c, 18, 18, 220, 220, rgba(20, 28, 16, .6), 4)
	D.stroke_rect(c, 24, 24, 208, 208, rgba(255, 255, 255, .12), 2)
	D.dot(c, 214, 128, 7, Color("c9b48a"))
	D.speckle(c, 256, 256, 1500, [Color.BLACK, Color.WHITE], 1, 2, .03, .07)

## 256x64: butcher-block counter top (demo: butcherTex)
static func butcher(c: CanvasItem) -> void:
	var cols := [Color("a7743f"), Color("b98451"), Color("94653a"), Color("c08d58")]
	for i in 16:
		D.rect(c, i * 16, 0, 16, 64, cols[i % 4])
	for j in 60:
		var xx := randf_range(0, 256)
		D.line(c, xx, 0, xx + randf_range(-4, 4), 64, rgba(60, 30, 10, .25), 1)

## 256x256: the night outside the window: stars, the moon, hills, the window cross (demo: nightTex)
static func night(c: CanvasItem) -> void:
	D.lin_grad(c, Rect2(0, 0, 256, 256), Vector2(0, 0), Vector2(0, 256), [[0.0, Color("0b1430")], [1.0, Color("26365f")]])
	for i in 60:
		D.rect(c, randf_range(0, 256), randf_range(0, 180), 1.5, 1.5, Color(1, 1, 1, randf_range(.3, .9)))
	D.rad_grad(c, 180, 70, 4, 40, [[0.0, rgba(255, 248, 220, 1)], [.35, rgba(255, 248, 220, .95)], [.4, rgba(255, 248, 220, .2)], [1.0, rgba(255, 248, 220, 0)]])
	D.poly(c, PackedVector2Array([Vector2(0, 256), Vector2(0, 200), Vector2(60, 180), Vector2(120, 205), Vector2(200, 175), Vector2(256, 195), Vector2(256, 256)]), Color("0a0f1c"))
	D.rect(c, 124, 0, 8, 256, Color("e8dcc2"))
	D.rect(c, 0, 124, 256, 8, Color("e8dcc2"))

## 256x256: frosty white inside of the freezer (demo: frostTex)
static func frost(c: CanvasItem) -> void:
	D.lin_grad(c, Rect2(0, 0, 256, 256), Vector2(0, 0), Vector2(0, 256), [[0.0, Color("f3f8fb")], [1.0, Color("c3d4e0")]])
	D.speckle(c, 256, 256, 2500, [Color.WHITE, Color("a9c0d0")], 1, 3, .2, .6)
	for i in 40:
		var px := randf_range(0, 256); var py := randf_range(0, 256)
		for a in 3:
			var an := a * PI / 3
			D.line(c, px - cos(an) * 5, py - sin(an) * 5, px + cos(an) * 5, py + sin(an) * 5, rgba(255, 255, 255, .55), 1)

## 128x256: ribbed plastic lining of the freezer door (demo: linerTex)
static func liner(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 128, 256, Color("dfe4e8"))
	var i := 0
	while i < 128:
		D.rect(c, i, 0, 4, 256, rgba(0, 0, 0, .05))
		D.rect(c, i + 4, 0, 2, 256, rgba(255, 255, 255, .5))
		i += 12
	D.stroke_rect(c, 4, 4, 120, 248, rgba(0, 0, 0, .18), 6)

## 64x16: cream with a red stripe (the lid's edge, the badge on the freezer door) (demo: stripeTex)
static func stripe(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 64, 16, CREAM)
	D.rect(c, 0, 5, 64, 6, RED)


# ---------- the pint ----------

## 512x256: the label around the pint: mountains, the shop's name, ICE CREAM, the flavour, frost
## (demo: pintLabelTex). Only about a third of it faces you, so the text keeps to the middle.
static func pint_label(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 512, 256, CREAM)
	D.speckle(c, 512, 256, 2000, [Color("b9a688"), Color.WHITE], 1, 2, .08, .25)
	c.draw_polyline(PackedVector2Array([Vector2(196, 34), Vector2(220, 16), Vector2(238, 28), Vector2(260, 10), Vector2(288, 32), Vector2(316, 34)]), RED, 3, true)
	D.rect(c, 0, 44, 512, 104, RED)
	D.rect(c, 0, 44, 512, 4, Color("5d2222"))
	D.rect(c, 0, 144, 512, 4, Color("5d2222"))
	D.stack_text(c, brand_name().to_upper(), 256, 86, 180, 36, 16, D.font(D.SERIF, 700), Color("f6eadb"), 2, 0.95)
	D.text(c, D.font(D.SANS, 600), 16, "I C E   C R E A M", 256, 136, Color("f6eadb"))
	D.stack_text(c, flavor_name(), 256, 196, 160, 17, 11, D.font(D.SERIF, 500, true), INK, 4, 1.0)
	for i in 140:
		D.dot(c, randf_range(0, 512), randf_range(0, 256), randf_range(.5, 2), Color(1, 1, 1, randf_range(.2, .7)))

## 256x256: the top of the lid (demo: lidTopTex)
static func lid_top(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 256, 256, CREAM)
	D.ring(c, 128, 128, 110, RED, 14)
	D.ring(c, 128, 128, 92, RED, 2)
	D.stack_text(c, brand_name().to_upper(), 128, 90, 150, 26, 13, D.font(D.SERIF, 700), RED, 2, 0.95)
	D.text(c, D.font(D.SANS, 700), 12, "ICE CREAM", 128, 134, RED)
	D.stack_text(c, flavor_name(), 128, 166, 130, 14, 9, D.font(D.SERIF, 500, true), INK, 3, 1.0)
	for i in 90:
		D.dot(c, randf_range(0, 256), randf_range(0, 256), randf_range(.5, 2), Color(1, 1, 1, randf_range(.2, .7)))

## 256x96: the card on a freezer bin. Price colour: green = owned, black = you can afford it,
## red = not enough saved yet (demo: binLabel)
static func bin_label(c: CanvasItem, u: Dictionary) -> void:
	D.rect(c, 0, 0, 256, 96, Color("f5ecd9"))
	D.stroke_rect(c, 3, 3, 250, 90, INK, 4)
	D.text(c, D.font(D.SERIF, 600), 26, u.name, 16, 38, INK, "left")
	D.text(c, D.font(D.SANS, 700), 16, u.effect, 16, 64, Color("6b5a4e"), "left")
	var f := D.font(D.SANS, 800)
	if Game.up.get(u.id, false):
		D.text(c, f, 18, "Owned", 240, 84, Color("3d7a34"), "right")
	else:
		D.text(c, f, 18, "$%d" % u.price, 240, 84, Color("1f1712") if Game.coins >= u.price else Color("b3261e"), "right")


## 256x96: a mix-in line's card on a freezer bin (look A): the line and its perk, the next mix-in
## and what it does, and three dots for the levels you have
static func mix_label(c: CanvasItem, line: Dictionary) -> void:
	D.rect(c, 0, 0, 256, 96, Color("f5ecd9"))
	D.stroke_rect(c, 3, 3, 250, 90, INK, 4)
	var lv: int = Game.mix[line.id]
	D.text(c, D.font(D.SANS, 800), 13, (line.title + " · " + line.perk).to_upper(), 16, 24, Color("a9472a"), "left")
	var nxt: Dictionary = Game.mix_next(line)
	if nxt.is_empty():
		D.text(c, D.font(D.SERIF, 600), 24, line.levels[-1].name, 16, 56, INK, "left")
		D.text(c, D.font(D.SANS, 700), 15, "All in", 16, 80, Color("3d7a34"), "left")
	elif lv >= Game.mix_cap():
		# the themed top level opens with the next pint
		D.text(c, D.font(D.SERIF, 600), 24, nxt.name, 16, 56, Color(0.23, 0.18, 0.16, 0.45), "left")
		D.text(c, D.font(D.SANS, 700), 15, "Opens with the next pint", 16, 80, Color("a9472a"), "left")
	else:
		D.text(c, D.font(D.SERIF, 600), 24, nxt.name, 16, 56, INK, "left")
		D.text(c, D.font(D.SANS, 700), 15, nxt.effect, 16, 80, Color("6b5a4e"), "left")
	for i in 3:
		var col := Color("b8862b") if i < lv else Color(0.23, 0.18, 0.16, 0.25)
		D.dot(c, 196 + i * 18, 22, 6, col)

# ---------- soft glows (drawn pixel by pixel because they need see-through edges) ----------

## A soft round glow fading out from the middle (demo: glowTex)
static func glow(col: Color, size := 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size / 2.0
	for y in size:
		for x in size:
			var t := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
			var a := 0.0
			if t < 0.25: a = lerpf(1.0, 0.5, t / 0.25)
			elif t < 1.0: a = lerpf(0.5, 0.0, (t - 0.25) / 0.75)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a * col.a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## A soft white dot for the cold mist (demo: softDot)
static func soft_dot(size := 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size / 2.0
	for y in size:
		for x in size:
			var t := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
			var a := 0.0
			if t < 0.4: a = lerpf(1.0, 0.5, t / 0.4)
			elif t < 1.0: a = lerpf(0.5, 0.0, (t - 0.4) / 0.6)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
