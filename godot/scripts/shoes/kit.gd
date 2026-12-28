extends RefCounted
## Shared bits for the shoe and trim phases: hand-drawn textures, materials, a mesh builder,
## the glowing dots, and finding where the mouse points on the hoof.
## Everything here is "static": call it as Kit.shoe_tex(true) after
##   const Kit := preload("res://scripts/shoes/kit.gd")
##
## Ports the demo's canvas textures (shoeTex, gritTex, gripTex, woodTex, glowTex, speckle),
## steelMat, and the RIM.plane raycast used by handleShoeOff / handleTrimMove / handleNail.

const Pix := preload("res://scripts/look/pix.gd")

const NAIL_AT := [0.13, 0.23, 0.33, 0.67, 0.77, 0.87]   # where the nails sit along the shoe (0 = one heel, 1 = the other)
const NAIL_HALF := [0.14, 0.28, 0.42]   # a half-shoe's three (the ox's), from the outside heel toward the toe (shoe.gd nail_fracs)
## One pose for every tool in hand (Liam, Dec 4, after the tools were each angled their own way;
## he picked "flat" over "toward you", which had the handles coming down-right toward the camera):
## the handle lies across the screen, TOOL_ANGLE below level, pointing down and right, and the
## tool's side faces you, tipped back by TOOL_ROLL so its working end leans a little into the hoof.
const TOOL_ANGLE := 40.0
const TOOL_ROLL := 0.45
const TOOL_DIR := Vector3(0.766044, -0.642788, 0.0)      # the handle's direction: cos and -sin of TOOL_ANGLE
const TOOL_FACE := Vector3(-0.263778, -0.314358, 0.911922) # the side that faces you: (0,0,1) + TOOL_ROLL * (TOOL_DIR x (0,0,1)), normalized
# The hammers and nailers lean in more, so they strike into the hoof and not across it (Liam, Dec 28)
const STRIKE_ROLL := 1.25  # as TOOL_ROLL: about 51 degrees, where the rest have 24
const STRIKE_LIFT := 0.3   # and the end of the handle comes up toward you, in radians
const TOOL_Z_CLIP := 0.2   # hand tools are drawn squeezed toward the camera so they never sink into the hoof

## A Blender tool's turn in the hand. All of them have their working point at the origin and their
## handle along -Z. face says which of the model's axes is the side to show:
## "x" (hooks, knives, hammers), "y" (flat working ends: loop knife, nippers, rasp, trimmer),
## "-y" (the grinder, held turned over), "grip" (the nailer: its grip hangs along -Y instead).
static func posed(face: String, s: float) -> Basis:
	return _pose(face, s, TOOL_DIR, TOOL_FACE)

## The same for a tool that strikes: the hammers and nailers
static func posed_strike(face: String, s: float) -> Basis:
	return _pose(face, s, strike_turn() * TOOL_DIR, strike_face())

## The side of a hammer that faces you. The tap swings about it.
static func strike_face() -> Vector3:
	return strike_turn() * (Vector3(0, 0, 1) + STRIKE_ROLL * TOOL_DIR.cross(Vector3(0, 0, 1))).normalized()

static func strike_turn() -> Basis:
	return Basis(TOOL_DIR.cross(Vector3(0, 0, 1)).normalized(), STRIKE_LIFT)

static func _pose(face: String, s: float, h: Vector3, u: Vector3) -> Basis:
	var x: Vector3; var y: Vector3; var z: Vector3
	match face:
		"x": x = u; z = -h; y = z.cross(x)
		"y": y = u; z = -h; x = y.cross(z)
		"-y": y = -u; z = -h; x = y.cross(z)
		"grip": x = u; y = -h; z = x.cross(y)
	return Basis(x, y, z).scaled(Vector3.ONE * s)

static var _cache := {}


# ---------- little drawing helpers (the demo drew these on a canvas) ----------

