extends "res://scripts/ending/olympus.gd"
## The Olympus ending (Dec 27), from Liam's idea: "you hammer the constellation into the sky using the
## mechanics you've been using. You pop out the old stars, scrape off the stardust, pull out an asteroid belt, then
## hammer in the new stars. You grab your divine tools from that table beforehand."
## Liam's notes on it, also Dec 27: no tool names on the table, six stars like every horseshoe's six nails, the hammer
## goes where your hand goes, one hit a nail, and it all just looks like the night sky. Then: the stars and dust are up
## there before the camera is, you clear every bit of the dust yourself, and the nails face you.
## The details (which tools, the words, how long it takes) are Claude's stand-ins.
## The place itself (the temple, the clouds, the sky, the voice) is olympus.gd, which this builds on.
##
## state: rise -> table (take the four things) -> climb -> oldstars -> dust -> belt -> nails -> sky -> end
##
## The work happens on a flat, see-through patch `work`, as far from the camera and as big as a hoof in the barn, so the tools
## look and handle the same. When it's done the patch is made ten times bigger and ten times further off (it looks
## the same), and the camera pulls back to show it hanging over the temple.

const Kit := preload("res://scripts/shoes/kit.gd")
const Picks := preload("res://scripts/barn/picks.gd")
const Pulloffs := preload("res://scripts/shoes/pulloffs.gd")
const MagicScript := preload("res://scripts/look/magic.gd")
const KSfx := preload("res://scripts/kitchen/kitchen_sfx.gd")

const TABLE_TOP := 1.005
const WORK_CAM := Vector3(0, 6.0, 12.5)    # where you stand to work on the sky ...
const PITCH := 0.40                        # ... looking up this much: nothing but sky
const FAR := 1.95                          # how far off the patch is, like the hoof in the barn
const SIZE := 1.9                          # the patch's square, in the hoof's units
const GRID := 114                          # the dust's points each way
const SWEEP := 0.17                        # how wide the trident clears
const WISP := 10.0                         # a cut-off bit of dust smaller than this (in dust points) blows away by itself
const STAR_NEED := 105.0                   # pixels of drag to pull an old star (a find in the barn takes 120)
const BELT_NEED := 330.0                   # ... and the whole asteroid belt
const NEAR := 0.055                        # how close the hammer must land, as a share of the screen's height (as in the barn)
const DEEP := {"top": Color("080a24"), "horizon": Color("28357c"), "low": Color("0e1230")}      # the night sky
const GROW := 10.0
const GOLDEN := Color(1.18, 0.86, 0.36)     # the pincers' steel, turned to gold
const NAIL_BOW := 0.34                     # how far the star nails lean out, each straight away from the middle of the shoe, so you see their shanks (Liam, Dec 29)
const LAST_BIT := 700                      # with fewer points of dust than this left, what's left shines brighter
const NAIL_OUT := [0.17, 0.012]            # how far a star's head stands off the sky, before and after its one hit
const HOLES := [-30, 10, 50, 130, 170, 210]              # round the shoe, three a side like every shoe in the barn
const OLD_AT := [Vector2(-0.33, 0.30), Vector2(0.06, 0.40), Vector2(0.37, 0.20), Vector2(-0.12, 0.07), Vector2(-0.40, -0.14), Vector2(0.22, -0.24)]
const ROCKS := 11
# what the voice says (stand-ins)
const SAY_TAKE := "Every hero here has a place among the stars. Take up your tools, and make yours."
const SAY_STEP := {"oldstars": "Pull out the old stars.", "dust": "Scrape away the stardust.", "belt": "Drag out the asteroid belt.", "nails": "Now hammer in your own."}

var props := []                   # what's on the table: {id, name, node, at, up, taken}
var over = null                   # the one under the mouse
var work: Node3D
var patch: ShaderMaterial
var dust := PackedFloat32Array()  # how thick the stardust is at each point, 0..1
var dust_im: Image
var dust_tex: ImageTexture
var dust_left := GRID * GRID                # points of dust still there, but for the wisps
var wisps := {}                   # points of cut-off scraps, blowing away
var next_look := 0.0              # when to look for scraps again ...
var look_due := false             # ... if any dust has gone since the last look
var last_bit := 0.0               # 0..1: how much the last of it shines
var dust_gone := false            # all clear: the next step comes when you lift the mouse
var dust_dirty := false
var trident: Node3D
var pincers: Node3D
var hammer_tool: Node3D
var hammer_pivot: Node3D
var swing := 0.0
var magic: Node3D
var mouse := Vector2(-999, -999)
var down := false
var last_p := Vector2.INF
var old := []                     # the old stars: {node, at, rot, out}
var belt := []                    # the asteroids: {node, u, at, size, shown, loose, off, spin}
var nails := []                   # the star nails: {root, head, shank, at, driven, len, glow}
var grip = null                   # what the pincers hold: an old star, or an asteroid
var grip_from := Vector2.ZERO
var pull := 0.0
var creaked := 0.0
var figure_lines := []
var streaks := []                 # shooting stars: {node, t, from, to}
var next_streak := 4.0


func _ready() -> void:
	KSfx.bake_all()
	super()

# ---------- the table ----------

func _build_table() -> void:
	add_child(Pix.model("res://models/olympus_table.glb", 2.4, {"dither": 0.4, "spec": 0.2}))
	# the tools lie with their working ends away from you
	var lie := Basis(Vector3.UP, PI)
	_prop("trident", "Trident", "res://models/trident.glb", Transform3D(Basis(Vector3.UP, 0.10) * lie.scaled(Vector3.ONE * 1.9), Vector3(-0.44, TABLE_TOP + 0.03, -0.25)))
	_prop("pincers", "Golden pincers", "res://models/pulloffs.glb", Transform3D(Basis(Vector3.UP, 0.04) * lie.scaled(Vector3.ONE * 1.5), Vector3(-0.14, TABLE_TOP + 0.03, -0.25)), GOLDEN)
	_prop("hammer", "Hammer of Hephaestus", "res://models/hephaestus_hammer.glb", Transform3D(Basis(Vector3.UP, -0.05) * Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD).scaled(Vector3.ONE * 1.6), Vector3(0.13, TABLE_TOP + 0.05, -0.21)))
	nail = Finds.make_mesh("goldnail")
	nail.scale = Vector3.ONE * 1.5
	_add(nail, Vector3(0.54, TABLE_TOP + 0.13, 0.0))
	nail_glow = Geo.mesh(Geo.plane(0.36, 0.36), Geo.additive(glow_tex))
	_add(nail_glow, nail.position)
	props.append({"id": "nail", "name": "Golden nail", "node": nail, "at": nail.position, "up": 0.0, "taken": false})

func _prop(id: String, label: String, file: String, tr: Transform3D, tint := Color.WHITE) -> void:
	var n := Pix.model(file, 3.4, {"dither": 0.4, "spec": 0.35, "rough": 0.6, "tint": tint})
	add_child(n)
	n.transform = tr
	props.append({"id": id, "name": label, "node": n, "at": tr.origin, "up": 0.0, "taken": false})

