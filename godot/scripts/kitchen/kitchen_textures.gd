extends RefCounted
## Kitchen textures: the demo's canvas drawings, redrawn with Godot's 2D drawing (see painter.gd).
## Each function draws one texture onto canvas `c`; the size it expects is in its comment.
## Ports of tileTex, paperWallTex, cabinetTex, butcherTex, nightTex, frostTex, linerTex, stripeTex,
## pintLabelTex, lidTopTex, binLabel, glowTex, softDot, plus brandName, flavorName and pintTitle.

const D = preload("res://scripts/kitchen/draw.gd")
const Look := preload("res://scripts/ui/look.gd")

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
	var mix := mix_names()
	if mix.is_empty(): return "Vanilla Bean"
	if mix.size() == 1: return "Vanilla " + mix[0]
	return ", ".join(mix.slice(0, -1)) + " & " + mix[-1]

## The flavour, a line for each mix-in: long names read better stacked (Liam, Dec 26: "when you have maxed
## out things on the pint, the label text looks funny")
static func flavor_lines() -> Array:
	var mix := mix_names()
	if mix.is_empty(): return ["Vanilla Bean"]
	if mix.size() == 1: return ["Vanilla", mix[0]]
	mix[-1] = "& " + mix[-1]
	return mix

static func mix_names() -> Array:
	var mix := []
	if Game.mode == "full":
		for line in Game.MIX_LINES:
			var lv: int = Game.mix[line.id]
			if lv > 0: mix.append(String(line.levels[lv - 1].name).capitalize())
		return mix
	if Game.up.get("dough", false): mix.append("Cookie Dough")
	if Game.up.get("caramel", false): mix.append("Caramel")
	if Game.up.get("honey", false): mix.append("Honeycomb")
	if Game.up.get("marsh", false): mix.append("Marshmallow")
	return mix

## The flavour's lines, centred round (cx, cy) in one size that fits them all in a max_w x max_h space
static func flavor_block(c: CanvasItem, cx: float, cy: float, max_w: float, max_h: float, size: int, col: Color, f: Font = D.PLAIN) -> void:
	var lines := flavor_lines()
	var s := mini(size, int(max_h / lines.size() / 1.0))
	for l in lines: s = mini(s, D.fit_size(f, l, max_w, s, 8))
	for i in lines.size():
		D.text(c, f, s, lines[i], cx, cy + (i - (lines.size() - 1) / 2.0) * s * 1.0 + s * 0.34, col)

static func pint_title() -> String:
	return brand_name() + " · " + flavor_name()


# ---------- the room ----------

## 256x256: red and cream checker floor, each tile worn a little lighter toward its middle
static func tile(c: CanvasItem) -> void:
	var s := 64
	for i in 4:
		for j in 4:
			var odd := (i + j) % 2 == 1
			var base := Color("efdfbb") if odd else Color("b3402f")
			var k := [0.0, 0.05, -0.04, 0.02][(i * 3 + j * 5) % 4] as float
			base = base.lightened(k) if k > 0 else base.darkened(-k)
			D.rect(c, i * s, j * s, s, s, base.darkened(0.2))
			D.rect(c, i * s + 3, j * s + 3, s - 6, s - 6, base)
			D.rect(c, i * s + 3, j * s + 3, s - 6, 3, base.lightened(0.22))
			D.rect(c, i * s + 3, j * s + 3, 3, s - 6, base.lightened(0.14))
			D.ellipse(c, i * s + 32, j * s + 34, 20, 17, Color(1, 1, 1, .06))
	D.speckle(c, 256, 256, 500, [Color("3a1420"), Color.WHITE], 1, 3, .04, .12)
	for k in 5:
		D.line(c, k * s, 0, k * s, 256, Color("5a3038"), 3)
		D.line(c, 0, k * s, 256, k * s, Color("5a3038"), 3)