## Paint one pixel with a see-through color (like canvas globalAlpha)
static func blend(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height(): return
	var d := img.get_pixel(x, y)
	img.set_pixel(x, y, Color(lerpf(d.r, c.r, c.a), lerpf(d.g, c.g, c.a), lerpf(d.b, c.b, c.a), d.a))

## A filled rectangle (canvas fillRect)
static func rect(img: Image, x: float, y: float, w: float, h: float, c: Color) -> void:
	for yy in range(floori(y), ceili(y + h)):
		for xx in range(floori(x), ceili(x + w)):
			blend(img, xx, yy, c)

## Lots of tiny random squares in a few colors (the demo's speckle())
static func speckle(img: Image, n: int, cols: Array, s0: float, s1: float, a0: float, a1: float) -> void:
	var w := img.get_width(); var h := img.get_height()
	for i in n:
		var c: Color = Color(cols[i % cols.size()])
		c.a = randf_range(a0, a1)
		var r := randf_range(s0, s1)
		rect(img, randf_range(0, w), randf_range(0, h), r, r, c)

## A thin line, for scratches and wood grain
static func line(img: Image, a: Vector2, b: Vector2, c: Color) -> void:
	var steps := maxi(1, ceili(a.distance_to(b)))
	for s in steps + 1:
		var p := a.lerp(b, float(s) / steps)
		blend(img, roundi(p.x), roundi(p.y), c)

static func _finish(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------- textures ----------

## The horseshoe's face: rusty for the old shoe, brushed steel for the new one.
## A groove (the fuller) runs near the outer edge with the six nail holes in it. (demo: shoeTex)
## holes: where the nail holes go along it (a half-shoe's three are elsewhere, shoe.gd nail_fracs).
static func shoe_tex(rusty: bool, holes: Array = NAIL_AT) -> ImageTexture:
	var key := ("shoe_rust" if rusty else "shoe_steel") + ("" if holes == NAIL_AT else str(holes))
	if _cache.has(key): return _cache[key]
	# painted by blender/textures/build.py; the nail holes go in here, since they move with the shoe
	var img: Image = load("res://look/tex/shoe_%s.png" % ("rust" if rusty else "steel")).get_image()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var W := img.get_width(); var H := img.get_height()
	var gy := roundi(H * 0.315)
	for f in holes:
		rect(img, f * W - 6, gy - 4, 12, 7, Color("1c1418"))
	_cache[key] = _finish(img)
	return _cache[key]

## Light grey grit, to give the trimmed wall a bit of grain (demo: gritTex)
static func grit_tex() -> ImageTexture:
	if _cache.has("grit"): return _cache.grit
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color("e4e4e4"))
	speckle(img, 1400, ["a8a8a8", "ffffff", "c4c4c4", "8a8a8a"], 1, 2.5, 0.25, 0.7)
	_cache.grit = _finish(img)
	return _cache.grit

## Red rubber grip with rings around it (demo: gripTex)
static func grip_tex() -> ImageTexture:
	if _cache.has("grip"): return _cache.grip
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color("8f2a22"))
	for i in 8: rect(img, 0, i * 8, 64, 3, Color8(40, 8, 6, 140))
	speckle(img, 120, ["b8453a", "5a1610"], 1, 2, 0.3, 0.6)
	_cache.grip = _finish(img)
	return _cache.grip

## Planks of wood with grain and a knot or two (demo: woodTex), used for hammer handles
static func wood_tex() -> ImageTexture:
	if _cache.has("wood"): return _cache.wood
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var bases := [Color8(92, 62, 38), Color8(104, 70, 42), Color8(84, 56, 34), Color8(98, 66, 40)]
	var pw := 64
	for i in 4:
		rect(img, i * pw, 0, pw, 256, bases[i])
		for g in 26:
			var c := Color8(40, 24, 12); c.a = randf_range(0.08, 0.28)
			var ox := i * pw + randf_range(3, pw - 3)
			var wob := randf_range(0.5, 2.5)
			var prev := Vector2(ox, 0)
			for y in range(16, 257, 16):
				var p := Vector2(ox + sin(y * 0.05 + g) * wob, y)
				line(img, prev, p, c)
				prev = p
		if randf() < 0.8:
			var kx := i * pw + randf_range(14, pw - 14); var ky := randf_range(24, 232)
			for yy in range(int(ky) - 12, int(ky) + 13):
				for xx in range(int(kx) - 6, int(kx) + 7):
					var d := Vector2((xx - kx) / 6.0, (yy - ky) / 12.0).length()
					if d < 1.0: blend(img, xx, yy, Color(38 / 255.0, 20 / 255.0, 8 / 255.0, 0.85 * (1.0 - d)))
		rect(img, i * pw, 0, 3, 256, Color8(18, 10, 4, 230))
	_cache.wood = _finish(img)
	return _cache.wood

## A soft round glow, bright in the middle (demo: glowTex('rgba(255,236,170,1)'))
static func glow_tex() -> ImageTexture:
	if _cache.has("glow"): return _cache.glow
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var col := Color8(255, 236, 170)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var a := 0.0
			if d < 0.25: a = lerpf(1.0, 0.5, d / 0.25)
			elif d < 1.0: a = lerpf(0.5, 0.0, (d - 0.25) / 0.75)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	_cache.glow = _finish(img)
	return _cache.glow


# ---------- materials ----------

