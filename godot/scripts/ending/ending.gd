extends Node3D
## The ending: opening day at your own ice cream shop. The camera glides down the street to the
## shopfront with your shop's name on the sign, the door bell rings and swings open, and it goes
## inside behind the counter. A family comes in; the kid asks for a cone of your flavour. Click the
## tub, scoop a spoonful, and it goes on a cone and into the kid's hand. They cheer, Hollis is
## proud, and "The end".
##
## Ported from the demo's ending section: buildShop, startEnding, enterShop, familyEnters, grabTub,
## serveCone, kidHappy, endCard, updateShop and kitchenCam("counter"). The people are in person.gd,
## the bubbles and cards in ending_ui.gd. In the demo the shop sat 30 units to the side of the
## kitchen (SHOP_X); here it has its own scene, so it sits at x = 0.
##
## state, same names as the demo: shopIntro -> shopWait -> shopOrder -> toTub -> scoop -> served

const Geo = preload("res://scripts/kitchen/geo.gd")
const KT = preload("res://scripts/kitchen/kitchen_textures.gd")
const ST = preload("res://scripts/ending/shop_textures.gd")
const KitchenSfx = preload("res://scripts/kitchen/kitchen_sfx.gd")
const IceScript = preload("res://scripts/kitchen/ice.gd")
const PainterScript = preload("res://scripts/kitchen/painter.gd")
const TweensScript = preload("res://scripts/kitchen/tweens.gd")
const ScooperScript = preload("res://scripts/kitchen/scooper.gd")
const PersonScript = preload("res://scripts/ending/person.gd")
const UIScript = preload("res://scripts/ending/ending_ui.gd")
const PeopleLooks = preload("res://scripts/ending/person_looks.gd")   # looks A to D of the people (P key)

const SHOP_X := 0.0
const FZ := -2.4                 # the street front wall
const STEP := 0.19               # the kid's step stool in front of the counter: how high it is
const SHOW_OPENING_CARD := false  # Game.start_ending() already shows "<shop> / Opening day" before loading this scene

@onready var cam: Camera3D = $Camera3D

var painter: PainterScript
var tw: TweensScript
var scooper: ScooperScript
var ui: UIScript
var state := "shopIntro"

var shop: Node3D                 # the shop (everything but the tub and the camera)
var shop_door: Node3D
var tub: Node3D                  # your flavour's tub, the one you scoop from
var tub_home := Vector3.ZERO
var ice: IceScript
var cone: Node3D                 # the cone you hand over
var cone_scoop: MeshInstance3D
var cam_light: OmniLight3D
var kid: PersonScript
var mom: PersonScript
var dad: PersonScript
var spots := []                  # [person, where they stand]
var people := []
var sparkles := []               # {sprite, t, v}
var glow_tex := []

var cam_pos := Vector3.ZERO      # where the camera is heading
var cam_look := Vector3.ZERO
var cur_pos := Vector3.ZERO      # where it is
var cur_look := Vector3.ZERO
var down := false


func _ready() -> void:
	visible = false
	painter = PainterScript.new(); add_child(painter)
	tw = TweensScript.new(); add_child(tw)
	ui = UIScript.new(); add_child(ui)
	KitchenSfx.bake_all()
	Game.scene = "ending"
	Game.actions.emit([])
	Game.hint.emit("")
	if SHOW_OPENING_CARD: ui.show_cover(KT.brand_name(), "Opening day")
	PeopleLooks.from_args()
	_build_shop()
	scooper = ScooperScript.new(); add_child(scooper)
	scooper.setup(cam, ice)
	scooper.scooped.connect(_serve_cone)
	get_viewport().size_changed.connect(func(): if state != "shopIntro": _counter_cam())
	if painter.busy(): await painter.flushed
	visible = true
	if "--people-shots" in OS.get_cmdline_user_args(): PeopleLooks.shots(self); return
	if SHOW_OPENING_CARD:
		# the demo's cover(): the scene starts under the card, which fades after 1.8 seconds
		_enter_shop()
		tw.later(1.8, ui.hide_cover)
	else:
		_enter_shop()
	if "--test-ending" in OS.get_cmdline_user_args(): _self_test()

func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


# =====================================================================
#   building the shop (demo: buildShop)
# =====================================================================

func _add(node: Node3D, pos: Vector3, parent: Node = null) -> Node3D:
	node.position = pos
	(parent if parent else shop).add_child(node)
	return node

func _brick_box(brick_tex: Texture2D, x0: float, x1: float, y0: float, y1: float) -> void:
	var w := x1 - x0; var h := y1 - y0
	_add(Geo.mesh(Geo.box(w, h, 0.14), Geo.lam(Color.WHITE, brick_tex, Vector2(w / 1.2, h / 1.2))), Vector3((x0 + x1) / 2, (y0 + y1) / 2, FZ))