## 256x256: warm mustard wallpaper with soft stripes and little sprigs of flowers
static func paper_wall(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 256, 256, Color("c8934a"))
	for i in 4:
		D.rect(c, i * 64, 0, 32, 256, Color("bd8541"))
		D.rect(c, i * 64, 0, 2, 256, Color("a8703a"))
		D.rect(c, i * 64 + 30, 0, 2, 256, Color("a8703a"))
	for row in 4:
		for i in 4:
			var x := i * 64 + (16 if row % 2 else 48); var y := row * 64 + 30
			D.line(c, x, y + 4, x, y + 20, Color("5f7a44"), 2.5)
			D.ellipse(c, x - 5, y + 14, 5, 2.6, Color("6f8c4c"))
			D.ellipse(c, x + 5, y + 10, 5, 2.6, Color("6f8c4c"))
			for a in 5:
				var an := a * TAU / 5 - PI / 2
				D.dot(c, x + cos(an) * 4.4, y + sin(an) * 4.4, 3.1, Color("ecd198"))
			D.dot(c, x, y, 2.6, Color("b85a34"))
	D.speckle(c, 256, 256, 300, [Color("7a4a2a"), Color("f6d890")], 1, 3, .05, .12)

## 256x64: butcher-block counter top (demo: butcherTex)
static func butcher(c: CanvasItem) -> void:
	var cols := [Color("a7743f"), Color("b98451"), Color("94653a"), Color("c08d58")]
	for i in 16:
		D.rect(c, i * 16, 0, 16, 64, cols[i % 4])
	for j in 60:
		var xx := randf_range(0, 256)
		D.line(c, xx, 0, xx + randf_range(-4, 4), 64, rgba(60, 30, 10, .25), 1)

## 128x104: the night outside the window: bands of blue, stars, the moon, hills and a far-off barn with its
## light on. Drawn at the size it shows, one dot a pixel
static func night(c: CanvasItem) -> void:
	var sky := [Color("101a44"), Color("16245a"), Color("1e3270"), Color("2b4585"), Color("405d98"), Color("5f7aa8")]
	for y in 104:
		var t := y / 92.0 * 5.0
		for x in 128:
			var k := clampi(int(floorf(t + ([0.0, 0.5, 0.75, 0.25][(x % 2) + (y % 2) * 2] - 0.4) * 0.9)), 0, 5)
			D.rect(c, x, y, 1, 1, sky[k])
	for i in 46:
		var sx := (i * 53 + 17) % 128; var sy := (i * 37 + 5) % 62
		D.rect(c, sx, sy, 1, 1, Color("fff6d8") if i % 3 else Color("a9c4ee"))
		if i % 11 == 0:
			for q in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: D.rect(c, sx + q.x, sy + q.y, 1, 1, Color("8fa8d8"))
	for r in [[17, Color("2c4488")], [14, Color("4a639c")]]: _px_disc(c, 92, 26, r[0], r[1])
	_px_disc(c, 92, 26, 11, Color("fff3c8"))
	_px_disc(c, 90, 24, 8, Color("fffdee"))
	for q in [[96, 29, 2], [89, 31, 2], [95, 21, 1]]: _px_disc(c, q[0], q[1], q[2], Color("ecd9a0"))
	for x in 128:
		var y1 := 74.0 + sin(x * 0.055 + 1.0) * 6 + sin(x * 0.13) * 2
		D.rect(c, x, roundf(y1), 1, 104, Color("22386a"))
		var y2 := 84.0 + sin(x * 0.04 + 3.4) * 6 + sin(x * 0.17 + 2.0) * 1.4
		D.rect(c, x, roundf(y2), 1, 104, Color("14234a"))
		D.rect(c, x, roundf(y2), 1, 1, Color("34508a"))
	D.rect(c, 26, 78, 15, 10, Color("0d1838"))
	for k in 6: D.rect(c, 25 + k, 78 - k, 17 - k * 2, 1, Color("0d1838"))
	D.rect(c, 31, 82, 4, 5, Color("ffc95e"))
	D.rect(c, 32, 76, 2, 2, Color("ffe49a"))