## A plain matte material (the demo's Lambert / soft Phong)
static func mat(col: Color, rough := 0.9, metal := 0.0, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex: m.albedo_texture = tex
	return m

## Polished steel (demo: steelMat, a shiny Phong). Kept light so it reads as bright metal
## even though the barn has no reflections to show.
static func steel(col := Color("b8bec6"), rough := 0.32) -> StandardMaterial3D:
	var key := "steel_%s_%f" % [col.to_html(), rough]
	if _cache.has(key): return _cache[key]
	var m := mat(col, rough, 0.45)
	m.metallic_specular = 0.8
	_cache[key] = m
	return m

## The wall-trimming bits that fly off (demo: layerMat('trim'), flat shaded)
static func trim_mat() -> StandardMaterial3D:
	if _cache.has("trim"): return _cache.trim
	var m := mat(Color("8f7454"), 0.95)
	_cache.trim = m
	return m

## Painted pixels for each unit of length in the camera's space, for every tool in hand, so their pixels
## are all one size on screen however big each model is drawn (the hoof's are 160: a tool's are a bit finer).
const TOOL_PIXELS := 200.0
## Tools are lit by the whole barn at once, so bright steel would wash out to plain white: this brings them down
const TOOL_TINT := Color(0.78, 0.79, 0.86)

## A painted Blender model (blender/lib/paint.py), scaled by s, given its painted-pixel materials,
## drawn on top of the hoof. Models made of ordinary materials are left alone (as_hand_tool does those).
static func paint_tool(model: Node, s: float) -> void:
	Pix.paint_model(model, TOOL_PIXELS * 0.01 * s, {"on_top": true, "tint": TOOL_TINT, "levels": 10.0, "dither": 0.36, "spec": 0.1})

## Turn a hand tool's model into one that draws on top of the hoof (like the demo's second
## render pass): every material gets squeezed toward the camera, and the tool casts no shadow.
## Painted models get their painted pixels here too, sized by how big each part is drawn.
static func as_hand_tool(root: Node, s := 1.0) -> void:
	if root is Node3D: s *= (root as Node3D).basis.get_scale().x
	for c in root.get_children():
		if c is MeshInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var m := c.material_override as BaseMaterial3D
			if m:
				m = m.duplicate()
				m.use_z_clip_scale = true
				m.z_clip_scale = TOOL_Z_CLIP
				c.material_override = m
			elif c.mesh:
				# a Blender model's materials live on its mesh: squeeze a copy of each one
				for i in c.mesh.get_surface_count():
					if c.get_surface_override_material(i) is ShaderMaterial: continue     # painted already
					var sm := c.mesh.surface_get_material(i) as BaseMaterial3D
					if sm and sm.resource_name.begins_with("painted_"):
						paint_tool(c, s * c.basis.get_scale().x)
						break
					if sm:
						sm = sm.duplicate()
						sm.use_z_clip_scale = true
						sm.z_clip_scale = TOOL_Z_CLIP
						c.set_surface_override_material(i, sm)
		as_hand_tool(c, s)


# ---------- meshes ----------

## Fill an ArrayMesh from the demo's style of arrays. idx is in three.js order (counter-clockwise
## faces); normals are worked out the way three.js computeVertexNormals() does it (smooth, shared
## vertices averaged), then the triangles are flipped to Godot's clockwise order.
static func fill_mesh(mesh: ArrayMesh, pos: PackedVector3Array, col: PackedColorArray, uv: PackedVector2Array, idx: PackedInt32Array) -> void:
	var nrm := PackedVector3Array(); nrm.resize(pos.size())
	var gidx := PackedInt32Array(); gidx.resize(idx.size())
	for t in range(0, idx.size(), 3):
		var a := idx[t]; var b := idx[t + 1]; var c := idx[t + 2]
		var n := (pos[c] - pos[b]).cross(pos[a] - pos[b])
		nrm[a] += n; nrm[b] += n; nrm[c] += n
		gidx[t] = a; gidx[t + 1] = c; gidx[t + 2] = b
	for i in nrm.size():
		nrm[i] = nrm[i].normalized() if nrm[i].length_squared() > 0 else Vector3.BACK
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	if col.size() == pos.size(): arrays[Mesh.ARRAY_COLOR] = col
	if uv.size() == pos.size(): arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = gidx
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

## A box, cylinder or sphere part for a tool model
static func box(parent: Node3D, size: Vector3, m: Material, at := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size
	return _part(parent, b, m, at, rot)

static func cyl(parent: Node3D, r_top: float, r_bottom: float, h: float, segs: int, m: Material, at := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r_top; c.bottom_radius = r_bottom; c.height = h
	c.radial_segments = segs; c.rings = 1
	return _part(parent, c, m, at, rot)

static func ball(parent: Node3D, r: float, m: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2; s.radial_segments = 10; s.rings = 6
	return _part(parent, s, m, at, Vector3.ZERO)

static func _part(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = m
	mi.position = at; mi.rotation = rot
	parent.add_child(mi)
	return mi

## A glowing dot that always faces the camera (demo: a Sprite with glowTex, added on top)
static func glow(size: float) -> MeshInstance3D:
	var q := QuadMesh.new(); q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = glow_tex()
	m.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = q; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## A curl of horn: part of a ring, like the demo's TorusGeometry(radius, tube, 3, 7, arc)
static func arc_mesh(radius: float, tube: float, arc: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)     # flat shaded, like the demo's chips
	var RS := 3; var TS := 7
	var ring := []
	for j in TS + 1:
		var u := float(j) / TS * arc
		var row := []
		for i in RS:
			var v := float(i) / RS * TAU
			row.append(Vector3((radius + tube * cos(v)) * cos(u), (radius + tube * cos(v)) * sin(u), tube * sin(v)))
		ring.append(row)
	for j in TS:
		for i in RS:
			var i2 := (i + 1) % RS
			var a: Vector3 = ring[j][i]; var b: Vector3 = ring[j + 1][i]; var c: Vector3 = ring[j + 1][i2]; var d: Vector3 = ring[j][i2]
			for p in [a, c, b, a, d, c]: st.add_vertex(p)
	st.generate_normals()
	return st.commit()


# ---------- the outline of the hoof ----------

## Points evenly spaced (by distance) around an outline, already turned into the hoof's 3D x/y.
## Same as the demo's toShape(cmds).getSpacedPoints(m), without the repeated last point.
static func spaced_points(cmds: Array, m: int, hs: float) -> PackedVector2Array:
	var dense := PackedVector2Array()
	var cur := Vector2.ZERO
	for c in cmds:
		if c[0] == "M":
			cur = Vector2(c[1], c[2]); dense.append(cur)
		elif c[0] == "L":
			var e := Vector2(c[1], c[2])
			for s in range(1, 41): dense.append(cur.lerp(e, s / 40.0))
			cur = e
		else:
			var a := Vector2(c[1], c[2]); var b := Vector2(c[3], c[4]); var e2 := Vector2(c[5], c[6])
			for s in range(1, 201): dense.append(cur.bezier_interpolate(a, b, e2, s / 200.0))
			cur = e2
	for i in dense.size():
		dense[i] = Vector2((dense[i].x - 150.0) / 300.0 * hs, -(dense[i].y - 150.0) / 300.0 * hs)
	# walk along the outline, dropping a point every total/m
	var lens := PackedFloat32Array([0.0])
	for i in range(1, dense.size()): lens.append(lens[i - 1] + dense[i].distance_to(dense[i - 1]))
	var total := lens[lens.size() - 1]
	var out := PackedVector2Array()
	var k := 1
	for n in m:
		var want := total * n / m
		while k < dense.size() - 1 and lens[k] < want: k += 1
		var seg := maxf(1e-9, lens[k] - lens[k - 1])
		out.append(dense[k - 1].lerp(dense[k], clampf((want - lens[k - 1]) / seg, 0, 1)))
	return out


# ---------- where the mouse points ----------

## The point (in world space) where the mouse ray crosses a flat sheet just above the wall,
## or null if it misses. The sheet goes on past the hoof, so a tool never vanishes from your hand when
## it leaves the hoof (Liam, Dec 26); what a tool can reach is each phase's own check.
static func plane_hit(barn: Node3D, mouse: Vector2):
	var hoof: Node3D = barn.hoof
	var cam: Camera3D = barn.cam
	var inv := hoof.global_transform.affine_inverse()
	var o: Vector3 = inv * cam.project_ray_origin(mouse)
	var d: Vector3 = inv.basis * cam.project_ray_normal(mouse)
	if absf(d.z) < 1e-6: return null
	var t: float = (hoof.z0 + 0.02 - o.z) / d.z
	if t < 0: return null
	var p := o + d * t
	if absf(p.x) > 4.0 or absf(p.y) > 4.0: return null
	return hoof.global_transform * p

## Put a hand tool where the mouse is (demo: placeTool): just in front of the point, in camera space
static func place_tool(tool: Node3D, cam: Camera3D, world_point: Vector3) -> void:
	tool.position = cam.to_local(world_point) + Vector3(0, 0, 0.025)

## Seconds since the game started (performance.now() / 1000 in the demo)
static func now() -> float:
	return Time.get_ticks_msec() / 1000.0