func _build_shop() -> void:
	shop = Geo.group(self)
	shop.position.x = SHOP_X
	# the room: tiled floor, striped walls, ceiling
	var fl := _add(Geo.mesh(Geo.plane(6, 4.4), Geo.lam(Color.WHITE, painter.paint(256, 256, ST.shop_tile), Vector2(6, 4.4))), Vector3(0, 0, -0.2))
	fl.rotation.x = -PI / 2
	var wall_m := Geo.lam(Color.WHITE, painter.paint(256, 256, ST.shop_wall), Vector2(4, 1))
	_add(Geo.mesh(Geo.plane(6, 3.2), wall_m), Vector3(0, 1.6, 2.0)).rotation.y = PI
	_add(Geo.mesh(Geo.plane(4.4, 3.2), wall_m), Vector3(-3, 1.6, -0.2)).rotation.y = PI / 2
	_add(Geo.mesh(Geo.plane(4.4, 3.2), wall_m), Vector3(3, 1.6, -0.2)).rotation.y = -PI / 2
	_add(Geo.mesh(Geo.plane(6, 4.4), Geo.lam(Color("f3ede0"))), Vector3(0, 3.2, -0.2)).rotation.x = PI / 2

	# the street front: brick with a big window and a door
	var brick := painter.paint(256, 256, ST.brick)
	_brick_box(brick, -3, -1.75, 0, 3.2); _brick_box(brick, -0.05, 0.42, 0, 3.2); _brick_box(brick, 1.38, 3, 0, 3.2)
	_brick_box(brick, -1.75, -0.05, 0, 0.75); _brick_box(brick, -1.75, -0.05, 2.15, 3.2); _brick_box(brick, 0.42, 1.38, 2.08, 3.2)
	_add(Geo.mesh(Geo.plane(1.7, 1.4), Geo.glass(Color("d8eef6"), 0.22, 100)), Vector3(-0.9, 1.45, FZ))
	var trim_m := Geo.lam(Color("f6eadb"))
	_add(Geo.mesh(Geo.box(1.8, 0.07, 0.22), trim_m), Vector3(-0.9, 0.76, FZ))
	shop_door = _add(Geo.group(), Vector3(0.42, 0, FZ))
	_add(Geo.mesh(Geo.box(0.94, 2.06, 0.05), Geo.lam(Color("2f6b5c"))), Vector3(0.47, 1.03, 0), shop_door)
	_add(Geo.mesh(Geo.plane(0.62, 0.9), Geo.glass(Color("d8eef6"), 0.45, 30)), Vector3(0.47, 1.45, -0.03), shop_door).rotation.y = PI
	_add(Geo.mesh(Geo.plane(0.3, 0.15), Geo.basic(Color.WHITE, painter.paint(128, 64, ST.open_sign))), Vector3(0.47, 1.2, -0.04), shop_door).rotation.y = PI
	_add(Geo.mesh(Geo.sphere(0.03, 8, 6), Geo.phong(Color("d4a531"), 80)), Vector3(0.82, 1.0, -0.05), shop_door)
	# the sign with your shop's name (its face is the side toward the street)
	var sign_m := Geo.lam(Color("7a2e2e"))
	var sign_face := Geo.basic(Color.WHITE, painter.paint(1024, 200, ST.sign))
	_add(Geo.mesh(Geo.box(3.1, 0.6, 0.1), [sign_m, sign_m, sign_m, sign_m, sign_m, sign_face]), Vector3(-0.15, 2.62, FZ - 0.12))
	var awn := _add(Geo.mesh(Geo.plane(1.95, 0.7), Geo.two_sided(Geo.lam(Color.WHITE, painter.paint(128, 64, ST.awning), Vector2(3, 1)))), Vector3(-0.9, 2.18, FZ - 0.32))
	awn.rotation.x = 0.95
	_add(Geo.mesh(Geo.plane(6, 5), Geo.lam(Color("b9b2a5"))), Vector3(0, 0.001, FZ - 2.5)).rotation.x = -PI / 2     # pavement
	_add(Geo.mesh(Geo.plane(14, 8), Geo.lam(Color("55585c"))), Vector3(0, -0.02, FZ - 7)).rotation.x = -PI / 2     # road
	# planters either side, with flowers
	for px in [-2.4, 2.2]:
		_add(Geo.mesh(Geo.box(0.5, 0.4, 0.3), Geo.lam(Color("8c5a3c"))), Vector3(px, 0.2, FZ - 0.35))
		for i in 5:
			_add(Geo.mesh(Geo.gem("icosa", 0.11), Geo.lam(Color("5f9a4e") if i % 2 else Color("6fae5a"))), Vector3(px - 0.18 + i * 0.09, 0.47 + (i % 2) * 0.05, FZ - 0.35))
			_add(Geo.mesh(Geo.sphere(0.035, 6, 4), Geo.lam([Color("f2c94c"), Color("e07a8a"), Color("f6eadb")][i % 3])), Vector3(px - 0.16 + i * 0.08, 0.58, FZ - 0.42))

	# the counter: dipping case on the left, serving area on the right
	var butcher := painter.paint(256, 64, KT.butcher)
	# the counter body and top have a hole under the case where your tub sits (Liam, Dec 13: they ran
	# through the tub, so a dug-out tub showed wood). The case top hides the square edges.
	var tx := SHOP_X - 0.42; var tz := 0.02; var th := 0.16
	_holed_box(-1.8, 1.2, -0.275, 0.275, 0.0, 0.9, tx, tz, th, Geo.lam(Color("e7a6ae")))
	_holed_box(-1.83, 1.23, -0.31, 0.31, 0.9, 0.04, tx, tz, th, Geo.lam(Color.WHITE, butcher, Vector2(3, 1)))
	for p in 6:
		_add(Geo.mesh(Geo.box(0.03, 0.7, 0.02), trim_m), Vector3(-1.65 + p * 0.55, 0.45, -0.285))
	var case_m := Geo.lam(Color("f2f4f5"))
	# the case top, with a round hole your tub sits in (Liam, Dec 13: once scooped, a solid top showed
	# the case instead of the inside of the tub). Around a square hole at the tub, then a plate that
	# rounds the hole off.
	var hx := SHOP_X - 0.42; var hz := 0.02; var hh := 0.16
	_add(Geo.mesh(Geo.box(hx - hh + 1.675, 0.06, 0.55), case_m), Vector3((-1.675 + hx - hh) / 2, 0.95, 0))
	_add(Geo.mesh(Geo.box(-0.225 - (hx + hh), 0.06, 0.55), case_m), Vector3((hx + hh - 0.225) / 2, 0.95, 0))
	_add(Geo.mesh(Geo.box(hh * 2, 0.06, (hz - hh) + 0.275), case_m), Vector3(hx, 0.95, (-0.275 + hz - hh) / 2))
	_add(Geo.mesh(Geo.box(hh * 2, 0.06, 0.275 - (hz + hh)), case_m), Vector3(hx, 0.95, (hz + hh + 0.275) / 2))
	_add(Geo.mesh(_square_ring(hh, 0.149, 32), case_m), Vector3(hx, 0.98, hz)).rotation.x = -PI / 2
	var guard := _add(Geo.mesh(Geo.plane(1.45, 0.35), Geo.two_sided(Geo.glass(Color("dff1f7"), 0.28, 100))), Vector3(-0.95, 1.15, -0.3))
	guard.rotation.x = -0.35
	var flavors := [Color("5a3420"), Color("f2a9b5"), Color("a8dcc4")]     # chocolate, strawberry, mint chip
	for i in flavors.size():
		var x0 := -1.5 + i * 0.36
		_add(Geo.mesh(Geo.circle(0.15, 18), Geo.lam(flavors[i])), Vector3(x0, 0.985, 0.02)).rotation.x = -PI / 2
		_add(Geo.mesh(Geo.torus(0.152, 0.01, 4, 18), case_m), Vector3(x0, 0.985, 0.02)).rotation.x = PI / 2
	# your flavour's tub: this is the one you scoop from
	tub = Geo.group(self)
	var tub_m := Geo.lam(Color("f6f1e6"))
	_add(Geo.mesh(Geo.cyl(0.15, 0.13, 0.3, 28, true), tub_m), Vector3.ZERO, tub)
	_add(Geo.mesh(Geo.cyl(0.147, 0.128, 0.286, 28, true), Geo.back_side(Geo.lam(Color("ece2cf")))), Vector3(0, 0.004, 0), tub)
	_add(Geo.mesh(Geo.torus(0.151, 0.012, 4, 28), Geo.lam(Color("7a2e2e"))), Vector3(0, 0.14, 0), tub).rotation.x = PI / 2
	_add(Geo.mesh(Geo.circle(0.128, 28), Geo.lam(Color("e0d4bb"))), Vector3(0, -0.138, 0), tub).rotation.x = -PI / 2
	ice = IceScript.new()
	tub.add_child(ice)
	tub.position = Vector3(SHOP_X - 0.42, 0.862, 0.02)
	tub_home = tub.position
	var tag := _add(Geo.mesh(Geo.plane(0.3, 0.08), Geo.basic(Color.WHITE, painter.paint(256, 64, ST.flavor_tag))), Vector3(-0.42, 1.04, -0.31))
	tag.rotation = Vector3(-0.35, PI, 0)
	# serving side: the till and a stack of cones
	_add(Geo.mesh(Geo.box(0.34, 0.16, 0.28), Geo.lam(Color("3b3f44"))), Vector3(0.9, 1.02, 0.08))
	var scr_m := Geo.lam(Color("2b2f33"))
	scr_m.emission_enabled = true; scr_m.emission = Color("1f4a40")
	_add(Geo.mesh(Geo.box(0.26, 0.18, 0.03), scr_m), Vector3(0.9, 1.2, 0.18)).rotation.x = 0.4
	var waffle := Geo.lam(Color.WHITE, painter.paint(64, 64, ST.waffle), Vector2(2, 2))
	_add(Geo.mesh(Geo.cyl(0.06, 0.06, 0.12, 10, true), Geo.two_sided(Geo.lam(Color("d8dde2")))), Vector3(0.45, 1.0, 0.12))
	for c in 3:
		_add(Geo.mesh(Geo.cone(0.05, 0.16, 12, true), waffle), Vector3(0.45, 1.06 + c * 0.025, 0.12)).rotation.x = PI
	_add(Geo.mesh(Geo.plane(0.8, 1.0), Geo.basic(Color.WHITE, painter.paint(256, 320, ST.menu))), Vector3(-2.97, 1.85, -1.0)).rotation.y = PI / 2
	# the cone you'll hand over, held in front of the camera
	cone = Geo.group(cam)
	_add(Geo.mesh(Geo.cone(0.03, 0.1, 12), waffle), Vector3.ZERO, cone).rotation.x = PI
	cone_scoop = _add(Geo.mesh(Geo.sphere(0.034, 12, 9), Geo.lam(Color("f7e4b6"))), Vector3(0, 0.06, 0), cone)
	cone_scoop.visible = false
	cone.visible = false

	# pendant lights (with a soft glow under each shade) and daylight
	var glow := KT.glow(Color8(255, 226, 170))
	for l in 3:
		var lx := -1.3 + l * 1.1
		_add(Geo.mesh(Geo.cyl(0.004, 0.004, 0.5, 4), Geo.lam(Color("333333"))), Vector3(lx, 2.95, 0.1))
		_add(Geo.mesh(Geo.cone(0.16, 0.16, 12, true), Geo.two_sided(Geo.lam(Color("2f6b5c")))), Vector3(lx, 2.62, 0.1))
		_add(Geo.mesh(Geo.sphere(0.035, 10, 6), Geo.basic(Color("fff1d6"))), Vector3(lx, 2.56, 0.1))     # the bulb
		_add(_sprite(glow, 0.35), Vector3(lx, 2.52, 0.1))
		var pl := OmniLight3D.new()
		pl.light_color = Color("ffe2b0"); pl.light_energy = 0.8; pl.omni_range = 4.5; pl.omni_attenuation = 1.5
		_add(pl, Vector3(lx, 2.4, 0.1))
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff4e0"); sun.light_energy = 0.7
	add_child(sun)
	sun.look_at_from_position(Vector3(SHOP_X - 2, 4, -6), Vector3(SHOP_X, 0, 0))
	# (the demo's kitchen moonlight shone here too, since it was all one scene)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("9fb6e0"); moon.light_energy = 0.2
	add_child(moon)
	moon.look_at_from_position(Vector3(2, 2, 1), Vector3.ZERO)
	cam_light = OmniLight3D.new()
	cam_light.light_color = Color("fff0dd"); cam_light.light_energy = 0.0; cam_light.omni_range = 3.0; cam_light.omni_attenuation = 1.5
	_add(cam_light, Vector3(0.3, 0.4, 0.2), cam)
	for col in [Color8(255, 226, 150), Color8(255, 180, 200), Color8(180, 230, 255)]:
		glow_tex.append(KT.glow(col, 64))

	_add(Geo.mesh(Geo.box(0.46, STEP, 0.34), Geo.lam(Color("b0622f"))), Vector3(0.2, STEP / 2, -0.77))
	# the family
	kid = _person({"h": 1.32, "kid": true, "skin": Color("e8b48f"), "shirt": Color("f2c94c"), "pants": Color("4f7fa8"), "denim": true, "shorts": true, "shortSleeve": true, "hair": Color("5a3520"), "hairStyle": "mop",
		"top": {"collar": "crew", "cone": true}, "iris": Color("4a7a9a"), "brow": Color("4a2a18"), "lip": Color("b4645a"), "lipFill": Color("d08a7a"), "blush": 0.45, "shoe": Color("f4efe6"), "sole": Color("ffffff"), "stripeShoe": Color("c0473a")})
	mom = _person({"h": 1.66, "skin": Color("c98c64"), "shirt": Color("8fc7b4"), "pants": Color("3b3f5c"), "hair": Color("2a1a12"), "hairStyle": "long", "chest": true,
		"top": {"collar": "v"}, "iris": Color("4a2e1a"), "brow": Color("2a1a12"), "lip": Color("a0524a"), "lipFill": Color("b0605a"), "lashes": true, "blush": 0.18, "shoe": Color("6a3a2a"), "sole": Color("3a2a20")})
	dad = _person({"h": 1.8, "skin": Color("e0aa86"), "shirt": Color("c0473a"), "pants": Color("3d5a80"), "denim": true, "belt": true, "rolled": true, "hair": Color("8a6a48"), "hairStyle": "short",
		"top": {"placket": true, "pocket": true}, "iris": Color("5a7a50"), "brow": Color("6a4a30"), "lip": Color("a86a5a"), "lipFill": Color("b07a6a"), "stubble": true, "shoe": Color("5a3a24"), "sole": Color("2a2018")})
	spots = [[kid, Vector3(0.2, 0, -0.78)], [mom, Vector3(-0.35, 0, -1.05)], [dad, Vector3(0.75, 0, -1.15)]]
	for s in spots:
		s[0].visible = false
		people.append(s[0])
	PeopleLooks.introduce(self)

