extends RefCounted
## The barn's hand-painted textures, made in code when the game starts.
##
## The demo painted these on little <canvas> pictures (woodTex, strawTex, keratinTex,
## hornTex, gritTex, hairTex, gripTex, glowTex, softDot). Godot has no canvas for that,
## so a small "Painter" below does the same few things pixel by pixel: fill, rectangles,
## lines, dots and gradients. Then each picture becomes an ImageTexture.
##
## Use from any script:   const Tex := preload("res://scripts/barn/tex.gd")
##                        mat.albedo_texture = Tex.wood()
## Each texture is made once and then reused (they're cached in _cache).

static var _cache := {}


# ---------- the painter: a tiny canvas ----------

class Painter:
	var w: int
	var h: int
	var px := PackedFloat32Array()      # r, g, b, a for every pixel (0..1)
	var mark := PackedInt32Array()      # which line last touched each pixel, so a line paints a pixel once
	var stamp := 0
	var wrap := false                   # true: drawing off one edge comes back on the other (tiles seamlessly)

	func _init(width: int, height: int, bg: Color, tiles := false) -> void:
		w = width; h = height; wrap = tiles
		px.resize(w * h * 4)
		mark.resize(w * h)
		for i in w * h:
			px[i * 4] = bg.r; px[i * 4 + 1] = bg.g; px[i * 4 + 2] = bg.b; px[i * 4 + 3] = bg.a

	## Paint colour c over one pixel at strength a (0..1), like canvas "source-over"
	func blend(x: int, y: int, c: Color, a: float) -> void:
		if wrap:
			x = posmod(x, w); y = posmod(y, h)
		elif x < 0 or y < 0 or x >= w or y >= h:
			return
		var i := (y * w + x) * 4
		var da := px[i + 3]
		var oa := a + da * (1.0 - a)
		if oa <= 0.0: return
		px[i] = (c.r * a + px[i] * da * (1.0 - a)) / oa
		px[i + 1] = (c.g * a + px[i + 1] * da * (1.0 - a)) / oa
		px[i + 2] = (c.b * a + px[i + 2] * da * (1.0 - a)) / oa
		px[i + 3] = oa

	func fill_rect(x: float, y: float, rw: float, rh: float, c: Color, a := 1.0) -> void:
		for yy in range(roundi(y), roundi(y + rh)):
			for xx in range(roundi(x), roundi(x + rw)):
				blend(xx, yy, c, a)

	## A line through the points, `width` pixels wide. Each pixel is painted once per line.
	func stroke(pts: PackedVector2Array, width: float, c: Color, a: float) -> void:
		stamp += 1
		var r := maxf(0.5, width * 0.5)
		if width < 1.0: a *= width            # hairlines just come out fainter
		for s in pts.size() - 1:
			var p0 := pts[s]; var p1 := pts[s + 1]
			var n := maxi(1, ceili(p0.distance_to(p1) / 0.5))
			for t in n + 1:
				var p := p0.lerp(p1, float(t) / n)
				for yy in range(floori(p.y - r), ceili(p.y + r) + 1):
					for xx in range(floori(p.x - r), ceili(p.x + r) + 1):
						if Vector2(xx + 0.5, yy + 0.5).distance_to(p) > r: continue
						var mx := posmod(xx, w) if wrap else xx
						var my := posmod(yy, h) if wrap else yy
						if mx < 0 or my < 0 or mx >= w or my >= h: continue
						if mark[my * w + mx] == stamp: continue
						mark[my * w + mx] = stamp
						blend(mx, my, c, a)

	## A filled circle
	func disc(cx: float, cy: float, r: float, c: Color, a := 1.0) -> void:
		for yy in range(floori(cy - r), ceili(cy + r) + 1):
			for xx in range(floori(cx - r), ceili(cx + r) + 1):
				if Vector2(xx + 0.5 - cx, yy + 0.5 - cy).length() <= r: blend(xx, yy, c, a)

	## Little squares of random colours (the demo's speckle())
	func speckle(n: int, cols: Array, s0: float, s1: float, a0: float, a1: float) -> void:
		for i in n:
			var a := randf_range(a0, a1)
			var r := randf_range(s0, s1)
			fill_rect(floorf(randf_range(0, w)), floorf(randf_range(0, h)), maxf(1.0, r), maxf(1.0, r), Color(cols[i % cols.size()]), a)

	## Shade the whole picture from top to bottom: stops are [[pos 0..1, Color with alpha], ...]
	func vgrad(stops: Array) -> void:
		for y in h:
			var c := _grad(stops, (y + 0.5) / h)
			for x in w: blend(x, y, c, c.a)

	## A round gradient centred at (cx, cy) out to radius r, painted only inside `mask(x, y)` if given
	func radial(cx: float, cy: float, r0: float, r: float, stops: Array, mask := Callable()) -> void:
		for yy in range(floori(cy - r), ceili(cy + r) + 1):
			for xx in range(floori(cx - r), ceili(cx + r) + 1):
				var d := Vector2(xx + 0.5 - cx, yy + 0.5 - cy).length()
				if d > r: continue
				if mask.is_valid() and not mask.call(xx + 0.5, yy + 0.5): continue
				var c := _grad(stops, clampf((d - r0) / (r - r0), 0.0, 1.0))
				blend(xx, yy, c, c.a)

	static func _grad(stops: Array, t: float) -> Color:
		if t <= stops[0][0]: return stops[0][1]
		for i in range(1, stops.size()):
			if t <= stops[i][0]:
				var a: Array = stops[i - 1]; var b: Array = stops[i]
				return (a[1] as Color).lerp(b[1], (t - a[0]) / maxf(0.0001, b[0] - a[0]))
		return stops[-1][1]

	func image() -> Image:
		var data := PackedByteArray()
		data.resize(w * h * 4)
		for i in w * h * 4:
			data[i] = int(clampf(px[i], 0.0, 1.0) * 255.0 + 0.5)
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
		img.generate_mipmaps()
		return img

	func texture() -> ImageTexture:
		return ImageTexture.create_from_image(image())


