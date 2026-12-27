extends Node3D
## The first Olympus ending, kept to compare; olympus_sky.gd is the new one and builds on this.
## (Designed by Claude while Liam was away, Dec 13: every choice here is a
## stand-in for Liam to change.) You chose to join the gods. From a white flash you rise up through
## the clouds at sunrise to a round marble temple on the cloud tops. On a marble anvil inside, the
## golden nail stands over a golden horseshoe, and the voice from the heavens asks you to set it.
## Three clicks hammer it home; the shoe lights up and rises into the sky as night falls, and
## becomes a constellation, "The Farrier", the way the Greek heroes were put among the stars.
## Then "The end".
##
## state: rise -> set (waiting for the hammer) -> sky -> end

const Geo = preload("res://scripts/kitchen/geo.gd")
const KT = preload("res://scripts/kitchen/kitchen_textures.gd")
const TweensScript = preload("res://scripts/kitchen/tweens.gd")
const Finds = preload("res://scripts/barn/finds.gd")
const Look = preload("res://scripts/ui/look.gd")
const EndingScript = preload("res://scripts/ending/ending.gd")
const BarnSounds = preload("res://scripts/barn/barn_sounds.gd")

const ANVIL_TOP := 1.08
const Pix = preload("res://scripts/look/pix.gd")
# the sky at sunrise and at night (look/pix_sky.gdshader)
const DAY := {"top": Color("2f63b8"), "horizon": Color("fbc274"), "low": Color("d8b8c4")}
const NIGHT := {"top": Color("1b1450"), "horizon": Color("8a55b0"), "low": Color("1d1c33")}
const HITS := 3                   # hammer blows to set the nail
const SKY_SPOT := Vector3(0, 14.2, -16.0)   # where the constellation goes
# what the voice says (stand-ins)
const SAY_WELCOME := "Welcome to Olympus, farrier."
const SAY_SET := "Every hero here has a place among the stars. Set the nail, and earn yours."
const SAY_STARS := "The Farrier. Among the stars, for all time."

@onready var cam: Camera3D = $Camera3D

var tw: TweensScript
var state := "rise"
var env: Environment
var sky: ShaderMaterial
var sun: DirectionalLight3D
var shoe_gold: ShaderMaterial
var shoe: Node3D                  # the golden shoe and its nail, which go up to the stars together
var nail: Node3D
var hammer: Node3D
var nail_glow: MeshInstance3D
var glow_tex: Texture2D
var hits := 0
var stars := []                   # the night sky: {sprite, phase}
var figure := []                  # the constellation's stars
var lines: MeshInstance3D         # ... and the lines between them
var sparks := []                  # {sprite, t, v}
var cur_pos := Vector3(0, -2.5, 15)
var cur_look := Vector3(0, -2.2, 0)
var shake := 0.0
var islands := true               # little temples on floating rocks, far off (the new version has none)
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
	_build_anvil()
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
	# little temples on floating rocks, far off to either side
	var far_off := [[Vector3(-13, 3.4, -17), 1.5, 0.5], [Vector3(15, 5.6, -24), 2.0, -0.5], [Vector3(-27, 9.0, -36), 2.6, 0.2]]
	for t in far_off if islands else []:
		var isle: MeshInstance3D = all.get_node("islet").duplicate()
		_add(isle, t[0])
		isle.scale = Vector3.ONE * t[1]; isle.rotation.y = t[2]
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

## The marble anvil in the middle, the golden shoe lying on it, the nail standing over its last
## hole, and a golden hammer ready beside it
func _build_anvil() -> void:
	var all: Node3D = load("res://models/olympus_anvil.glb").instantiate()
	var part := func(n: String, parent: Node3D, opts: Dictionary) -> MeshInstance3D:
		var mi: MeshInstance3D = all.get_node(n).duplicate()
		Pix.paint_model(mi, 3.2, {"dither": 0.4}.merged(opts))
		_add(mi, Vector3.ZERO, parent)
		return mi
	part.call("anvil", self, {"spec": 0.25})
	shoe = Geo.group(self)
	shoe.position = Vector3(0.04, ANVIL_TOP + 0.017, 0)
	shoe_gold = part.call("shoe", shoe, {"rough": 0.4, "spec": 0.6, "levels": 12.0}).get_surface_override_material(0)     # the shoe's own, so only it lights up at the end
	_shine(0.1)
	# the nail, standing over the shoe's right side, from the barn's own model
	nail = Finds.make_mesh("goldnail")
	shoe.add_child(nail)
	nail.scale = Vector3.ONE * 1.7
	nail.position = Vector3(0.13, 0.17, 0.03)
	nail_glow = Geo.mesh(Geo.plane(0.34, 0.34), Geo.additive(glow_tex))
	nail_glow.material_override.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_add(nail_glow, Vector3(0.13, 0.12, 0.03), shoe)
	# the hammer: swung from the end of its handle
	hammer = Geo.group(self)
	hammer.position = Vector3(0.62, ANVIL_TOP + 0.06, 0.05)
	part.call("hammer", hammer, {"rough": 0.45, "spec": 0.5})
	hammer.rotation.z = 0.9
	all.free()

