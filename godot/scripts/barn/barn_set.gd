extends Node3D
## The barn around the hoof: board walls, straw floor, posts and beam, the window and the stall door,
## hay bales, the anvil, a bucket, the tack on the walls, the hanging lantern, the lights, the fog, the
## sunbeam from the window and the dust drifting in it.
##
## The shapes and their painted pictures are made in Blender (blender/barn_set/build.py, sizes in its
## parts.json) at the game's own scale and place, so every piece is simply loaded at (0, 0, 0). They're
## drawn with the painted-pixel look (look/pix.gd). The numbers beside each file are pixels per 1/100 unit:
## fewer far away, more close up, so every pixel looks one size on screen.
##
## The idea of the colours: the wall is grey-violet, a bit dark and hazy, so any hoof (white, chestnut,
## sea-green, black) stands out in front of it. The warm, bright things sit at the sides.

const Tex := preload("res://scripts/barn/tex.gd")
const Holder := preload("res://scripts/barn/holder.gd")
const Pix := preload("res://scripts/look/pix.gd")

const MOTES := 150
const BEAM_MOTES := 60                              # how many of them float in the sunbeam
const LANTERN_AT := Vector3(1.78, 0.55, -1.4)       # the middle of its glass
const HOOK_AT := Vector3(1.78, 1.5, -1.4)           # what it swings from
const KEY_FROM := Vector3(-1.2, 1.5, 2.0)           # the sun comes from here: over your left shoulder (an open barn door)
const WINDOW_AT := Vector3(1.7, 0.8, -3.55)         # the middle of the window
const WINDOW_SIZE := Vector2(0.84, 0.88)
const BEAM_DIR := Vector3(-0.8, -1.85, 1.35)       # the way the light falls in through it

var lantern_light: OmniLight3D
var glow_mat: StandardMaterial3D

var env: Environment
var sky_mat: ProceduralSkyMaterial
var key_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var window_light: SpotLight3D
var lantern: Node3D
var motes: MultiMesh
var mote_pos := PackedVector3Array()
var time := 0.0


func _ready() -> void:
	_environment()
	_lights()
	_room()
	_window()
	_lantern()
	_dust()
	# what holds the hoof up (a cast-iron stand): barn/holder.gd
	var holder := Holder.new()
	holder.name = "Holder"
	add_child(holder)


## Haze, and the soft daylight that fills the room: cool from above, warm bounced up off the straw.
## Bright daytime and bold colour are Liam's calls (Dec 12); keep the soft light high enough that the
## mud's layers on the sole stay easy to read.
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6f6272")
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("eef0ff")
	sky_mat.sky_horizon_color = Color("b9a8a4")
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color("8a6644")
	sky_mat.sun_angle_max = 0.0
	sky_mat.sky_curve = 0.5; sky_mat.ground_curve = 0.5
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# a thin violet haze: things further off get paler and calmer, which is what makes the room feel deep
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("807386")
	env.fog_density = 1.0
	env.fog_depth_begin = 3.4
	env.fog_depth_end = 13.0
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	# a soft glow only around things brighter than white (the lantern glass)
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## The sun over your left shoulder (the only big light with shadows), a weak fill from the front, a cool
## rim from behind on the window's side, and the sunlight coming in through the window
func _lights() -> void:
	key_light = _dir_light(Color("fff0d4"), 1.05, KEY_FROM)
	key_light.shadow_enabled = true
	key_light.shadow_opacity = 0.8
	key_light.shadow_blur = 0.7
	key_light.shadow_bias = 0.03
	key_light.shadow_normal_bias = 1.2
	key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key_light.directional_shadow_max_distance = 8.0       # just past the back wall, so the shadows stay sharp
	fill_light = _dir_light(Color("ffe6c8"), 0.2, Vector3(0.8, 0.4, 3))
	rim_light = _dir_light(Color("cfe6ff"), 0.45, Vector3(1.7, 1.3, -1.6))
	rim_light.light_cull_mask = 1                          # not the floor and walls (they're on layer 2)
	window_light = SpotLight3D.new()
	window_light.light_color = Color("fff3c9")
	window_light.light_energy = 5.0
	window_light.spot_range = 9.0
	window_light.spot_angle = 16.0
	window_light.spot_attenuation = 0.4
	window_light.spot_angle_attenuation = 0.3
	window_light.light_specular = 0.2
	window_light.shadow_enabled = true                     # so the window's bars show in the patch on the floor
	window_light.shadow_blur = 0.5
	window_light.shadow_bias = 0.03
	add_child(window_light)
	var from := WINDOW_AT - BEAM_DIR.normalized() * 3.4
	window_light.look_at_from_position(from, WINDOW_AT)