## Up through the clouds to the temple and in to the table
func _rise() -> void:
	tw.tween(1.4, func(k: float): white.color.a = 1 - k)
	var path := [Vector3(0, -2.5, 15), Vector3(0.4, -0.6, 12.5), Vector3(0.3, 1.6, 9.5), Vector3(0.1, 2.2, 5.0), Vector3(0.05, 2.12, 1.38)]
	var look := [Vector3(0, -1.6, 0), Vector3(0, 0.2, 0), Vector3(0, 1.6, 0), Vector3(0, 1.3, 0), Vector3(0.05, TABLE_TOP - 0.10, 0.0)]
	Sfx.play("dayBell", 0.5, 0.8, true)
	tw.later(4.6, func(): say(SAY_WELCOME))
	tw.tween(7.5, func(k: float):
		var e := Geo.ease_in_out(k)
		cur_pos = catmull(path, e)
		cur_look = catmull(look, e),
		func():
			say(SAY_TAKE)
			state = "table")

## The thing on the table under the mouse, or null
func _prop_at(pos: Vector2):
	var best = null
	var bd := get_viewport().get_visible_rect().size.y * 0.13
	for p in props:
		if p.taken: continue
		var a := cam.unproject_position(p.at + Vector3(0, 0, 0.02))
		var b := a if p.id == "nail" else cam.unproject_position(p.at + Vector3(0, 0, 0.46))
		var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, a, b))
		if d < bd: bd = d; best = p
	return best

## Take one: it flies up into your hand
func take(p: Dictionary) -> void:
	if p.taken: return
	p.taken = true
	if over == p: over = null
	var n: Node3D = p.node
	var from := n.position; var b := n.basis
	Sfx.play("settle", 0.7); Sfx.play("ding", 0.5, 0.9 + 0.12 * props.filter(func(q): return q.taken).size())
	for i in 10: _burst(p.at + Vector3(randf_range(-0.05, 0.05), 0.03, 0.4 * randf() if p.id != "nail" else 0.0), 1)
	if p.id == "nail": tw.tween(0.4, func(k: float): nail_glow.scale = Vector3.ONE * (1 - k) + Vector3.ONE * 0.001, func(): nail_glow.visible = false)
	tw.tween(0.6, func(k: float):
		var e := k * k * (3 - 2 * k)
		n.position = from.lerp(cam.global_position + cam.global_basis * Vector3(0.12, -0.42, -0.5), e) + Vector3(0, sin(k * PI) * 0.16, 0)
		n.basis = Basis(Vector3.RIGHT, 0.7 * e) * b,
		func(): n.visible = false)
	if props.all(func(q): return q.taken):
		state = "climb"
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		hush()
		tw.later(0.9, _climb)

# ---------- up into the night ----------

func _climb() -> void:
	Sfx.play("dayBell", 0.8, 1.0, true)
	_build_stars()
	_build_work()
	voice.anchor_top = 0.93; voice.anchor_bottom = 0.93
	# the sky you'll work on is up there from the start, ten times bigger and ten times further off; from where you
	# end up it looks just the same as close by, so it can be swapped for the near one unseen
	_hang(GROW)
	work.visible = true
	var path := [cur_pos, Vector3(0, 1.95, 4.6), Vector3(0, 3.2, 9.6), WORK_CAM]
	var look := [cur_look, Vector3(0, 1.8, 0), Vector3(0, 4.2, -2.0), WORK_CAM + _ahead_dir() * 14.0]
	tw.tween(5.6, func(k: float):
		var e := Geo.ease_in_out(k)
		cur_pos = catmull(path, e)
		cur_look = catmull(look, e)
		_night(smoothstep(0.0, 0.5, e)),               # night has fallen before you look up
		func():
			_hang(1.0)
			tw.later(0.3, _begin.bind("oldstars")))

## Hang the patch this many times bigger and further off (from WORK_CAM it always looks the same)
func _hang(times: float) -> void:
	work.basis = Basis(Vector3.RIGHT, PITCH).scaled(Vector3.ONE * times)
	work.position = WORK_CAM + (_ahead_dir() * FAR + Basis(Vector3.RIGHT, PITCH).y * 0.045) * times

static func _ahead_dir() -> Vector3:
	return Vector3(0, sin(PITCH), -cos(PITCH))

## How far night has fallen, 0..1
func _night(e: float) -> void:
	for n in DAY: sky.set_shader_parameter(n, DAY[n].lerp(DEEP[n], e))
	sky.set_shader_parameter("sun_on", 1.0 - e)
	sky.set_shader_parameter("streaks", 1.0 - e)
	sky.set_shader_parameter("small_stars", e)
	env.ambient_light_color = Color("dcd0f0").lerp(Color("6f7fe0"), e)
	env.ambient_light_energy = 0.55 * (1 + 0.15 * e)
	env.fog_light_color = Color("f3c895").lerp(Color("1a2150"), e)
	sun.light_color = Color("ffe2b0").lerp(Color("ffdfae"), e)
	sun.light_energy = 1.25 * (1 - 0.45 * e)
	for s in stars: s.a = e * s.bright
	if hero_mat: hero_mat.albedo_color.a = e * HERO_FAINT
	if patch: patch.set_shader_parameter("fade", e)

## The big stars, smaller and dimmer where you'll be working so they don't get mixed up with yours
func _build_stars() -> void:
	super()
	for s in stars:
		var near: bool = s.sprite.position.normalized().angle_to(_ahead_dir()) < 0.5
		s.sprite.scale = Vector3.ONE * (0.3 if near else 0.62)
		if near: s.bright *= 0.6
	_build_heroes()

## Behind your constellation, the real ones from the Perseus story: Pegasus, Andromeda, Perseus and Cassiopeia (Liam,
## Dec 29), each star in its true place: [hours round the sky, degrees up it, how bright 0..1]. In our sky Pegasus flies
## upside down, so the whole group is turned round together, never mirrored, to put him upright.
const HERO_STARS := {
	"enif": [21.736, 9.88, 1.0], "biham": [22.170, 6.20, 0.55], "homam": [22.691, 10.83, 0.6], "markab": [23.079, 15.21, 0.9], "scheat": [23.063, 28.08, 0.9], "algenib": [0.220, 15.18, 0.75],
	"alpheratz": [0.140, 29.09, 1.0], "matar": [22.717, 30.22, 0.65], "iota": [22.117, 25.35, 0.5], "sadalbari": [22.833, 24.60, 0.5], "jih": [21.744, 25.65, 0.45],
	"delta_and": [0.655, 30.86, 0.6], "mirach": [1.162, 35.62, 1.0], "almach": [2.065, 42.33, 1.0], "mu_and": [0.946, 38.50, 0.5], "nu_and": [0.830, 41.08, 0.45],
	"mirfak": [3.405, 49.86, 1.0], "algol": [3.136, 40.96, 0.9], "gamma_per": [3.080, 53.51, 0.65], "eta_per": [2.845, 55.90, 0.5], "delta_per": [3.715, 47.79, 0.65], "epsilon_per": [3.964, 40.01, 0.65], "xi_per": [3.983, 35.79, 0.5], "zeta_per": [3.902, 31.88, 0.65], "rho_per": [3.086, 38.84, 0.5],
	"caph": [0.153, 59.15, 0.9], "schedar": [0.675, 56.54, 0.95], "gamma_cas": [0.945, 60.72, 0.95], "ruchbah": [1.430, 60.24, 0.8], "segin": [1.907, 63.67, 0.6],
}
const HERO_LINES := [
	["enif", "biham", "homam", "markab", "algenib", "alpheratz", "scheat", "markab"], ["scheat", "matar"], ["scheat", "sadalbari", "iota", "jih"],
	["alpheratz", "delta_and", "mirach", "almach"], ["mirach", "mu_and", "nu_and"],
	["eta_per", "gamma_per", "mirfak", "delta_per", "epsilon_per", "xi_per", "zeta_per"], ["mirfak", "algol", "rho_per"],
	["caph", "schedar", "gamma_cas", "ruchbah", "segin"],
]
const HERO_TURN := 174.0                    # degrees round from how it hangs in the real sky
const HERO_SIZE := 0.66                     # a bit smaller than life, so it all fits round your horseshoe
const HERO_MID := [1.0, 31.0]               # this spot of it (hours, degrees) goes ...
const HERO_AT := Vector2(-0.06, 0.37)         # ... here: radians right, and up from level
const HERO_FAINT := 0.42                    # how strong the lines are at most
var hero_mat: StandardMaterial3D

