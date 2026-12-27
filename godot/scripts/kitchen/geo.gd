extends RefCounted
## Geo: shape and material helpers for the kitchen and the ending.
##
## The demo built everything out of three.js shapes (boxes, cylinders, spheres, tori, lathes...).
## These functions make the same shapes with the SAME sizes, facing and texture layout, so the
## numbers from index.html can be copied over as they are. Use it like:
##     const Geo = preload("res://scripts/kitchen/geo.gd")
##     var m := Geo.mesh(Geo.cyl(0.15, 0.13, 0.3, 32, true), Geo.lam(Color("e8dcc4")))
##
## One thing to know: three.js and Godot disagree on which way round a triangle's corners go for its
## front side, so every shape is written the three.js way and flipped once in _commit().

# ---------- materials ----------

## A plain matte material (three.js MeshLambertMaterial): a colour and/or a texture.
## repeat = how many times the texture tiles across (three.js tex(c, rx, ry)).
static func lam(color = Color.WHITE, tex: Texture2D = null, repeat := Vector2.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color if color is Color else Color(color)
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if tex:
		m.albedo_texture = tex
		if repeat != Vector2.ONE:
			m.uv1_scale = Vector3(repeat.x, repeat.y, 1)
		m.texture_repeat = true
	return m

## A slightly shiny material (three.js MeshPhongMaterial). shininess like three.js (10 = dull, 100 = glossy).
static func phong(color: Color, shininess := 30.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = clampf(1.0 - sqrt(shininess / 140.0), 0.2, 0.9)
	m.metallic_specular = 0.5
	return m

## A material that ignores lights (three.js MeshBasicMaterial): signs, the night window
static func basic(color := Color.WHITE, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if tex: m.albedo_texture = tex
	return m

## See-through glass (opacity 0..1)
static func glass(color: Color, opacity: float, shininess := 90.0) -> StandardMaterial3D:
	var m := phong(color, shininess)
	m.albedo_color.a = opacity
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

## A soft glowing sprite material that adds light (glows, mist, sparkles)
static func additive(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m

static func two_sided(m: StandardMaterial3D) -> StandardMaterial3D:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func back_side(m: StandardMaterial3D) -> StandardMaterial3D:
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	return m


# ---------- nodes ----------

## A MeshInstance3D from a mesh and one material (or an Array of materials, one per part, like three.js)
static func mesh(am: Mesh, mats = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = am
	if mats is Array:
		for i in mini(mats.size(), am.get_surface_count()):
			mi.set_surface_override_material(i, mats[i])
	elif mats != null:
		mi.material_override = mats
	mi.rotation_order = EULER_ORDER_XYZ    # three.js turns things in X, Y, Z order
	return mi

## An empty group (three.js THREE.Group)
static func group(parent: Node = null) -> Node3D:
	var g := Node3D.new()
	g.rotation_order = EULER_ORDER_XYZ
	if parent: parent.add_child(g)
	return g

## A rotation from x/y/z angles in three.js order
static func quat(x: float, y: float, z: float) -> Quaternion:
	return Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ).get_rotation_quaternion()


# ---------- shapes (each is a three.js geometry with the same arguments) ----------

## Flat rectangle facing +z (PlaneGeometry)
static func plane(w: float, h: float) -> ArrayMesh:
	var v := PackedVector3Array([Vector3(-w / 2, h / 2, 0), Vector3(w / 2, h / 2, 0), Vector3(-w / 2, -h / 2, 0), Vector3(w / 2, -h / 2, 0)])
	var n := PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	var am := ArrayMesh.new()
	_commit(am, v, n, uv, PackedInt32Array([0, 2, 1, 2, 3, 1]))
	return am

## Box (BoxGeometry). Six parts in three.js order: +x, -x, +y, -y, +z (front), -z (back);
## each face carries the whole texture, like three.js.
static func box(w: float, h: float, d: float) -> ArrayMesh:
	var am := ArrayMesh.new()
	var hx := w / 2; var hy := h / 2; var hz := d / 2
	# [top-left corner, step right, step down, normal]
	var faces := [
		[Vector3(hx, hy, hz), Vector3(0, 0, -d), Vector3(0, -h, 0), Vector3.RIGHT],
		[Vector3(-hx, hy, -hz), Vector3(0, 0, d), Vector3(0, -h, 0), Vector3.LEFT],
		[Vector3(-hx, hy, -hz), Vector3(w, 0, 0), Vector3(0, 0, d), Vector3.UP],
		[Vector3(-hx, -hy, hz), Vector3(w, 0, 0), Vector3(0, 0, -d), Vector3.DOWN],
		[Vector3(-hx, hy, hz), Vector3(w, 0, 0), Vector3(0, -h, 0), Vector3.BACK],
		[Vector3(hx, hy, -hz), Vector3(-w, 0, 0), Vector3(0, -h, 0), Vector3.FORWARD],
	]
	for f in faces:
		var tl: Vector3 = f[0]; var r: Vector3 = f[1]; var dn: Vector3 = f[2]; var nn: Vector3 = f[3]
		var v := PackedVector3Array([tl, tl + r, tl + dn, tl + r + dn])
		var idx := PackedInt32Array([0, 2, 1, 2, 3, 1])
		if (v[2] - v[0]).cross(v[1] - v[0]).dot(nn) < 0:
			idx = PackedInt32Array([0, 1, 2, 2, 1, 3])
		_commit(am, v, PackedVector3Array([nn, nn, nn, nn]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]), idx)
	return am

## Cylinder (CylinderGeometry). Parts: side, top cap, bottom cap (caps skipped when open or radius 0).
## The texture wraps around starting at the front (+z), like three.js.
static func cyl(rt: float, rb: float, h: float, seg := 32, open := false, t_start := 0.0, t_len := TAU, hseg := 1) -> ArrayMesh:
	var am := ArrayMesh.new()
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	var slope := (rb - rt) / h
	for y in hseg + 1:
		var fv := float(y) / hseg
		var r := fv * (rb - rt) + rt
		for x in seg + 1:
			var fu := float(x) / seg
			var th := fu * t_len + t_start
			v.append(Vector3(r * sin(th), -fv * h + h / 2, r * cos(th)))
			n.append(Vector3(sin(th), slope, cos(th)).normalized())
			uv.append(Vector2(fu, fv))
	for x in seg:
		for y in hseg:
			var a := y * (seg + 1) + x; var b := (y + 1) * (seg + 1) + x
			var c := (y + 1) * (seg + 1) + x + 1; var d := y * (seg + 1) + x + 1
			idx.append_array([a, b, d, b, c, d])
	_commit(am, v, n, uv, idx)
	if not open:
		if rt > 0: _cap(am, rt, h / 2, 1.0, seg, t_start, t_len)
		if rb > 0: _cap(am, rb, -h / 2, -1.0, seg, t_start, t_len)
	return am

static func _cap(am: ArrayMesh, r: float, y: float, sign: float, seg: int, t_start: float, t_len: float) -> void:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	for x in seg:
		v.append(Vector3(0, y, 0)); n.append(Vector3(0, sign, 0)); uv.append(Vector2(0.5, 0.5))
	for x in seg + 1:
		var th := float(x) / seg * t_len + t_start
		v.append(Vector3(r * sin(th), y, r * cos(th))); n.append(Vector3(0, sign, 0))
		uv.append(Vector2(cos(th) * 0.5 + 0.5, 1.0 - (sin(th) * 0.5 * sign + 0.5)))
	for x in seg:
		var c := x; var i := seg + x
		if sign > 0: idx.append_array([i, i + 1, c])
		else: idx.append_array([i + 1, i, c])
	_commit(am, v, n, uv, idx)

## Cone (ConeGeometry): a cylinder with no top
static func cone(r: float, h: float, seg := 12, open := false) -> ArrayMesh:
	return cyl(0.0, r, h, seg, open)

## Sphere (SphereGeometry), optionally just a slice of it. Texture: u around, v from top to bottom.
static func sphere(r: float, ws := 12, hs := 8, p_start := 0.0, p_len := TAU, t_start := 0.0, t_len := PI) -> ArrayMesh:
	var d := sphere_data(r, ws, hs, p_start, p_len, t_start, t_len)
	var am := ArrayMesh.new()
	_commit(am, d.v, d.n, d.uv, d.idx)
	return am

## A ball with soft bumps, like a scoop of ice cream
static func lumpy(r: float, ws := 14, hs := 10) -> ArrayMesh:
	var d := sphere_data(r, ws, hs)
	for i in d.v.size():
		var p: Vector3 = d.v[i]
		d.v[i] = p * (1.0 + 0.07 * sin(p.x / r * 5.0 + 1.0) * cos(p.z / r * 4.0) + 0.05 * sin(p.y / r * 9.0))
	return from_data(d)

## The raw points of a sphere, for shapes that bend it first (the heads)
static func sphere_data(r: float, ws := 12, hs := 8, p_start := 0.0, p_len := TAU, t_start := 0.0, t_len := PI) -> Dictionary:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	var t_end := minf(t_start + t_len, PI)
	for iy in hs + 1:
		var fv := float(iy) / hs
		for ix in ws + 1:
			var fu := float(ix) / ws
			var p := Vector3(-r * cos(p_start + fu * p_len) * sin(t_start + fv * t_len), r * cos(t_start + fv * t_len), r * sin(p_start + fu * p_len) * sin(t_start + fv * t_len))
			v.append(p); n.append(p.normalized()); uv.append(Vector2(fu, fv))
	for iy in hs:
		for ix in ws:
			var a := iy * (ws + 1) + ix + 1; var b := iy * (ws + 1) + ix
			var c := (iy + 1) * (ws + 1) + ix; var dd := (iy + 1) * (ws + 1) + ix + 1
			if iy != 0 or t_start > 0: idx.append_array([a, b, dd])
			if iy != hs - 1 or t_end < PI: idx.append_array([b, c, dd])
	return {"v": v, "n": n, "uv": uv, "idx": idx}

## Mesh from raw data (after bending it), with smooth normals worked out again
static func from_data(d: Dictionary, renormal := true) -> ArrayMesh:
	var am := ArrayMesh.new()
	_commit(am, d.v, smooth_normals(d.v, d.idx) if renormal else d.n, d.uv, d.idx)
	return am

## Ring (TorusGeometry) lying in the x/y plane; arc < TAU makes a horseshoe
static func torus(rad: float, tube: float, rs := 8, ts := 24, arc := TAU) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	for j in rs + 1:
		for i in ts + 1:
			var u := float(i) / ts * arc; var w := float(j) / rs * TAU
			var p := Vector3((rad + tube * cos(w)) * cos(u), (rad + tube * cos(w)) * sin(u), tube * sin(w))
			v.append(p); n.append((p - Vector3(rad * cos(u), rad * sin(u), 0)).normalized())
			uv.append(Vector2(float(i) / ts, 1.0 - float(j) / rs))
	for j in range(1, rs + 1):
		for i in range(1, ts + 1):
			var a := (ts + 1) * j + i - 1; var b := (ts + 1) * (j - 1) + i - 1
			var c := (ts + 1) * (j - 1) + i; var d := (ts + 1) * j + i
			idx.append_array([a, b, d, b, c, d])
	var am := ArrayMesh.new()
	_commit(am, v, n, uv, idx)
	return am

## Flat disc facing +z (CircleGeometry)
static func circle(r: float, seg := 24) -> ArrayMesh:
	var v := PackedVector3Array([Vector3.ZERO]); var n := PackedVector3Array([Vector3.BACK]); var uv := PackedVector2Array([Vector2(0.5, 0.5)]); var idx := PackedInt32Array()
	for s in seg + 1:
		var th := float(s) / seg * TAU
		var p := Vector3(r * cos(th), r * sin(th), 0)
		v.append(p); n.append(Vector3.BACK); uv.append(Vector2((p.x / r + 1) / 2, 1.0 - (p.y / r + 1) / 2))
	for i in range(1, seg + 1): idx.append_array([i, i + 1, 0])
	var am := ArrayMesh.new()
	_commit(am, v, n, uv, idx)
	return am

## A shape spun around the y axis from a side profile (LatheGeometry): bodies, hips.
## pts are Vector2(radius, height), bottom to top.
static func lathe(pts: Array, seg := 16) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	var np := pts.size()
	for i in seg + 1:
		var phi := float(i) / seg * TAU
		for j in np:
			var p: Vector2 = pts[j]
			v.append(Vector3(p.x * sin(phi), p.y, p.x * cos(phi)))
			uv.append(Vector2(float(i) / seg, 1.0 - float(j) / (np - 1)))
	for i in seg:
		for j in np - 1:
			var base := j + i * np
			var a := base; var b := base + np; var c := base + np + 1; var d := base + 1
			idx.append_array([a, b, d, b, c, d])
	var am := ArrayMesh.new()
	_commit(am, v, smooth_normals(v, idx), uv, idx)
	return am

## A faceted gem shape (icosahedron, octahedron, dodecahedron) with flat faces
static func gem(kind: String, r: float) -> ArrayMesh:
	var pts: Array[Vector3] = []
	var t := (1.0 + sqrt(5.0)) / 2.0
	if kind == "octa":
		pts = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	elif kind == "icosa":
		for a in [-1, 1]:
			for b in [-1, 1]:
				pts.append(Vector3(0, a, b * t)); pts.append(Vector3(a, b * t, 0)); pts.append(Vector3(b * t, 0, a))
	else:   # dodecahedron
		var ir := 1.0 / t
		for a in [-1, 1]:
			for b in [-1, 1]:
				for c in [-1, 1]: pts.append(Vector3(a, b, c))
				pts.append(Vector3(0, a * ir, b * t)); pts.append(Vector3(a * ir, b * t, 0)); pts.append(Vector3(b * t, 0, a * ir))
	for i in pts.size(): pts[i] = pts[i].normalized() * r
	return hull(pts)

## Flat-faced shape wrapped around a handful of points (tries every triangle; fine for small sets)
static func hull(pts: Array[Vector3]) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	var c := Vector3.ZERO
	for p in pts: c += p
	c /= pts.size()
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			for k in range(j + 1, pts.size()):
				var nn := (pts[j] - pts[i]).cross(pts[k] - pts[i])
				if nn.length() < 1e-9: continue
				nn = nn.normalized()
				var d := nn.dot(pts[i])
				if nn.dot(c) > d: nn = -nn; d = -d
				var ok := true
				for p in pts:
					if nn.dot(p) > d + 1e-5: ok = false; break
				if not ok: continue
				# (a five-sided face gets several overlapping triangles; they lie flat on each other, so it's fine)
				var a := pts[i]; var b := pts[j]; var e := pts[k]
				if (b - a).cross(e - a).dot(nn) < 0: var tmp := b; b = e; e = tmp
				var s := v.size()
				v.append_array([a, b, e]); n.append_array([nn, nn, nn]); uv.append_array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
				idx.append_array([s, s + 1, s + 2])
	var am := ArrayMesh.new()
	_commit(am, v, n, uv, idx)
	return am

## Normals that average the faces around each point (points at the same spot count as one, so seams don't show)
static func smooth_normals(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var acc := {}
	for t in range(0, idx.size(), 3):
		var a := v[idx[t]]; var b := v[idx[t + 1]]; var c := v[idx[t + 2]]
		var fn := (b - a).cross(c - a)
		for q in [a, b, c]:
			var key := Vector3i(roundi(q.x * 1e5), roundi(q.y * 1e5), roundi(q.z * 1e5))
			acc[key] = acc.get(key, Vector3.ZERO) + fn
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in v.size():
		var key := Vector3i(roundi(v[i].x * 1e5), roundi(v[i].y * 1e5), roundi(v[i].z * 1e5))
		var s: Vector3 = acc.get(key, Vector3.UP)
		n[i] = s.normalized() if s.length() > 1e-12 else Vector3.UP
	return n

## Add one part to a mesh. Triangles come in the three.js way round and are flipped for Godot here.
static func _commit(am: ArrayMesh, v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, col := PackedColorArray()) -> void:
	var flipped := PackedInt32Array()
	flipped.resize(idx.size())
	for t in range(0, idx.size(), 3):
		flipped[t] = idx[t]; flipped[t + 1] = idx[t + 2]; flipped[t + 2] = idx[t + 1]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if col.size() == v.size(): arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = flipped
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


# ---------- easing (the demo's easeInOut / easeOut) ----------
static func ease_in_out(t: float) -> float:
	return 2 * t * t if t < 0.5 else 1 - pow(-2 * t + 2, 2) / 2

static func ease_out(t: float) -> float:
	return 1 - pow(1 - t, 3)