func _dir_light(col: Color, energy: float, from: Vector3) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.shadow_enabled = false
	add_child(l)
	l.look_at_from_position(from, Vector3.ZERO)
	return l


## The painted Blender pieces: the room itself, the floor, everything standing in it, the loose straw
func _room() -> void:
	var room := _piece("barn_room", 0.5, {"spec": 0.1, "rough": 0.95, "dither": 0.3, "levels": 13.0})
	_layer(room, 2)
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		# only the side wall must not cast a shadow (it would block the sun); the rest is one skin thick, so both sides count
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mi.name == "Side" else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if mi.name == "Gaps":                                # the dark behind the boards
			var dark := StandardMaterial3D.new()
			dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dark.albedo_color = Color("2c2133")
			mi.material_override = dark
	var ground := _piece("barn_floor", 0.72, {"spec": 0.05, "rough": 1.0, "dither": 0.35, "levels": 13.0})
	_layer(ground, 2)
	_piece("barn_props", 0.62, {"spec": 0.3, "rough": 0.7, "dither": 0.45, "levels": 12.0})
	var bits := _piece("barn_straw", 1.0)
	for mi in bits.find_children("*", "MeshInstance3D", true, false):
		var m := (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.roughness = 1.0
		m.metallic_specular = 0.1
		mi.material_override = m

func _piece(file: String, per_cm: float, opts := {}) -> Node3D:
	var n := Pix.model("res://models/%s.glb" % file, per_cm, opts)
	n.name = file.to_pascal_case()
	add_child(n)
	return n

func _layer(n: Node, bit: int) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false): mi.layers = bit


## What's out there on each day: summer, spring blossom, autumn, snow, then an evening with somewhere far off over the
## hills (Liam, Dec 29). Painted by blender/barn_set/view.py
const VIEWS := ["", "_spring", "_autumn", "_winter", "_myth"]
var view_mat: ShaderMaterial

func set_season(day: int) -> void:
	view_mat.set_shader_parameter("tex", load("res://models/barn_view%s.png" % VIEWS[clampi(day, 1, VIEWS.size()) - 1]))