## Which way a star is, from its place in the real sky
static func _hero_dir(star: Array) -> Vector3:
	var ra: float = (star[0] - HERO_MID[0]) * TAU / 24.0; var de := deg_to_rad(star[1]); var d0 := deg_to_rad(HERO_MID[1])
	var k := 2.0 / (1.0 + sin(d0) * sin(de) + cos(d0) * cos(de) * cos(ra))                  # laid flat, as on a star map ...
	var p := Vector2(-cos(de) * sin(ra), cos(d0) * sin(de) - sin(d0) * cos(de) * cos(ra)) * k      # ... seen from below: east is left
	p = p.rotated(deg_to_rad(HERO_TURN)) * HERO_SIZE
	return (Basis(Vector3.RIGHT, HERO_AT.y) * Vector3(p.x + HERO_AT.x, p.y, -1.0)).normalized()

func _build_heroes() -> void:
	var dirs := {}
	for id in HERO_STARS: dirs[id] = _hero_dir(HERO_STARS[id])
	for s in stars:                                                  # the sky's other stars keep out of their way
		if dirs.values().any(func(d): return s.sprite.position.normalized().angle_to(d) < 0.05): s.bright = 0.0
	for id in HERO_STARS:
		var b: float = HERO_STARS[id][2]
		var sp := _star(0.7 + 0.95 * b)
		sp.position = dirs[id] * 88.0
		stars.append({"sprite": sp, "phase": randf() * TAU, "bright": 0.6 + 0.4 * b, "a": 0.0})
	# a fine dotted line between them, stopping short of each star
	hero_mat = StandardMaterial3D.new()
	hero_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hero_mat.disable_fog = true
	hero_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hero_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hero_mat.render_priority = -2
	hero_mat.albedo_color = Color("9fb4f0", 0.0)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, hero_mat)
	for line in HERO_LINES:
		for i in line.size() - 1:
			var a: Vector3 = dirs[line[i]] * 89.0; var b: Vector3 = dirs[line[i + 1]] * 89.0
			var far := a.distance_to(b); var n := int((far - 2.6) / 0.62)
			for k in n:
				var c := a.lerp(b, (1.3 + (k + 0.5) * (far - 2.6) / n) / far)
				var side := c.cross(Vector3.UP).normalized() * 0.10; var up := side.cross(c).normalized() * 0.10
				for q in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]: im.surface_add_vertex(c + side * q[0] + up * q[1])
	im.surface_end()
	var m := MeshInstance3D.new()
	m.name = "Heroes"
	m.mesh = im
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

func _begin(what: String) -> void:
	state = what
	say(SAY_STEP[what])
	_show_tools()

# ---------- building the patch of sky ----------

func _build_work() -> void:
	work = Node3D.new()
	add_child(work)
	_hang(1.0)
	work.visible = false
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	# a thin, roundish cloud of stardust, soft at the rim. Anything too faint to see is left out, so none of it hides
	var noise := FastNoiseLite.new(); noise.seed = 4; noise.frequency = 0.035
	dust.resize(GRID * GRID)
	for j in GRID:
		for i in GRID:
			var p := _spot(i, j)
			var out := Vector2(p.x / 0.74, (p.y - 0.01) / 0.64).length() + noise.get_noise_2d(i, j) * 0.13
			var thick := smoothstep(1.0, 0.45, out)
			dust[j * GRID + i] = thick if thick > 0.2 else 0.0
	dust_im = Image.create(GRID, GRID, false, Image.FORMAT_R8)
	dust_tex = ImageTexture.create_from_image(dust_im)
	_paint_dust()
	patch = ShaderMaterial.new()
	patch.shader = preload("res://scripts/ending/olympus_sky.gdshader")
	patch.set_shader_parameter("dust_tex", dust_tex)
	patch.set_shader_parameter("size", SIZE)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(SIZE, SIZE); q.mesh = qm
	q.material_override = patch
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	work.add_child(q)
	var all: Node3D = load("res://models/olympus_sky.glb").instantiate()
	var make := func(n: String, opts: Dictionary) -> MeshInstance3D:
		var mi: MeshInstance3D = all.get_node(n).duplicate()
		mi.position = Vector3.ZERO
		Pix.paint_model(mi, 1.7, {"dither": 0.4, "levels": 11.0}.merged(opts))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi
	var face := Basis(Vector3.RIGHT, PI / 2)          # the models face up: turn them to face you
	# the old stars, burnt out and crooked
	for at in OLD_AT:
		var g := Geo.group(work)
		g.position = Vector3(at.x, at.y, 0.035)
		g.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3), rng.randf() * TAU)
		var mi: MeshInstance3D = make.call("old_star", {"glow": Color(0.10, 0.06, 0.12)})
		mi.basis = face.scaled(Vector3.ONE * rng.randf_range(1.0, 1.25))
		g.add_child(mi)
		old.append({"node": g, "at": g.position, "rot": g.rotation, "out": false})
	# the asteroid belt: big rocks in a line that dips across the patch, with rubble between
	for i in ROCKS * 3 - 2:
		var u := float(i) / (ROCKS * 3 - 3)
		var big := i % 3 == 0
		var p := Vector3(lerpf(-0.50, 0.50, u), 0.24 - 0.62 * u + 0.17 * sin(u * PI * 1.9) + (0.0 if big else rng.randf_range(-0.03, 0.03)), 0.045 if big else 0.03)
		var mi: MeshInstance3D = make.call("rock_" + "abc"[rng.randi() % 3], {"glow": Color(0.09, 0.06, 0.10)})
		# a rock past the edge of the dust shows when the nearest dust inward goes (they used to pop in at the end: Liam, Dec 29)
		var watch := p
		while _dust_at(watch) < 0.35 and watch.length() > 0.05: watch *= 0.95
		var g := Geo.group(work)
		g.position = p
		g.add_child(mi)
		mi.basis = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		g.visible = false
		belt.append({"node": g, "u": u, "at": p, "watch": watch, "under": _dust_at(watch), "size": rng.randf_range(0.85, 1.2) if big else rng.randf_range(0.22, 0.4), "big": big, "shown": -1.0, "loose": false, "off": Vector3.ZERO,
			"thrown": Vector3.ZERO, "spin": Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))})
	# the star nails: a head, and a shank that gets shorter as it's driven in
	for a in HOLES:
		var w := deg_to_rad(a + 180.0)
		var root := Geo.group(work)
		root.position = Vector3(cos(w) * 0.40, sin(w) * 0.40 * 1.15 + 0.02, 0.0)
		var out := Vector2(root.position.x, root.position.y - 0.02).normalized() * NAIL_BOW
		root.quaternion = Quaternion(Vector3.UP, Vector3(out.x, out.y, 1).normalized())
		root.visible = false
		var shank: MeshInstance3D = make.call("star_shank", {"glow": Color(0.30, 0.19, 0.05)})
		var head: MeshInstance3D = make.call("star_head", {"glow": Color(0.30, 0.20, 0.04)})
		root.add_child(shank); root.add_child(head)
		nails.append({"root": root, "head": head, "shank": shank, "at": root.position, "w": w, "driven": false, "len": NAIL_OUT[0], "glow": null, "ready": false})
	nails.sort_custom(func(x, y): return atan2(x.at.x, -x.at.y) < atan2(y.at.x, -y.at.y))        # from the left heel round to the right
	for n in nails: _set_nail(n)
	all.free()
	# the tools in your hand, held as in the barn
	trident = Node3D.new(); cam.add_child(trident)
	Picks._blender(trident, Picks.PICKS_ACT3[3])
	Kit.as_hand_tool(trident)
	pincers = Pulloffs.make(); cam.add_child(pincers)
	for mi in pincers.find_children("*", "MeshInstance3D", true, false):
		var m: ShaderMaterial = mi.get_surface_override_material(0).duplicate()
		m.set_shader_parameter("tint", GOLDEN)
		mi.set_surface_override_material(0, m)
	hammer_tool = Node3D.new(); cam.add_child(hammer_tool)
	var b := Kit.posed_strike("x", 1.45)
	var hand := b * Vector3(0, 0.065, -0.21)
	hammer_pivot = Node3D.new(); hammer_tool.add_child(hammer_pivot)
	hammer_pivot.position = hand
	var hm: Node3D = load("res://models/hephaestus_hammer.glb").instantiate()
	hm.basis = b; hm.position = -hand
	hammer_pivot.add_child(hm)
	Kit.as_hand_tool(hammer_tool)
	var ember := hm.find_child("ember", true, false) as MeshInstance3D
	if ember:
		var m: ShaderMaterial = ember.get_surface_override_material(0).duplicate()
		m.set_shader_parameter("emission", Color(0.42, 0.1, 0.0))
		ember.set_surface_override_material(0, m)
	for t in [trident, pincers, hammer_tool]: t.visible = false
	magic = MagicScript.new()
	magic.barn = self
	add_child(magic)

