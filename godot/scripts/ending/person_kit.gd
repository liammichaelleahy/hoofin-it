extends RefCounted
## Shape helpers for the low-poly people (looks B and C in person_lowpoly.gd).
##
## PS2-era characters were made of a few hundred to a few thousand flat panels, shaped like a body
## rather than glued together from balls and tubes. These helpers make that kind of shape in code:
##
##   loft()     a tube through a stack of rings, each ring its own width, front depth and back depth
##              (torsos, arms, legs, necks, shoes). Few sides = the chunky low-poly outline.
##   tube()     a tube along a bent path that can taper to a point (hair locks, fingers, thumbs)
##   head_*     a head shaped from a profile (chin, jaw, cheeks, brow, crown), and a hair cap that
##              follows the same surface a little further out
##
## Rings and points are written in the same "three.js way round" as geo.gd, and handed to
## Geo._commit, which flips them for Godot. Colours per corner (vertex colours, look C) are optional:
## pass a Callable col(u, t, pos) -> Color, with u going round the shape and t from bottom (0) to top (1).

const Geo = preload("res://scripts/kitchen/geo.gd")

## Flat panels (look C): every panel shaded in one tone, so the facets show, instead of the light
## blending smoothly across them. person_lowpoly.gd sets it before building a person.
static var flat := false


## Squash cos/sin toward a square: sq = 0 is an ellipse, 1 is close to a rounded box
static func _sq(c: float, sq: float) -> float:
	if sq <= 0.0: return c
	return signf(c) * pow(absf(c), 1.0 - sq * 0.65)

## One point on a ring r at angle th. Angle PI is the back, TAU (= 0) the front (+z).
## Ring: {y, w (half width), f (front depth), b (back depth), x, z (centre offsets), sq}
static func ring_point(r: Dictionary, th: float) -> Vector3:
	var s := _sq(sin(th), r.get("sq", 0.0))
	var c := _sq(cos(th), r.get("sq", 0.0))
	var d: float = r.get("f", r.w) if c > 0 else r.get("b", r.get("f", r.w))
	return Vector3(r.get("x", 0.0) + r.w * s, r.y, r.get("z", 0.0) + d * c)

## A tube through rings (listed bottom to top). seg = sides. cap0 / cap1 close the bottom / top.
## The texture wraps round with its middle (u = 0.5) on the front, top of the picture at the top.
static func loft(rings: Array, seg: int, cap0 := true, cap1 := true, col = null) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	var cols := PackedColorArray()
	var n := rings.size()
	var y0: float = rings[0].y; var y1: float = rings[n - 1].y
	var span := maxf(1e-5, absf(y1 - y0))
	for i in seg + 1:
		var u := float(i) / seg
		var th := PI + u * TAU
		for j in n:
			var p := ring_point(rings[j], th)
			v.append(p)
			var t := absf(p.y - y0) / span
			uv.append(Vector2(u, 1.0 - t))
			if col != null: cols.append(col.call(u, t, p))
	for i in seg:
		for j in n - 1:
			var a := i * n + j; var b := a + n; var c := a + n + 1; var d := a + 1
			idx.append_array([a, b, d, b, c, d])
	for end in [0, 1]:
		if (end == 0 and not cap0) or (end == 1 and not cap1): continue
		var j := 0 if end == 0 else n - 1
		var r: Dictionary = rings[j]
		var centre := Vector3(r.get("x", 0.0), r.y, r.get("z", 0.0))
		var ci := v.size()
		v.append(centre); uv.append(Vector2(0.5, 1.0 if end == 0 else 0.0))
		if col != null: cols.append(col.call(0.5, float(end), centre))
		for i in seg:
			var p0 := i * n + j; var p1 := (i + 1) * n + j
			if end == 1: idx.append_array([ci, p0, p1])
			else: idx.append_array([ci, p1, p0])
	var am := ArrayMesh.new()
	_commit(am, v, uv, idx, cols)
	return am

