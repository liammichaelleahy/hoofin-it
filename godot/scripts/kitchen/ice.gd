extends MeshInstance3D
## Ice: the ice cream inside the pint (or the shop's tub), as a bumpy surface you dig into.
##
## It's a grid of 112 x 112 heights seen from above. Scooping lowers the heights under the spoon.
## Colours come from the 3D spot that's showing, so the swirl's ribbon
## changes as you dig down; the mix-ins are
## real little models half sunk in it, that come away on the spoon. You eat it in three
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
	"carton": Color("e6dcc6"), "van": Color("fdf0d2"), "vanDeep": Color("eccb8e"), "fleck": Color("8d6a4a"),
	"caramel": Color("c9762a"),
	# the other swirls (Liam, Dec 13)
	"choc": Color("3f1e10"), "saltCaramel": Color("b06a22"), "salt": Color("fbf6ec"),
}
# the ribbon for each swirl level, and the pieces for each crunch and special level
const SWIRL_COL := ["choc", "caramel", "saltCaramel"]
const CRUNCH_KIND := ["brittle", "honey", "toffee"]
const SPECIAL_KIND := ["dough", "mallow", "brownie"]
## The model for each kind of mix-in (blender/kitchen's "mixins"); two of them come in white and pink
const PIECE := {"brittle": ["mix_brittle"], "honey": ["mix_honey"], "toffee": ["mix_toffee"], "dough": ["mix_dough"],
	"mallow": ["mix_mallow", "mix_mallow2"], "brownie": ["mix_brownie"]}
## Thin ones, modelled standing up: they're laid over, tipped a little, so you see their faces
const THIN := ["brittle", "honey", "toffee"]
const Pix = preload("res://scripts/look/pix.gd")
## Soft mix-ins squish on the spoon; the rest crunch (scooper.gd)
const SOFT := ["dough", "mallow", "brownie"]

var h := PackedFloat32Array()      # height of each grid point
var gx := PackedFloat32Array()     # where each grid point sits (before squeezing in at the wall)
var gz := PackedFloat32Array()
var used := PackedByteArray()      # 1 if the point is part of the surface
var vol0 := 0.0                    # how much ice there was (sum of heights)
var vol := 0.0                     # how much is left
var over := PackedFloat32Array()   # how high the mix-ins still in the ice reach over each grid point (-9 = none), for the spoon
var blobs := []                    # the mix-ins in the ice (node: its model)
var seeds := [0.0, 0.0]
var active := false                # a scoop is happening
var contact := 0.0                 # height where the spoon went in
var floor_y := IBOT                # this scoop's floor
var scoop_vol := 0.0               # how much is on the spoon
var last = null                    # last spoon spot [x, z]
var cell_a := 0.0                  # area of one grid square
var done := false

var _kit: Node3D                   # the mix-ins' models, kept to copy from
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

## Fill the pint: a fresh, slightly wavy surface with new mix-ins (demo: makeIce)
func make_ice() -> void:
	seeds = [randf_range(0, 6), randf_range(0, 6)]
	for b in blobs:
		if b.node: b.node.queue_free()
	blobs = []
	# a plain vanilla bean pint, plus the newest mix-in of each line you've added (Liam, Dec 13)
	if Game.mix.crunch > 0: _add_pieces(CRUNCH_KIND[Game.mix.crunch - 1], [5, 4, 4], 0.029, 0.034)
	if Game.mix.special > 0: _add_pieces(SPECIAL_KIND[Game.mix.special - 1], [4, 4, 4], 0.025, 0.030)
	_map_blobs()
	_map_tops()
	vol0 = 0.0
	for k in IM * IM:
		h[k] = ITOP + sin(gx[k] * 40 + seeds[0]) * cos(gz[k] * 36 + seeds[1]) * 0.005 - Vector2(gx[k], gz[k]).length() * 0.02
		if used[k]:
			_vert(k)
			vol0 += h[k] - IBOT
	vol = vol0; done = false; active = false
	flush()