static func _px_disc(c: CanvasItem, x: int, y: int, r: int, col: Color) -> void:
	for j in range(-r, r + 1):
		var w := int(sqrt(r * r - j * j + r * 0.6))
		D.rect(c, x - w, y + j, w * 2 + 1, 1, col)

## 128x64: plain waxed card: soft streaks, darker toward the bottom
static func card(c: CanvasItem) -> void:
	D.lin_grad(c, Rect2(0, 0, 256, 128), Vector2(0, 0), Vector2(0, 100), [[0.0, Color("f7ebcf")], [1.0, Color("d9bf98")]])
	D.speckle(c, 256, 128, 260, [Color("fffaf0"), Color("b8946a")], 2, 5, .06, .16)

## 68x84: a crayon drawing of an ice cream cone on a sheet of paper
static func drawing(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 68, 84, Color("d8c8a8"))
	D.rect(c, 1, 1, 65, 81, Color("fdf6e2"))
	D.poly(c, PackedVector2Array([Vector2(21, 46), Vector2(47, 46), Vector2(34, 74)]), Color("dd9a48"))
	for k in 3:
		D.line(c, 25 + k * 7, 47, 33 + k * 3, 64 - k * 5, Color("a8642c"), 1.5)
		D.line(c, 43 - k * 7, 47, 35 - k * 3, 64 - k * 5, Color("a8642c"), 1.5)
	D.dot(c, 26, 38, 10, Color("f39aa4")); D.dot(c, 42, 38, 10, Color("fbe3a0")); D.dot(c, 34, 27, 10.5, Color("8a5236"))
	D.dot(c, 34, 15, 4, Color("d8342c"))
	D.dot(c, 57, 11, 6, Color("f7c33c"))
	for k in 5: D.line(c, 8 + k * 11, 79, 10 + k * 11, 75, Color("5f9a48"), 2)

## 256x256: frosty inside of the freezer: pale blue, with drifts of white and deeper blue low down
static func frost(c: CanvasItem) -> void:
	D.lin_grad(c, Rect2(0, 0, 256, 256), Vector2(0, 0), Vector2(0, 256), [[0.0, Color("dff0f6")], [0.6, Color("b4d3e4")], [1.0, Color("8fb4d2")]])
	for i in 60:
		var x := randf_range(0, 256); var y := randf_range(0, 256); var r := randf_range(5, 18)
		D.ellipse(c, x, y, r * 1.6, r, Color(1, 1, 1, .10) if i % 3 else rgba(90, 140, 190, .10))
	for i in 26:
		var px := randf_range(6, 250); var py := randf_range(6, 250); var l := randf_range(3, 7)
		for a in 3:
			var an := a * PI / 3
			D.line(c, px - cos(an) * l, py - sin(an) * l, px + cos(an) * l, py + sin(an) * l, rgba(255, 255, 255, .8), 1.6)

## 128x256: ribbed plastic lining of the freezer door (demo: linerTex)
static func liner(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 128, 256, Color("dfe4e8"))
	var i := 0
	while i < 128:
		D.rect(c, i, 0, 4, 256, rgba(0, 0, 0, .05))
		D.rect(c, i + 4, 0, 2, 256, rgba(255, 255, 255, .5))
		i += 12
	D.stroke_rect(c, 4, 4, 120, 248, rgba(0, 0, 0, .18), 6)

## 64x32: the lid's edge: cream and red stripes, with a lit top and a dark foot
static func stripe(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 64, 32, Color("fff3d6"))
	D.rect(c, 0, 0, 32, 32, Color("c33a34"))
	D.rect(c, 0, 0, 64, 5, Color(1, 1, 1, .3))
	D.rect(c, 0, 24, 64, 8, rgba(60, 10, 40, .28))


# ---------- the pint ----------

## 1024x512 (drawn on a 512x256 plan, twice the size): the label around the pint. A striped awning, a sunset
## over prairie hills with windmills, the shop's name on a red ribbon, the flavour below. Only about a third
## of it faces you, so the words keep to the middle; the hills run all the way round.
static func pint_label(c: CanvasItem) -> void:
	[_label_classic, _label_stripes, _label_colour, _label_farm][label_look].call(c)

