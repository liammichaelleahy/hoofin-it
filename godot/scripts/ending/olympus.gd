extends Node3D
## Olympus itself, for the ending where you join the gods: the sunrise sky, the sea of clouds, the round marble
## temple, the voice from the heavens, the camera and the stars. What happens there is olympus_sky.gd, which builds on
## this and fills in _build_table, _rise and _self_test. (The first version of this ending, one nail on a marble anvil,
## was here too; Liam chose the new one and it was taken out on Dec 27. It's in the git history.)

const Geo = preload("res://scripts/kitchen/geo.gd")
const KT = preload("res://scripts/kitchen/kitchen_textures.gd")
const TweensScript = preload("res://scripts/kitchen/tweens.gd")
const Finds = preload("res://scripts/barn/finds.gd")
const Look = preload("res://scripts/ui/look.gd")
const EndingScript = preload("res://scripts/ending/ending.gd")
const BarnSounds = preload("res://scripts/barn/barn_sounds.gd")

const Pix = preload("res://scripts/look/pix.gd")
# the sky at sunrise (look/pix_sky.gdshader)
const DAY := {"top": Color("2f63b8"), "horizon": Color("fbc274"), "low": Color("d8b8c4")}
# what the voice says (stand-ins)
const SAY_WELCOME := "Welcome to Olympus, farrier."
const SAY_STARS := "The Farrier. Among the stars, for all time."

@onready var cam: Camera3D = $Camera3D

var tw: TweensScript
var state := "rise"
var env: Environment
var sky: ShaderMaterial
var sun: DirectionalLight3D
var nail: Node3D                  # the golden nail from the barn
var nail_glow: MeshInstance3D
var glow_tex: Texture2D
var stars := []                   # the night sky: {sprite, phase}
var lines: MeshInstance3D         # the constellation's lines, once it's all up there (the scene viewer waits for this)
var sparks := []                  # {sprite, t, v}
var cur_pos := Vector3(0, -2.5, 15)
var cur_look := Vector3(0, -2.2, 0)
var shake := 0.0
var time := 0.0
# the words and the white flash
var layer: CanvasLayer
var white: ColorRect
var voice: Label


func _ready() -> void:
	tw = TweensScript.new(); add_child(tw)
	BarnSounds.setup()            # the ding, nail and bell (already there if you came from the barn)
	Game.scene = "olympus"
	Game.actions.emit([])
	Game.hint.emit("")
	glow_tex = KT.glow(Color8(255, 222, 140))
	_build_sky()
	_build_clouds()
	_build_temple()
	_build_table()
	_build_ui()
	_place_cam()
	_rise()
	if "--test-olympus" in OS.get_cmdline_user_args() or Game.has_meta("test_olympus"): _self_test()

func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _add(node: Node3D, pos: Vector3, parent: Node = null) -> Node3D:
	node.position = pos
	(parent if parent else self).add_child(node)
	return node


# ---------- building ----------

## A sunrise sky in painted pixels (look/pix_sky.gdshader): gold at the horizon through rose to deep blue
func _build_sky() -> void:
	sky = ShaderMaterial.new()
	sky.shader = preload("res://look/pix_sky.gdshader")
	for n in DAY: sky.set_shader_parameter(n, DAY[n])
	var s := Sky.new(); s.sky_material = sky
	s.radiance_size = Sky.RADIANCE_SIZE_32
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dcd0f0")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("f3c895")
	env.fog_sky_affect = 0.0           # the sky keeps its own colours
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 90.0
	var we := WorldEnvironment.new(); we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("ffe2b0")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.shadow_blur = 0.4
	sun.rotation = Vector3(-0.62, 0.62, 0)
	add_child(sun)