## How brightly the golden shoe glows
func _shine(k: float) -> void:
	shoe_gold.set_shader_parameter("emission", Color("ffcc55") * k)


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

## Up through the clouds to the temple (about 7 seconds), then the voice
func _rise() -> void:
	tw.tween(1.4, func(k: float): white.color.a = 1 - k)
	var path := [Vector3(0, -2.5, 15), Vector3(0.4, -0.6, 12.5), Vector3(0.3, 1.6, 9.5), Vector3(0.1, 2.0, 5.5), Vector3(0.05, 1.6, 1.35)]
	var look := [Vector3(0, -1.6, 0), Vector3(0, 0.2, 0), Vector3(0, 1.6, 0), Vector3(0, 1.3, 0), Vector3(0.05, ANVIL_TOP + 0.05, 0)]
	Sfx.play("dayBell", 0.5, 0.8, true)
	tw.tween(7.5, func(k: float):
		var e := Geo.ease_in_out(k)
		cur_pos = catmull(path, e)
		cur_look = catmull(look, e),
		func():
			say(SAY_WELCOME)
			tw.later(3.2, func():
				say(SAY_SET)
				state = "set"))

## One blow of the hammer (a click on the nail or the anvil)
func strike() -> void:
	if state != "set" or hits >= HITS: return
	hits += 1
	tw.tween(0.12, func(k: float): hammer.rotation.z = 0.9 * (1 - k), func():
		Sfx.play("nail", 1.0, 1.0 + hits * 0.08)
		shake = 0.18
		_burst(shoe.to_global(nail.position + Vector3(0, -0.02, 0)), 10)
		var y0 := nail.position.y
		tw.tween(0.1, func(k: float): nail.position.y = y0 - 0.032 * k)
		tw.tween(0.25, func(k: float): hammer.rotation.z = 0.9 * k))
	if hits == HITS:
		state = "sky"
		hush()
		tw.later(0.8, _to_the_stars)

## The shoe lights up and rises into a sky turning to night, then becomes the constellation
func _to_the_stars() -> void:
	Sfx.play("dayBell", 0.8, 1.0, true)
	hammer.visible = false
	_burst(shoe.global_position + Vector3(0, 0.05, 0), 24)
	tw.tween(1.0, func(k: float): _shine(0.1 + 0.9 * k))
	_build_stars()
	var flight := [shoe.position, Vector3(0.04, 1.7, 1.6), Vector3(0, 3.0, 4.6), Vector3(0, 6.8, 2.5), SKY_SPOT]
	var amb := env.ambient_light_energy
	var look_from := cur_look; var pos_from := cur_pos
	tw.tween(6.0, func(k: float):
		var e := Geo.ease_in_out(k)
		# out between the front columns, up over the roof and away into the sky, turning
		shoe.position = catmull(flight, e)
		shoe.rotation = Vector3(e * 1.3, e * 6.0, 0)
		nail_glow.scale = Vector3.ONE * (1 + 8 * e)
		# the camera backs out of the temple and looks up: the temple below, the sky above
		var c := minf(1.0, k * 1.6)
		cur_pos = pos_from.lerp(Vector3(0, 1.4, 10.5), Geo.ease_in_out(c))
		cur_look = look_from.lerp(Vector3(0, 3.6, 0.5), Geo.ease_in_out(c))
		# night falls
		for n in DAY: sky.set_shader_parameter(n, DAY[n].lerp(NIGHT[n], e))
		sky.set_shader_parameter("sun_on", 1.0 - e)
		sky.set_shader_parameter("streaks", 1.0 - 0.9 * e)
		env.ambient_light_color = Color("dcd0f0").lerp(Color("6f7fe0"), e)
		sun.light_color = Color("ffe2b0").lerp(Color("ffdfae"), e)         # the shoe's own golden light
		env.fog_light_color = Color("f3c895").lerp(Color("2c2850"), e)
		env.ambient_light_energy = amb * (1 + 0.15 * e)
		sun.light_energy = 1.25 * (1 - 0.6 * e)
		for s in stars: s.a = e * s.bright,
		func():
			shoe.visible = false
			_draw_figure())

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