func _person(o: Dictionary) -> PersonScript:
	var p := PersonScript.new()
	p.build(o, painter)
	shop.add_child(p)
	return p

## A glowing sprite that adds light (demo: Sprite with glowTex and additive blending)
func _sprite(tex: Texture2D, size: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.material_override = Geo.additive(tex)
	s.pixel_size = size / tex.get_width()
	return s


# =====================================================================
#   what happens (demo: enterShop, familyEnters, grabTub, serveCone, kidHappy, endCard)
# =====================================================================

## The camera glides down the street, the door opens with a bell, and in behind the counter (demo: enterShop)
func _enter_shop() -> void:
	state = "shopIntro"
	Game.hint.emit("")
	Game.actions.emit([])
	scooper.hide_all()
	var X := SHOP_X
	var path := [Vector3(X + 0.7, 1.55, -8.2), Vector3(X + 0.9, 1.6, -4.2), Vector3(X + 0.9, 1.65, -2.4), Vector3(X + 0.6, 1.9, -0.6), Vector3(X + 0.15, 1.9, 1.4), Vector3(X, 1.85, 2.0)]
	var look := [Vector3(X - 0.1, 2.3, -2.4), Vector3(X + 0.3, 2.0, -2.4), Vector3(X + 0.4, 1.3, 0), Vector3(X, 1.0, 0.2), Vector3(X + 0.05, 1.1, -0.6), Vector3(X + 0.12, 1.12, -0.6)]
	cur_pos = catmull_rom(path, 0.0); cur_look = catmull_rom(look, 0.0)
	_place_cam()
	shop_door.rotation.y = 0
	tw.later(1.4, func():
		Sfx.play("k_bell")
		tw.tween(0.6, func(k: float): shop_door.rotation.y = -1.3 * Geo.ease_out(k)))
	tw.tween(5.2, func(k: float):
		var e := Geo.ease_in_out(k)
		cur_pos = catmull_rom(path, e)
		cur_look = catmull_rom(look, e),
		func():
			_counter_cam()
			state = "shopWait"
			Game.say("ending")
			_family_enters())

## The family walks in one after another; the kid raises a hand and asks for a cone (demo: familyEnters)
func _family_enters() -> void:
	Sfx.play("k_bell")
	shop_door.rotation.y = -1.3
	var start_p := Vector3(0.9, 0, -2.9)
	for i in spots.size():
		var p: PersonScript = spots[i][0]
		var to: Vector3 = spots[i][1]
		var from := start_p + Vector3(0, 0, -i * 0.5)
		p.visible = true
		p.position = from
		p.walk = 3
		# straight in past the open door first, then over to their spot (Liam, Dec 13: cutting
		# across diagonally walked them through the door and each other)
		var inside := Vector3(0.95, 0, FZ + 1.05)
		tw.later(i * 0.6, func():
			tw.tween(2.2, func(k: float):
				var e := Geo.ease_in_out(k)
				var q: Vector3 = from.lerp(inside, e * 2) if e < 0.5 else inside.lerp(to, e * 2 - 1)
				p.position.x = q.x
				p.position.z = q.z,
				func():
					p.walk = 0
					# the kid hops up on the step stool, to see over the counter
					if p == kid: tw.tween(0.38, func(k: float):
						p.floor_y = STEP * smoothstep(0.1, 0.75, k)
						p.base = sin(k * PI) * 0.12, func(): p.base = 0.0)))
	tw.later(3.1, func():
		tw.tween(0.5, func(k: float): shop_door.rotation.y = -1.3 * (1 - k))
		tw.tween(0.4, func(k: float): kid.strike("ask", Geo.ease_out(k)))
		ui.bubble(kid, "Hi! Can I get a " + KT.flavor_name() + " cone, please?", 0.32)
		state = "shopOrder")

## A box from x0..x1, z0..z1, bottom at y0 and h tall, with a square hole (half-width hh) at hx, hz,
## built as four boxes around the hole
func _holed_box(x0: float, x1: float, z0: float, z1: float, y0: float, h: float, hx: float, hz: float, hh: float, m: Material) -> void:
	var y := y0 + h / 2
	_add(Geo.mesh(Geo.box(hx - hh - x0, h, z1 - z0), m), Vector3((x0 + hx - hh) / 2, y, (z0 + z1) / 2))
	_add(Geo.mesh(Geo.box(x1 - hx - hh, h, z1 - z0), m), Vector3((hx + hh + x1) / 2, y, (z0 + z1) / 2))
	_add(Geo.mesh(Geo.box(hh * 2, h, hz - hh - z0), m), Vector3(hx, y, (z0 + hz - hh) / 2))
	_add(Geo.mesh(Geo.box(hh * 2, h, z1 - hz - hh), m), Vector3(hx, y, (hz + hh + z1) / 2))

## A flat square (half-width `half`) with a round hole of radius r in the middle, facing +z like
## Geo.circle (turn it to face up)
func _square_ring(half: float, r: float, seg: int) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var idx := PackedInt32Array()
	for i in seg + 1:
		var th := float(i) / seg * TAU
		var d := Vector2(cos(th), sin(th))
		var sq := d / maxf(absf(d.x), absf(d.y)) * half
		v.append(Vector3(sq.x, sq.y, 0)); v.append(Vector3(d.x * r, d.y * r, 0))
		n.append(Vector3.BACK); n.append(Vector3.BACK)
	for i in seg:
		var s0 := i * 2; var c0 := s0 + 1; var s1 := s0 + 2; var c1 := s0 + 3
		idx.append_array([s0, c0, s1, c0, c1, s1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

## Pick up the tub and hold it tipped toward you (demo: grabTub)
func grab_tub() -> void:
	if state != "shopOrder": return
	state = "toTub"
	Game.hint.emit("")
	Sfx.play("k_pop")
	tub.reparent(cam, true)
	var from_p := tub.position; var from_q := tub.quaternion
	var d := 0.147 / (0.364 * minf(1.0, _aspect())) / 0.7
	var to_p := Vector3(0, -0.055, -(d + 0.12))
	var to_q := Geo.quat(PI / 2 - 0.24, 0, 0)
	cam_light.light_energy = 0.7
	tw.tween(0.9, func(k: float):
		var e := Geo.ease_in_out(k)
		tub.position = from_p.lerp(to_p, e)
		tub.quaternion = from_q.slerp(to_q, e),
		func():
			state = "scoop"
			scooper.enabled = true)

## The spoonful goes on a cone, the tub goes back in the case, and the cone goes to the kid (demo: serveCone)
func _serve_cone() -> void:
	state = "served"
	scooper.enabled = false
	Game.hint.emit("")
	scooper.spoon.visible = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	var ball: MeshInstance3D = scooper.ball
	(cone_scoop.material_override as StandardMaterial3D).albedo_color = scooper.ball_mat.albedo_color
	cone.visible = true
	cone.position = Vector3(0.02, -0.17, -0.55)
	cone.rotation = Vector3(0.25, 0, 0)
	cone.scale = Vector3.ONE
	# the tub goes back in the case
	tub.reparent(self, true)
	var tp0 := tub.position; var tq0 := tub.quaternion
	tw.tween(0.8, func(k: float):
		var e := Geo.ease_in_out(k)
		tub.position = tp0.lerp(tub_home, e)
		tub.quaternion = tq0.slerp(Quaternion.IDENTITY, e),
		func(): cam_light.light_energy = 0.0)
	# the scoop drops onto the cone
	var b0 := ball.position; var s0 := ball.scale.x
	var b1 := cone.position + Vector3(0, 0.055, 0)
	tw.tween(0.55, func(k: float):
		var e := Geo.ease_in_out(k)
		ball.position = b0.lerp(b1, e) + Vector3(0, sin(k * PI) * 0.05, 0)
		ball.scale = Vector3.ONE * (s0 + (0.034 - s0) * e),
		func():
			ball.visible = false
			cone_scoop.visible = true
			Sfx.play("k_munch")
			# hand it over
			tw.later(0.35, func():
				var hand := kid.hand(1)
				cone.reparent(self, true)
				var c0 := cone.position; var q0 := cone.quaternion
				tw.tween(1.0, func(k2: float):
					var e2 := Geo.ease_in_out(k2)
					var hp := hand.global_position + Vector3(0, 0.02, 0.06)
					cone.position = c0.lerp(hp, e2) + Vector3(0, sin(k2 * PI) * 0.12, 0)
					cone.quaternion = q0.slerp(Quaternion.IDENTITY, e2),
					func():
						cone.reparent(hand, true)
						_kid_happy())))

## The kid hops and cheers, sparkles fly, the family grins (demo: kidHappy)
func _kid_happy() -> void:
	ui.clear_bubbles()
	# how thick the cone is at each finger: it widens 0.3 per unit up from 0.015 at its middle, and sits
	# 0.012 above the middle of the grip; finger f is (f - 1.5) * 0.017 * scale above the grip
	var radii := []
	for f in 4: radii.append(maxf(0.004, 0.015 + 0.3 * ((f - 1.5) * 0.017 * kid.s_ - 0.012)))
	# the kid hugs the cone up by their face and hops
	var c0: float = cone.global_basis.get_scale().x
	tw.tween(0.4, func(k: float):
		var e := Geo.ease_out(k)
		kid.strike("hold", e)
		kid.grip(1, e, radii)
		cone.global_basis = Basis.from_scale(Vector3.ONE * lerpf(c0, kid.cone_size(), e))      # upright, scoop on top
		cone.global_position = kid.cone_spot())
	for t in [0.0, 0.45]:
		tw.later(t, func():
			tw.tween(0.4, func(k: float): kid.base = sin(k * PI) * 0.18, func(): kid.base = 0.0))
	kid.set_mood("grin")
	tw.later(0.9, func():
		mom.set_mood("grin")
		dad.set_mood("grin"))
	var top := kid.to_global(Vector3(0, kid.head_top, 0))
	for i in 26:
		var sp := _sprite(glow_tex[i % 3], 0.12)
		add_child(sp)
		sp.global_position = top
		sparkles.append({"sprite": sp, "t": 0.0, "v": Vector3(randf_range(-0.8, 0.8), randf_range(0.5, 1.4), randf_range(-0.4, 0.6))})
	Sfx.play("k_cheer")
	ui.bubble(kid, "Thank you!! It’s the best one!", 0.32)
	tw.later(1.3, func(): ui.bubble(mom, "Opening day? Congratulations. We’ll be back.", 0.25, true))
	tw.later(2.6, func(): Game.say("proud"))
	tw.later(6.2, _end_card)

## "The end" (demo: endCard)
func _end_card() -> void:
	ui.clear_bubbles()
	state = "end"
	Game.show_end_card()   # the front end's end card, with Play again (back to the intro)

## The demo reloaded the page. Here: a fresh run, back to the start.
func _play_again() -> void:
	if Game.has_method("new_game"):
		Game.new_game()
		return
	Game.coins = 40; Game.today = 0; Game.hooves = 0; Game.day = 1; Game.clock = 0.0
	Game.hooves_total = 0; Game.animals_met = {}; Game.finds_found = {}
	Game.shift_over = false; Game.shift_done = false; Game.finds_today.clear(); Game.said_today = {}
	Game.horse = 0; Game.foot = 0; Game.flavor = 0
	for k in Game.up.keys(): Game.up[k] = false
	for k in Game.tools.keys(): Game.tools[k] = 0
	Game.changed.emit()
	get_tree().reload_current_scene()


# =====================================================================
#   camera
# =====================================================================

func _aspect() -> float:
	var s := get_viewport().get_visible_rect().size
	return s.x / maxf(1.0, s.y)

## Behind the counter, looking out at the customers (demo: kitchenCam("counter"))
func _counter_cam() -> void:
	var dz := maxf(0.0, 1.4 / _aspect() - 1.4) * 0.9
	cam_pos = Vector3(SHOP_X, 1.85 + dz * 0.25, 2.0 + dz)
	cam_look = Vector3(SHOP_X + 0.12, 1.12, -0.6)

func _place_cam() -> void:
	if cur_pos.distance_to(cur_look) < 1e-4: return     # not placed yet
	cam.position = cur_pos
	cam.look_at(cur_look)

## A point along a smooth curve through pts, t from 0 to 1 (three.js CatmullRomCurve3.getPoint,
## "centripetal" kind, which is what the demo's camera path used)
static func catmull_rom(pts: Array, t: float) -> Vector3:
	var l := pts.size()
	var p := (l - 1) * t
	var ip := floori(p)
	var w := p - ip
	if w == 0 and ip == l - 1:
		ip = l - 2; w = 1.0
	var p0: Vector3 = pts[ip - 1] if ip > 0 else pts[0] * 2 - pts[1]
	var p1: Vector3 = pts[ip]
	var p2: Vector3 = pts[ip + 1]
	var p3: Vector3 = pts[ip + 2] if ip + 2 < l else pts[l - 1] * 2 - pts[l - 2]
	var dt0 := pow(p0.distance_squared_to(p1), 0.25)
	var dt1 := pow(p1.distance_squared_to(p2), 0.25)
	var dt2 := pow(p2.distance_squared_to(p3), 0.25)
	if dt1 < 1e-4: dt1 = 1.0
	if dt0 < 1e-4: dt0 = dt1
	if dt2 < 1e-4: dt2 = dt1
	var out := Vector3.ZERO
	for a in 3:
		var t1: float = (p1[a] - p0[a]) / dt0 - (p2[a] - p0[a]) / (dt0 + dt1) + (p2[a] - p1[a]) / dt1
		var t2: float = (p2[a] - p1[a]) / dt1 - (p3[a] - p1[a]) / (dt1 + dt2) + (p3[a] - p2[a]) / dt2
		t1 *= dt1; t2 *= dt1
		var c0: float = p1[a]; var c1 := t1
		var c2: float = -3 * p1[a] + 3 * p2[a] - 2 * t1 - t2
		var c3: float = 2 * p1[a] - 2 * p2[a] + t1 + t2
		out[a] = c0 + c1 * w + c2 * w * w + c3 * w * w * w
	return out


# =====================================================================
#   every frame (demo: updateShop and the kitchen half of loop())
# =====================================================================

func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	tw.step(dt)
	PeopleLooks.tick(self)
	PeopleLooks.glance(self)
	for p in [kid, mom, dad]: p.animate(dt)       # (the kid first: mom's hand follows the kid's shoulder)
	if kid.painted and cone.get_parent() == kid.hand(1) and kid.pose_name == "hold":
		cone.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * kid.cone_size()), kid.cone_spot())
	if state != "shopIntro":
		cur_pos = cur_pos.lerp(cam_pos, minf(1.0, dt * 3))
		cur_look = cur_look.lerp(cam_look, minf(1.0, dt * 3))
	_place_cam()
	ui.update_bubbles(cam, dt)
	for i in range(sparkles.size() - 1, -1, -1):
		var s: Dictionary = sparkles[i]
		s.t += dt
		s.sprite.position += s.v * dt
		s.v.y -= 0.6 * dt
		s.sprite.modulate.a = maxf(0.0, 1 - s.t / 1.6)
		if s.t > 1.6:
			s.sprite.queue_free()
			sparkles.remove_at(i)


# =====================================================================
#   the mouse
# =====================================================================

func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_P: PeopleLooks.next(self)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			down = true
			if state == "shopOrder":
				if _hit_tub(e.position): grab_tub()
			elif state == "scoop":
				scooper.move(e.position, true, true)
		else:
			down = false
			scooper.finish()
	elif e is InputEventMouseMotion:
		if state == "scoop":
			scooper.move(e.position, false, down)
			Input.set_default_cursor_shape(Input.CURSOR_CROSS if scooper.spoon.visible else Input.CURSOR_ARROW)
		elif state == "shopOrder":
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _hit_tub(e.position) else Input.CURSOR_ARROW)

