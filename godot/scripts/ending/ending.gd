extends Node3D
## The ending: opening day at your own ice cream shop. The camera glides down the street to the
## shopfront with your shop's name on the sign, the door bell rings and swings open, and it goes
## inside behind the counter. A family comes in; the kid asks for a cone of your flavour. Click the
## tub, scoop a spoonful, and it goes on a cone and into the kid's hand. They cheer, and "The end".
## (Hollis isn't part of it: Liam, Dec 27.)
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
const ShopSet = preload("res://scripts/ending/shop_set.gd")            # the painted shop: models, lettering, lights
const UIScript = preload("res://scripts/ending/ending_ui.gd")
const ToysScript = preload("res://scripts/ending/shop_toys.gd")       # the till, the bell and the rest, to play with
const PeopleLooks = preload("res://scripts/ending/person_looks.gd")   # who they look at, and their picture sheet

const SHOP_X := 0.0
const FZ := -2.4                 # the street front wall
const DOOR_OPEN := 1.78           # how far the door swings in: past straight, so nobody brushes it
const STEP := 0.19               # the kid's step stool in front of the counter: how high it is
const SHOW_OPENING_CARD := false  # Game.start_ending() already shows "<shop> / Opening day" before loading this scene

const PLAY := ["shopWait", "shopOrder", "served"]      # when the things on the counter can be played with

@onready var cam: Camera3D = $Camera3D

var painter: PainterScript
var tw: TweensScript
var scooper: ScooperScript
var ui: UIScript
var toys: ToysScript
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
	if "--all-in" in OS.get_cmdline_user_args(): Game.mix = {"swirl": 3, "crunch": 3, "special": 3}      # self-test: the longest flavour
	Game.actions.emit([])
	Game.hint.emit("")
	if SHOW_OPENING_CARD: ui.show_cover(KT.brand_name(), "Opening day")
	_build_shop()
	toys = ToysScript.new(); add_child(toys)
	toys.setup(self)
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

func _build_shop() -> void:
	shop = Geo.group(self)
	shop.position.x = SHOP_X
	ShopSet.build(self)              # the street, the shopfront, the room, the counter, lettering and lights
	# your flavour's tub: this is the one you scoop from
	tub = ShopSet.tub(self)
	ice = IceScript.new()
	tub.add_child(ice)
	tub.position = Vector3(SHOP_X - 0.42, 0.862, 0.02)
	tub_home = tub.position
	# the cone you'll hand over, held in front of the camera
	var c := ShopSet.cone(self)
	cone = c[0]; cone_scoop = c[1]
	cone_scoop.visible = false
	cone.visible = false
	cam_light = OmniLight3D.new()
	cam_light.light_color = Color("fff0dd"); cam_light.light_energy = 0.0; cam_light.omni_range = 3.0; cam_light.omni_attenuation = 1.5
	_add(cam_light, Vector3(0.3, 0.4, 0.2), cam)
	for col in [Color8(255, 226, 150), Color8(255, 180, 200), Color8(180, 230, 255)]:
		glow_tex.append(KT.glow(col, 64))
	# the family
	kid = _person("kid"); mom = _person("mom"); dad = _person("dad")
	spots = [[kid, Vector3(0.2, 0, -0.78)], [mom, Vector3(-0.35, 0, -1.05)], [dad, Vector3(0.75, 0, -1.15)]]
	for s in spots:
		s[0].visible = false
		people.append(s[0])
	PeopleLooks.introduce(self)

func _person(who: String) -> PersonScript:
	var p := PersonScript.new()
	p.build(who)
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
		tw.tween(0.6, func(k: float): shop_door.rotation.y = -DOOR_OPEN * Geo.ease_out(k)))
	tw.later(4.3, func(): tw.tween(0.7, func(k: float): shop_door.rotation.y = -DOOR_OPEN * (1 - Geo.ease_in_out(k))))      # it shuts behind you
	tw.tween(5.2, func(k: float):
		var e := Geo.ease_in_out(k)
		cur_pos = catmull_rom(path, e)
		cur_look = catmull_rom(look, e),
		func():
			_counter_cam()
			state = "shopWait"
			_family_enters())

