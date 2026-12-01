extends Node3D
## One hoof: the wall, a bit of leg, and the sole as a live height field.
##
## Every point on the sole holds a stack of mud layers (dry crust, packed mud,
## wet muck). One stroke of the pick takes one layer off whatever it passes over.
## Ported from the HTML demo (buildHoof, buildHeightmap, setupMud, scrapeAt).
##
## The hoof is drawn in the demo's 300 x 300 "drawing space" (y pointing down),
## then shrunk into 3D. In 3D the sole faces +z, toward the camera.

const N := 120               # the sole is an N x N grid of points
const HS := 0.95             # how big the hoof is in 3D
const LAYER_H := 0.0135      # thickness of one mud layer
const DEPTH := 0.26          # how deep the wall is

# Outlines as drawing commands: M = move, L = line, C = curve (two handles, then the end point)
const OUTER := [["M",150,28],["C",232,28,272,96,270,168],["C",268,222,246,262,214,274],["C",206,252,194,236,172,232],["L",128,232],["C",106,236,94,252,86,274],["C",54,262,32,222,30,168],["C",28,96,68,28,150,28]]
const INNER := [["M",150,46],["C",220,46,252,104,251,166],["C",250,210,234,240,212,252],["C",202,236,190,224,170,219],["L",130,219],["C",110,224,98,236,88,252],["C",66,240,50,210,49,166],["C",48,104,80,46,150,46]]
const FROG := [["M",150,112],["C",162,142,184,188,190,214],["C",176,222,164,218,158,208],["L",150,194],["L",142,208],["C",136,218,124,222,110,214],["C",116,188,138,142,150,112]]

# Colors (same as the demo)
const COL := {
	"crust": Color("64574a"), "packed": Color("45301c"), "muck": Color("24180e"),
	"straw": Color("c9a55a"), "pebble": Color("7d766c"),
	"sole": Color("dcbd8f"), "edge": Color("eedfb8"), "frog": Color("9a7350"), "wall": Color("6e5034"),
}

var z0 := 0.0                # height of the top of the wall; the sole sits around here

# Per-point data for the sole grid (index k = j*N + i)
var inside := PackedByteArray()    # 1 if the point is on the sole
var frog := PackedByteArray()      # 1 if it's on the frog (the V in the middle)
var edge := PackedByteArray()      # 1 if it's near the wall
var layers := PackedByteArray()    # mud layers left: 3 crust, 2 packed, 1 muck, 0 clean
var base := PackedFloat32Array()   # the shape of the bare sole (cupped, with grooves by the frog)
var thick := PackedFloat32Array()  # how thick each mud layer is here
var jit := PackedFloat32Array()    # tiny brightness wobble so it doesn't look flat
var straw := PackedByteArray()     # 1 = a bit of straw, 2 = a pebble
var stroke := PackedInt32Array()   # last stroke that touched this point (one layer per stroke)
var seed3 := [0.0, 0.0, 0.0]

var mud0 := 0                # mud points at the start
var mud := 0                 # mud points left

var _pos := PackedVector3Array()
var _nrm := PackedVector3Array()
var _col := PackedColorArray()
var _idx := PackedInt32Array()
var _uv := PackedVector2Array()
var _mesh := ArrayMesh.new()
var _dirty := false
var _inner_pts := PackedVector2Array()
var _frog_pts := PackedVector2Array()


func _ready() -> void:
	_build_wall()
	_build_leg()
	_build_heightmap()
	setup_mud()
	rotation = Vector3(0.22, -0.12, 0.0)


# ---------- turning drawing-space points into 3D ----------

func T(x: float, y: float) -> Vector2:
	return Vector2((x - 150.0) / 300.0 * HS, -(y - 150.0) / 300.0 * HS)

func vpx(i: int) -> float: return 30.0 + float(i) / (N - 1) * 240.0
func vpy(j: int) -> float: return 28.0 + float(j) / (N - 1) * 246.0