## The pint's looks, to flip between with 1 to 4 while the freezer is open (Liam, Dec 26: not a fan of the
## detailed farm picture, preferred the plainer style it had before)
const LABELS := ["Classic red band", "Stripes", "Flavor color", "Farm picture"]
static var label_look := 0

## 1, the pint's first label, in crisp pixels: cream paper, a red line of hills and a broad red band
static func _label_classic(c: CanvasItem) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	D.rect(c, 0, 0, 512, 256, Color("fbeccb"))
	for r in 4:                                   # the hills run all the way round
		var x := r * 128.0
		c.draw_polyline(PackedVector2Array([Vector2(x, 37), Vector2(x + 24, 37), Vector2(x + 44, 21), Vector2(x + 58, 31), Vector2(x + 76, 15), Vector2(x + 102, 37), Vector2(x + 129, 37)]), Color("a82a30"), 4)
	D.rect(c, 0, 52, 512, 106, Color("a82a30"))
	D.rect(c, 0, 52, 512, 4, Color("7a1a2c")); D.rect(c, 0, 154, 512, 4, Color("7a1a2c"))
	D.stack_text(c, brand_name().to_upper(), 256, 96, 158, 36, 15, D.POSTER, Color("fff3d6"), 2, 0.98)
	D.text(c, SMALL, 10, "ICE CREAM", 256, 147, Color("f4c65a"))
	flavor_block(c, 256, 199, 152, 66, 28, Color("3a1d24"))
	c.draw_set_transform(Vector2.ZERO)

## 2, an ice cream parlour's: the awning's stripes round the top and the foot, big red letters on cream
static func _label_stripes(c: CanvasItem) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	D.rect(c, 0, 0, 512, 256, Color("fbeccb"))
	for i in 32:
		var col := Color("c33a34") if i % 2 else Color("fff3d6")
		D.rect(c, i * 16, 0, 16, 34, col); D.dot(c, i * 16 + 8, 34, 8, col)
		D.rect(c, i * 16, 236, 16, 20, col)
	D.rect(c, 0, 233, 512, 3, Color("a82a30"))
	D.stack_text(c, brand_name().to_upper(), 256, 86, 162, 36, 15, D.POSTER, Color("a82a30"), 2, 0.98)
	D.rect(c, 196, 126, 120, 3, Color("e0b04a"))
	flavor_block(c, 256, 180, 158, 84, 30, Color("3a1d24"))
	c.draw_set_transform(Vector2.ZERO)

## 3, a different colour for each swirl, with everything on one cream oval
static func _label_colour(c: CanvasItem) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	var col := swirl_paint()
	D.rect(c, 0, 0, 512, 256, col)
	D.rect(c, 0, 0, 512, 12, col.darkened(0.22)); D.rect(c, 0, 244, 512, 12, col.darkened(0.22))
	for x in [0, 256]:
		D.ellipse(c, x, 128, 97, 109, col.darkened(0.3)); D.ellipse(c, x, 128, 93, 105, Color("fbeccb"))
		D.ellipse(c, 512 + x, 128, 97, 109, col.darkened(0.3)); D.ellipse(c, 512 + x, 128, 93, 105, Color("fbeccb"))
	D.stack_text(c, brand_name().to_upper(), 256, 84, 142, 31, 13, D.POSTER, Color("a82a30"), 2, 0.98)
	D.rect(c, 206, 120, 100, 3, col)
	flavor_block(c, 256, 166, 146, 72, 26, Color("3a1d24"))
	c.draw_set_transform(Vector2.ZERO)

## The colour that goes with the swirl: a warm yellow for plain vanilla
static func swirl_paint() -> Color:
	if Game.mode != "full": return Color("e8b64c")
	return [Color("e8b64c"), Color("6b3a28"), Color("c9742c"), Color("3f7f86")][Game.mix.swirl]

