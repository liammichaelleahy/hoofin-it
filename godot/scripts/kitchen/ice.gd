extends MeshInstance3D
## Ice: the ice cream inside the pint (or the shop's tub), as a bumpy surface you dig into.
##
## It's a grid of 112 x 112 heights seen from above. Scooping lowers the heights under the spoon.
## Colours come from the 3D spot that's showing, so the fudge ribbon, caramel and the mix-ins
## (cookie dough, honeycomb, marshmallow horseshoes) change as you dig down. You eat it in three
## layers: one scoop only goes down to the next layer's floor.
##
## Ported from the demo's buildIce, iceColor, iceVert, makeIce, cutAt and scoopTo.
## Put it inside the pint (its centre is the pint's centre). The scene handles the spoon, the
## scoop on the spoon and the sounds; this file only does the ice.

const IM := 112                   # grid points across
const R := 0.147                  # radius of the grid
const ITOP := 0.128               # height of a full pint's surface
const IBOT := -0.132              # the bottom
const WALL_BOT := -0.139
const WALL_TOP := 0.147
const SCOOP_R := 0.085            # how wide the spoon digs
const SCOOP_D := 0.09             # how deep at the middle
const SCOOP_CAP := 0.0026         # a spoonful: the scoop ends by itself at this much
const FLOORS := [ITOP - (ITOP - IBOT) / 3.0, ITOP - 2.0 * (ITOP - IBOT) / 3.0, IBOT]   # the three layers

# colours (demo: ICOL)
const COL := {
	"carton": Color("e6dcc6"), "honeyEdge": Color("8a4a0e"), "honeyCell": Color("f6b844"), "marsh": Color("f7f1e8"),
	"marshPink": Color("f2c2cf"), "chipDark": Color("2a140a"), "doughLight": Color("ecc68a"), "van": Color("fdf0d2"),
	"vanDeep": Color("eccb8e"), "fleck": Color("8d6a4a"), "fudgeEdge": Color("7a4a30"), "caramelEdge": Color("e6b163"),
	"fudge": Color("4a2418"), "caramel": Color("c9762a"), "bean": Color("2e1a0f"), "chip": Color("2a140a"),
	"dough": Color("d6a562"), "honey": Color("e6a634"),
	# the full game's mix-ins (Liam, Dec 13)
	"choc": Color("3f1e10"), "saltCaramel": Color("b06a22"), "salt": Color("fbf6ec"),
	"brittle": Color("d99a3c"), "peanut": Color("ecd29c"), "toffee": Color("a8622a"), "toffeeEdge": Color("6e3a14"),
	"mallow": Color("fbf7ef"), "brownie": Color("3a2114"), "brownieCrumb": Color("5a3620"),
}
# the ribbon for each swirl level, and the chunks for each crunch and special level (full game)
const SWIRL_COL := ["choc", "caramel", "saltCaramel"]
const CRUNCH_KIND := ["brittle", "honey", "toffee"]
const SPECIAL_KIND := ["dough", "mallow", "brownie"]
## Soft mix-ins squish on the spoon; the rest crunch (scooper.gd)
const SOFT := ["marsh", "dough", "mallow", "brownie"]

var h := PackedFloat32Array()      # height of each grid point
var gx := PackedFloat32Array()     # where each grid point sits (before squeezing in at the wall)
var gz := PackedFloat32Array()
var used := PackedByteArray()      # 1 if the point is part of the surface
var vol0 := 0.0                    # how much ice there was (sum of heights)
var vol := 0.0                     # how much is left
var blobs := []                    # chocolate chips and mix-ins hidden in the ice
var seeds := [0.0, 0.0]
var active := false                # a scoop is happening
var contact := 0.0                 # height where the spoon went in
var floor_y := IBOT                # this scoop's floor
var scoop_vol := 0.0               # how much is on the spoon
var last = null                    # last spoon spot [x, z]
var cell_a := 0.0                  # area of one grid square
var done := false

var _pos := PackedVector3Array()
var _uv := PackedVector2Array()    # each point's own column and row (the shader looks its colour up by them)
var _look := PackedByteArray()     # each point's colour, r g b a: the ice's picture, one pixel a point
var _idx := PackedInt32Array()
var _dirty := false
var _bump := 0.0                   # how far the mix-in at the last ice_color() spot stands proud, 0..1
var _near := []                    # the mix-ins near each square of a coarse 8 x 8 map, so colouring is quick
var _swirl := FastNoiseLite.new()  # soft streaks and a wobble in the ribbons
var _grain := FastNoiseLite.new()  # the churned, icy texture
var _mat := ShaderMaterial.new()
var _look_img: ImageTexture
var _height_img: ImageTexture