## Turns drawing commands into a list of points (in drawing space)
func outline(cmds: Array, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cur := Vector2.ZERO
	for c in cmds:
		if c[0] == "M":
			cur = Vector2(c[1], c[2])
			pts.append(cur)
		elif c[0] == "L":
			var e := Vector2(c[1], c[2])
			for s in range(1, steps + 1):
				pts.append(cur.lerp(e, float(s) / steps))
			cur = e
		else:
			var a := Vector2(c[1], c[2])
			var b := Vector2(c[3], c[4])
			var e2 := Vector2(c[5], c[6])
			for s in range(1, steps + 1):
				pts.append(cur.bezier_interpolate(a, b, e2, float(s) / steps))
			cur = e2
	pts.remove_at(pts.size() - 1)   # the last point is the same as the first
	return pts

## A little smooth randomness, the same formula as the demo
func noise(x: float, y: float, s: Array) -> float:
	return (sin(x * 0.09 + s[0]) * sin(y * 0.11 + s[1]) + 0.5 * sin(x * 0.23 + y * 0.19 + s[2]) + 0.25 * sin(x * 0.5 - y * 0.43 + s[0] * 2.1)) / 1.75


# ---------- the wall ----------

func _build_wall() -> void:
	z0 = DEPTH + 0.016
	var o := outline(OUTER, 10)
	var inn := outline(INNER, 10)   # same number of points as the outer, so they pair up
	var center := Vector2.ZERO
	for p in o: center += p
	center /= o.size()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := o.size()
	for i in n:
		var i2 := (i + 1) % n
		var a := T(o[i].x, o[i].y); var b := T(o[i2].x, o[i2].y)
		var c := T(inn[i].x, inn[i].y); var d := T(inn[i2].x, inn[i2].y)
		# top of the wall (the ring you see around the sole)
		st.set_normal(Vector3.BACK)
		for p in [a, c, b, b, c, d]:
			st.add_vertex(Vector3(p.x, p.y, z0))
		# the outside of the wall, going back toward the leg
		var out_a := Vector3(o[i].x - center.x, -(o[i].y - center.y), 0).normalized()
		var out_b := Vector3(o[i2].x - center.x, -(o[i2].y - center.y), 0).normalized()
		for v in [[a, z0, out_a], [a, 0.0, out_a], [b, z0, out_b], [b, z0, out_b], [a, 0.0, out_a], [b, 0.0, out_b]]:
			st.set_normal(v[2])
			st.add_vertex(Vector3(v[0].x, v[0].y, v[1]))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("5a4029")
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := MeshInstance3D.new()
	wall.mesh = st.commit()
	wall.material_override = mat
	add_child(wall)


# ---------- a bit of leg above the hoof ----------

func _build_leg() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b5703f").darkened(0.45)    # Buttercup's chestnut, darkened like the demo's hair texture
	mat.roughness = 0.95
	var coronet := _cyl(0.3, 0.38, 0.12, mat)
	coronet.rotation.x = PI / 2; coronet.position = Vector3(0, 0.02, -0.03)
	var leg := _cyl(0.2, 0.27, 2.3, mat)
	leg.rotation.x = -PI / 4; leg.position = Vector3(0, 0.82, -0.86)
	var fet := MeshInstance3D.new()
	var sph := SphereMesh.new(); sph.radius = 0.235; sph.height = 0.47
	fet.mesh = sph; fet.material_override = mat
	fet.scale = Vector3(1, 1.2, 0.95); fet.position = Vector3(0, 0.5, -0.56)
	add_child(fet)

func _cyl(r_top: float, r_bottom: float, h: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new(); c.top_radius = r_top; c.bottom_radius = r_bottom; c.height = h
	m.mesh = c; m.material_override = mat
	add_child(m)
	return m


# ---------- the sole as a height field ----------

func _build_heightmap() -> void:
	var n := N * N
	inside.resize(n); frog.resize(n); edge.resize(n); layers.resize(n); straw.resize(n)
	base.resize(n); thick.resize(n); jit.resize(n); stroke.resize(n)
	_pos.resize(n); _nrm.resize(n); _col.resize(n); _uv.resize(n)
	_inner_pts = outline(INNER, 10)
	_frog_pts = outline(FROG, 10)

	for j in N:
		for i in N:
			var k := j * N + i
			var px := vpx(i); var py := vpy(j)
			var p := T(px, py)
			_pos[k] = Vector3(p.x, p.y, -0.012)
			_nrm[k] = Vector3.BACK
			_uv[k] = Vector2(float(i) / (N - 1), float(j) / (N - 1))
			var ins := Geometry2D.is_point_in_polygon(Vector2(px, py), _inner_pts)
			inside[k] = 1 if ins else 0
			frog[k] = 1 if ins and Geometry2D.is_point_in_polygon(Vector2(px, py), _frog_pts) else 0

	# points within 4 steps of the wall count as "edge"
	for j in N:
		for i in N:
			var k := j * N + i
			if not inside[k]: continue
			var near_wall := false
			for dj in range(-4, 5):
				for di in range(-4, 5):
					var ii := i + di; var jj := j + dj
					if ii < 0 or jj < 0 or ii >= N or jj >= N: continue
					if not inside[jj * N + ii]: near_wall = true
			edge[k] = 1 if near_wall else 0

	# real hoof depth: a cupped sole that falls into deep grooves either side of the frog,
	# a frog that rises out of them, and a cleft down the middle of the frog
	var to_frog := _steps_from(func(k): return frog[k] == 1)
	var in_frog := _steps_from(func(k): return frog[k] == 0)
	for j in N:
		for i in N:
			var k := j * N + i
			if not inside[k]: continue
			var px := vpx(i); var py := vpy(j)
			var dx := (px - 150.0) / 104.0; var dy := (py - 142.0) / 112.0
			var b := -0.03 * (1.0 - minf(1.0, dx * dx + dy * dy))
			if frog[k]:
				var e := minf(1.0, in_frog[k] / 5.0)
				b = b - 0.03 + 0.036 * sqrt(e)
				if absf(px - 150.0) < 4.0 and py > 175.0:
					b -= 0.016 * (1.0 - absf(px - 150.0) / 4.0)
			else:
				var g := to_frog[k]
				b -= 0.034 * maxf(0.0, 1.0 - g / 5.0) + 0.012 * maxf(0.0, 1.0 - g / 18.0)
			base[k] = b

	for y in N - 1:
		for x in N - 1:
			var a := y * N + x; var bq := a + 1; var c := a + N; var d := c + 1
			if inside[a] or inside[bq] or inside[c] or inside[d]:
				_idx.append_array([a, bq, c, bq, d, c])

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = mat
	mi.position.z = z0
	add_child(mi)

## How many grid steps each point is from the nearest point where seed_fn is true
func _steps_from(seed_fn: Callable) -> PackedFloat32Array:
	var d := PackedFloat32Array(); d.resize(N * N); d.fill(1e9)
	var q := PackedInt32Array()
	for k in N * N:
		if seed_fn.call(k): d[k] = 0; q.append(k)
	var h := 0
	while h < q.size():
		var k2 := q[h]; h += 1
		var x := k2 % N; var y := k2 / N
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var xx: int = x + o.x; var yy: int = y + o.y
			if xx < 0 or yy < 0 or xx >= N or yy >= N: continue
			var kk := yy * N + xx
			if d[kk] > d[k2] + 1: d[kk] = d[k2] + 1; q.append(kk)
	return d


## Fresh mud on the hoof: blobs of crust over packed mud over muck, with straw and pebbles
func setup_mud() -> void:
	seed3 = [randf_range(0, 6), randf_range(0, 6), randf_range(0, 6)]
	var spots := [[95,112],[205,115],[150,80],[118,168],[184,170],[150,206],[98,200],[204,202],[150,145],[78,158],[224,158],[130,118],[172,122]]
	var blobs := []
	for s in spots:
		if randf() < 0.8: blobs.append([s[0] + randf_range(-10, 10), s[1] + randf_range(-10, 10), randf_range(26, 46)])
	blobs.append([150, 192, 36])
	mud0 = 0
	for j in N:
		for i in N:
			var k := j * N + i
			stroke[k] = -1
			jit[k] = randf_range(0.9, 1.06)
			if not inside[k]:
				layers[k] = 0
				continue
			var px := vpx(i); var py := vpy(j); var f := 0.0
			for b in blobs:
				f = maxf(f, 1.0 - Vector2(px - b[0], py - b[1]).length() / b[2])
			var t := f + noise(px, py, seed3) * 0.2
			var L := 3 if t > 0.6 else (2 if t > 0.3 else (1 if t > 0.03 else 0))
			if frog[k] and py > 168: L = maxi(L, 2)
			layers[k] = L
			if L > 0: mud0 += 1
			thick[k] = LAYER_H * (1.0 + 0.35 * noise(px * 1.7, py * 1.7, seed3))
			var r := randf()
			straw[k] = 1 if (L > 0 and r < 0.045) else (2 if (L > 0 and r < 0.065) else 0)
	mud = mud0
	for k in N * N: _look(k)
	_dirty = true


## Height and color of one point, from its mud layers
func _look(k: int) -> void:
	var c: Color
	var z: float
	if not inside[k]:
		z = -0.012; c = COL.wall
	else:
		var L := layers[k]
		z = base[k]
		if L > 0:
			var i := k % N; var j := k / N
			z += L * thick[k] + noise(vpx(i) * 3, vpy(j) * 3, seed3) * 0.0018 * L
			c = COL.crust if L >= 3 else (COL.packed if L == 2 else COL.muck)
			if straw[k] == 1: c = COL.straw
			elif straw[k] == 2: c = COL.pebble
		else:
			c = COL.frog if frog[k] else (COL.edge if edge[k] else COL.sole)
	var jt := jit[k] * (maxf(0.62, 1.0 + base[k] * 5.5) if inside[k] else 1.0)
	var v := _pos[k]; v.z = z; _pos[k] = v
	_col[k] = Color(c.r * jt, c.g * jt, c.b * jt)


func _process(_dt: float) -> void:
	if _dirty: _flush()

## Rebuild the sole mesh after scraping (at most once a frame)
func _flush() -> void:
	_dirty = false
	var sx := 240.0 / (N - 1) / 300.0 * HS     # 3D distance between grid points, across
	var sy := -246.0 / (N - 1) / 300.0 * HS    # ... and down (negative: drawing y points down)
	for j in range(1, N - 1):
		for i in range(1, N - 1):
			var k := j * N + i
			if not inside[k] and not inside[k - 1] and not inside[k + 1] and not inside[k - N] and not inside[k + N]: continue
			var gx := (_pos[k + 1].z - _pos[k - 1].z) / (2.0 * sx)
			var gy := (_pos[k + N].z - _pos[k - N].z) / (2.0 * sy)
			_nrm[k] = Vector3(-gx, -gy, 1.0).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pos
	arrays[Mesh.ARRAY_NORMAL] = _nrm
	arrays[Mesh.ARRAY_COLOR] = _col
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _idx
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


# ---------- scraping ----------

## Where a camera ray lands on the sole. Returns {} if it misses,
## or {ci, cj (grid position), point (3D, world space)}.
func hit(ray_from: Vector3, ray_dir: Vector3) -> Dictionary:
	var inv := global_transform.affine_inverse()
	var lf: Vector3 = inv * ray_from
	var ld: Vector3 = (inv.basis * ray_dir).normalized()
	if absf(ld.z) < 1e-5: return {}
	var t := (z0 - 0.02 - lf.z) / ld.z
	if t < 0: return {}
	var p := lf + ld * t
	var px := p.x / HS * 300.0 + 150.0
	var py := -p.y / HS * 300.0 + 150.0
	var ci := (px - 30.0) / 240.0 * (N - 1)
	var cj := (py - 28.0) / 246.0 * (N - 1)
	var i := roundi(ci); var j := roundi(cj)
	if i < 0 or j < 0 or i >= N or j >= N or not inside[j * N + i]: return {}
	var local := Vector3(p.x, p.y, z0 + _pos[j * N + i].z)
	return {"ci": ci, "cj": cj, "point": global_transform * local}

## One step of the pick at grid position (ci, cj). Each point loses at most one layer per stroke.
func scrape_at(ci: float, cj: float, r: float, stroke_id: int, out: Dictionary) -> void:
	var r2 := r * r
	for j in range(maxi(0, floori(cj - r)), mini(N - 1, ceili(cj + r)) + 1):
		for i in range(maxi(0, floori(ci - r)), mini(N - 1, ceili(ci + r)) + 1):
			var k := j * N + i
			if not inside[k] or stroke[k] == stroke_id: continue
			var d2 := (i - ci) * (i - ci) + (j - cj) * (j - cj)
			if d2 > r2: continue
			if d2 > r2 * 0.55 and randf() < 0.45: continue   # ragged, chunky edges
			if layers[k] == 0: continue                      # clean sole (paring it comes in step 2)
			stroke[k] = stroke_id
			var L := layers[k]
			out["mud"] += 1
			out["layer"] = "crust" if L >= 3 else ("packed" if L == 2 else "muck")
			layers[k] = L - 1
			if L == 1: mud -= 1
			_look(k)
	_dirty = true

## The pick dragged from one grid point to another
func scrape_seg(i0: float, j0: float, i1: float, j1: float, r: float, stroke_id: int) -> Dictionary:
	var out := {"mud": 0, "layer": ""}
	var steps := maxi(1, ceili(Vector2(i1 - i0, j1 - j0).length() / 2.0))
	for s in steps + 1:
		var t := float(s) / steps
		scrape_at(lerpf(i0, i1, t), lerpf(j0, j1, t), r, stroke_id, out)
	return out

func clean_fraction() -> float:
	return 1.0 - float(mud) / mud0 if mud0 > 0 else 1.0
