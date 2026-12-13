extends Node3D
## The Olympus ending (designed by Claude while Liam was away, Dec 13: every choice here is a
## stand-in for him to change). You chose to join the gods. From a white flash you rise up through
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
const HITS := 3                   # hammer blows to set the nail
const SKY_SPOT := Vector3(0, 13.0, -16.0)   # where the constellation goes
# what the voice says (stand-ins)
const SAY_WELCOME := "Welcome to Olympus, farrier."
const SAY_SET := "Every hero here has a place among the stars. Set the nail, and earn yours."
const SAY_STARS := "The Farrier. Among the stars, for all time."

@onready var cam: Camera3D = $Camera3D

var tw: TweensScript
var state := "rise"
var env: Environment
var sky: ProceduralSkyMaterial
var sun: DirectionalLight3D
var marble: StandardMaterial3D
var gold: StandardMaterial3D
var shoe_gold: StandardMaterial3D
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

## A sunrise sky: deep blue overhead, warm gold at the horizon, and a low sun
func _build_sky() -> void:
	sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("2f63b8")
	sky.sky_horizon_color = Color("f2b46e")
	sky.ground_bottom_color = Color("c9b8c8")
	sky.ground_horizon_color = Color("f2b46e")
	sky.sun_angle_max = 20.0
	var s := Sky.new(); s.sky_material = sky
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1dc")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("f3c895")
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 90.0
	var we := WorldEnvironment.new(); we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("ffe2b0")
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.rotation = Vector3(-0.5, 0.7, 0)
	add_child(sun)

## A sea of cloud tops all the way to the horizon, a thicker heap under the temple, and a layer
## below it that you rise up through
func _build_clouds() -> void:
	var cloud := Geo.lam(Color("fffaf3"))
	var puff := Geo.sphere(1.0, 14, 9)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for i in 110:          # the sea
		var a := rng.randf() * TAU; var r := rng.randf_range(4.5, 45.0)
		var c := _add(Geo.mesh(puff, cloud), Vector3(cos(a) * r, rng.randf_range(-0.5, 0.1), sin(a) * r))
		c.scale = Vector3(rng.randf_range(2.0, 4.5), rng.randf_range(0.7, 1.2), rng.randf_range(2.0, 4.0))
	for i in 16:           # the heap the temple stands on
		var a := float(i) / 16 * TAU + rng.randf() * 0.3; var r := rng.randf_range(2.6, 3.8)
		var c := _add(Geo.mesh(puff, cloud), Vector3(cos(a) * (r + 0.6), rng.randf_range(-0.75, -0.45), sin(a) * (r + 0.6)))
		c.scale = Vector3.ONE * rng.randf_range(1.0, 1.5) * Vector3(1.3, 0.6, 1.3)
	for i in 30:           # the layer you rise through, along the camera's way in
		var c := _add(Geo.mesh(puff, cloud), Vector3(rng.randf_range(-3.5, 3.5), rng.randf_range(-1.6, -0.6), rng.randf_range(6.0, 16.0)))
		c.scale = Vector3(rng.randf_range(1.2, 2.4), rng.randf_range(0.6, 1.0), rng.randf_range(1.2, 2.2))

## A round marble temple (a tholos): three steps, ten columns, a ring of stone on top and a low
## gold-trimmed roof
func _build_temple() -> void:
	marble = Geo.lam(Color("ebe4d8"))
	gold = Geo.phong(Color("e2b13c"), 80)
	gold.metallic = 0.6
	gold.emission_enabled = true
	gold.emission = Color("ffcc55")
	gold.emission_energy_multiplier = 0.1
	shoe_gold = gold.duplicate()        # the shoe's own, so only it lights up at the end
	for s in 3:
		_add(Geo.mesh(Geo.cyl(3.3 - s * 0.25, 3.3 - s * 0.25, 0.2, 48), marble), Vector3(0, 0.1 + s * 0.2, 0))
	var n := 10
	for i in n:
		var a := (float(i) + 0.5) / n * TAU
		var p := Vector3(sin(a) * 2.45, 0.6, cos(a) * 2.45)
		_add(Geo.mesh(Geo.box(0.42, 0.12, 0.42), marble), p + Vector3(0, 0.06, 0))
		_add(Geo.mesh(Geo.cyl(0.15, 0.18, 2.5, 16), marble), p + Vector3(0, 1.37, 0))
		_add(Geo.mesh(Geo.box(0.44, 0.14, 0.44), marble), p + Vector3(0, 2.69, 0))
	_add(Geo.mesh(Geo.cyl(2.75, 2.75, 0.34, 48), marble), Vector3(0, 2.93, 0))
	_add(Geo.mesh(Geo.torus(2.76, 0.035, 6, 64), gold), Vector3(0, 2.8, 0)).rotation.x = PI / 2
	_add(Geo.mesh(Geo.cone(3.0, 0.85, 48), marble), Vector3(0, 3.52, 0))
	_add(Geo.mesh(Geo.torus(2.98, 0.04, 6, 64), gold), Vector3(0, 3.1, 0)).rotation.x = PI / 2
	_add(Geo.mesh(Geo.sphere(0.12, 12, 8), gold), Vector3(0, 3.97, 0))