## Build the grid (demo: buildIce)
func _ready() -> void:
	var n := IM * IM
	h.resize(n); gx.resize(n); gz.resize(n); used.resize(n)
	_pos.resize(n); _uv.resize(n); _look.resize(n * 4); _look.fill(255)
	_swirl.frequency = 9.0; _grain.frequency = 34.0; _grain.fractal_octaves = 2
	for j in IM:
		for i in IM:
			var k := j * IM + i
			gx[k] = -R + 2 * R * i / (IM - 1)
			gz[k] = -R + 2 * R * j / (IM - 1)
			_uv[k] = Vector2(i, j)
	for y in IM - 1:
		for x in IM - 1:
			var a := y * IM + x; var b := a + 1; var c := a + IM; var d := c + 1
			var any := false
			for q in [a, b, c, d]:
				if Vector2(gx[q], gz[q]).length() <= R: any = true
			if any:
				# (three.js order a,c,b / b,c,d, flipped for Godot)
				_idx.append_array([a, b, c, b, d, c])
				used[a] = 1; used[b] = 1; used[c] = 1; used[d] = 1
	cell_a = (2 * R / (IM - 1)) * (2 * R / (IM - 1))
	mesh = ArrayMesh.new()
	_mat.shader = preload("res://look/ice.gdshader")
	_mat.set_shader_parameter("points", IM)
	_mat.set_shader_parameter("spacing", 2 * R / (IM - 1))
	_mat.set_shader_parameter("bottom", IBOT)
	material_override = _mat
	make_ice()

func _process(_dt: float) -> void:
	if _dirty: flush()

## Fill the pint: a fresh, slightly wavy surface with new chips and mix-ins (demo: makeIce)
func make_ice() -> void:
	seeds = [randf_range(0, 6), randf_range(0, 6)]
	blobs = []
	if Game.mode == "full":
		# a plain vanilla bean pint, plus the newest mix-in of each line you've added (Liam, Dec 13)
		if Game.mix.crunch > 0: _add_blobs(CRUNCH_KIND[Game.mix.crunch - 1], 13, 0.024, 0.032)
		if Game.mix.special > 0: _add_blobs(SPECIAL_KIND[Game.mix.special - 1], 13, 0.024, 0.032)
	else:
		_add_blobs("chip", 26, 0.008, 0.012)
		if Game.up.get("dough", false): _add_blobs("dough", 9, 0.026, 0.034)
		if Game.up.get("honey", false): _add_blobs("honey", 7, 0.026, 0.032)
		if Game.up.get("marsh", false): _add_blobs("marsh", 7, 0.022, 0.028)
	_map_blobs()
	vol0 = 0.0
	for k in IM * IM:
		h[k] = ITOP + sin(gx[k] * 40 + seeds[0]) * cos(gz[k] * 36 + seeds[1]) * 0.005 - Vector2(gx[k], gz[k]).length() * 0.02
		if used[k]:
			_vert(k)
			vol0 += h[k] - IBOT
	vol = vol0; done = false; active = false
	flush()

func _add_blobs(kind: String, n: int, r0: float, r1: float) -> void:
	for i in n:
		var a := randf_range(0, TAU); var r := sqrt(randf()) * 0.11
		blobs.append({"kind": kind, "x": cos(a) * r, "z": sin(a) * r, "y": randf_range(IBOT + 0.03, ITOP - 0.015),
			"r": randf_range(r0, r1), "rot": randf_range(0, TAU), "pink": randf() < 0.5, "found": false})

## Note which mix-ins could show in each square of an 8 x 8 map of the pint
func _map_blobs() -> void:
	_near.clear()
	for q in 64: _near.append([])
	var w := 2 * R / 8.0
	for b in blobs:
		var e: float = b.r * 1.3
		for j in range(maxi(0, int((b.z - e + R) / w)), mini(7, int((b.z + e + R) / w)) + 1):
			for i in range(maxi(0, int((b.x - e + R) / w)), mini(7, int((b.x + e + R) / w)) + 1):
				_near[j * 8 + i].append(b)