## The family comes along the pavement from out of sight, round the wall and in at the door (it opens as the kid
## gets there), one after another (demo: familyEnters; Liam, Dec 27: they used to pop up in the doorway)
func _family_enters() -> void:
	var last_in := 0.0
	for i in spots.size():
		var p: PersonScript = spots[i][0]
		# behind the wall to the right of the door, along the pavement, up the middle of the doorway, well past
		# the end of the open door, then over to their spot
		var way := _rounded([Vector3(2.9, 0, -3.35), Vector3(1.75, 0, -3.35), Vector3(1.02, 0, -2.85), Vector3(1.0, 0, FZ + 1.2), spots[i][1]])
		var whole: float = way[-1].w
		var dur := whole / 1.35
		var wait := i * 0.75
		last_in = maxf(last_in, wait + dur)
		p.position = Vector3(way[0].x, 0, way[0].z)
		tw.later(maxf(wait, 0.01), func():
			p.visible = true
			p.walk = 3
			tw.tween(dur, func(k: float):
				var d := whole * lerpf(k, 1.0 - (1.0 - k) * (1.0 - k), 0.3)
				var q := _along_way(way, d)
				p.position.x = q.x
				p.position.z = q.z
				# the kid's last step is a hop up on the step stool, to see over the counter
				if p == kid:
					var hop := clampf((0.50 - (whole - d)) / 0.42, 0.0, 1.0)
					p.floor_y = STEP * smoothstep(0.3, 0.75, hop)
					p.base = sin(hop * PI) * 0.12,
				func(): p.walk = 0))
	tw.later(1.0, func():
		Sfx.play("k_bell")
		tw.tween(0.5, func(k: float): shop_door.rotation.y = -DOOR_OPEN * Geo.ease_out(k)))
	tw.later(last_in + 0.1, func():
		tw.tween(0.5, func(k: float): shop_door.rotation.y = -DOOR_OPEN * (1 - k))
		ui.bubble(kid, "One scoop of that one, please!", 0.32)
		# two little bounces on their toes (Liam, Dec 27: no more hand up in the air)
		for t in [0.15, 0.5]:
			tw.later(t, func(): tw.tween(0.3, func(k: float): kid.base = sin(k * PI) * 0.045, func(): kid.base = 0.0))
		state = "shopOrder")

## A smooth line through some points on the floor: Vector4(x, y, z, metres walked so far)
static func _rounded(pts: Array) -> Array:
	var out := []
	var far := 0.0
	for i in 121:
		var q := catmull_rom(pts, i / 120.0)
		if i > 0: far += q.distance_to(Vector3(out[-1].x, out[-1].y, out[-1].z))
		out.append(Vector4(q.x, q.y, q.z, far))
	return out

static func _along_way(way: Array, d: float) -> Vector3:
	for i in range(1, way.size()):
		if way[i].w >= d:
			var a: Vector4 = way[i - 1]; var b: Vector4 = way[i]
			var m := a.lerp(b, clampf((d - a.w) / maxf(1e-5, b.w - a.w), 0.0, 1.0))
			return Vector3(m.x, m.y, m.z)
	return Vector3(way[-1].x, way[-1].y, way[-1].z)

## Pick up the tub and hold it tipped toward you (demo: grabTub)
func grab_tub() -> void:
	if state != "shopOrder": return
	state = "toTub"
	toys.leave()
	ui.drop(kid)
	Game.hint.emit("")
	Sfx.play("k_pop")
	tub.reparent(cam, true)
	var from_p := tub.position; var from_q := tub.quaternion
	var d := 0.147 / (0.364 * minf(1.0, _aspect())) / 0.7
	var to_p := Vector3(0, -0.055, -(d + 0.12))
	var to_q := Geo.quat(PI / 2 - 0.24, 0, 0)
	cam_light.light_energy = 0.7
	# straight up out of its hole first, then over to you (Liam, Dec 26: it went through the counter)
	var up := _lift_in_cam()
	tw.tween(1.15, func(k: float):
		var a := smoothstep(0.0, 0.45, k); var e := smoothstep(0.36, 1.0, k)
		tub.position = (from_p + up * a).lerp(to_p, e)
		tub.quaternion = from_q.slerp(to_q, e),
		func():
			state = "scoop"
			scooper.enabled = true)

## A tub's height straight up, as the camera sees it
func _lift_in_cam() -> Vector3:
	return cam.global_basis.inverse() * Vector3(0, 0.36, 0)