## 4, the art overhaul's: a farm at sunset all the way round (Dec 23)
static func _label_farm(c: CanvasItem) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	D.lin_grad(c, Rect2(0, 0, 512, 100), Vector2(0, 14), Vector2(0, 84), [[0.0, Color("6fc0c0")], [0.55, Color("f7dc9c")], [1.0, Color("f9b36a")]])
	for r in [[34, Color("fbd98a")], [26, Color("fff0b0")], [19, Color("fffbe0")]]: D.dot(c, 256, 66, r[0], r[1])
	for x in range(0, 512, 2):
		var w := x / 512.0 * TAU
		D.rect(c, x, 62 + sin(w * 3 + 0.6) * 7 + sin(w * 7) * 3, 2, 60, Color("d98a4e"))
		D.rect(c, x, 73 + sin(w * 4 + 2.4) * 5 + sin(w * 9 + 1) * 2, 2, 60, Color("8a9a4a"))
		D.rect(c, x, 82 + sin(w * 5 + 4.0) * 3, 2, 60, Color("4f7a4a"))
	for bx in [190, 20, 432]: _barn(c, bx, 84)
	for bx in [318, 96, 372]:                  # a water windmill: a tall lattice tower, a round fan and its tail
		for q in [-7.0, 7.0]: D.line(c, bx + q, 90, bx + q * 0.15, 50, Color("6a3a3e"), 1.8)
		for q in 4: D.line(c, bx - 6.5 + q * 1.4, 86 - q * 9, bx + 6.5 - q * 1.4, 86 - q * 9, Color("6a3a3e"), 1.2)
		D.poly(c, PackedVector2Array([Vector2(bx, 48), Vector2(bx + 15, 43), Vector2(bx + 15, 52), Vector2(bx, 50)]), Color("c33a34"))
		D.dot(c, bx, 49, 8.5, Color("6a3a3e")); D.dot(c, bx, 49, 7, Color("fff3d6"))
		for a in 8: D.line(c, bx, 49, bx + cos(a * TAU / 8) * 7, 49 + sin(a * TAU / 8) * 7, Color("6a3a3e"), 1.4)
	for i in 32:                               # the awning along the top
		var col := Color("c33a34") if i % 2 else Color("fff3d6")
		D.rect(c, i * 16, 0, 16, 16, col)
		D.dot(c, i * 16 + 8, 16, 8, col)
		D.rect(c, i * 16, 0, 16, 5, col.lightened(0.25))
	D.rect(c, 0, 88, 512, 76, Color("a82a30"))                    # the ribbon and the shop's name
	D.rect(c, 0, 88, 512, 5, Color("f4c65a")); D.rect(c, 0, 159, 512, 5, Color("f4c65a"))
	D.rect(c, 0, 93, 512, 3, Color("7a1a2c")); D.rect(c, 0, 155, 512, 4, Color("7a1a2c"))
	for q in [[1.5, 2.0, Color("5a1022")], [0.0, 0.0, Color("fff3d6")]]:
		D.stack_text(c, brand_name().to_upper(), 256 + q[0], 125 + q[1], 146, 32, 13, D.POSTER, q[2], 2, 0.98)
	D.rect(c, 0, 164, 512, 92, Color("fbeccb"))                   # the flavour, on cream
	D.rect(c, 0, 240, 512, 16, Color("a82a30")); D.rect(c, 0, 237, 512, 3, Color("f4c65a"))
	D.text(c, SMALL, 10, "ICE CREAM", 256, 180, Color("a82a30"))
	flavor_block(c, 256, 211, 150, 52, 28, Color("3a1d24"))
	for x in [40, 128, 384, 472]: _cone(c, x, 200, 1.0)
	c.draw_set_transform(Vector2.ZERO)