## How far out the ice reaches at height y (the carton is a little wider at the top)
func r_edge(y: float) -> float:
	return 0.128 + (y - WALL_BOT) / (WALL_TOP - WALL_BOT) * (0.147 - 0.128) - 0.002

static func hash3(x: float, y: float, z: float) -> float:
	var s := sin(x * 1271.1 + y * 3117.7 + z * 747.3) * 43758.5453
	return s - floorf(s)

## The colour of the ice at a 3D spot inside the pint (demo: iceColor)
func ice_color(x: float, y: float, z: float) -> Color:
	var wob := _swirl.get_noise_3d(x, y, z) * 1.6
	# vanilla with soft streaks through it, warmer in some and paler in others
	var c: Color = COL.vanDeep.lerp(COL.van, clampf(0.72 + wob * 0.55, 0.0, 1.0))
	var van := c
	_bump = 0.0
	if Game.mode == "full":
		# the swirl line's ribbon: chocolate, caramel, or salt lick caramel with flakes of salt
		var sw := absf(sin(x * 26 + z * 9 - y * 30 + seeds[1] + wob))
		if Game.mix.swirl > 0 and sw < 0.30:
			c = COL[SWIRL_COL[Game.mix.swirl - 1]]
			if sw > 0.21: c = c.lerp(COL.van, 0.3)
			elif sw < 0.07: c = c.lightened(0.10)
			if Game.mix.swirl == 3 and hash3(roundf(x * 300), roundf(y * 300), roundf(z * 300)) < 0.12: c = COL.salt
	else:
		var fd := absf(sin(z * 30 - x * 12 + y * 24 + seeds[0] + wob))
		if fd < 0.30: c = COL.fudgeEdge if fd > 0.21 else (COL.fudge.lightened(0.09) if fd < 0.07 else COL.fudge)
		var ca := absf(sin(x * 26 + z * 9 - y * 30 + seeds[1] + wob)) if Game.up.get("caramel", false) else 1.0
		if ca < 0.28: c = COL.caramelEdge if ca > 0.19 else (COL.caramel.lightened(0.14) if ca < 0.06 else COL.caramel)
	for bl in _near[clampi(int((z + R) / (2 * R) * 8), 0, 7) * 8 + clampi(int((x + R) / (2 * R) * 8), 0, 7)]:
		var dx: float = x - bl.x; var dy: float = y - bl.y; var dz: float = z - bl.z; var r: float = bl.r
		if absf(dx) > r * 1.3 or absf(dz) > r * 1.3 or absf(dy) > r * 1.3: continue
		var cr := cos(bl.rot); var sr := sin(bl.rot)
		var lx := dx * cr - dz * sr; var lz := dx * sr + dz * cr
		if bl.kind == "honey":
			# a blocky shard with a honeycomb cell pattern on every face
			if maxf(maxf(absf(lx), absf(dy) * 1.25), absf(lz)) < r * 0.8:
				var hx := lx / 0.0105
				var hz := lz / 0.0105 + fmod(floorf(hx), 2.0) * 0.5
				var fx := hx - floorf(hx); var fz := hz - floorf(hz)
				c = COL.honeyEdge if (fx < 0.22 or fz < 0.22 or absf(dy) > r * 0.62 or maxf(absf(lx), absf(lz)) > r * 0.66) else COL.honeyCell
				_bump = _dome(dx, dz, r)
				break
		elif bl.kind == "marsh":
			# a little marshmallow horseshoe lying flat
			var ring := Vector2(lx, lz).length(); var ang := atan2(lz, lx)
			if absf(ring - r * 0.7) < r * 0.32 and absf(dy) < r * 0.35 and absf(ang) > 0.65:
				c = COL.marshPink if bl.pink else COL.marsh
				_bump = _dome(dx, dz, r)
				break
		elif bl.kind == "brittle":
			# a thin flat shard of brittle with pale peanuts in it
			if maxf(absf(lx) * 0.8, absf(lz)) < r * 0.85 and absf(dy) < r * 0.35:
				var nut := hash3(roundf(lx * 160), roundf(dy * 160), roundf(lz * 160)) < 0.3
				c = COL.peanut if nut else COL.brittle
				_bump = _dome(dx, dz, r)
				break
		elif bl.kind == "toffee":
			# a little toffee horseshoe lying flat, darker at its edges
			var tr := Vector2(lx, lz).length(); var ta := atan2(lz, lx)
			var off := absf(tr - r * 0.7)
			if off < r * 0.3 and absf(dy) < r * 0.35 and absf(ta) > 0.7:
				c = COL.toffeeEdge if (off > r * 0.2 or absf(dy) > r * 0.25) else COL.toffee
				_bump = _dome(dx, dz, r)
				break
		elif bl.kind == "mallow":
			# a mini marshmallow: a soft little cylinder, white or pink
			if Vector2(lx, lz).length() < r * 0.6 and absf(dy) < r * 0.55:
				c = COL.marshPink if bl.pink else COL.mallow
				_bump = _dome(dx, dz, r)
				break
		elif bl.kind == "brownie":
			# a fudgy brownie cube with darker and lighter crumbs
			if maxf(maxf(absf(lx), absf(lz)), absf(dy)) < r * 0.7:
				var cr2 := hash3(roundf(x * 260), roundf(y * 260), roundf(z * 260))
				c = COL.chipDark if cr2 < 0.15 else (COL.brownieCrumb if cr2 < 0.35 else COL.brownie)
				_bump = _dome(dx, dz, r)
				break
		elif bl.kind == "dough":
			var lump: float = r * (0.85 + 0.2 * sin(lx * 400 + bl.rot * 3) * cos(lz * 380))
			if dx * dx + dy * dy * 1.6 + dz * dz < lump * lump:
				var hh := hash3(roundf(x * 230), roundf(y * 230), roundf(z * 230))
				c = COL.chipDark if hh < 0.07 else (COL.doughLight if hh < 0.4 else COL.dough)
				_bump = _dome(dx, dz, r)
				break
		elif dx * dx + dy * dy * 1.7 + dz * dz < r * r:
			c = COL[bl.kind]
			_bump = _dome(dx, dz, r)
			break
	if c == van and hash3(x, y, z) < 0.005: c = COL.fleck      # a vanilla bean fleck
	return c