## A tube along a path (an Array of Vector3), sides = how many corners round it. widths[k] and
## depths[k] are its half sizes at path point k (0 = it ends in a point). up = a direction the
## tube's "depth" leans toward (for flat locks of hair: away from the head).
static func tube(path: Array, widths: Array, depths: Array, sides := 5, up := Vector3.UP, col = null, cap0 := true) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	var cols := PackedColorArray()
	var centres := []      # the path point each corner belongs to, to check which way is out
	var n := path.size()
	for k in n:
		var tg: Vector3
		if k == 0: tg = path[1] - path[0]
		elif k == n - 1: tg = path[k] - path[k - 1]
		else: tg = path[k + 1] - path[k - 1]
		tg = tg.normalized()
		var side := tg.cross(up)
		if side.length() < 1e-4: side = tg.cross(Vector3.RIGHT)
		side = side.normalized()
		var nrm := side.cross(tg).normalized()
		for i in sides + 1:
			var a := float(i) / sides * TAU
			var p: Vector3 = path[k] + side * cos(a) * float(widths[k]) + nrm * sin(a) * float(depths[k])
			v.append(p); uv.append(Vector2(float(i) / sides, float(k) / (n - 1)))
			centres.append(path[k])
			if col != null: cols.append(col.call(float(i) / sides, float(k) / (n - 1), p))
	for k in n - 1:
		for i in sides:
			var a := k * (sides + 1) + i; var b := a + 1
			var c := a + sides + 1; var d := c + 1
			idx.append_array([a, b, d, a, d, c])
	if cap0:
		var ci := v.size()
		v.append(path[0]); uv.append(Vector2(0.5, 0)); centres.append(path[0] - (path[1] - path[0]))
		if col != null: cols.append(col.call(0.5, 0.0, path[0]))
		for i in sides: idx.append_array([ci, i, i + 1])
	# turn every triangle to face away from the middle of the tube
	for t in range(0, idx.size(), 3):
		var p0 := v[idx[t]]; var p1 := v[idx[t + 1]]; var p2 := v[idx[t + 2]]
		var mid: Vector3 = (centres[idx[t]] + centres[idx[t + 1]] + centres[idx[t + 2]]) / 3.0
		var fc := (p0 + p1 + p2) / 3.0
		# (Geo._commit flips every triangle for Godot, so here "out" is the three.js way round)
		if (p1 - p0).cross(p2 - p0).dot(fc - mid) < 0:
			var tmp := idx[t + 1]
			idx[t + 1] = idx[t + 2]; idx[t + 2] = tmp
	var am := ArrayMesh.new()
	_commit(am, v, uv, idx, cols)
	return am

## A rounded box made as a loft (palms, soles, chunky fingers): w, h, d are full sizes, centred,
## standing along y. bevel 0..1 rounds the corners.
## tip < 1 narrows the bottom end (a fingertip).
static func block(w: float, h: float, d: float, sides := 8, bevel := 0.5, col = null, tip := 1.0) -> ArrayMesh:
	var rings := []
	var steps := [[-0.5, (1.0 - bevel * 0.35) * tip], [-0.5 + 0.12 * bevel, lerpf(tip, 1.0, 0.6)], [0.5 - 0.12 * bevel, 1.0], [0.5, 1.0 - bevel * 0.35]]
	for st in steps:
		rings.append({"y": h * st[0], "w": w / 2 * st[1], "f": d / 2 * st[1], "b": d / 2 * st[1], "sq": 1.0 - bevel * 0.6})
	return loft(rings, sides, true, true, col)


# ---------- heads ----------

## The head's shape at height t (-1 = under the chin, 1 = crown), worked out between the profile's
## rows. A row is [t, half width, front depth, back depth, forward shift, squareness], in head radii.
static func head_row(prof: Array, t: float) -> Array:
	if t <= prof[0][0]: return prof[0]
	for k in range(1, prof.size()):
		if t <= prof[k][0]:
			var a: Array = prof[k - 1]; var b: Array = prof[k]
			var f: float = (t - a[0]) / maxf(1e-5, b[0] - a[0])
			var out := []
			for q in a.size(): out.append(lerpf(a[q], b[q], f))
			return out
	return prof[prof.size() - 1]