static func _rgba(r: int, g: int, b: int, a := 1.0) -> Color:
	return Color8(r, g, b, int(a * 255))

static func _cached(key: String, make: Callable) -> Texture2D:
	if not _cache.has(key): _cache[key] = make.call()
	return _cache[key]


# ---------- the textures ----------

## Barn boards: four planks with grain, a knot, dark gaps and nail heads (demo woodTex)
static func wood() -> Texture2D:
	return _cached("wood", func():
		var p := Painter.new(256, 256, Color.BLACK)
		var pw := 64
		var bases := [Color8(92, 62, 38), Color8(104, 70, 42), Color8(84, 56, 34), Color8(98, 66, 40)]
		for i in 4:
			p.fill_rect(i * pw, 0, pw, 256, bases[i])
			for g in 26:
				var a := randf_range(0.08, 0.28)
				var wdt := randf_range(0.5, 1.7)
				var ox := i * pw + randf_range(3, pw - 3)
				var pts := PackedVector2Array()
				for y in range(0, 257, 16):
					pts.append(Vector2(ox + sin(y * 0.05 + g) * randf_range(0.5, 2.5), y))
				p.stroke(pts, wdt, Color8(40, 24, 12), a)
			if randf() < 0.8:
				# a knot: a dark oval fading out from the middle
				var kx := i * pw + randf_range(14, pw - 14); var ky := randf_range(24, 232)
				p.radial(kx, ky, 1, 11, [[0.0, _rgba(38, 20, 8, 0.85)], [1.0, _rgba(38, 20, 8, 0.0)]],
					func(x, y): return pow((x - kx) / 6.0, 2) + pow((y - ky) / 12.0, 2) <= 1.0)
			p.fill_rect(i * pw, 0, 3, 256, Color8(18, 10, 4), 0.9)
			for yy in [30, 226]:
				p.disc(i * pw + 12, yy, 2.3, Color8(28, 28, 28), 0.85)
				p.disc(i * pw + 52, yy, 2.3, Color8(28, 28, 28), 0.85)
		p.vgrad([[0.0, _rgba(0, 0, 0, 0.0)], [1.0, _rgba(20, 10, 0, 0.3)]])
		return p.texture())