## A mix-in's rounded top: 1 over its middle, falling away at its edge
static func _dome(dx: float, dz: float, r: float) -> float:
	return 0.35 + 0.65 * sqrt(maxf(0.0, 1.0 - (dx * dx + dz * dz) / (r * r)))

## Place one grid point and colour it (demo: iceVert)
func _vert(k: int) -> void:
	var y := h[k]
	var r := Vector2(gx[k], gz[k]).length()
	var re := r_edge(y)
	var s := re / r if r > re else 1.0
	var x := gx[k] * s; var z := gz[k] * s
	_pos[k] = Vector3(x, y, z)
	var c: Color = COL.carton if y <= IBOT + 0.0015 else ice_color(x, y, z)
	var shade := 0.95 + _grain.get_noise_3d(x, y * 2.0, z) * 0.10
	if absf(y - FLOORS[0]) < 0.003 or absf(y - FLOORS[1]) < 0.003: shade *= 0.95
	_look[k * 4] = clampi(int(c.r * shade * 255.0), 0, 255)
	_look[k * 4 + 1] = clampi(int(c.g * shade * 255.0), 0, 255)
	_look[k * 4 + 2] = clampi(int(c.b * shade * 255.0), 0, 255)
	_look[k * 4 + 3] = 0 if y <= IBOT + 0.0015 else int(_bump * 255.0)     # (only drawn: the ice's real height doesn't change)
	_dirty = true

## Send the changed surface to the screen (at most once a frame)
func flush() -> void:
	_dirty = false
	var li := Image.create_from_data(IM, IM, false, Image.FORMAT_RGBA8, _look)
	var hi := Image.create_from_data(IM, IM, false, Image.FORMAT_RF, h.to_byte_array())
	if _look_img:
		_look_img.update(li); _height_img.update(hi)
	else:
		_look_img = ImageTexture.create_from_image(li); _height_img = ImageTexture.create_from_image(hi)
		_mat.set_shader_parameter("look_tex", _look_img); _mat.set_shader_parameter("height_tex", _height_img)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pos
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _idx
	var am: ArrayMesh = mesh
	am.clear_surfaces()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


# ---------- scooping ----------

