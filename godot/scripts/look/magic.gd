extends Node3D
## The tools' little bits of magic (Liam, Dec 26): steam from the steam tools, lightning from the trident
## and the lightning trimmer, embers from the Hammer of Hephaestus, and a glitter of gold behind every
## other day 5 tool. All of it chunky pixel sprites, no soft blurs, so it matches the painted look.
## barn.gd owns one and tells it what the tools are doing (tools, strike).

const PUFF := [
	["..####..", ".######.", "########", "########", "########", "########", ".######.", "..####.."],
	["..###...", ".#####..", "###.###.", "##...###", "###..###", ".######.", "..####..", "........"],
	["........", ".##..#..", ".#......", "......#.", "..#...##", ".##.....", "....#...", "........"]]
const STAR := [["...#...", "...#...", "..###..", "#######", "..###..", "...#...", "...#..."],
	[".......", "...#...", "...#...", ".#####.", "...#...", "...#...", "......."], [".......", ".......", "...#...", "..###..", "...#...", ".......", "......."]]
const DOT := [["####", "####", "####", "####"], [".##.", "####", "####", ".##."], ["....", ".##.", ".##.", "...."]]

static var _tex := {}

var barn: Node3D
var bits := []                 # {node, frames, t, life, vel, fall, size, grow}
var bolts: MeshInstance3D      # the lightning, redrawn a few times a second
var bolt_mat: StandardMaterial3D
var bolt_in := 0.0
var bolt_left := 0.0           # how much longer this flash shows
var steam_in := 0.0
var glint_in := 0.0
var last := Vector3.ZERO


func _ready() -> void:
	bolts = MeshInstance3D.new()
	bolts.mesh = ImmediateMesh.new()
	bolts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt_mat = _mat(null)
	bolt_mat.vertex_color_use_as_albedo = true
	bolt_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(bolts)

static func _mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.render_priority = 40              # over the tool in your hand
	m.disable_fog = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if tex: m.albedo_texture = tex
	return m

static func _frame(rows: Array) -> Texture2D:
	var key := hash(rows)
	if not _tex.has(key):
		var im := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[0].length():
				if rows[y][x] == "#": im.set_pixel(x, y, Color(1, 1, 1) if y < rows.size() * 0.6 else Color(0.86, 0.88, 0.94))
		_tex[key] = ImageTexture.create_from_image(im)
	return _tex[key]

## One sprite: it plays its frames over its life, then goes
func bit(frames: Array, at: Vector3, vel: Vector3, col: Color, size: float, life: float, fall := 0.0, grow := 0.0) -> void:
	if bits.size() > 90: return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(size, size)
	mi.mesh = q
	var m := _mat(_frame(frames[0])); m.albedo_color = col
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = at
	bits.append({"node": mi, "frames": frames, "t": 0.0, "life": life, "vel": vel, "fall": fall, "grow": grow})

func puff(at: Vector3, n := 1) -> void:
	for i in n:
		bit(PUFF, at + _any(0.02), Vector3(randf_range(-0.12, 0.12), randf_range(0.22, 0.45), 0.05), Color("f4f6fb") if randf() < 0.7 else Color("cfd8e6"),
			randf_range(0.05, 0.085), randf_range(0.5, 0.9), -0.1, 0.9)

func glitter(at: Vector3, col: Color, n := 1, spread := 0.03) -> void:
	for i in n:
		bit(STAR, at + _any(spread), Vector3(randf_range(-0.1, 0.1), randf_range(-0.05, 0.14), 0.02), col, randf_range(0.022, 0.04), randf_range(0.3, 0.6))

func embers(at: Vector3, n := 14) -> void:
	for i in n:
		var a := randf() * TAU; var s := randf_range(0.35, 0.95)
		bit(DOT, at, Vector3(cos(a) * s, sin(a) * s * 0.8 + 0.35, randf_range(0.0, 0.3)), [Color("ffef9a"), Color("ff9a2e"), Color("ff5a1f")][i % 3],
			randf_range(0.009, 0.018), randf_range(0.35, 0.75), 1.9)

static func _any(r: float) -> Vector3:
	return Vector3(randf_range(-r, r), randf_range(-r, r), randf_range(0, r * 0.5))

## Steam out of a tool's own chimney, the way it points (Liam, Dec 29: it came from beside the tool, and hid your work)
func steam(tool: Node3D, n := 1) -> void:
	var m: MeshInstance3D = null
	for c in tool.find_children("chimney", "MeshInstance3D", true, false):
		if c.is_visible_in_tree(): m = c
	if m == null:                                  # (the Twin nailer has no chimney: out of the end of its air tank)
		for c in tool.find_children("tank", "MeshInstance3D", true, false):
			if c.is_visible_in_tree(): m = c
	if m == null: return
	var b := m.get_aabb(); var ax := b.size.max_axis_index()
	var end := b.get_center(); var foot := end
	var far: float = b.end[ax] if absf(b.end[ax]) > absf(b.position[ax]) else b.position[ax]      # (its mouth is the end away from the boiler)
	end[ax] = far
	var at := m.global_transform * end
	var way := (at - m.global_transform * foot).normalized()
	for i in n:
		bit(PUFF, at + _any(0.004), way * randf_range(0.16, 0.30) + Vector3(randf_range(-0.03, 0.03), 0.06, 0.0), Color("f4f6fb") if randf() < 0.7 else Color("cfd8e6"),
			randf_range(0.022, 0.034), randf_range(0.35, 0.6), -0.12, 1.1)