## Loose straw on the floor and on the bales (demo strawTex). Tiles seamlessly.
static func straw() -> Texture2D:
	return _cached("straw", func():
		var p := Painter.new(256, 256, Color("6a512d"), true)
		var cols := ["c9a55a", "b08a43", "dcc078", "8d6b34", "e6cf8f", "a07a3a"]
		for i in 1900:
			var a := randf_range(0, PI); var l := randf_range(6, 24)
			var x := randf_range(0, 256); var y := randf_range(0, 256)
			p.stroke(PackedVector2Array([Vector2(x, y), Vector2(x + cos(a) * l, y + sin(a) * l)]),
				randf_range(0.8, 2.2), Color(cols[i % 6]), randf_range(0.45, 1.0))
		return p.texture())

## The outside of the hoof wall: growth rings running round it (demo keratinTex)
static func keratin() -> Texture2D:
	return _cached("keratin", func():
		var p := Painter.new(128, 128, Color.BLACK, true)
		p.vgrad([[0.0, Color("4f3520")], [0.5, Color("8a6644")], [1.0, Color("62452b")]])
		for i in 46:
			var c := Color8(30, 18, 8) if randf() < 0.5 else Color8(196, 158, 112)
			var a := randf_range(0.1, 0.35); var wdt := randf_range(0.5, 2.0); var y := randf_range(0, 128)
			var pts := PackedVector2Array()
			for xx in range(0, 129, 16): pts.append(Vector2(xx, y + sin(xx * 0.08 + i) * 1.5))
			p.stroke(pts, wdt, c, a)
		for j in 70:
			var x0 := randf_range(0, 128)
			p.stroke(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + randf_range(-3, 3), 128)]), 1.0, Color8(40, 25, 12), 0.16)
		return p.texture())

## The flat top of the hoof wall (demo hornTex)
static func horn() -> Texture2D:
	return _cached("horn", func():
		var p := Painter.new(128, 128, Color("6e5034"), true)
		p.speckle(900, ["4a3220", "8a6a48", "5b4029", "a5835c"], 1, 3, 0.2, 0.6)
		return p.texture())

## A light grey grain that roughens the sole and the trimmed wall (demo gritTex)
static func grit() -> Texture2D:
	return _cached("grit", func():
		var p := Painter.new(128, 128, Color("e4e4e4"), true)
		p.speckle(1400, ["a8a8a8", "ffffff", "c4c4c4", "8a8a8a"], 1, 2.5, 0.25, 0.7)
		return p.texture())

## Short hair streaks for the leg, tinted by the horse's colour (demo hairTex)
static func hair() -> Texture2D:
	return _cached("hair", func():
		var p := Painter.new(128, 256, Color("a8a8a8"), true)
		for i in 900:
			var c := Color(1, 1, 1) if randf() < 0.5 else Color(0, 0, 0)
			var x := randf_range(0, 128); var y := randf_range(-20, 256)
			p.stroke(PackedVector2Array([Vector2(x, y), Vector2(x + randf_range(-2, 2), y + randf_range(10, 26))]), randf_range(0.6, 1.6), c, 0.22)
		return p.texture())

## Ribbed red rubber for the starter pick's grip (demo gripTex)
static func grip() -> Texture2D:
	return _cached("grip", func():
		var p := Painter.new(64, 64, Color("8f2a22"), true)
		for i in 8: p.fill_rect(0, i * 8, 64, 3, Color8(40, 8, 6), 0.55)
		p.speckle(120, ["b8453a", "5a1610"], 1, 2, 0.3, 0.6)
		return p.texture())

## A soft round glow (lantern halo, glints). col is the colour at the middle. (demo glowTex)
static func glow(col: Color) -> Texture2D:
	return _cached("glow" + col.to_html(), func():
		var p := Painter.new(128, 128, Color(0, 0, 0, 0))
		var half := Color(col, 0.5)
		p.radial(64, 64, 0, 64, [[0.0, col], [0.25, half], [1.0, Color(0, 0, 0, 0)]])
		return p.texture())

## A soft white dot for the dust motes (demo softDot)
static func soft_dot() -> Texture2D:
	return _cached("softdot", func():
		var p := Painter.new(64, 64, Color(0, 0, 0, 0))
		p.radial(32, 32, 0, 32, [[0.0, Color(1, 1, 1, 1)], [0.4, Color(1, 1, 1, 0.5)], [1.0, Color(1, 1, 1, 0)]])
		return p.texture())