## Where a dust point is on the patch
static func _spot(i: int, j: int) -> Vector2:
	return Vector2((i + 0.5) / GRID - 0.5, 0.5 - (j + 0.5) / GRID) * SIZE

func _paint_dust() -> void:
	var by := PackedByteArray(); by.resize(GRID * GRID)
	for k in GRID * GRID: by[k] = int(dust[k] * 255.0)
	dust_im.set_data(GRID, GRID, false, Image.FORMAT_R8, by)
	dust_tex.update(dust_im)

func _dust_at(p: Vector3) -> float:
	var i := int((p.x / SIZE + 0.5) * GRID); var j := int((0.5 - p.y / SIZE) * GRID)
	return dust[j * GRID + i] if i >= 0 and j >= 0 and i < GRID and j < GRID else 0.0

# ---------- the tools ----------

## Where the mouse is on the patch (its own units), or `high` in front of it; null if it's nowhere near
func _on_work(pos: Vector2, high := 0.0):
	var o := work.to_local(cam.project_ray_origin(pos))
	var d := work.global_basis.inverse() * cam.project_ray_normal(pos)
	if d.z > -1e-4: return null
	var p := o - d * ((o.z - high) / d.z)
	return Vector2(p.x, p.y) if absf(p.x) < 3.0 and absf(p.y) < 3.0 else null

func _show_tools() -> void:
	if trident == null: return
	pincers.visible = state in ["oldstars", "belt"]
	trident.visible = state == "dust"
	hammer_tool.visible = state == "nails"
	var p = _on_work(mouse)
	if p == null or mouse.x < 0:
		for t in [trident, pincers, hammer_tool]: t.visible = false
		return
	var at := work.to_global(Vector3(p.x, p.y, 0.02))
	match state:
		"oldstars", "belt":
			var g = grip if grip != null else _grab_at(mouse)
			if grip != null: at = grip.node.global_position
			pincers.set_meta("want", Pulloffs.SHUT if grip != null else (Pulloffs.OPEN if g != null else Pulloffs.REST))
			Kit.place_tool(pincers, cam, at)
		"dust": Kit.place_tool(trident, cam, at)
		"nails":
			# it goes wherever your hand goes, clear of the nails, and comes down to the sky when you swing
			var high := 0.17 - 0.14 * sin(minf(1.0, swing / 0.16) * PI)
			p = _on_work(mouse, high)
			Kit.place_tool(hammer_tool, cam, work.to_global(Vector3(p.x, p.y, high)))

## The old star or asteroid the pincers would grab here
func _grab_at(pos: Vector2):
	var best = null; var bd := 46.0
	for x in (old if state == "oldstars" else belt):
		if x.get("out", false) or not x.get("big", true): continue
		var d := cam.unproject_position(x.node.global_position).distance_to(pos)
		if d < bd: bd = d; best = x
	return best

## The star nail under the hammer, or null
func _nail_at(pos: Vector2):
	var best = null; var bd := get_viewport().get_visible_rect().size.y * NEAR
	for n in nails:
		if not n.ready or n.driven: continue
		var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, cam.unproject_position(n.head.global_position), cam.unproject_position(n.root.global_position)))
		if d < bd: bd = d; best = n
	return best

# ---------- 1: the old stars ----------

func _grab(pos: Vector2) -> void:
	grip = _grab_at(pos)
	if grip == null: return
	grip_from = pos
	pull = 0.0; creaked = 0.0
	Sfx.play("click")

func _tug(pos: Vector2) -> void:
	var need := STAR_NEED if state == "oldstars" else BELT_NEED
	pull = clampf(pos.distance_to(grip_from) / need, 0.0, 1.0)
	if pull - creaked > (0.24 if state == "oldstars" else 0.12):
		creaked = pull
		Sfx.play("creak", 0.25, 1.6 if state == "oldstars" else 1.1)
	var a = _on_work(grip_from); var b = _on_work(pos)
	var v: Vector2 = b - a if a != null and b != null else Vector2.ZERO
	if state == "oldstars":
		var lean := v.limit_length(0.08) * pull
		grip.node.position = grip.at + Vector3(lean.x, lean.y, 0.012 + 0.05 * pull)
		if pull >= 1.0: _pop_star(grip, v)
	else: _drag_belt(v)

func _let_go() -> void:
	if grip == null: return
	if state == "oldstars":
		grip.node.position = grip.at; grip.node.rotation = grip.rot
	else:
		for r in belt: r.loose = false       # it settles back (see _process)
	grip = null
	pull = 0.0
	Sfx.play("click")

## An old star comes out, tumbles off and falls away as a shooting star
func _pop_star(s: Dictionary, v: Vector2) -> void:
	grip = null; pull = 0.0
	s.out = true
	hush()
	Sfx.play("nailOut", 0.6); Sfx.play("k_pop", 0.6)
	var n: Node3D = s.node
	magic.glitter(n.global_position, Color("ffb9a0"), 7, 0.05)
	var from := n.position; var way := Vector3(v.x, v.y, 0).normalized() * 0.7 + Vector3(0, 0.25, 0.5)
	tw.tween(0.55, func(k: float):
		n.position = from + way * k + Vector3(0, -1.1 * k * k, 0)
		n.rotation = s.rot + Vector3(5, 3, 7) * k
		n.scale = Vector3.ONE * (1.0 - 0.75 * k),
		func():
			n.visible = false
			_shoot())
	var left := old.filter(func(o): return not o.out).size()
	Sfx.play("ding", 0.35, 1.5 - 0.08 * left)
	if left == 0:
		state = "wait"
		tw.later(0.7, _begin.bind("dust"))