## A little red barn with a silo, for the label
static func _barn(c: CanvasItem, x: float, y: float) -> void:
	D.rect(c, x + 13, y - 24, 8, 26, Color("d9cdb8")); D.dot(c, x + 17, y - 24, 4, Color("8a9aa8"))
	D.poly(c, PackedVector2Array([Vector2(x - 14, y + 2), Vector2(x - 14, y - 12), Vector2(x - 9, y - 20), Vector2(x, y - 25), Vector2(x + 9, y - 20), Vector2(x + 14, y - 12), Vector2(x + 14, y + 2)]), Color("c33a34"))
	c.draw_polyline(PackedVector2Array([Vector2(x - 16, y - 11), Vector2(x - 10, y - 21), Vector2(x, y - 26.5), Vector2(x + 10, y - 21), Vector2(x + 16, y - 11)]), Color("6a2430"), 2.6, true)
	D.rect(c, x - 5, y - 10, 10, 12, Color("fff3d6")); D.rect(c, x - 3.6, y - 8.6, 7.2, 10.6, Color("8a2630"))

## A little ice cream cone, for the label
static func _cone(c: CanvasItem, x: float, y: float, s: float) -> void:
	D.poly(c, PackedVector2Array([Vector2(x - 11 * s, y), Vector2(x + 11 * s, y), Vector2(x, y + 28 * s)]), Color("d98f3e"))
	D.line(c, x - 6 * s, y + 2, x + 4 * s, y + 16 * s, Color("a8622c"), 1.6)
	D.line(c, x + 6 * s, y + 2, x - 4 * s, y + 16 * s, Color("a8622c"), 1.6)
	D.dot(c, x, y - 5 * s, 12 * s, Color("e8a878")); D.dot(c, x - 2 * s, y - 8 * s, 9 * s, Color("fff6dc"))

## 512x512 (drawn on a 256x256 plan, twice the size): the top of the lid
static func lid_top(c: CanvasItem) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	var m := Vector2(128, 128)
	D.rect(c, 0, 0, 256, 256, Color("fbeccb"))
	match label_look:
		0:                                         # two red rings, like the first lid
			D.ring(c, 128, 128, 112, Color("a82a30"), 14); D.ring(c, 128, 128, 97, Color("a82a30"), 3)
		2:                                         # the swirl's colour round a cream middle
			D.dot(c, 128, 128, 130, swirl_paint()); D.dot(c, 128, 128, 98, swirl_paint().darkened(0.3)); D.dot(c, 128, 128, 94, Color("fbeccb"))
		_:                                         # stripes round the edge, like the awning
			for i in 24:
				var a0 := i * TAU / 24; var a1 := a0 + TAU / 24; var am := (a0 + a1) / 2
				var col := Color("c33a34") if i % 2 else Color("fff3d6")
				D.poly(c, PackedVector2Array([m + Vector2.from_angle(a0) * 130, m + Vector2.from_angle(a1) * 130, m + Vector2.from_angle(a1) * 104, m + Vector2.from_angle(a0) * 104]), col)
				D.dot(c, 128 + cos(am) * 104, 128 + sin(am) * 104, 13.4, col)
			D.dot(c, 128, 128, 88, Color("e0b04a")); D.dot(c, 128, 128, 85, Color("fbeccb"))
	D.text(c, SMALL, 10, "ICE CREAM", 128, 70, Color("a82a30"))
	D.stack_text(c, brand_name().to_upper(), 128, 98, 142, 27, 11, D.POSTER, Color("a82a30"), 2, 0.92)
	D.rect(c, 78, 124, 100, 2, Color("e0b04a"))
	flavor_block(c, 128, 159, 138, 62, 24, Color("3a1d24"))
	c.draw_set_transform(Vector2.ZERO)

# the painted-pixel look's cards (Dec 23): the same letters and 2-point pixels as the menus
const BIG := preload("res://ui/fonts/HoofinSlab14.ttf")
const MID := preload("res://ui/fonts/HoofinSlab11.ttf")         # for the long names
const SMALL := preload("res://ui/fonts/HoofinPlain7.ttf")