## Is the mouse over the tub?
func _hit_tub(pos: Vector2) -> bool:
	var inv := tub.global_transform.affine_inverse()
	var o: Vector3 = inv * cam.project_ray_origin(pos)
	var d: Vector3 = inv.basis * cam.project_ray_normal(pos)
	var lo := Vector3(-0.16, -0.16, -0.16); var hi := Vector3(0.16, 0.16, 0.16)
	var t0 := 0.0; var t1 := 1e9
	for a in 3:
		if absf(d[a]) < 1e-9:
			if o[a] < lo[a] or o[a] > hi[a]: return false
			continue
		var ta := (lo[a] - o[a]) / d[a]; var tb := (hi[a] - o[a]) / d[a]
		t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
	return t0 <= t1


# =====================================================================
#   self-test:  -- --scene=ending --test-ending
#   Watches the walk in, clicks the tub, scoops one spoonful, and watches the cone go to the kid,
#   saving pictures to user://ending_*.png
# =====================================================================

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://%s%s.png" % [PeopleLooks.shot_prefix(), name]
	img.save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path), "  state=", state)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _mouse(pos: Vector2, pressed = null) -> void:
	var ev: InputEvent
	if pressed == null:
		ev = InputEventMouseMotion.new()
	else:
		ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
	ev.position = pos
	_unhandled_input(ev)

