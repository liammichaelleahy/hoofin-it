extends Node
## Scooper: the spoon in your hand and the ice cream on it. Used by the kitchen (eating the
## pint) and the ending (scooping a cone). Ported from the demo's buildSpoon, handleScoop,
## startScoop, scoopTo and the start of endScoop.
##
## The spoon is about as wide as the path it digs, and the ice cream heaps up inside its bowl as you
## drag (Liam, Dec 26: the ball used to be far bigger than the spoon, like a lollipop). Mix-ins you dig
## up ride on the heap.
##
## The scene tells it where the mouse is (move) and when the button comes up (finish). When a
## spoonful is done it emits `scooped`, and the scene decides what happens to it: eat() it, or put
## it on a cone (lift_heap()).

signal scooped       # a spoonful came out (it's heaped in the spoon)

const Geo = preload("res://scripts/kitchen/geo.gd")
const Pix = preload("res://scripts/look/pix.gd")

const PLAIN := Color("fdeecb")
const SIZE := 1.9                                   # the spoon's size, times the real one: a big spoon for a big pint
const FULL := Vector3(0.0215, 0.021, 0.034)         # a full heap: half its width, height and length, in the spoon's own size

var cam: Camera3D
var ice                          # ice.gd node
var spoon: Node3D
var heap: Node3D                 # the ice cream in the bowl, and the mix-ins riding on it
var ball: MeshInstance3D         # just the ice cream
var ball_mat: StandardMaterial3D
var enabled := false             # true while digging is allowed (state "scoop")
var eating := false              # a spoonful is on its way to your mouth, so the empty spoon waits out of sight
var _swirl = false               # the swirl colour the ball's picture was drawn with

## Make the spoon; it rides along with the camera
func setup(camera: Camera3D, ice_node) -> void:
	cam = camera
	ice = ice_node
	ball_mat = Geo.lam(Color.WHITE)
	ball_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spoon = _build_spoon()
	spoon.scale = Vector3.ONE * SIZE
	spoon.visible = false
	cam.add_child(spoon)

## The heap's picture: churned ice cream in a few shades with the swirl running through it, in big pixels
static func _churn(swirl) -> ImageTexture:
	var n := FastNoiseLite.new(); n.frequency = 0.09; n.fractal_octaves = 2
	var img := Image.create(48, 24, false, Image.FORMAT_RGB8)
	for y in 24:
		for x in 48:
			var a := x / 48.0 * TAU
			var q := n.get_noise_3d(cos(a) * 9.0, y * 1.6, sin(a) * 9.0)
			var v := floorf(clampf(0.9 + (q + 0.3 - y / 60.0) * 0.22 + (0.03 if (x + y) % 2 else -0.03), 0.66, 1.0) * 14.0) / 14.0
			var c := PLAIN
			if swirl != null and absf(sin(a * 2.0 + y * 0.42 + q * 5.0)) < 0.26: c = swirl
			img.set_pixel(x, y, Color(c.r * v, c.g * v * 0.985, c.b * v * 0.96))
	return ImageTexture.create_from_image(img)

## The steel spoon (blender/kitchen): its bowl where you dig, its handle pointing back toward you
func _build_spoon() -> Node3D:
	var g := Geo.group()
	var kit: Node3D = load("res://models/kitchen_things.glb").instantiate()
	var sp: Node3D = kit.find_child("spoon", true, false)
	sp.get_parent().remove_child(sp); sp.owner = null
	kit.free()
	Pix.paint_model(sp, 3.0, {"rough": 0.4, "spec": 0.5})
	var dir := Vector3(0.5, -0.5, 0.7).normalized()
	# in the model the handle runs along -z and the bowl's hollow looks up (+y); the hollow faces the camera
	var up := (Vector3(-0.25, 0.75, 1.0) - dir * Vector3(-0.25, 0.75, 1.0).dot(dir)).normalized()
	sp.basis = Basis(up.cross(-dir), up, -dir)
	g.add_child(sp)
	heap = Node3D.new()
	heap.basis = sp.basis
	heap.visible = false
	g.add_child(heap)
	ball = Geo.mesh(Geo.lumpy(1, 14, 10), ball_mat)
	heap.add_child(ball)
	return g