## A sea of cloud tops all the way to the horizon, a thicker heap under the temple, and a layer
## below it that you rise up through
func _build_clouds() -> void:
	var shapes := []
	# near ones get finer pixels, so the pixels stay about one size on screen
	var opts := {"dither": 0.35, "levels": 12.0, "spec": 0.0, "rough": 1.0, "glow": Color(0.10, 0.07, 0.08)}
	var all := Pix.model("res://models/olympus_clouds.glb", 0.32, opts)
	for n in ["cloud_a", "cloud_b", "cloud_c"]: shapes.append(all.get_node(n))
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var puff := func(at: Vector3, size: Vector3) -> void:
		var c: MeshInstance3D = shapes[rng.randi() % 3].duplicate()
		var away := at.distance_to(Vector3(0, 1, 6))
		if at.z > 5.0 and absf(at.x) < 5.0: Pix.paint_model(c, 1.6, opts.merged({"glow": Color(0.36, 0.30, 0.33)}, true))
		elif away < 14.0: Pix.paint_model(c, 1.1, opts)
		_add(c, at)
		c.rotation.y = rng.randf() * TAU
		c.scale = size * Vector3(1.2, 1.7, 1.2)
	for i in 110:          # the sea
		var a := rng.randf() * TAU; var r := rng.randf_range(4.5, 45.0)
		puff.call(Vector3(cos(a) * r, rng.randf_range(-0.7, -0.1), sin(a) * r),
			Vector3(rng.randf_range(2.0, 4.5), rng.randf_range(0.7, 1.2), rng.randf_range(2.0, 4.0)))
	for i in 16:           # the heap the temple stands on
		var a := float(i) / 16 * TAU + rng.randf() * 0.3; var r := rng.randf_range(2.6, 3.8)
		puff.call(Vector3(cos(a) * (r + 0.6), rng.randf_range(-0.85, -0.55), sin(a) * (r + 0.6)), Vector3(1.3, 0.6, 1.3) * rng.randf_range(1.0, 1.5))
	for i in 30:           # the layer you rise through, along the camera's way in
		puff.call(Vector3(rng.randf_range(-3.5, 3.5), rng.randf_range(-1.6, -0.6), rng.randf_range(6.0, 16.0)),
			Vector3(rng.randf_range(1.2, 2.4), rng.randf_range(0.6, 1.0), rng.randf_range(1.2, 2.2)))
	all.free()

## A round marble temple (a tholos), painted in Blender (blender/olympus/build.py): one tenth of it,
## a column and what it carries, set ten times round, then the floor, the cap and the flame
func _build_temple() -> void:
	var opts := {"dither": 0.4, "spec": 0.25, "levels": 13.0}
	var all := Pix.model("res://models/olympus_temple.glb", 0.8, opts)
	var sector: Node3D = all.get_node("sector")
	for i in 10:
		var c: Node3D = sector.duplicate()
		_add(c, Vector3.ZERO).rotation.y = (i + 0.5) / 10.0 * TAU
	_add(all.get_node("middle").duplicate(), Vector3.ZERO)
	all.free()

## The table of divine tools (olympus_sky.gd)
func _build_table() -> void: pass


# ---------- the words and the flash ----------

func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	voice = Look.label("", Look.display(), 30, Color("fff3d6"))
	Look.outline(voice)
	voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	voice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	voice.add_theme_color_override("font_shadow_color", Color(0.2, 0.1, 0.0, 0.8))
	voice.add_theme_constant_override("shadow_offset_y", 2)
	voice.add_theme_constant_override("shadow_outline_size", 10)
	voice.anchor_left = 0.15; voice.anchor_right = 0.85
	voice.anchor_top = 0.8; voice.anchor_bottom = 0.8
	voice.grow_vertical = Control.GROW_DIRECTION_BOTH
	voice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voice.modulate.a = 0.0
	layer.add_child(voice)
	white = ColorRect.new()
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.color = Color(1, 0.98, 0.93, 1)       # starts white: the barn's moment flashed to white
	layer.add_child(white)

