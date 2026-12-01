extends RefCounted
## Small building blocks for the barn's models: materials and the few shapes the demo used
## (from three.js) that Godot doesn't have built in: part of a ring (TorusGeometry with an arc),
## part of a tube (CylinderGeometry with a start and sweep angle), a gem (OctahedronGeometry)
## and a lumpy rock (DodecahedronGeometry pulled out of shape).
##   const Shapes := preload("res://scripts/barn/shapes.gd")

## A plain, matte material (the demo's Lambert/Phong look). rough near 1 = matte.
static func mat(col: Color, rough := 0.9, metal := 0.0, tex: Texture2D = null, uv := Vector2.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(uv.x, uv.y, 1)
		m.texture_repeat = true
	return m

## Polished steel for picks, nails and blades (the demo's shiny Phong steel)
static func steel(col := Color("b8bec6")) -> StandardMaterial3D:
	var m := mat(col, 0.32, 0.35)
	m.metallic_specular = 0.8
	return m

## Shiny gold (finds); flat-shaded so its facets catch the light
static func gold() -> StandardMaterial3D:
	var m := mat(Color("d4a531"), 0.3, 0.45)
	m.metallic_specular = 0.8
	return m

## Put a mesh with a material under parent at pos
static func add(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_order = EULER_ORDER_XYZ     # same rotation order as three.js, so the demo's angles carry over
	parent.add_child(mi)
	return mi

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = size
	return b

## A box whose every face shows the whole texture (like three.js boxes; Godot's own BoxMesh
## spreads one texture over all six faces instead)
static func box_full_uv(size: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	# each face: its normal, and the two directions across it (right, up)
	var faces := [[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK]]
	for f in faces:
		var n: Vector3 = f[0]; var r: Vector3 = f[1]; var u: Vector3 = f[2]
		var c := n * h; var rr := r * h; var uu := u * h
		var corners := [[c - rr - uu, Vector2(0, 1)], [c + rr - uu, Vector2(1, 1)], [c + rr + uu, Vector2(1, 0)], [c - rr + uu, Vector2(0, 0)]]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n); st.set_uv(corners[i][1]); st.add_vertex(corners[i][0])
	return st.commit()

static func cyl(r_top: float, r_bottom: float, h: float, segs := 10, caps := true) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top; c.bottom_radius = r_bottom; c.height = h
	c.radial_segments = segs; c.rings = 1
	c.cap_top = caps; c.cap_bottom = caps
	return c

static func sphere(r: float, segs := 8, rings := 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r; s.height = r * 2; s.radial_segments = segs; s.rings = rings
	return s

## Part of a ring lying flat in the X-Y plane, starting at +X and sweeping `arc` radians
## (three.js TorusGeometry(radius, tube, radialSegments, tubularSegments, arc))
static func ring(radius: float, tube: float, rsegs: int, tsegs: int, arc := TAU) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := []
	for j in rsegs + 1:
		var row := []
		for i in tsegs + 1:
			var u := float(i) / tsegs * arc
			var v := float(j) / rsegs * TAU
			var centre := Vector3(radius * cos(u), radius * sin(u), 0)
			var p := Vector3((radius + tube * cos(v)) * cos(u), (radius + tube * cos(v)) * sin(u), tube * sin(v))
			row.append([p, (p - centre).normalized(), Vector2(float(i) / tsegs, float(j) / rsegs)])
		grid.append(row)
	_grid_tris(st, grid)
	return st.commit()

## Part of an open tube standing along Y (three.js CylinderGeometry with thetaStart/thetaLength,
## openEnded). Angle 0 points along +Z, angle PI/2 along +X, like three.js.
static func tube_part(r: float, h: float, segs: int, theta0: float, sweep: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := []
	for j in 2:
		var row := []
		for i in segs + 1:
			var th := theta0 + float(i) / segs * sweep
			var n := Vector3(sin(th), 0, cos(th))
			row.append([Vector3(n.x * r, h * 0.5 - j * h, n.z * r), n, Vector2(float(i) / segs, j)])
		grid.append(row)
	_grid_tris(st, grid)
	return st.commit()

static func _grid_tris(st: SurfaceTool, grid: Array) -> void:
	for j in grid.size() - 1:
		for i in grid[j].size() - 1:
			var a: Array = grid[j][i]; var b: Array = grid[j][i + 1]
			var c: Array = grid[j + 1][i]; var d: Array = grid[j + 1][i + 1]
			for tri in [[a, c, b], [b, c, d]]:
				# Godot draws the side whose corners run clockwise; turn the triangle to face along its normals
				var q0: Vector3 = tri[0][0]; var q1: Vector3 = tri[1][0]; var q2: Vector3 = tri[2][0]
				if (q2 - q0).cross(q1 - q0).dot(tri[0][1] + tri[1][1] + tri[2][1]) < 0:
					tri = [tri[0], tri[2], tri[1]]
				for v in tri:
					st.set_normal(v[1]); st.set_uv(v[2]); st.add_vertex(v[0])

## A gem: two pyramids back to back (three.js OctahedronGeometry), flat faces
static func gem(r: float) -> ArrayMesh:
	var p := [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, r, 0), Vector3(0, -r, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]
	var faces := [[0, 2, 4], [0, 4, 3], [0, 3, 5], [0, 5, 2], [1, 2, 5], [1, 5, 3], [1, 3, 4], [1, 4, 2]]
	return _flat(p, faces)

## A little four-sided crumb (three.js TetrahedronGeometry)
static func tetra(r: float) -> ArrayMesh:
	var p := [Vector3(1, 1, 1), Vector3(-1, -1, 1), Vector3(-1, 1, -1), Vector3(1, -1, -1)]
	for i in 4: p[i] = p[i].normalized() * r
	return _flat(p, [[0, 1, 2], [0, 3, 1], [0, 2, 3], [1, 3, 2]])

## A lumpy rock: a low-poly ball, each point pushed in or out at random, flat faces.
## sx/sy/sz are [min, max] stretch ranges, like the demo's dodecahedron chunks.
static func rock(r: float, sx := Vector2(0.75, 1.25), sy := Vector2(0.75, 1.2), sz := Vector2(0.6, 1.0)) -> ArrayMesh:
	# a dodecahedron-ish ball: 12 points around a ring pair plus top and bottom
	var pts := [Vector3(0, 1, 0), Vector3(0, -1, 0)]
	for i in 5:
		var a := TAU * i / 5.0
		pts.append(Vector3(cos(a) * 0.894, 0.447, sin(a) * 0.894))
	for i in 5:
		var a := TAU * (i + 0.5) / 5.0
		pts.append(Vector3(cos(a) * 0.894, -0.447, sin(a) * 0.894))
	for i in pts.size():
		var v: Vector3 = pts[i]
		pts[i] = Vector3(v.x * randf_range(sx.x, sx.y), v.y * randf_range(sy.x, sy.y), v.z * randf_range(sz.x, sz.y)) * r
	var faces := []
	for i in 5:
		var a := 2 + i; var b := 2 + (i + 1) % 5
		var c := 7 + i; var d := 7 + (i + 1) % 5
		faces.append([0, b, a])
		faces.append([a, b, c]); faces.append([b, d, c])
		faces.append([1, c, d])
	return _flat(pts, faces)

## Triangles with one normal per face (the demo's flatShading)
static func _flat(p: Array, faces: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var a: Vector3 = p[f[0]]; var b: Vector3 = p[f[1]]; var c: Vector3 = p[f[2]]
		var n := (b - a).cross(c - a).normalized()
		if n.dot(a + b + c) < 0:     # keep every face pointing outward
			n = -n; var t := b; b = c; c = t
		for v in [a, c, b]:
			st.set_normal(n); st.add_vertex(v)
	return st.commit()
