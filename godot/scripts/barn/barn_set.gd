extends Node3D
## The barn around the hoof: board walls, straw floor, beam and posts, hay bales, a bucket,
## a horseshoe on the wall, the hanging lantern with its flickering light and halo, the lights,
## the fog, and dust drifting in the lantern light.
## Ported from the demo's buildBarn() and the barn part of its animate loop.
##
## About the lights: the demo's three.js did its lighting maths straight on the screen colours;
## Godot does it on "linear" colours, which makes dim light come out brighter. So the light
## strengths here aren't the demo's numbers; they're tuned by eye to match its screenshot.

const Tex := preload("res://scripts/barn/tex.gd")
const Shapes := preload("res://scripts/barn/shapes.gd")

const MOTES := 150
const LANTERN_AT := Vector3(1.55, 0.9, -1.4)

var lantern_light: OmniLight3D
var glow_mat: StandardMaterial3D

## Two looks for the barn, flipped with L in the barn (Liam, Dec 12: try it brighter, bolder colour,
## no bigger pixels). "original" is the dim lantern-lit barn; "bright" is daytime with a window.
## Static so the choice survives going to the kitchen and back.
static var bright := false
var env: Environment
var sky_mat: ProceduralSkyMaterial
var key_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var window_bits: Array[Node3D] = []
var motes: MultiMesh
var mote_pos := PackedVector3Array()
var time := 0.0


func _ready() -> void:
	_environment()
	_lights()
	_room()
	_props()
	_lantern()
	_dust()
	_window()
	apply_look()


## Background colour, fog, and the soft light that fills the room (demo: background, fog and
## HemisphereLight: bluish from above, brown from the floor)
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1a110a")
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("8f9ab8")
	sky_mat.sky_horizon_color = Color("8f9ab8").lerp(Color("3a2614"), 0.5)
	sky_mat.ground_horizon_color = Color("8f9ab8").lerp(Color("3a2614"), 0.5)
	sky_mat.ground_bottom_color = Color("3a2614")
	sky_mat.sun_angle_max = 0.0
	sky_mat.sky_curve = 0.5; sky_mat.ground_curve = 0.5
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.3
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("1a110a")
	env.fog_density = 1.0
	env.fog_depth_begin = 3.2
	env.fog_depth_end = 10.5
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.0
	# a little less colour and a little more contrast, closer to the demo's muted barn
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.08
	# a soft glow only around things brighter than white (the lantern glass)
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## Key light from the upper left, a weak fill from the front, a cool rim from behind (demo lights)
func _lights() -> void:
	key_light = _dir_light(Color("ffd7a8"), 0.8, Vector3(-1.9, 2.6, 1.9))
	fill_light = _dir_light(Color("ffe6c8"), 0.12, Vector3(0.8, 0.4, 3))
	rim_light = _dir_light(Color("9fb2d8"), 0.1, Vector3(-2.5, 1, -1))

func _dir_light(col: Color, energy: float, from: Vector3) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.shadow_enabled = false
	add_child(l)
	l.look_at_from_position(from, Vector3.ZERO)
	return l


## A window in the back wall with daylight behind it; only shown in the bright look
func _window() -> void:
	var sky := Shapes.add(self, _plane(Vector2(1.3, 0.95)), _sky_material(), Vector3(0.15, 1.55, -3.58))
	window_bits.append(sky)
	var frame := Shapes.mat(Color("9a8268"), 1.0, 0.0, Tex.wood(), Vector2(0.6, 0.2))
	for f in [[1.45, 0.08, 0.15, 2.06], [1.45, 0.08, 0.15, 1.04], [0.08, 1.1, -0.53, 1.55], [0.08, 1.1, 0.83, 1.55], [0.05, 0.95, 0.15, 1.55], [1.3, 0.05, 0.15, 1.55]]:
		window_bits.append(Shapes.add(self, Shapes.box(Vector3(f[0], f[1], 0.08)), frame, Vector3(f[2], f[3], -3.55)))
	var glow := Shapes.add(self, _plane(Vector2(3.2, 2.6)), _glow_material(Tex.glow(Color8(255, 244, 214)), 0.35), Vector3(0.15, 1.5, -3.4))
	window_bits.append(glow)

func _sky_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("d9f0ff")
	m.disable_fog = true
	return m