## Where a camera ray (world space) first touches the ice, in the pint's own space; null if it misses
func hit_local(from: Vector3, dir: Vector3):
	var inv := global_transform.affine_inverse()
	var o: Vector3 = inv * from
	var d: Vector3 = (inv.basis * dir).normalized()
	# the box around the pint: find where the ray is inside it
	var lo := Vector3(-0.16, IBOT - 0.01, -0.16); var hi := Vector3(0.16, WALL_TOP + 0.03, 0.16)
	var t0 := 0.0; var t1 := 100.0
	for a in 3:
		if absf(d[a]) < 1e-9:
			if o[a] < lo[a] or o[a] > hi[a]: return null
			continue
		var ta := (lo[a] - o[a]) / d[a]; var tb := (hi[a] - o[a]) / d[a]
		t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
	if t0 > t1: return null
	var steps := 160
	var prev := t0
	for s in steps + 1:
		var t := t0 + (t1 - t0) * s / steps
		if _below(o + d * t):
			# narrow it down between the last point above and this one
			var a := prev; var b := t
			for it in 10:
				var m := (a + b) / 2
				if _below(o + d * m): b = m
				else: a = m
			return o + d * b
		prev = t
	return null

func _below(p: Vector3) -> bool:
	if Vector2(p.x, p.z).length() > r_edge(p.y) + 0.004: return false
	return p.y <= height_at(p.x, p.z)

## The surface height at (x, z), blended between grid points
func height_at(x: float, z: float) -> float:
	var fi := clampf((x + R) / (2 * R) * (IM - 1), 0, IM - 1.001)
	var fj := clampf((z + R) / (2 * R) * (IM - 1), 0, IM - 1.001)
	var i := int(fi); var j := int(fj); var u := fi - i; var v := fj - j
	var k := j * IM + i
	return lerpf(lerpf(h[k], h[k + 1], u), lerpf(h[k + IM], h[k + IM + 1], u), v)

## The spoon goes in at local point lp (demo: startScoop, without the spoon itself)
func start_scoop(lp: Vector3) -> void:
	active = true; scoop_vol = 0.0; last = null; contact = lp.y + 0.004
	# a scoop only goes down one layer: the next floor below where the spoon went in
	floor_y = IBOT
	for f in FLOORS:
		if f < lp.y - 0.008:
			floor_y = f
			break

## Dig the spoon's bowl shape at (x, z) (demo: cutAt). Returns how much came out.
func _cut_at(x: float, z: float) -> float:
	var step := 2 * R / (IM - 1)
	var i0 := maxi(0, floori((x - SCOOP_R + R) / step)); var i1 := mini(IM - 1, ceili((x + SCOOP_R + R) / step))
	var j0 := maxi(0, floori((z - SCOOP_R + R) / step)); var j1 := mini(IM - 1, ceili((z + SCOOP_R + R) / step))
	var removed := 0.0
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * IM + i
			if not used[k]: continue
			var d := Vector2(_pos[k].x - x, _pos[k].z - z).length()
			if d >= SCOOP_R: continue
			var prof := sqrt(1 - d * d / (SCOOP_R * SCOOP_R))
			var yb := maxf(floor_y, contact - SCOOP_D * prof)
			if yb < h[k]:
				removed += h[k] - yb
				h[k] = yb
				_vert(k)
	return removed

## Drag the spoon to (x, z), digging all along the way (demo: scoopTo).
## Returns {"removed": amount, "found": [mix-in kinds dug up this time]}.
func scoop_to(x: float, z: float) -> Dictionary:
	var from: Array = last if last != null else [x, z]
	var len := Vector2(x - from[0], z - from[1]).length()
	var steps := maxi(1, ceili(len / 0.012))
	var rem := 0.0
	for s in range(1, steps + 1):
		rem += _cut_at(from[0] + (x - from[0]) * s / steps, from[1] + (z - from[1]) * s / steps)
	last = [x, z]
	var found := []
	if rem > 0:
		vol -= rem
		scoop_vol += rem * cell_a
		for b in blobs:
			if b.found or b.kind == "chip": continue
			if Vector2(b.x - x, b.z - z).length() < SCOOP_R * 0.8 and b.y > maxf(floor_y, contact - SCOOP_D):
				b.found = true
				found.append(b.kind)
	return {"removed": rem, "found": found}

## Size of the ball of ice on the spoon
func ball_radius() -> float:
	return pow(scoop_vol * 3.0 / (4.0 * PI), 1.0 / 3.0) * 0.85

## The last smears melt off the bottom: t goes 0 -> 1 (demo: finishPint's tween)
func melt(start: PackedFloat32Array, t: float) -> void:
	for k in IM * IM:
		if not used[k]: continue
		h[k] = start[k] + (IBOT - start[k]) * t
		_vert(k)
