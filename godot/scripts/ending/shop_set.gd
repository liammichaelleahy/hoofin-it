extends RefCounted
## The painted shop (Dec 23): puts the Blender models from blender/shop_set in place, with the
## lettering, the glass, the sky and the lights. ending.gd calls build() and then runs the story.
##
## Every model is painted in big square pixels. PER_CM says how many of them fit in one real cm: things
## close to the camera get more, so the squares look about the same size all over the screen.

const Geo = preload("res://scripts/kitchen/geo.gd")
const KT = preload("res://scripts/kitchen/kitchen_textures.gd")
const ST = preload("res://scripts/ending/shop_textures.gd")
const Pix = preload("res://scripts/look/pix.gd")

const PER_CM := {"front": 0.8, "street": 0.35, "far": 0.2, "room": 0.75, "counter": 1.6, "props": 1.9, "shade": 0.75, "tub": 3.0, "cone": 6.0}

static func build(e) -> void:
	for n in ["front", "street", "far", "room", "counter", "props", "shade"]:
		var m := Pix.model("res://models/shop_%s.glb" % n, PER_CM[n], {"levels": 13.0, "dither": 0.4, "rough": 0.9, "spec": 0.15})
		m.name = n
		if n == "far":
			for mi in m.find_children("*", "MeshInstance3D", true, false): mi.layers = 2
		e.shop.add_child(m)
	e.shop_door = e.shop.get_node("front").find_child("door", true, false)
	_lettering(e)
	_glass(e)
	_lights(e)
	_sky(e)

## Flat pictures with words on: drawn sharp, never in big pixels, so they're easy to read
static func _words(e, w: float, h: float, px: Vector2i, draw: Callable, pos: Vector3, turn: Vector3, parent: Node = null) -> void:
	var q: Node3D = e._add(Geo.mesh(Geo.plane(w, h), Geo.lam(Color.WHITE, e.painter.paint(px.x, px.y, draw))), pos, parent)
	q.rotation = turn

static func _lettering(e) -> void:
	var fz: float = e.FZ
	_words(e, 3.18, 0.62, Vector2i(1024, 200), ST.sign, Vector3(-0.15, 2.62, fz - 0.186), Vector3(0, PI, 0))
	_words(e, 0.34, 0.17, Vector2i(256, 128), ST.open_sign, Vector3(0.48, 1.36, -0.045), Vector3(0, PI, 0), e.shop_door)
	_words(e, 0.82, 1.08, Vector2i(512, 640), ST.menu, Vector3(-2.985, 1.85, -1.0), Vector3(0, PI / 2, 0))
	# a card in front of each tub, on your side of the case
	var names := ["Chocolate", "Strawberry", "Mint Chip", KT.flavor_name()]
	for i in 4:
		var x: float = [-1.5, -1.14, -0.78, -0.42][i]
		if i < 3: _words(e, 0.25, 0.07, Vector2i(256, 72), ST.flavor_card.bind(names[i]), Vector3(x, 0.95, 0.3175), Vector3.ZERO)
		else: _words(e, 0.32, 0.12, Vector2i(512, 192), ST.your_card, Vector3(x, 0.965, 0.3175), Vector3.ZERO)      # yours is bigger: long flavours take three lines

static func _pane(e, w: float, h: float, pos: Vector3, turn: Vector3, opts := {}, parent: Node = null) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ending/shop_glass.gdshader")
	m.set_shader_parameter("size_cm", Vector2(w, h) * 100.0)
	for k in opts: m.set_shader_parameter(k, opts[k])
	var q: MeshInstance3D = Geo.mesh(Geo.plane(w, h), m)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e._add(q, pos, parent)
	q.rotation = turn

static func _glass(e) -> void:
	# the big window and the door's window
	_pane(e, 1.6, 1.33, Vector3(-0.9, 1.445, e.FZ), Vector3.ZERO, {"per_cm": 0.8, "streaks": 0.22, "edge": 0.0, "every": 95.0})
	_pane(e, 0.7, 0.85, Vector3(0.48, 1.48, 0), Vector3.ZERO, {"per_cm": 0.8, "streaks": 0.25, "edge": 0.0, "every": 60.0}, e.shop_door)
	# the low guard in front of the tubs, on the customers' side
	for x in [-1.3025, -0.5875]:
		_pane(e, 0.70, 0.32, Vector3(x, 1.14, -0.272), Vector3(-0.09, 0, 0), {"every": 47.0, "streaks": 0.4})

static func _lights(e) -> void:
	# sunshine down the street: it lights the shopfront and comes in through the window and the door
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0cf"); sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.light_cull_mask = 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 16.0
	sun.shadow_bias = 0.03; sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 0.6
	e.add_child(sun)
	sun.look_at_from_position(Vector3(-2.3, 3.7, -5.4), Vector3.ZERO)
	# the far side of the road faces away from that sun, so it gets a light of its own (it's on layer 2)
	var over := DirectionalLight3D.new()
	over.light_color = Color("fff0cf"); over.light_energy = 1.1
	over.light_cull_mask = 2
	e.add_child(over)
	over.look_at_from_position(Vector3(-2.5, 3.0, 4.0), Vector3.ZERO)
	# the main light indoors, high up on your left: it gives everyone a lit side and a shaded side
	var key := SpotLight3D.new()
	key.light_color = Color("ffe9c8"); key.light_energy = 1.7
	key.spot_range = 8.0; key.spot_angle = 52.0; key.spot_attenuation = 0.6; key.spot_angle_attenuation = 0.6
	key.shadow_enabled = true; key.shadow_blur = 0.8; key.shadow_bias = 0.03
	e.shop.add_child(key)
	key.look_at_from_position(Vector3(-1.7, 3.0, 1.75), Vector3(0.3, 0.75, -1.0))
	# the three lamps over the counter
	var glow := KT.glow(Color8(255, 226, 170))
	for x in [-1.3, -0.2, 0.9]:
		e._add(e._sprite(glow, 0.42), Vector3(x, 2.54, 0.1))
		var pl := OmniLight3D.new()
		pl.light_color = Color("ffd9a0"); pl.light_energy = 0.28; pl.omni_range = 4.2; pl.omni_attenuation = 1.0
		e._add(pl, Vector3(x, 2.3, 0.1))

static func _sky(e) -> void:
	var we: WorldEnvironment = e.get_node("WorldEnvironment")
	var env: Environment = we.environment.duplicate()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://scripts/ending/shop_sky.gdshader")
	sm.set_shader_parameter("pic", load("res://models/shop_sky.png"))
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4bed2")          # shadows lean a little violet, against the warm sun
	env.ambient_light_energy = 0.95
	# a light haze, only far away over the hills
	env.fog_light_color = Color("cfe6ee")
	env.fog_depth_begin = 14.0; env.fog_depth_end = 60.0
	env.fog_density = 0.7
	env.fog_sky_affect = 0.0
	we.environment = env
	e.cam.far = 90.0

## Your flavour's tub, and the ice in it (the ice itself is kitchen/ice.gd)
static func tub(e) -> Node3D:
	var t: Node3D = Geo.group(e)
	t.add_child(Pix.model("res://models/shop_tub.glb", PER_CM.tub, {"two_sided": true}))      # (both sides: you look into it past the ice)
	return t

## The cone you hand over: returns [the cone, its scoop]
static func cone(e) -> Array:
	var c: Node3D = Geo.group(e.cam)
	c.add_child(Pix.model("res://models/shop_cone.glb", PER_CM.cone))
	return [c, c.find_child("scoop", true, false)]