func _empty() -> void:
	heap.visible = false
	for c in heap.get_children():
		if c != ball: heap.remove_child(c); c.queue_free()

## Size the heap to how full the spoon is: it fills the bowl first, then piles up
func _pile() -> void:
	var f: float = ice.fullness()
	var w := 0.5 + 0.5 * pow(f, 0.4)
	ball.scale = Vector3(FULL.x * w, FULL.y * (0.35 + 0.65 * f), FULL.z * w)
	ball.position = Vector3(0, 0.002 + FULL.y * 0.22 * f, 0)

## A mix-in lands on the heap (the first three show)
func _land(kind: String) -> void:
	var n := heap.get_child_count() - 1
	if n >= 3: return
	var p: MeshInstance3D = ice.piece(kind)
	heap.add_child(p)
	var at: Vector3 = [Vector3(-0.005, 0.021, 0.010), Vector3(0.008, 0.020, -0.011), Vector3(-0.011, 0.014, -0.015)][n]
	p.position = at
	p.basis = Basis.from_euler(Vector3(randf_range(-1.1, -0.5), randf_range(0, TAU), randf_range(-0.4, 0.4))).scaled(Vector3.ONE * 0.38)

## The mouse moved (or was pressed: start = true) at screen spot pos (demo: handleScoop)
func move(pos: Vector2, start: bool, down: bool) -> void:
	var lp = ice.hit_local(cam.project_ray_origin(pos), cam.project_ray_normal(pos))
	if lp == null:
		if not ice.active: spoon.visible = false
		return
	if start: eating = false
	spoon.visible = not eating
	# the spoon sits just in front of the spot it touches (demo: placeTool)
	var world: Vector3 = ice.global_transform * lp
	var local: Vector3 = cam.global_transform.affine_inverse() * world
	local.z += 0.03
	spoon.position = local
	if not enabled: return
	if start:
		_start(lp)
		return
	if ice.active and down:
		_dig(lp.x, lp.z)

func _start(lp: Vector3) -> void:
	ice.start_scoop(lp)
	_empty()
	var sw = ice.swirl_colour()
	if not ball_mat.albedo_texture or sw != _swirl:
		_swirl = sw
		ball_mat.albedo_texture = _churn(sw)
	Game.hint.emit("")
	_dig(lp.x, lp.z)

func _dig(x: float, z: float) -> void:
	var res: Dictionary = ice.scoop_to(x, z)
	if res.removed <= 0: return
	Sfx.play("k_scoop", 1.0, 1.0, false, 0.0, 0.07)
	heap.visible = true
	_pile()
	# mix-ins you dig through: a crunch (or a squish for the soft ones), and they ride on the spoon
	for kind in res.found:
		Sfx.play("k_squish" if kind in ice.SOFT else "k_crunch")
		_land(kind)
	if ice.scoop_vol >= ice.SCOOP_CAP: finish()

## The button came up, or the spoon is full (demo: endScoop's first lines)
func finish() -> void:
	if not ice.active: return
	ice.active = false
	if ice.scoop_vol < 0.00008:
		_empty()
		return
	scooped.emit()

## The full spoon goes to your mouth: a copy of it does, so you can already dig again
func eat(tw) -> void:
	var s: Node3D = spoon.duplicate()
	cam.add_child(s)
	_empty()
	eating = true
	spoon.visible = false
	var p0 := s.position
	tw.tween(0.5, func(k: float):
		var e := Geo.ease_in_out(k)
		s.position = p0.lerp(Vector3(0.0, -0.2, -0.16), e) + Vector3(0, sin(k * PI) * 0.03, 0)
		s.scale = Vector3.ONE * SIZE * (1 - e * 0.35),
		func():
			s.queue_free()
			eating = false)

## Hand the ice cream over (to go on a cone): it leaves the spoon and hangs from the camera where it is
func lift_heap() -> Node3D:
	var h: Node3D = heap.duplicate()
	cam.add_child(h)
	h.transform = spoon.transform * heap.transform
	hide_all()
	return h

func hide_all() -> void:
	spoon.visible = false
	_empty()
	if ice: ice.active = false