## The constellation: nine stars in a horseshoe, lit one by one, then joined with faint lines
func _draw_figure() -> void:
	var pts := []
	for i in 9:
		var a := lerpf(-0.15, 1.15, float(i) / 8) * PI      # an open U, its open end up
		pts.append(SKY_SPOT + Vector3(cos(a) * 2.6, -sin(a) * 2.9 + 0.6, 0))
	for i in pts.size():
		tw.later(i * 0.18, func():
			var sp := _star(1.5)
			sp.position = pts[i]
			figure.append(sp)
			Sfx.play("ding", 0.35, 1.0 + i * 0.06)
			tw.tween(0.4, func(k: float): sp.modulate.a = k))
	tw.later(pts.size() * 0.18 + 0.3, func():
		var im := ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, 0.9, 0.65, 0.0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, m)
		for i in pts.size() - 1:
			var d: Vector3 = (pts[i + 1] - pts[i]).normalized()
			var a: Vector3 = pts[i] + d * 0.42; var b: Vector3 = pts[i + 1] - d * 0.42      # a gap at each star
			var s := Vector3(-d.y, d.x, 0) * 0.035
			for v in [a - s, a + s, b + s, a - s, b + s, b - s]: im.surface_add_vertex(v)
		im.surface_end()
		lines = MeshInstance3D.new(); lines.mesh = im
		add_child(lines)
		tw.tween(1.2, func(k: float): m.albedo_color.a = 0.7 * k)
		say(SAY_STARS)
		tw.later(4.5, hush)
		tw.later(5.2, func():
			if Game.viewing: return      # the scene viewer has its own button for the card
			state = "end"
			Game.olympus_card_shown.emit()))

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
	if state == "set" or state == "rise":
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


# ---------- the mouse ----------

func _unhandled_input(e: InputEvent) -> void:
	if state != "set": return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _over_anvil(e.position): strike()
	elif e is InputEventMouseMotion:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _over_anvil(e.position) else Input.CURSOR_ARROW)

## Is the mouse near the nail and the shoe? (generous, so the click isn't fiddly)
func _over_anvil(pos: Vector2) -> bool:
	var c := cam.unproject_position(shoe.global_position + Vector3(0.06, 0.06, 0))
	return pos.distance_to(c) < get_viewport().get_visible_rect().size.y * 0.16


# ---------- self-test:  -- --scene=olympus --test-olympus ----------
# Watches the rise, strikes the nail three times, and watches the shoe go up to the stars,
# saving pictures to user://olympus_*.png

func _shot(name: String) -> void:
	await Game.drawn()
	get_viewport().get_texture().get_image().save_png("user://olympus_%s.png" % name)
	print("SHOT olympus_", name, "  state=", state)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _self_test() -> void:
	for at in [0.3, 2.0, 4.0, 6.0]:
		await _wait(at - time)
		await _shot("rise_%d" % int(at))
	await _wait(8.0 - time)
	await _shot("welcome")
	while state != "set": await _wait(0.2)
	await _wait(1.0)
	await _shot("set")
	var c := cam.unproject_position(shoe.global_position)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = c
	for i in HITS:
		_unhandled_input(ev)
		await _wait(0.13)
		if i == 0: await _shot("strike")
		await _wait(0.5)
	print("HITS ", hits, " state ", state)
	await _wait(3.5)
	await _shot("rising")
	await _wait(3.0)
	await _shot("night")
	await _wait(2.5)
	await _shot("stars")
	while state != "end": await _wait(0.2)
	await _wait(1.0)
	await _shot("end")
	print("OLYMPUS TEST DONE state=", state)
	get_tree().quit()