## A shooting star crosses the sky behind
func _shoot() -> void:
	var m := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true
	m.mesh = im; m.material_override = mat
	add_child(m)
	var side := -1.0 if randf() < 0.5 else 1.0
	var d := cam.global_basis
	var c := cam.global_position - d.z * 80.0
	var from := c + d.x * side * randf_range(8, 30) + d.y * randf_range(12, 26)
	streaks.append({"node": m, "t": 0.0, "from": from, "way": (d.x * side * randf_range(18, 34) - d.y * randf_range(10, 20)), "up": d.y})

# ---------- 2: the stardust ----------

func _sweep(to: Vector2) -> void:
	var from := last_p if last_p != Vector2.INF else to
	last_p = to
	var n := maxi(1, ceili(from.distance_to(to) / 0.05))
	var got := 0.0
	var step := SIZE / GRID
	for s in range(1, n + 1):
		var p := from.lerp(to, float(s) / n) + Vector2(0.03, 0.035)          # the prongs reach up and to the right of the mouse
		for j in range(maxi(0, int((0.5 - (p.y + SWEEP) / SIZE) * GRID)), mini(GRID, int((0.5 - (p.y - SWEEP) / SIZE) * GRID) + 1)):
			for i in range(maxi(0, int(((p.x - SWEEP) / SIZE + 0.5) * GRID)), mini(GRID, int(((p.x + SWEEP) / SIZE + 0.5) * GRID) + 1)):
				var k := j * GRID + i
				if dust[k] <= 0.0: continue
				var d := _spot(i, j).distance_to(p) / (SWEEP * (0.86 + 0.28 * fposmod(sin(k * 12.9898) * 43758.5, 1.0)))
				if d >= 1.0: continue
				var take_off := minf(dust[k], 1.5 * (1.0 - d * d))
				dust[k] -= take_off
				if dust[k] < 0.15: dust[k] = 0.0          # no film left behind that you can't see
				got += take_off
	if got <= 0.0: return
	dust_dirty = true
	if got > 2.0:
		hush()
		Sfx.play("grit_dust", minf(1.0, 0.4 + got * 0.01), 1.25, false, 0.0, 0.07)
		var at := work.to_global(Vector3(to.x, to.y, 0.05))
		for i in mini(5, 1 + int(got / 14.0)):
			magic.bit(MagicScript.DOT, at + _any3(0.09), Vector3(randf_range(-0.7, 0.7), randf_range(0.1, 0.8), 0.2), [Color("e8ecff"), Color("a9b6ea"), Color("7585cc"), Color("4a59a4")].pick_random(),
				randf_range(0.012, 0.03), randf_range(0.5, 0.9), 1.6)
		if randf() < 0.5: magic.glitter(at, Color("dfe6ff"), 2, 0.10)

static func _any3(r: float) -> Vector3:
	return Vector3(randf_range(-r, r), randf_range(-r, r), 0)

## You clear all of it (Liam, Dec 27). Only a scrap that's been cut off, too small to spot, blows away by itself.
## It never ends mid-stroke: the belt comes once it's all gone and you've lifted the mouse.
func _dust_tick(dt: float) -> void:
	for k in wisps.keys():
		dust[k] = maxf(0.0, dust[k] - dt * 2.5)
		dust_dirty = true
		if dust[k] <= 0.0: wisps.erase(k)
	next_look -= dt
	if dust_dirty: look_due = true
	if look_due and next_look <= 0.0:
		look_due = false
		next_look = 0.12
		_find_wisps()
	last_bit = move_toward(last_bit, 1.0 if dust_left < LAST_BIT and not look_due else last_bit, dt * 1.5)
	patch.set_shader_parameter("last_bit", last_bit)
	if look_due or dust_left > 0 or not wisps.is_empty(): return
	if not dust_gone:
		dust_gone = true
		hush()
		Sfx.play("ding", 0.6, 1.2)
	if not down: _dust_done()

## Go over the dust piece by piece (points that touch), and let the tiny pieces go
func _find_wisps() -> void:
	var seen := PackedByteArray(); seen.resize(GRID * GRID)
	dust_left = 0
	for k0 in GRID * GRID:
		if dust[k0] <= 0.0 or seen[k0] or wisps.has(k0): continue
		var piece := PackedInt32Array([k0]); seen[k0] = 1
		var much := 0.0
		var at := 0
		while at < piece.size():
			var k := piece[at]; at += 1
			much += dust[k]
			var i := k % GRID
			for q in [k - 1 if i > 0 else -1, k + 1 if i < GRID - 1 else -1, k - GRID, k + GRID]:
				if q < 0 or q >= GRID * GRID or seen[q] or dust[q] <= 0.0 or wisps.has(q): continue
				seen[q] = 1
				piece.append(q)
		if much < WISP:
			for k in piece: wisps[k] = true
		else: dust_left += piece.size()

## On to the belt (any dust still there goes: only when the scene viewer skips ahead)
func _dust_done() -> void:
	state = "wait"
	last_p = Vector2.INF
	wisps.clear()
	var was := dust.duplicate()
	tw.tween(0.5, func(k: float):
		for i in dust.size(): dust[i] = was[i] * (1.0 - k)
		dust_dirty = true)
	tw.later(0.8, _begin.bind("belt"))

# ---------- 3: the asteroid belt ----------

## Drag any big rock: the ones next to it come loose first, then the rest of the line, like pond weed
func _drag_belt(v: Vector2) -> void:
	for r in belt:
		var away: float = absf(r.u - grip.u)
		if not r.loose and away < pull * 1.05 - 0.04:
			r.loose = true
			if r.big:
				hush()
				Sfx.play("clump", 0.8, 1.25 - 0.4 * away)
				for c in 5: magic.bit(MagicScript.DOT, r.node.global_position + _any3(0.04), Vector3(randf_range(-0.4, 0.4), randf_range(-0.1, 0.5), 0.1), [Color("c4a8ac"), Color("957a96"), Color("f0dcc8")][c % 3], randf_range(0.012, 0.024), randf_range(0.35, 0.6), 1.4)
				shake = maxf(shake, 0.05)
		r.off = Vector3(v.x, v.y, 0.12) * (1.0 - 0.45 * away) if r.loose else Vector3(v.x, v.y, 0).limit_length(0.05) * maxf(0.0, 1.0 - away * 3.0)
	if pull >= 1.0: _belt_out(v)

func _belt_out(v: Vector2) -> void:
	var g: float = grip.u if grip != null else 0.5
	grip = null; pull = 0.0
	state = "wait"
	hush()
	Sfx.play("nailOut", 0.7, 0.8); Sfx.play("shoeOff", 0.5, 0.8)
	shake = 0.25
	var way := Vector3(v.x, v.y, 0).normalized() if v.length() > 0.01 else Vector3(1, 0.3, 0).normalized()
	for r in belt:
		r.loose = true
		r.thrown = way                      # it keeps drifting the way you pulled until its turn, not back to where it was (Liam, Dec 29)
		var n: Node3D = r.node
		tw.later(absf(r.u - g) * 0.45, func():
			var from := n.position; var rot := n.rotation
			r.shown = -2.0                      # it's on its own now
			tw.tween(0.9, func(k: float):
				n.position = from + way * (2.2 * k * k + 0.8 * k) + Vector3(0, 0.25 * sin(k * PI), 0.35 * k)
				n.rotation = rot + r.spin * k,
				func(): n.visible = false))
	for i in 3: tw.later(0.8 + i * 0.25, _shoot)
	tw.later(1.7, _split_nail)