## Real pieces, half sunk in the ice (Liam, Dec 26: "they should feel like real items in the mix"). counts: how
## many poke out of the top when you lift the lid, and out of the floor of the first and second scoops' layers.
func _add_pieces(kind: String, counts: Array, r0: float, r1: float) -> void:
	for layer in 3:
		var y0: float = [ITOP, FLOORS[0], FLOORS[1]][layer]
		for i in counts[layer]:
			var r := randf_range(r0, r1)
			# the roomiest of a few random spots, so they don't sit in each other
			var best := Vector2.ZERO; var room := -1.0
			for t in 24:
				var a := randf_range(0, TAU)
				var q := Vector2(cos(a), sin(a)) * sqrt(randf()) * (minf(0.139, r_edge(y0 - r) - 0.004) - r * 1.12)
				var gap := 1.0
				for b in blobs:
					if b.node and absf(b.y - y0) < 0.04: gap = minf(gap, q.distance_to(Vector2(b.x, b.z)) - b.r)
				if gap > room: room = gap; best = q
			var thin: bool = kind in THIN
			var up := randf_range(-0.05, 0.22) if thin else randf_range(-0.05, 0.3)       # how much of it stands clear
			var b := {"kind": kind, "x": best.x, "z": best.y, "y": y0 - best.length() * 0.02 + r * up, "r": r, "found": false}
			b.node = piece(kind)
			add_child(b.node)
			var tip := randf_range(0.18, 0.62)
			var turn := Basis(Vector3.UP, randf_range(0, TAU))
			b.node.basis = (turn * (Basis(Vector3.RIGHT, -PI / 2 + tip) * Basis(Vector3.BACK, randf_range(-PI, PI)) if thin \
				else Basis(Vector3.RIGHT, tip))).scaled(Vector3.ONE * r / 0.030)
			b.node.position = Vector3(b.x, b.y, b.z)
			blobs.append(b)

## A new copy of a mix-in's model, about 6 cm across
func piece(kind: String) -> MeshInstance3D:
	if _kit == null:
		_kit = load("res://models/kitchen_mixins.glb").instantiate()
		Pix.paint_model(_kit, 4.6, {"rough": 0.5, "spec": 0.45})
	var n: MeshInstance3D = _kit.find_child(PIECE[kind].pick_random(), true, false).duplicate()
	n.owner = null
	return n