## The spoonful goes on a cone, the tub goes back in the case, and the cone goes to the kid (demo: serveCone)
func _serve_cone() -> void:
	state = "served"
	scooper.enabled = false
	Game.hint.emit("")
	scooper.spoon.visible = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	var heap: Node3D = scooper.lift_heap()
	var ball: MeshInstance3D = heap.get_child(0)
	_dress_cone()
	cone.visible = true
	cone.position = Vector3(0.02, -0.17, -0.55)
	cone.rotation = Vector3(0.25, 0, 0)
	cone.scale = Vector3.ONE
	# the tub goes back in the case
	tub.reparent(self, true)
	var tp0 := tub.position; var tq0 := tub.quaternion
	tw.tween(1.1, func(k: float):
		var a := smoothstep(0.55, 1.0, k); var e := smoothstep(0.0, 0.62, k)
		tub.position = tp0.lerp(tub_home + Vector3(0, 0.36 * (1 - a), 0), e)
		tub.quaternion = tq0.slerp(Quaternion.IDENTITY, e),
		func(): cam_light.light_energy = 0.0)
	# the scoop drops onto the cone
	var b0 := heap.position; var q0h := heap.quaternion; var z0 := heap.scale; var s0 := ball.scale
	var b1 := cone.position + Vector3(0, 0.055, 0)
	tw.tween(0.55, func(k: float):
		var e := Geo.ease_in_out(k)
		heap.position = b0.lerp(b1, e) + Vector3(0, sin(k * PI) * 0.05, 0)
		heap.quaternion = q0h.slerp(Quaternion.IDENTITY, e)
		heap.scale = z0.lerp(Vector3.ONE * 0.9, e)
		ball.scale = s0.lerp(Vector3.ONE * 0.036, e),
		func():
			heap.queue_free()
			cone_scoop.visible = true
			Sfx.play("k_munch")
			# hand it over
			tw.later(0.35, func():
				var hand := kid.hand(1)
				cone.reparent(self, true)
				var c0 := cone.position; var q0 := cone.quaternion
				# the kid reaches out; it comes to just above the hand, then straight down beside the palm, and the
				# fingers close round it (Liam, Dec 27: it went through the hand)
				tw.tween(0.5, func(k2: float): kid.strike("ask", Geo.ease_in_out(k2)))
				tw.tween(1.35, func(k2: float):
					var over := smoothstep(0.0, 0.70, k2); var low := smoothstep(0.66, 0.97, k2)
					var spot := kid.cone_spot()
					cone.position = c0.lerp(spot + Vector3(0, 0.17, 0), over) + Vector3(0, sin(over * PI) * 0.12, 0) - Vector3(0, 0.17 * low, 0)
					cone.basis = Basis(q0.slerp(Quaternion.IDENTITY, over)).scaled(Vector3.ONE * lerpf(1.0, kid.cone_size(), over))
					kid.grip(smoothstep(0.90, 1.0, k2)),
					func():
						kid.grip(1.0)
						cone.reparent(hand, true)
						_kid_happy())))