# ---------- 4: the new stars ----------

## The golden nail from the barn turns in the middle of the clean sky, and bursts into six star nails, one for
## each hole of the horseshoe
func _split_nail() -> void:
	nail.get_parent().remove_child(nail); work.add_child(nail)
	nail_glow.get_parent().remove_child(nail_glow); work.add_child(nail_glow)
	nail.visible = true; nail_glow.visible = true
	nail.position = Vector3(0, 0, 0.12); nail_glow.position = Vector3(0, 0, 0.08)
	nail.basis = Basis.IDENTITY
	Sfx.play("dayBell", 0.5, 1.3, true)
	tw.tween(0.8, func(k: float): patch.set_shader_parameter("ghost", k))
	tw.tween(1.5, func(k: float):
		nail.rotation.y = k * k * 16.0
		nail.scale = Vector3.ONE * 1.9 * minf(1.0, k * 4.0)
		nail_glow.scale = Vector3.ONE * (0.4 + 2.2 * k * k),
		func():
			nail.visible = false
			nail_glow.visible = false
			shake = 0.2
			Sfx.play("ding", 0.8, 0.8)
			magic.embers(work.to_global(Vector3(0, 0, 0.1)), 24)
			for i in nails.size(): _nail_in(i))

func _nail_in(i: int) -> void:
	var n: Dictionary = nails[i]
	tw.later(i * 0.07, func():
		n.root.visible = true
		tw.tween(0.5, func(k: float):
			var e := Geo.ease_out(k)
			n.root.position = Vector3(0, 0, 0.25).lerp(n.at, e) + Vector3(0, 0, 0.2 * sin(k * PI))
			n.head.rotation.y = (1.0 - e) * 9.0,
			func():
				n.ready = true
				Sfx.play("nail", 0.5, 1.2 + i * 0.05)
				if i == nails.size() - 1: _begin("nails")))

## Put a nail's head at the end of what's still showing of its shank
func _set_nail(n: Dictionary) -> void:
	n.head.position = Vector3(0, n.len, 0)
	n.shank.scale = Vector3(1, maxf(0.02, n.len / 0.10), 1)

## One hit drives a star home, as the Hammer of Hephaestus does in the barn, and it lights.
func hit(n: Dictionary) -> void:
	if n.driven: return
	n.driven = true
	swing = 0.16
	tw.later(0.05, func():
		Sfx.play("nail", 1.0, 1.1)
		shake = 0.16
		magic.strike("Hammer of Hephaestus", n.head.global_position, hammer_tool)
		tw.tween(0.07, func(k: float):
			n.len = lerpf(NAIL_OUT[0], NAIL_OUT[1], k)
			_set_nail(n),
			_light.bind(n)))

func _light(n: Dictionary) -> void:
	hush()
	var lit := nails.filter(func(x): return x.glow != null).size()
	n.shank.visible = false
	Sfx.play("ding", 0.7, [1.0, 1.122, 1.26, 1.498, 1.682, 2.0][lit])
	# the head turns flat against the sky, and a star shines out of it
	var q0: Quaternion = n.root.quaternion; var q1 := Quaternion(Vector3.UP, Vector3.BACK)
	tw.tween(0.2, func(k: float): n.root.quaternion = q0.slerp(q1, k))
	var g := _flat_star(0.25, Vector3(n.at.x, n.at.y, 0.035))
	n.glow = g
	tw.tween(0.45, func(k: float):
		g.modulate.a = k
		g.scale = Vector3.ONE * (1.0 + 1.3 * sin(k * PI)))
	for k in 12:
		var a := k * TAU / 12
		magic.bit(MagicScript.DOT, work.to_global(Vector3(n.at.x, n.at.y, 0.03)), Vector3(cos(a), sin(a), 0) * 0.55, Color("fff0b0"), 0.014, 0.45)
	var i := nails.find(n)
	for j in [i - 1, i + 1]:
		if j >= 0 and j < nails.size() and nails[j].glow != null: _join(nails[mini(i, j)], nails[maxi(i, j)])
	if lit + 1 == nails.size():
		state = "sky"
		_show_tools()
		tw.later(1.0, _finale)

## A star on the patch itself (it grows with the patch, so it can't be one of the far ones)
func _flat_star(across: float, at: Vector3) -> Sprite3D:
	var sp := _star(1.0)
	sp.reparent(work, false)
	sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sp.material_override.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	sp.material_override.render_priority = 6
	sp.texture = _spark_tex()
	sp.material_override.albedo_texture = _spark_tex()
	sp.pixel_size = across / 25.0
	sp.position = at
	return sp

## A star's shine in fine pixels: a long cross, a short slanting one, and a round glow in the middle
static var _spark_pic: Texture2D
static func _spark_tex() -> Texture2D:
	if _spark_pic == null:
		var im := Image.create(25, 25, false, Image.FORMAT_RGBA8)
		for y in 25:
			for x in 25:
				var a := absf(x - 12); var b := absf(y - 12)
				var v := maxf(0.0, 1.0 - (a + b * 5.0) / 12.5) + maxf(0.0, 1.0 - (b + a * 5.0) / 12.5)
				v += maxf(0.0, 1.0 - (maxf(a, b) + absf(a - b) * 4.0) / 6.0) * 0.6
				v += 0.55 * maxf(0.0, 1.0 - Vector2(a, b).length() / 7.0)
				v = floorf(clampf(v, 0.0, 1.0) * 5.0 + 0.5 + (0.3 if (x + y) % 2 == 0 else -0.3)) / 5.0
				im.set_pixel(x, y, Color(1.0, 0.97, 0.82, clampf(v, 0.0, 1.0)))
		_spark_pic = ImageTexture.create_from_image(im)
	return _spark_pic

## A dotted line of light from one star to the next, round the curve of the shoe
func _join(a: Dictionary, b: Dictionary) -> void:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 5
	mat.albedo_color = Color("ffe9a8")
	var im := ImmediateMesh.new()
	m.mesh = im
	work.add_child(m)
	figure_lines.append(m)
	var turn := wrapf(b.w - a.w, -PI, PI)
	var way: float = absf(turn) * 0.43                          # about how far it is round the curve
	var n := int((way - 0.13) / 0.022)
	tw.tween(0.5, func(k: float):
		im.clear_surfaces()
		var many := int(k * n)
		if many < 1: return
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
		for s in many:
			var w: float = a.w + turn * (0.065 + 0.022 * (s + 0.5)) / way
			var c := Vector3(cos(w) * 0.40, sin(w) * 0.40 * 1.15 + 0.02, 0.02)
			for q in [Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)]: im.surface_add_vertex(c + q * 0.0056)
		im.surface_end())

# ---------- the finale ----------