func _exit_tree() -> void:
	if _kit: _kit.free(); _kit = null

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
	# the swirl line's ribbon: chocolate, caramel, or salt lick caramel with flakes of salt
	var sw := absf(sin(x * 26 + z * 9 - y * 30 + seeds[1] + wob))
	if Game.mix.swirl > 0 and sw < 0.30:
		c = COL[SWIRL_COL[Game.mix.swirl - 1]]
		if sw > 0.21: c = c.lerp(COL.van, 0.3)
		elif sw < 0.07: c = c.lightened(0.10)
		if Game.mix.swirl == 3 and hash3(roundf(x * 300), roundf(y * 300), roundf(z * 300)) < 0.12: c = COL.salt
	var shade := 1.0
	for bl in _near[clampi(int((z + R) / (2 * R) * 8), 0, 7) * 8 + clampi(int((x + R) / (2 * R) * 8), 0, 7)]:
		var dx: float = x - bl.x; var dy: float = y - bl.y; var dz: float = z - bl.z; var r: float = bl.r
		if bl.node:
			# the ice dips into shadow where a piece goes in
			if not bl.found and absf(dy) < r * 1.2:
				var q := Vector2(dx, dz).length() / r
				if bl.kind == "toffee": q = maxf(q, 1.25 - q)       # (a horseshoe has a hole in it)
				shade = minf(shade, lerpf(0.72, 1.0, smoothstep(0.75, 1.2, q)))
	if c == van and hash3(x, y, z) < 0.005: c = COL.fleck      # a vanilla bean fleck
	return Color(c.r * shade, c.g * shade * (0.9 + 0.1 * shade), c.b * shade * (0.8 + 0.2 * shade))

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
## Work out how high each mix-in reaches over each grid point, from its model's real shape
func _map_tops() -> void:
	var step := 2 * R / (IM - 1)
	for b in blobs:
		var tops := {}
		b.tops = tops
		if b.node == null: continue
		var f: PackedVector3Array = b.node.mesh.get_faces()
		var tr: Transform3D = b.node.transform
		for t in range(0, f.size(), 3):
			var p := tr * f[t]; var q := tr * f[t + 1]; var s := tr * f[t + 2]
			var det := (q.z - s.z) * (p.x - s.x) + (s.x - q.x) * (p.z - s.z)
			for v in [p, q, s]:                      # its corners, then every grid point under it
				var k := clampi(roundi((v.z + R) / step), 0, IM - 1) * IM + clampi(roundi((v.x + R) / step), 0, IM - 1)
				tops[k] = maxf(tops.get(k, -9.0), v.y)
			if absf(det) < 1e-9: continue
			for j in range(maxi(0, ceili((minf(p.z, minf(q.z, s.z)) + R) / step)), mini(IM - 1, floori((maxf(p.z, maxf(q.z, s.z)) + R) / step)) + 1):
				for i in range(maxi(0, ceili((minf(p.x, minf(q.x, s.x)) + R) / step)), mini(IM - 1, floori((maxf(p.x, maxf(q.x, s.x)) + R) / step)) + 1):
					var x := i * step - R; var z := j * step - R
					var a := ((q.z - s.z) * (x - s.x) + (s.x - q.x) * (z - s.z)) / det
					var c := ((s.z - p.z) * (x - s.x) + (p.x - s.x) * (z - s.z)) / det
					if a < 0.0 or c < 0.0 or a + c > 1.0: continue
					tops[j * IM + i] = maxf(tops.get(j * IM + i, -9.0), a * p.y + c * q.y + (1 - a - c) * s.y)
	_stack_tops()

func _stack_tops() -> void:
	over.resize(IM * IM)
	over.fill(-9.0)
	for b in blobs:
		if b.found: continue
		for k in b.tops: over[k] = maxf(over[k], b.tops[k])

## The top of whatever is at (x, z): the ice, or a mix-in standing out of it
func top_at(x: float, z: float) -> float:
	var fi := clampf((x + R) / (2 * R) * (IM - 1), 0, IM - 1.001)
	var fj := clampf((z + R) / (2 * R) * (IM - 1), 0, IM - 1.001)
	var i := int(fi); var j := int(fj); var u := fi - i; var v := fj - j
	var k := j * IM + i
	var ice := lerpf(lerpf(h[k], h[k + 1], u), lerpf(h[k + IM], h[k + IM + 1], u), v)
	return maxf(ice, maxf(maxf(over[k], over[k + 1]), maxf(over[k + IM], over[k + IM + 1])))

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
			# a piece comes away once the ice is dug from under it
			if b.found or b.node == null or height_at(b.x, b.z) > b.y - b.r * 0.3: continue
			b.found = true
			b.node.visible = false
			found.append(b.kind)
		if found.size() > 0: _stack_tops()
	return {"removed": rem, "found": found}

## How full the spoon is, 0 to 1
func fullness() -> float:
	return clampf(scoop_vol / SCOOP_CAP, 0.0, 1.0)

## The colour of the swirl running through the ice, or null for none (for the ice cream on the spoon)
func swirl_colour():
	return COL[SWIRL_COL[Game.mix.swirl - 1]] if Game.mix.swirl > 0 else null

## The last smears melt off the bottom: t goes 0 -> 1 (demo: finishPint's tween)
func melt(start: PackedFloat32Array, t: float) -> void:
	for b in blobs:
		if b.node and not b.found: b.node.position.y = lerpf(b.y, IBOT - b.r * 1.5, t)
	for k in IM * IM:
		if not used[k]: continue
		h[k] = start[k] + (IBOT - start[k]) * t
		_vert(k)