static func _painted_card(c: CanvasItem) -> void:
	D.rect(c, 0, 0, 256, 96, Color("f8e8c8"))
	D.rect(c, 4, 88, 248, 4, Color("e2c391")); D.rect(c, 248, 4, 4, 88, Color("e2c391"))
	D.rect(c, 4, 4, 248, 2, Color("fffbef")); D.rect(c, 4, 4, 2, 86, Color("fffbef"))
	D.stroke_rect(c, 2, 2, 252, 92, Color("2a1626"), 4)

static func _card_words(c: CanvasItem, name: String, effect: String, alpha: float, col := Color("6b4a52")) -> void:
	var f: Font = BIG if D.width(BIG, name, 28) <= 234 else MID
	var size := 28 if f == BIG else 22
	var tight := 2.0 if D.width(f, name, size) > 236 else 0.0          # the longest names close up by a pixel a letter
	var x := 12.0
	for ch in name:
		D.text(c, f, size, ch, x, 60, Color("3a1a2a", alpha), "left")
		x += D.width(f, ch, size) - tight
	D.text(c, SMALL, 20, effect, 12, 82, col, "left")

## 256x96: the card on a freezer bin. Price colour: green = owned, black = you can afford it,
## red = not enough saved yet (demo: binLabel)
static func bin_label(c: CanvasItem, u: Dictionary) -> void:
	if Look.painted():
		_painted_card(c)
		# the price in a band across the top: green = yours, gold = you can afford it, red = not yet
		var own: bool = Game.up.get(u.id, false)
		var rich: bool = Game.coins >= u.price
		var band := Color("3f8a4a") if own else (Color("f0b23c") if rich else Color("b8332e"))
		D.rect(c, 8, 8, 240, 26, band); D.rect(c, 8, 8, 240, 2, band.lightened(0.3)); D.rect(c, 8, 34, 240, 2, Color("2a1626"))
		D.text(c, BIG, 28, "Owned" if own else "$%d" % u.price, 12, 32, Color("3a1a2a") if rich and not own else Color("fff3da"), "left")
		_card_words(c, u.name, u.effect, 1.0)
		return
	D.rect(c, 0, 0, 256, 96, Color("f5ecd9"))
	D.stroke_rect(c, 3, 3, 250, 90, INK, 4)
	D.text(c, D.font(D.SERIF, 600), D.fit_size(D.font(D.SERIF, 600), u.name, 222, 26, 16), u.name, 16, 38, INK, "left")
	D.text(c, D.font(D.SANS, 700), 16, u.effect, 16, 64, Color("6b5a4e"), "left")
	var f := D.font(D.SANS, 800)
	if Game.up.get(u.id, false):
		D.text(c, f, 18, "Owned", 240, 84, Color("3d7a34"), "right")
	else:
		D.text(c, f, 18, "$%d" % u.price, 240, 84, Color("1f1712") if Game.coins >= u.price else Color("b3261e"), "right")


## 256x96: a mix-in line's card on a freezer bin (look A): the line and its perk, the next mix-in
## and what it does, and three dots for the levels you have
static func mix_label(c: CanvasItem, line: Dictionary) -> void:
	if Look.painted():
		_painted_card(c)
		var have: int = Game.mix[line.id]
		var next: Dictionary = Game.mix_next(line)
		var bar: Color = {"swirl": Color("cb3c36"), "crunch": Color("cf7f24"), "special": Color("27717a")}.get(line.id, Color("cb3c36"))
		D.rect(c, 8, 8, 240, 24, bar); D.rect(c, 8, 8, 240, 2, bar.lightened(0.3)); D.rect(c, 8, 32, 240, 2, Color("2a1626"))
		D.text(c, SMALL, 20, line.title + " · " + line.perk, 12, 28, Color("fff3da"), "left")
		for i in 3: c.draw_texture(Look.art("icon_pip_on" if i < have else "icon_pip_off"), Vector2(194 + i * 17, 70))
		if next.is_empty(): _card_words(c, line.levels[-1].name, "All in", 1.0, Color("2c7a40"))
		elif have >= Game.mix_cap(): _card_words(c, next.name, "Opens next pint", 0.5, Color("a9472a"))
		else: _card_words(c, next.name, next.effect, 1.0)
		return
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