## Sets the lights, fog and colour for the chosen look
func apply_look() -> void:
	if bright:
		env.background_color = Color("6e5236")
		env.fog_light_color = Color("6e5236")
		env.fog_depth_begin = 5.0
		env.fog_depth_end = 16.0
		sky_mat.sky_top_color = Color("fff0dc")
		sky_mat.sky_horizon_color = Color("fff0dc").lerp(Color("5e4228"), 0.5)
		sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
		sky_mat.ground_bottom_color = Color("5e4228")
		env.ambient_light_energy = 0.55
		env.adjustment_saturation = 1.08     # bolder colour (the original mutes it to 0.82)
		env.adjustment_contrast = 1.04
		key_light.light_color = Color("fff0d4"); key_light.light_energy = 1.05
		fill_light.light_energy = 0.22
		rim_light.light_color = Color("cfe6ff"); rim_light.light_energy = 0.2
	else:
		env.background_color = Color("1a110a")
		env.fog_light_color = Color("1a110a")
		env.fog_depth_begin = 3.2
		env.fog_depth_end = 10.5
		sky_mat.sky_top_color = Color("8f9ab8")
		sky_mat.sky_horizon_color = Color("8f9ab8").lerp(Color("3a2614"), 0.5)
		sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
		sky_mat.ground_bottom_color = Color("3a2614")
		env.ambient_light_energy = 0.3
		env.adjustment_saturation = 0.82
		env.adjustment_contrast = 1.08
		key_light.light_color = Color("ffd7a8"); key_light.light_energy = 0.8
		fill_light.light_energy = 0.12
		rim_light.light_color = Color("9fb2d8"); rim_light.light_energy = 0.1
	for n in window_bits: n.visible = bright


## Walls and floor (demo: back wall, side wall, straw floor, beam and posts)
func _room() -> void:
	var wood := Tex.wood()
	var straw := Tex.straw()
	var back := Shapes.add(self, _plane(Vector2(14, 7)), Shapes.mat(Color.WHITE, 1.0, 0.0, wood, Vector2(5, 2.2)), Vector3(0, 1.4, -3.6))
	back.name = "BackWall"
	var side := Shapes.add(self, _plane(Vector2(10, 7)), Shapes.mat(Color.WHITE, 1.0, 0.0, wood, Vector2(3.5, 2.2)), Vector3(-4.2, 1.4, 0))
	side.rotation.y = PI / 2
	var floor_m := Shapes.add(self, _plane(Vector2(14, 10)), Shapes.mat(Color.WHITE, 1.0, 0.0, straw, Vector2(7, 5)), Vector3(0, -1.05, 0))
	floor_m.rotation.x = -PI / 2
	floor_m.name = "Floor"
	var beam_mat := Shapes.mat(Color("8a7a6a"), 1.0, 0.0, wood, Vector2(1, 0.25))
	Shapes.add(self, Shapes.box_full_uv(Vector3(14, 0.3, 0.3)), beam_mat, Vector3(0, 2.55, -3.35))
	var post_mat := Shapes.mat(Color("8a7a6a"), 1.0, 0.0, wood, Vector2(0.25, 1))
	for x in [-2.3, 2.5]:
		Shapes.add(self, Shapes.box_full_uv(Vector3(0.28, 4.2, 0.28)), post_mat, Vector3(x, 0.9, -3.3))