## The horseshoe fills with gold, then the camera pulls back: your constellation, over the temple
func _finale() -> void:
	Sfx.play("dayBell", 0.9, 1.0, true)
	hush()
	tw.tween(1.8, func(k: float): patch.set_shader_parameter("shoe", k))
	for i in 10: tw.later(0.15 * i, func():
		var a := randf_range(-2.4, 2.4)
		magic.glitter(work.to_global(Vector3(sin(a) * 0.4, -cos(a) * 0.46, 0.04)), Color("ffe07a"), 3, 0.06))
	tw.later(2.4, func():
		work.position = WORK_CAM + (work.position - WORK_CAM) * GROW
		work.scale = Vector3.ONE * GROW
		var from := cur_pos; var look := cur_look; var high := work.position
		voice.anchor_top = 0.88; voice.anchor_bottom = 0.88
		tw.tween(5.0, func(k: float):
			var e := Geo.ease_in_out(k)
			cur_pos = from.lerp(Vector3(0, 1.7, 27.0), e)
			cur_look = look.lerp(Vector3(0, 7.6, 0), e)
			work.position = high + Vector3(0, -2.0 * e, 0)           # down to hang just over the temple
			work.basis = Basis(Vector3.RIGHT, lerpf(PITCH, 0.2, e)).scaled(Vector3.ONE * GROW)
			patch.set_shader_parameter("settle", smoothstep(0.25, 1.0, k)),
			func():
				lines = figure_lines[0]           # (the scene viewer waits for this)
				say(SAY_STARS)
				for i in 4: tw.later(0.6 + i * 0.7, _shoot)
				tw.later(4.8, hush)
				tw.later(5.5, func():
					if Game.viewing: return       # the scene viewer has its own button for the card
					state = "end"
					Game.olympus_card_shown.emit())))

# ---------- every frame ----------

func _process(delta: float) -> void:
	super(delta)
	var dt := minf(0.05, delta)
	# the table: the thing under the mouse lifts
	for p in props:
		if p.taken: continue
		p.up = move_toward(p.up, 1.0 if over == p else 0.0, dt * 6.0)
		p.node.position = p.at + Vector3(0, 0.05 * p.up, 0)
		if p.id == "nail":
			p.node.position.y += 0.012 * sin(time * 2.0)
			p.node.rotation.y = time * 1.1
			nail_glow.position = p.node.position - (cam.global_basis.z * -0.02)
	for i in range(streaks.size() - 1, -1, -1):
		var s: Dictionary = streaks[i]
		s.t += dt / 0.8
		_draw_streak(s)
		if s.t >= 1.0:
			s.node.queue_free()
			streaks.remove_at(i)
	if work == null: return
	next_streak -= dt
	if next_streak <= 0.0 and state != "climb":
		next_streak = randf_range(5.0, 9.0)
		_shoot()
	if state == "dust": _dust_tick(dt)
	if dust_dirty:
		dust_dirty = false
		_paint_dust()
	# what the pincers hold wiggles harder the further you pull
	if grip != null and state == "oldstars": grip.node.rotation.z = grip.rot.z + sin(time * 38.0) * 0.35 * pull
	# asteroids show as the dust over them goes, drift a little, and follow your pull (or settle back)
	for r in belt:
		if r.shown < -1.5: continue
		if r.shown < 0.0:
			if work.visible and (state == "belt" or (state in ["dust", "wait"] and _dust_at(r.watch) < minf(0.3, r.under - 0.05))): r.shown = 0.0; r.node.visible = true
			continue
		r.shown = minf(1.0, r.shown + dt * 4.0)
		r.node.scale = Vector3.ONE * r.size * Geo.ease_out(r.shown)
		r.off += r.thrown * dt * 0.7
		var want: Vector3 = r.at + Vector3(0, 0.006 * sin(time * 1.3 + r.u * 9.0), 0) + (r.off if grip != null or r.thrown != Vector3.ZERO else Vector3.ZERO)
		r.node.position = r.node.position.lerp(want, 1.0 - exp(-dt * (22.0 if grip != null or r.thrown != Vector3.ZERO else 9.0)))
		r.node.rotation.z += dt * r.spin.z * (0.06 if not r.loose else 0.6)
	for n in nails:
		if n.glow != null and state != "nails": n.glow.modulate.a = 0.86 + 0.14 * sin(time * 2.4 + n.at.x * 9.0)
	# the hammer comes down and lifts again (the barn's swing)
	swing = maxf(0.0, swing - dt)
	var t := 1.0 - swing / 0.16
	hammer_pivot.basis = Basis(Kit.strike_face(), -0.24 * (1.0 - t / 0.3 if t < 0.3 else minf(1.0, (t - 0.3) / 0.7)))
	Pulloffs.anim(pincers, dt)
	_show_tools()
	if trident.visible:
		magic.tools("Trident", trident.global_position, down, dt)
	else: magic.bolts.visible = false

func _draw_streak(s: Dictionary) -> void:
	var im: ImmediateMesh = s.node.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var k: float = s.t
	var bright := sin(minf(1.0, k * 1.1) * PI)
	for i in 14:                                  # square pixels, fading along the tail
		var f := 1.0 - i / 14.0
		var at: Vector3 = s.from + s.way * (k - i * 0.022)
		var r := 0.32 * (0.45 + 0.55 * f)
		var x: Vector3 = cam.global_basis.x * r; var y: Vector3 = cam.global_basis.y * r
		im.surface_set_color(Color(1.0, 0.95, 0.75, bright * f * f))
		for v in [-x - y, x - y, x + y, -x - y, x + y, -x + y]: im.surface_add_vertex(at + v)
	im.surface_end()

# ---------- the mouse ----------

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouse): return
	mouse = e.position
	var click: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT
	if click: down = e.pressed
	if state == "table":
		over = _prop_at(mouse)
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over != null else Input.CURSOR_ARROW)
		if click and e.pressed and over != null: take(over)
		return
	if work == null: return
	match state:
		"oldstars", "belt":
			if click and e.pressed: _grab(mouse)
			elif click: _let_go()
			elif grip != null: _tug(mouse)
		"dust":
			if not down: last_p = Vector2.INF
			else:
				var p = _on_work(mouse)
				if p != null: _sweep(p)
		"nails":
			if click and e.pressed:
				var n = _nail_at(mouse)
				if n != null: hit(n)
				elif _on_work(mouse) != null:
					swing = 0.16          # a miss is just a tap on the sky
					Sfx.play("click")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT and grip == null: mouse = Vector2(-999, -999)      # no tool in the air when the mouse leaves

## Do the step that's up by itself (the scene viewer skips ahead with this). Returns what it did.
func finish_step() -> String:
	var was := state
	match state:
		"table":
			for p in props: take(p)
		"oldstars":
			for s in old: if not s.out: _pop_star(s, Vector2(0.1, 0.1))
		"dust": _dust_done()
		"belt": _belt_out(Vector2(1, 0.3))
		"nails":
			for n in nails:
				hit(n)
	return was

# ---------- self-test:  -- --scene=olympus --test-olympus ----------
# Plays the whole ending with a pretend mouse and saves pictures to user://olympus_*.png

func _send(pos: Vector2, press = null) -> void:
	var e: InputEventMouse = InputEventMouseMotion.new() if press == null else InputEventMouseButton.new()
	e.position = pos
	if press != null: e.button_index = MOUSE_BUTTON_LEFT; e.pressed = press
	_unhandled_input(e)

func _px(at: Vector3) -> Vector2:
	return cam.unproject_position(work.to_global(at))

func _until(what: String, cap := 12.0) -> bool:
	var t := 0.0
	while state != what and t < cap: await get_tree().process_frame; t += get_process_delta_time()
	if state != what: print("FAIL waited for %s, still %s" % [what, state])
	return state == what

func _drag(from: Vector2, by: Vector2, n := 12) -> void:
	for i in n:
		_send(from + by * float(i + 1) / n)
		await get_tree().process_frame