## A handful of lightning: jagged bolts from here to these places
func lightning(from: Array, to: Array, col: Color) -> void:
	var im: ImmediateMesh = bolts.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, bolt_mat)
	for n in to.size():
		var a: Vector3 = from[n % from.size()]; var b: Vector3 = to[n]
		var side := (b - a).cross(barn.cam.global_basis.z).normalized()
		var pts := [a]
		for s in range(1, 6): pts.append(a.lerp(b, s / 6.0) + side * randf_range(-0.22, 0.22) * a.distance_to(b))
		pts.append(b)
		for w in [[0.0058, col], [0.0024, Color("ffffff")]]:
			for s in pts.size() - 1:
				var u: Vector3 = (pts[s + 1] - pts[s]).cross(barn.cam.global_basis.z).normalized() * w[0]
				for v in [pts[s] - u, pts[s] + u, pts[s + 1] + u, pts[s] - u, pts[s + 1] + u, pts[s + 1] - u]:
					im.surface_set_color(w[1])
					im.surface_add_vertex(v)
	im.surface_end()
	bolts.visible = true
	bolt_left = 0.08

## A hammer blow: what flies off depends on the hammer
func strike(tool_name: String, at: Vector3, hammer: Node3D) -> void:
	match tool_name:
		"Steam nailer", "Twin nailer": steam(hammer, 3)
		"Hammer of Hephaestus":
			embers(at, 20)
			glitter(at, Color("ffb347"), 4, 0.05)
		"Bronze hammer", "Silver hammer": glitter(at, Color("ffe9a0"), 5, 0.05)

## Every frame, what's in your hand: its name, where its working end is, and whether it's at work
func tools(tool_name: String, at: Vector3, working: bool, dt: float, tool: Node3D = null) -> void:
	bolt_left -= dt
	bolts.visible = bolts.visible and working and bolt_left > 0.0 and tool_name in ["Trident", "Lightning trimmer"]
	if not working:
		last = at
		return
	steam_in -= dt; bolt_in -= dt; glint_in -= dt
	match tool_name:
		"Steam plow":
			if steam_in <= 0.0:
				steam_in = 0.09
				if tool: steam(tool)
		"Trident":
			if bolt_in <= 0.0:                    # a flash now and then, not a storm (Liam, Dec 29)
				bolt_in = randf_range(0.14, 0.34)
				var b: Basis = barn.cam.global_basis
				var prongs := [at + b * Vector3(-0.05, 0.02, 0.01), at + b * Vector3(-0.01, 0.055, 0.01), at + b * Vector3(0.035, 0.07, 0.01)]
				var ends := []
				for n in randi_range(1, 2):
					var a := randf() * TAU
					ends.append(at + b * Vector3(cos(a) * randf_range(0.08, 0.14), sin(a) * randf_range(0.08, 0.14), 0.0))
				prongs.shuffle()
				lightning(prongs, ends, Color("4fd0ff"))
				glitter(ends[0], Color("bff2ff"), 1, 0.01)
		"Lightning trimmer":
			if bolt_in <= 0.0:
				bolt_in = randf_range(0.14, 0.34)
				var b: Basis = barn.cam.global_basis
				var ends := []
				for n in randi_range(1, 2): ends.append(at + b * Vector3(randf_range(-0.14, 0.05), randf_range(0.02, 0.15), 0.0))
				lightning([at, at + b * Vector3(0.03, -0.02, 0.01)], ends, Color("ffd84a"))
				glitter(ends[0], Color("fff3b0"), 1, 0.01)
		_:
			if Game.act() >= 3 and glint_in <= 0.0 and at.distance_to(last) > 0.012:
				glint_in = 0.06
				glitter(at, Color("ffe07a") if tool_name.begins_with("Gold") or tool_name.begins_with("Bronze") else Color("eaf4ff"))
				last = at

func _process(dt: float) -> void:
	for i in range(bits.size() - 1, -1, -1):
		var b: Dictionary = bits[i]
		b.t += dt
		b.vel.y -= b.fall * dt
		var n: MeshInstance3D = b.node
		n.position += b.vel * dt
		n.scale = Vector3.ONE * (1.0 + b.grow * b.t / b.life)
		if b.t >= b.life:
			n.queue_free()
			bits.remove_at(i)
		else: n.material_override.albedo_texture = _frame(b.frames[mini(int(b.t / b.life * b.frames.size()), b.frames.size() - 1)])