## A flat rectangle facing +Z, the whole texture across it (three.js PlaneGeometry)
func _plane(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	return q


## Hay bales, a bucket and a horseshoe hung on the wall
func _props() -> void:
	var bale_mat := Shapes.mat(Color("e6d3a6"), 1.0, 0.0, Tex.straw(), Vector2(1.2, 0.6))
	var twine := Shapes.mat(Color("3a2a18"), 1.0)
	for b in [[-2.4, -0.8, -2.5, 0.25], [-2.2, -0.3, -2.6, 0.1], [-1.0, -0.8, -3.0, -0.1]]:
		var g := Node3D.new()
		g.position = Vector3(b[0], b[1], b[2]); g.rotation.y = b[3]
		add_child(g)
		Shapes.add(g, Shapes.box_full_uv(Vector3(1.2, 0.5, 0.62)), bale_mat)
		for tx in [-0.3, 0.3]:
			Shapes.add(g, Shapes.box(Vector3(0.03, 0.52, 0.64)), twine, Vector3(tx, 0, 0))
	# the galvanised bucket (open topped, so you see its dark bottom inside)
	var tin := Shapes.mat(Color("8c9298"), 0.45, 0.3)
	tin.cull_mode = BaseMaterial3D.CULL_DISABLED
	Shapes.add(self, Shapes.cyl(0.24, 0.19, 0.36, 12, false), tin, Vector3(2.0, -0.87, -2.2))
	var rim := Shapes.add(self, Shapes.ring(0.24, 0.008, 4, 24), tin, Vector3(2.0, -0.69, -2.2))
	rim.rotation.x = PI / 2
	Shapes.add(self, Shapes.cyl(0.19, 0.19, 0.005, 12), Shapes.mat(Color("3a3a3a"), 1.0), Vector3(2.0, -1.04, -2.2))
	# the horseshoe hanging on the wall
	var shoe := Shapes.add(self, Shapes.ring(0.16, 0.03, 6, 14, PI * 1.5), Shapes.mat(Color("5d5a56"), 0.6, 0.2), Vector3(-0.95, 0.75, -3.55))
	shoe.rotation.z = PI * 1.25


## The lantern: iron cap and base, four bars, a warm glass, its chain, a halo and its light
func _lantern() -> void:
	var lant := Node3D.new()
	lant.position = LANTERN_AT
	add_child(lant)
	var iron := Shapes.mat(Color("2b2622"), 0.6, 0.3)
	Shapes.add(lant, Shapes.cyl(0.0, 0.13, 0.12, 8), iron, Vector3(0, 0.2, 0))
	Shapes.add(lant, Shapes.cyl(0.12, 0.13, 0.05, 8), iron, Vector3(0, -0.17, 0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0, 0, 0)
	glass.emission_enabled = true
	glass.emission = Color("ffcf85")
	glass.emission_energy_multiplier = 1.6     # a touch over white, so it glows softly
	Shapes.add(lant, Shapes.cyl(0.1, 0.1, 0.3, 8), glass)
	for i in 4:
		var a := i * PI / 2 + PI / 4
		Shapes.add(lant, Shapes.box(Vector3(0.015, 0.34, 0.015)), iron, Vector3(cos(a) * 0.11, 0, sin(a) * 0.11))
	Shapes.add(lant, Shapes.cyl(0.008, 0.008, 1.4, 4), iron, Vector3(0, 0.95, 0))
	# the halo: a soft glow that always faces you, added on top of what's behind it
	glow_mat = _glow_material(Tex.glow(Color8(255, 196, 120)), 0.9)
	var halo := Shapes.add(lant, _plane(Vector2(1.5, 1.5)), glow_mat)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern_light = OmniLight3D.new()
	lantern_light.light_color = Color("ffb470")
	lantern_light.light_energy = 0.9
	lantern_light.omni_range = 7.0
	lantern_light.omni_attenuation = 1.0
	lantern_light.position = LANTERN_AT
	add_child(lantern_light)

## An additive, always-facing-you glow (the demo's glow Sprites). Set albedo_color.a for opacity.
static func _glow_material(tex: Texture2D, opacity: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	m.albedo_color = Color(1, 1, 1, opacity)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	return m


## Dust motes drifting up through the lantern light (demo: motes)
func _dust() -> void:
	motes = MultiMesh.new()
	motes.transform_format = MultiMesh.TRANSFORM_3D
	motes.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.03)
	var m := _glow_material(Tex.soft_dot(), 0.7)
	m.vertex_color_use_as_albedo = true
	q.material = m
	motes.mesh = q
	motes.instance_count = MOTES
	for j in MOTES:
		var p := Vector3(randf_range(-1.8, 2.6), randf_range(-0.8, 2), randf_range(-3, 0.6))
		mote_pos.append(p)
		var b := randf_range(0.25, 0.7)
		motes.set_instance_color(j, Color(b, b * 0.8, b * 0.5))
		motes.set_instance_transform(j, Transform3D(Basis(), p))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = motes
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Every frame: the lantern flickers, and the dust drifts up and sideways, wrapping round
func _process(dt: float) -> void:
	time += dt
	var fl := 1.35 + sin(time * 9) * 0.05 + sin(time * 23) * 0.04 + (randf() - 0.5) * 0.04
	lantern_light.light_energy = 0.9 * fl / 1.35
	glow_mat.albedo_color.a = 0.75 + (fl - 1.35) * 2
	for i in MOTES:
		var p := mote_pos[i]
		p.y += sin(time * 0.6 + i) * 0.0015 + 0.0008
		if p.y > 2: p.y = -0.8
		p.x += sin(time * 0.3 + i * 1.7) * 0.0009
		mote_pos[i] = p
		motes.set_instance_transform(i, Transform3D(Basis(), p))