func _self_test() -> void:
	var bad := 0
	var check := func(ok: bool, words: String) -> int:
		print(("PASS " if ok else "FAIL ") + words)
		return 0 if ok else 1
	for at in [3.0, 5.5]:
		await _wait(at - time)
		await _shot("a_rise_%d" % int(at))
	await _until("table")
	await _wait(1.3)
	await _shot("b_table")
	for p in props:
		_send(cam.unproject_position(p.at + (Vector3.ZERO if p.id == "nail" else Vector3(0, 0, 0.2))))
		await _wait(0.35)
		bad += check.call(over == p, "pointing at the " + p.name)
		if p.id != "pincers": await _shot("b_table_" + p.id)
		_send(mouse, true); _send(mouse, false)
		await _wait(0.3)
		if p.id == "trident": await _shot("b_table_taking")
	await _until("climb", 3.0)
	while work == null: await get_tree().process_frame
	# before any of the patch comes into view, the night, the dust and the old stars are all there already
	var seen := false; var n_climb := 0
	while state == "climb":
		var room := get_viewport().get_visible_rect()
		if not seen and (old.any(func(o): return not cam.is_position_behind(o.node.global_position) and room.has_point(cam.unproject_position(o.node.global_position)))
				or [Vector3(0, -0.6, 0), Vector3(-0.5, -0.45, 0), Vector3(0.5, -0.45, 0)].any(func(p): return not cam.is_position_behind(work.to_global(p)) and room.has_point(_px(p)))):
			seen = true
			bad += check.call(work.visible and patch.get_shader_parameter("fade") >= 0.99 and old.all(func(o): return o.node.scale.x > 0.9), "the sky is all there as it comes into view (%.2f)" % patch.get_shader_parameter("fade"))
			await _shot("c_climb_first")
		if n_climb % 45 == 0: await _shot("c_climb_%d" % (n_climb / 45))
		n_climb += 1
		if cur_pos.distance_to(WORK_CAM) < 0.004 and work.scale.x > 2.0: await _shot("c_swap_before")
		await get_tree().process_frame
	bad += check.call(seen, "the sky comes into view on the way up")
	await _shot("c_swap_after")
	await _wait(0.8)
	await _shot("d_old")
	# too short a pull: it settles back
	var s0: Vector2 = _px(old[0].at)
	_send(s0, true); await _drag(s0, Vector2(-50, 20), 5); _send(mouse, false)
	bad += check.call(not old[0].out and old[0].node.position.is_equal_approx(old[0].at), "a short pull settles back")
	for i in old.size():
		var p: Vector2 = _px(old[i].at)
		_send(p); await get_tree().process_frame
		_send(p, true)
		await _drag(p, Vector2(-70, -40), 8)
		if i == 1: await _shot("d_old_pulling")
		await _drag(mouse, Vector2(-60, -40), 5)
		_send(mouse, false)
		bad += check.call(old[i].out, "old star %d comes out" % (i + 1))
		if i == 1: await _wait(0.2); await _shot("d_old_out")
	await _until("dust")
	await _wait(0.8)
	await _shot("e_dust")
	var row := 0
	_send(_px(Vector3(-0.7, 0.6, 0))); _send(mouse, true)
	while not dust_gone and row < 14:
		var y := 0.62 - row * 0.11
		for i in 16:
			_send(_px(Vector3(lerpf(-0.85, 0.85, i / 15.0) * (1 if row % 2 == 0 else -1), y, 0)))
			await get_tree().process_frame
			if row == 5 and i == 9: await _shot("e_dust_half")
			if row == 3 and i == 0:
				# stop with most of it left, let go, and it all stays; a small cut-off scrap goes by itself
				_send(mouse, false)
				for k in dust.size(): if _spot(k % GRID, k / GRID).distance_to(Vector2(0, -0.42)) < 0.12 and _spot(k % GRID, k / GRID).distance_to(Vector2(0, -0.42)) > 0.025: dust[k] = 0.0
				dust_dirty = true
				var scrap := _dust_at(Vector3(0, -0.42, 0)); var big := _dust_at(Vector3(0.3, -0.2, 0))
				await _wait(1.2)
				bad += check.call(scrap > 0.1 and _dust_at(Vector3(0, -0.42, 0)) == 0.0, "a tiny cut-off scrap blows away")
				bad += check.call(big > 0.1 and is_equal_approx(_dust_at(Vector3(0.3, -0.2, 0)), big) and state == "dust", "the rest waits for you")
				_send(mouse, true)
			if row == 8 and i == 3: await _shot("e_dust_last")
			if row == 7 and i == 0:
				var here := 0
				for d in dust: if d > 0.0: here += 1
				bad += check.call(here > 0 and state == "dust", "it doesn't finish early (%d points left)" % here)
		row += 1
	await _wait(1.0)
	bad += check.call(dust_gone and Array(dust).max() <= 0.0, "every bit of the stardust clears, in %d sweeps" % row)
	bad += check.call(state == "dust" and trident.visible, "nothing moves on while the mouse is still down")
	_send(mouse, false)
	await get_tree().process_frame; await get_tree().process_frame
	bad += check.call(state != "dust", "lifting it goes on to the belt")
	await _until("belt")
	await _wait(0.8)
	await _shot("f_belt")
	var r: Dictionary = belt[6]
	var rp := cam.unproject_position(r.node.global_position)
	_send(rp, true)
	await _drag(rp, Vector2(120, 130), 14)
	await _wait(0.25)
	await _shot("f_belt_pulling")
	await _drag(mouse, Vector2(140, 150), 14)
	_send(mouse, false)
	bad += check.call(state == "wait", "the belt comes out")
	# every rock goes on the way you pulled, never back toward where it was
	var back := 0.0
	var was := belt.map(func(x): return x.node.position.dot(x.thrown))
	for n in 25:
		await get_tree().process_frame
		for i in belt.size():
			var now: float = belt[i].node.position.dot(belt[i].thrown)
			back = maxf(back, was[i] - now); was[i] = now
	bad += check.call(back < 0.002, "no rock drifts back (%.4f)" % back)
	await _shot("f_belt_out")
	await _wait(2.3)
	await _shot("g_nail")
	await _until("nails")
	await _wait(0.7)
	await _shot("g_nails")
	for i in nails.size():
		var n: Dictionary = nails[i]
		var p := cam.unproject_position(n.head.global_position)
		_send(p); await get_tree().process_frame
		if i == 0:
			await _wait(0.2); await _shot("g_hit_0")
			# free hand: beside the nail the hammer stays under the mouse, and a tap there misses
			var off := p + Vector2(-70, 40)
			_send(off); await get_tree().process_frame; await get_tree().process_frame
			bad += check.call(cam.unproject_position(hammer_tool.global_position).distance_to(off) < 12.0, "the hammer stays under the mouse")
			_send(off, true); _send(off, false)
			await _wait(0.3)
			bad += check.call(not n.driven, "a tap beside a nail misses")
			await _shot("g_miss")
			_send(p); await get_tree().process_frame
		_send(p, true); _send(p, false)
		await _wait(0.12)
		if i == 0: await _shot("g_hit_1")
		await _wait(0.3)
		bad += check.call(n.glow != null and absf(n.len - NAIL_OUT[1]) < 0.001, "star %d goes home in one hit and lights" % (i + 1))
		if i == 2: await _shot("g_nails_half")
	await _wait(0.4)
	await _shot("h_all")
	await _wait(2.2)
	await _shot("h_gold")
	await _wait(3.4)
	await _shot("h_back")
	await _wait(3.6)
	await _shot("h_stars")
	await _until("end")
	await _wait(1.0)
	await _shot("i_end")
	print("OLYMPUS TEST DONE state=%s, %d failed" % [state, bad])
	get_tree().quit()