## The paddock outside the window (a painted picture, further off than the wall so it shifts as you sway)
## and the sunbeam: a few see-through sheets of light hanging from the window down to the floor
func _window() -> void:
	var view := _quad(Vector2(1.44, 1.35), _shader_mat(VIEW_CODE), Vector3(2.06, 0.93, -4.8))
	view_mat = view.material_override
	set_season(Game.day)
	view.material_override.set_shader_parameter("cells", Vector2(88, 82))
	view.layers = 2
	var d := BEAM_DIR.normalized()
	var beam_m := _shader_mat(BEAM_CODE)
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var up := WINDOW_SIZE.y * (float(i) / 2.0 - 0.5) * 0.8
		var top := WINDOW_AT + Vector3(0, up, 0.02)
		var far := (top.y + 1.0) / -d.y                      # how far this sheet goes before it meets the floor
		var r := Vector3(WINDOW_SIZE.x * 0.5, 0, 0)
		var pts := [[top - r, Vector2(0, 0)], [top + r, Vector2(1, 0)], [top + r * 1.12 + d * far, Vector2(1, 1)], [top - r * 1.12 + d * far, Vector2(0, 1)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(pts[k][1]); st.set_uv2(Vector2(i, 0)); st.add_vertex(pts[k][0])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = beam_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _quad(size: Vector2, m: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _shader_mat(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m

const VIEW_CODE := """
shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://look/pix.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec2 cells;
void fragment() { ALBEDO = pix_read(tex, UV, cells, vec3(1.0), 15.0, 0.45); }
"""
# each sheet fades out at its edges and toward the floor, with slow soft streaks sliding across it
const BEAM_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float side = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float along = smoothstep(0.0, 0.22, UV.y) * pow(1.0 - UV.y, 0.8);
	float bar = 1.0 - 0.55 * (1.0 - smoothstep(0.02, 0.07, abs(UV.x - 0.5)));          // the window's upright bar
	float s = 0.75 + 0.25 * sin(UV.x * 23.0 + UV2.x * 2.1 + TIME * 0.21) * sin(UV.x * 11.0 - TIME * 0.13 + UV2.x);
	ALBEDO = vec3(1.0, 0.93, 0.72);
	ALPHA = 0.17 * side * along * bar * s;
}
"""


## The lantern: the painted Blender model hung from its hook (it sways a little), its glowing glass, a halo
## and its small warm light
func _lantern() -> void:
	lantern = _piece("barn_lantern", 0.8, {"spec": 0.4, "rough": 0.5})
	lantern.position = HOOK_AT
	for mi in lantern.find_children("Glass*", "MeshInstance3D", true, false):
		mi.material_override = _shader_mat(GLASS_CODE)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the halo: a soft glow that always faces you, added on top of what's behind it
	glow_mat = _glow_material(Tex.glow(Color8(255, 196, 120)), 0.5)
	var halo := _quad(Vector2(0.95, 0.95), glow_mat, Vector3.ZERO)
	halo.reparent(lantern, false)
	halo.position = LANTERN_AT - HOOK_AT
	lantern_light = OmniLight3D.new()
	lantern_light.light_color = Color("ffb060")
	lantern_light.light_energy = 0.8
	lantern_light.omni_range = 3.2
	lantern_light.omni_attenuation = 1.2
	lantern_light.position = LANTERN_AT - HOOK_AT
	lantern.add_child(lantern_light)

# hot pale yellow in the middle, orange toward the rim, in a few flat steps
const GLASS_CODE := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
void fragment() {
	float f = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.3) - 0.35 * abs(UV.y - 0.5);
	f = floor(f * 5.0 + 0.5) / 5.0;
	ALBEDO = mix(vec3(0.95, 0.40, 0.09), vec3(1.5, 1.22, 0.62), clamp(f * 1.15, 0.0, 1.0));
}
"""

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


## Dust motes drifting up: some all round the barn, and thicker, brighter ones in the sunbeam
func _dust() -> void:
	motes = MultiMesh.new()
	motes.transform_format = MultiMesh.TRANSFORM_3D
	motes.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(0.024, 0.024)
	var m := _glow_material(Tex.soft_dot(), 0.7)
	m.vertex_color_use_as_albedo = true
	q.material = m
	motes.mesh = q
	motes.instance_count = MOTES
	for j in MOTES:
		var p := Vector3(randf_range(-2.6, 2.6), randf_range(-0.8, 2), randf_range(-3, 0.4))
		var b := randf_range(0.15, 0.45)
		if j < BEAM_MOTES:
			p = _in_beam(randf())
			b = randf_range(0.5, 1.0)
		mote_pos.append(p)
		motes.set_instance_color(j, Color(b, b * 0.9, b * 0.68))
		motes.set_instance_transform(j, Transform3D(Basis(), p))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = motes
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## A spot inside the sunbeam: k = 0 at the window, 1 at the floor
func _in_beam(k: float) -> Vector3:
	return WINDOW_AT + BEAM_DIR * k + Vector3(randf_range(-0.4, 0.4), randf_range(-0.35, 0.35), randf_range(-0.05, 0.05))


## Every frame: the lantern flickers and sways, and the dust drifts up and sideways, wrapping round
func _process(dt: float) -> void:
	time += dt
	var fl := sin(time * 9) * 0.05 + sin(time * 23) * 0.04 + (randf() - 0.5) * 0.04
	lantern_light.light_energy = 0.8 * (1.0 + fl * 0.75)
	glow_mat.albedo_color.a = 0.42 + fl
	lantern.rotation = Vector3(sin(time * 0.7) * 0.012, 0, sin(time * 0.9) * 0.022)
	for i in MOTES:
		var p := mote_pos[i]
		p.y += sin(time * 0.6 + i) * 0.0015 + 0.0008
		if p.y > (0.75 if i < BEAM_MOTES else 2.0): p = _in_beam(randf_range(0.6, 1.0)) if i < BEAM_MOTES else Vector3(p.x, -0.8, p.z)
		p.x += sin(time * 0.3 + i * 1.7) * 0.0009
		mote_pos[i] = p
		motes.set_instance_transform(i, Transform3D(Basis(), p))