## The voice says one line (the last one fades out first)
func say(text: String) -> void:
	tw.tween(0.3, func(k: float): voice.modulate.a = minf(voice.modulate.a, 1 - k), func():
		voice.text = text
		tw.tween(0.7, func(k: float): voice.modulate.a = k))

func hush() -> void:
	var a0 := voice.modulate.a
	tw.tween(0.5, func(k: float): voice.modulate.a = a0 * (1 - k))


# ---------- what happens ----------

## Up through the clouds to the temple, and everything after (olympus_sky.gd)
func _rise() -> void: pass

## The night sky's stars, all around the top of the sky (faded in as night falls)
func _build_stars() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	for i in 180:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.15, 1), rng.randf_range(-1, 0.4)).normalized()
		var sp := _star(rng.randf_range(1.2, 3.2))
		sp.position = d * 90.0
		stars.append({"sprite": sp, "phase": rng.randf() * TAU, "bright": rng.randf_range(0.4, 1.0), "a": 0.0})

func _star(size: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = _star_tex()
	sp.material_override = Geo.additive(_star_tex())
	sp.material_override.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.material_override.disable_fog = true       # or the haze swallows them, this far away
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.pixel_size = size / 9.0
	sp.modulate.a = 0.0
	add_child(sp)
	return sp

## A star in square pixels: a bright cross with a fainter ring of light
static var _star_pic: Texture2D
static func _star_tex() -> Texture2D:
	if _star_pic == null:
		var rows := ["....1....", "....2....", "...131...", "..12421..", "123454321", "..12421..", "...131...", "....2....", "....1...."]
		var im := Image.create(9, 9, false, Image.FORMAT_RGBA8)
		for y in 9:
			for x in 9:
				var v: float = [0.0, 0.18, 0.42, 0.8, 1.0, 1.0][int(rows[y][x]) if rows[y][x] != "." else 0]
				im.set_pixel(x, y, Color(1.0, 0.95, 0.72, v))
		_star_pic = ImageTexture.create_from_image(im)
	return _star_pic

## A puff of golden sparks
func _burst(at: Vector3, n: int) -> void:
	for i in n:
		var sp := Sprite3D.new()
		sp.texture = glow_tex
		sp.material_override = Geo.additive(glow_tex)
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.pixel_size = 0.07 / glow_tex.get_width()
		add_child(sp)
		sp.global_position = at
		sparks.append({"sprite": sp, "t": 0.0, "v": Vector3(randf_range(-0.6, 0.6), randf_range(0.4, 1.2), randf_range(-0.6, 0.6))})


# ---------- every frame ----------

func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	time += dt
	tw.step(dt)
	shake = maxf(0.0, shake - dt)
	_place_cam()
	# the nail glows and bobs while it waits
	if state == "rise":
		var pulse := 0.5 + 0.5 * sin(time * 3.0)
		nail_glow.material_override.albedo_color.a = 0.45 + 0.35 * pulse
	for s in stars:             # twinkle
		s.sprite.modulate.a = s.a * (0.8 + 0.2 * sin(time * 2.3 + s.phase))
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.t += dt
		s.sprite.position += s.v * dt
		s.v.y -= 1.2 * dt
		s.sprite.modulate.a = maxf(0.0, 1 - s.t / 0.9)
		if s.t > 0.9:
			s.sprite.queue_free()
			sparks.remove_at(i)

func _place_cam() -> void:
	var sk := shake * 0.05
	cam.position = cur_pos + Vector3(randf_range(-sk, sk), randf_range(-sk, sk), 0)
	cam.look_at(cur_look)

static func catmull(pts: Array, t: float) -> Vector3:
	return EndingScript.catmull_rom(pts, t)


# ---------- for the self-test (olympus_sky.gd):  -- --scene=olympus --test-olympus ----------

func _shot(name: String) -> void:
	await Game.drawn()
	get_viewport().get_texture().get_image().save_png("user://olympus_%s.png" % name)
	print("SHOT olympus_", name, "  state=", state)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _self_test() -> void: pass