## The marble anvil in the middle, the golden shoe lying on it, the nail standing over its last
## hole, and a golden hammer ready beside it
func _build_anvil() -> void:
	_add(Geo.mesh(Geo.box(0.36, 0.3, 0.3), marble), Vector3(0, 0.75, 0))
	_add(Geo.mesh(Geo.box(0.26, 0.12, 0.24), marble), Vector3(0, 0.96, 0))
	_add(Geo.mesh(Geo.box(0.62, 0.1, 0.32), marble), Vector3(0, ANVIL_TOP - 0.05, 0))
	var horn := _add(Geo.mesh(Geo.cone(0.1, 0.26, 16), marble), Vector3(-0.43, ANVIL_TOP - 0.05, 0))
	horn.rotation.z = PI / 2
	# the shoe: an open ring, lying flat, its open end toward you
	shoe = Geo.group(self)
	shoe.position = Vector3(0.04, ANVIL_TOP + 0.017, 0)
	var ring := _add(Geo.mesh(Geo.torus(0.13, 0.022, 8, 36, TAU * 0.8), shoe_gold), Vector3.ZERO, shoe)
	ring.rotation = Vector3(PI / 2, 0, PI / 2 + TAU * 0.1)
	ring.scale = Vector3(1, 1.15, 0.7)
	# the nail, standing over the shoe's right side, from the barn's own model
	nail = Finds.make_mesh("goldnail")
	shoe.add_child(nail)
	nail.scale = Vector3.ONE * 1.7
	nail.position = Vector3(0.13, 0.17, 0.03)
	nail_glow = Geo.mesh(Geo.plane(0.34, 0.34), Geo.additive(glow_tex))
	nail_glow.material_override.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_add(nail_glow, Vector3(0.13, 0.12, 0.03), shoe)
	# the hammer: head and handle, swung from the end of the handle
	hammer = Geo.group(self)
	hammer.position = Vector3(0.62, ANVIL_TOP + 0.06, 0.05)
	_add(Geo.mesh(Geo.cyl(0.014, 0.017, 0.34, 10), Geo.lam(Color("7a4a26"))), Vector3(-0.17, 0, 0), hammer).rotation.z = PI / 2
	_add(Geo.mesh(Geo.box(0.07, 0.15, 0.07), gold), Vector3(-0.34, 0.0, 0), hammer)
	hammer.rotation.z = 0.9


# ---------- the words and the flash ----------

func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	voice = Look.label("", Look.display(), 30, Color("fff3d6"))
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
	var g0 := shoe_gold.emission_energy_multiplier
	tw.tween(1.0, func(k: float): shoe_gold.emission_energy_multiplier = g0 + 1.6 * k)
	_build_stars()
	var flight := [shoe.position, Vector3(0.04, 1.7, 1.6), Vector3(0, 3.0, 4.6), Vector3(0, 6.8, 2.5), SKY_SPOT]
	var top_from := sky.sky_top_color; var hor_from := sky.sky_horizon_color
	var gb := sky.ground_bottom_color; var gh := sky.ground_horizon_color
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
		sky.sky_top_color = top_from.lerp(Color("0b1330"), e)
		sky.sky_horizon_color = hor_from.lerp(Color("3a2f5a"), e)
		sky.ground_bottom_color = gb.lerp(Color("1d1c33"), e)
		sky.ground_horizon_color = gh.lerp(Color("3a2f5a"), e)
		env.fog_light_color = Color("f3c895").lerp(Color("2c2850"), e)
		env.ambient_light_energy = amb * (1 - 0.55 * e)
		sun.light_energy = 1.5 * (1 - 0.8 * e)
		for s in stars: s.a = e * s.bright,
		func():
			shoe.visible = false
			_draw_figure())

## The night sky's stars, all around the top of the sky (faded in as night falls)
func _build_stars() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	for i in 180:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.15, 1), rng.randf_range(-1, 0.4)).normalized()
		var sp := _star(rng.randf_range(0.8, 1.8))
		sp.position = d * 90.0
		stars.append({"sprite": sp, "phase": rng.randf() * TAU, "bright": rng.randf_range(0.4, 1.0), "a": 0.0})

func _star(size: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = glow_tex
	sp.material_override = Geo.additive(glow_tex)
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.pixel_size = size / glow_tex.get_width()
	sp.modulate.a = 0.0
	add_child(sp)
	return sp

## The constellation: nine stars in a horseshoe, lit one by one, then joined with faint lines
func _draw_figure() -> void:
	var pts := []
	for i in 9:
		var a := lerpf(-0.15, 1.15, float(i) / 8) * PI      # an open U, its open end up
		pts.append(SKY_SPOT + Vector3(cos(a) * 2.6, -sin(a) * 2.9 + 0.6, 0))
	for i in pts.size():
		tw.later(i * 0.18, func():
			var sp := _star(0.95)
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
		im.surface_begin(Mesh.PRIMITIVE_LINES, m)
		for i in pts.size() - 1:
			im.surface_add_vertex(pts[i]); im.surface_add_vertex(pts[i + 1])
		im.surface_end()
		lines = MeshInstance3D.new(); lines.mesh = im
		add_child(lines)
		tw.tween(1.2, func(k: float): m.albedo_color.a = 0.45 * k)
		say(SAY_STARS)
		tw.later(4.5, hush)
		tw.later(5.2, func():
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
	await RenderingServer.frame_post_draw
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