## The scoop on the cone shows your flavour: its swirl's colour, and bits of the mix-ins stuck in it
func _dress_cone() -> void:
	var sw = ice.swirl_colour()
	var m := (cone_scoop.get_active_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("tint", scooper.PLAIN if sw == null else scooper.PLAIN.lerp(sw, 0.22))
	cone_scoop.set_surface_override_material(0, m)
	var kinds := []
	for b in ice.blobs:
		if b.node and not b.kind in kinds: kinds.append(b.kind)
	for i in 5 if kinds.size() > 0 else 0:
		var n: MeshInstance3D = ice.piece(kinds[i % kinds.size()])
		cone_scoop.add_child(n)
		var out := Vector3([-0.55, 0.45, 0.0, -0.2, 0.8][i], [0.35, 0.55, 0.05, 0.95, -0.1][i], [0.75, 0.7, 1.0, 0.35, 0.6][i]).normalized()
		n.position = Vector3(0, 0.062, 0) + out * 0.031
		n.basis = Basis(Quaternion(Vector3.BACK, out)) * Basis.from_euler(Vector3(0.3, 0.2 * i, 1.3 * i)).scaled(Vector3.ONE * 0.36)

## The kid hops and cheers, sparkles fly, the family grins (demo: kidHappy)
func _kid_happy() -> void:
	# the kid hugs the cone up by their face and hops (_process keeps it in the hand)
	kid.strike("hold", 0.0)
	tw.tween(0.4, func(k: float): kid.strike("hold", Geo.ease_out(k)))
	for t in [0.0, 0.45]:
		tw.later(t, func():
			tw.tween(0.4, func(k: float): kid.base = sin(k * PI) * 0.18, func(): kid.base = 0.0))
	kid.set_mood("grin")
	tw.later(0.9, func():
		mom.set_mood("grin")
		dad.set_mood("grin"))
	var top := kid.to_global(Vector3(0, kid.head_top, 0))
	for i in 26: sparkle(top)
	Sfx.play("k_cheer")
	ui.bubble(kid, "Whoa. This is really good.", 0.32)
	# one at a time, so each bubble sits over whoever's talking (Liam, Dec 27: two at once pushed each other aside)
	tw.later(2.5, func(): ui.drop(kid))
	tw.later(2.8, func(): ui.bubble(mom, "Good luck today. We’ll be back.", 0.25, true))
	tw.later(6.6, _end_card)

func sparkle(from: Vector3, big := 1.0) -> void:
	var sp := _sprite(glow_tex[randi() % 3], 0.12)
	add_child(sp)
	sp.global_position = from
	sparkles.append({"sprite": sp, "t": 0.0, "v": Vector3(randf_range(-0.8, 0.8), randf_range(0.5, 1.4), randf_range(-0.4, 0.6)) * big})

## "The end" (demo: endCard)
func _end_card() -> void:
	if Game.viewing: return      # the scene viewer has its own button for the card
	if toys.quiet() < 3.0:       # you're playing with the till: it can wait
		tw.later(0.5, _end_card)
		return
	ui.clear_bubbles()
	state = "end"
	Game.show_end_card()   # the front end's end card, with Play again (back to the intro)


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
	toys.step(dt)
	PeopleLooks.glance(self)
	for p in [kid, mom, dad]: p.animate(dt)       # (the kid first: mom's hand follows the kid's shoulder)
	if cone.get_parent() == kid.hand(1) and kid.pose_name == "hold":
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
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			down = true
			if state in PLAY and toys.click(e.position): pass
			elif state == "shopOrder":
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
		elif state in PLAY:
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if toys.hover(e.position) or state == "shopOrder" and _hit_tub(e.position) else Input.CURSOR_ARROW)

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
#   self-test:  -- --scene=ending --test-ending   (with --full --all-in: every mix-in in it)
#   Watches the walk in, clicks the tub, scoops one spoonful, and watches the cone go to the kid,
#   saving pictures to user://ending_*.png
# =====================================================================

func _shot(name: String) -> void:
	await Game.drawn()
	var img := get_viewport().get_texture().get_image()
	var path := "user://ending_%s.png" % name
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
	if "--all-in" in OS.get_cmdline_user_args(): print("FLAVOR ", KT.flavor_name())
	await _shot("0_card")
	await _wait(2.1)
	await _shot("1_shopfront")
	await _wait(1.7)
	await _shot("2_door")
	await _wait(1.5)
	await _shot("3_inside")
	while state != "shopWait": await get_tree().process_frame
	for f in 9:
		await _wait(0.5)
		await _shot("3_walk%d" % f)
	while state != "shopOrder": await get_tree().process_frame
	await _wait(0.6)
	await _shot("4_order")
	if "--shade-down" in OS.get_cmdline_user_args(): toys._shade()      # (the rest of the scene with the window shade pulled down)
	if not "--handoff" in OS.get_cmdline_user_args():            # (--handoff: straight on to the scoop and the cone)
		var bad: int = await toys.check(_shot)
		print("TOYS %d failed" % bad)
	var tp := cam.unproject_position(tub.global_position)
	_mouse(tp, true); _mouse(tp, false)
	await _wait(0.45)
	await _shot("5_lift")
	await _wait(1.1)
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
	while cone.get_parent() == cam: await get_tree().process_frame
	# the handoff, close up
	var keep := [cur_pos, cur_look]
	Engine.time_scale = 0.3                       # (slowed down, so the pictures are close together)
	for f in 12:
		await _wait(0.72 if f == 0 else 0.055)
		cur_pos = kid.cone_spot() + Vector3(-0.12, 0.16, 0.42); cur_look = kid.cone_spot() + Vector3(0, 0.05, 0)
		_place_cam()
		await _shot("6_hand%d" % f)
	Engine.time_scale = 1.0
	cur_pos = keep[0]; cur_look = keep[1]
	await _wait(0.8)
	await _shot("7_happy")
	await _wait(2.9)
	await _shot("8_mom")
	# a close look at the kid's hand round the cone, then back
	keep = [cur_pos, cur_look]
	var cp := cone.global_position
	cur_pos = cp + Vector3(0.02, 0.06, 0.16); cur_look = cp
	_place_cam()
	await _shot("10_hand")
	cur_pos = keep[0]; cur_look = keep[1]
	_place_cam()
	await _wait(4.4)
	await _shot("9_end")
	get_tree().quit()