func _self_test() -> void:
	await _shot("0_card")
	await _wait(2.1)
	await _shot("1_shopfront")
	await _wait(1.7)
	await _shot("2_door")
	await _wait(1.5)
	await _shot("3_inside")
	for f in 4:
		await _wait(0.9)
		await _shot("3_walk%d" % f)
	await _wait(0.4)
	await _shot("4_order")
	var tp := cam.unproject_position(tub.global_position)
	_mouse(tp, true); _mouse(tp, false)
	await _wait(1.2)
	await _shot("5_tub")
	var lp := Vector3(0.0, ice.height_at(0, 0), 0.0)
	var sp := cam.unproject_position(ice.global_transform * lp)
	_mouse(sp, true)
	for s in 30:
		if state != "scoop": break
		_mouse(sp + Vector2(s * 3, s) * DisplayServer.screen_get_scale())
		await get_tree().process_frame
	_mouse(sp, false)
	await _wait(0.3)
	await _shot("6_cone")
	await _wait(1.6)
	await _shot("7_happy")
	await _wait(2.5)
	await _shot("8_mom")
	# a close look at the kid's hand round the cone, then back
	var keep := [cur_pos, cur_look]
	var cp := cone.global_position
	cur_pos = cp + Vector3(0.02, 0.06, 0.16); cur_look = cp
	_place_cam()
	await _shot("10_hand")
	cur_pos = keep[0]; cur_look = keep[1]
	_place_cam()
	await _wait(4.0)
	await _shot("9_end")
	get_tree().quit()