## A point on the head's surface: th = angle round (TAU = front), t = height, r = head radius,
## elong = how much taller than wide, grow = pushed out by this many radii (for the hair cap)
static func head_point(prof: Array, th: float, t: float, r: float, elong: float, grow := 0.0) -> Vector3:
	var row := head_row(prof, t)
	var ring := {"y": t * r * elong, "w": (row[1] + grow) * r, "f": (row[2] + grow) * r, "b": (row[3] + grow) * r, "z": row[4] * r, "sq": row[5]}
	var p := ring_point(ring, th)
	if grow > 0.0: p.y += grow * r * 0.6 * maxf(0.0, t)
	return p

## The head itself: rows from chin to crown, seg sides. Its picture wraps round with the face in the
## middle (u = 0.5) and the eyes on the middle line (v = 0.5 at t = 0).
static func head_mesh(prof: Array, r: float, elong: float, seg: int, rows: int) -> ArrayMesh:
	var rings := []
	for k in rows + 1:
		var t := -1.0 + 2.0 * k / rows
		var row := head_row(prof, t)
		rings.append({"y": t * r * elong, "w": row[1] * r, "f": row[2] * r, "b": row[3] * r, "z": row[4] * r, "sq": row[5]})
	return loft(rings, seg, true, true)

## A hair cap: the head's surface pushed out by grow, from the hairline up to the crown.
## edge(th) gives the hairline's height t at each angle round. Its picture runs crown (top) to edge.
static func cap_mesh(prof: Array, r: float, elong: float, grow: float, seg: int, rows: int, edge: Callable, col = null) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	var cols := PackedColorArray()
	for i in seg + 1:
		var u := float(i) / seg
		var th := PI + u * TAU
		var e: float = edge.call(th)
		for k in rows + 1:
			var t := lerpf(e, 1.0, float(k) / rows)
			var p := head_point(prof, th, t, r, elong, grow)
			v.append(p); uv.append(Vector2(u * 3.0, 1.0 - float(k) / rows))
			if col != null: cols.append(col.call(u, float(k) / rows, p))
	var n := rows + 1
	for i in seg:
		for j in rows:
			var a := i * n + j; var b := a + n; var c := a + n + 1; var d := a + 1
			idx.append_array([a, b, d, b, c, d])
	var am := ArrayMesh.new()
	_commit(am, v, uv, idx, cols)
	return am


# ---------- materials ----------

## A matte material coloured by the shape's corner colours (look C)
static func vcol_mat() -> StandardMaterial3D:
	var m := Geo.lam(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true     # the colours are written like any colour picker's, not "linear"
	return m

## A corner-colour painter for look C: the colour c, darker toward the bottom of the part and at its
## sides (the shadow PS1/PS2 artists painted in), lighter on top. lo / hi = how dark / light.
static func shade_fn(c: Color, lo := 0.72, hi := 1.08, sides := 0.12) -> Callable:
	return func(u: float, t: float, _p: Vector3) -> Color:
		var k := lerpf(lo, hi, t)
		k -= sides * pow(absf(sin(u * TAU)), 3.0) * 0.5 + sides * (0.5 + 0.5 * cos(u * TAU)) * 0.6
		return Color(minf(1.0, c.r * k), minf(1.0, c.g * k), minf(1.0, c.b * k))


## Hand the shape to Geo._commit with smooth normals, or (flat) with every triangle's corners
## split apart so each panel gets its own single normal.
static func _commit(am: ArrayMesh, v: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, cols: PackedColorArray) -> void:
	if not flat:
		Geo._commit(am, v, Geo.smooth_normals(v, idx), uv, idx, cols)
		return
	var fv := PackedVector3Array(); var fn := PackedVector3Array(); var fu := PackedVector2Array()
	var fc := PackedColorArray(); var fi := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var a := v[idx[t]]; var b := v[idx[t + 1]]; var c := v[idx[t + 2]]
		var nrm := (b - a).cross(c - a)
		if nrm.length() < 1e-12: continue
		nrm = nrm.normalized()
		for q in 3:
			fv.append(v[idx[t + q]]); fn.append(nrm); fu.append(uv[idx[t + q]])
			if cols.size() == v.size(): fc.append(cols[idx[t + q]])
			fi.append(fv.size() - 1)
	Geo._commit(am, fv, fn, fu, fi, fc)
