extends Node
## Scooper: the spoon in your hand and the ice cream on it. Used by the kitchen (eating the
## pint) and the ending (scooping a cone). Ported from the demo's buildSpoon, handleScoop,
## startScoop, scoopTo and the start of endScoop.
##
## The spoon is about as wide as the path it digs, and the ice cream heaps up inside its bowl as you
## drag (Liam, Dec 26: the ball used to be far bigger than the spoon, like a lollipop). Mix-ins you dig
## up ride on the heap.
##
## It finds its own angle (Liam, Dec 26: it always sat the same way, and went through the ice cream): the
## handle leans toward your hand and the way you're dragging, it digs in steep and levels off as it fills, and
## it never goes through the ice or the carton (_pose).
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

# points on the spoon, in its own size, to keep clear of the ice and the carton: [x, y, z], the handle along -z
const HANDLE := [[0.008, -0.002, -0.036], [0.005, 0.007, -0.05], [0.0055, 0.011, -0.084], [0.0055, 0.016, -0.1], [0.008, 0.011, -0.13],
	[0.0092, 0.0067, -0.156], [0.0115, 0.0059, -0.204], [0.0065, 0.0074, -0.216]]
const HAND := Vector2(0.20, 0.34)                   # where your hand is, seen from above the pint: down and to the right
const BITE := 0.004                                 # how far the bowl may sink into the ice
const RIM := 0.158                                  # the top of the carton's lip

var cam: Camera3D
var ice                          # ice.gd node
var spoon: Node3D
var heap: Node3D                 # the ice cream in the bowl, and the mix-ins riding on it
var ball: MeshInstance3D         # just the ice cream
var ball_mat: StandardMaterial3D
var enabled := false             # true while digging is allowed (state "scoop")
var eating := false              # a spoonful is on its way to your mouth, so the empty spoon waits out of sight
var _want := Vector3.ZERO        # the spot on the ice under the mouse, in the pint's own space
var _way := Vector2.ZERO         # which way you're dragging, smoothed (0 to 1 long)
var _yaw := 0.0                  # where the handle points, seen from above
var _pitch := 0.8                # how steeply it stands
var _at := Vector3.ZERO          # the bowl, in the pint's own space
var _posed := false              # false: the next pose jumps straight there instead of easing
var _bowl: PackedVector3Array    # points round the bowl
var _shaft: PackedVector3Array   # points along the handle
var slowest := 0                 # the longest it took to find its place (thousandths of a millisecond), for the self-test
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
	g.add_child(sp)               # in the model the handle runs along -z and the bowl's hollow looks up (+y)
	for i in 56:                                  # (close enough together that a thin sliver of ice can't slip between)
		var a := TAU * i / 56.0
		_bowl.append(Vector3(cos(a) * 0.0262, 0.0, sin(a) * 0.040) * SIZE)
		if i % 2 == 0: _bowl.append(Vector3(cos(a) * 0.0228, -0.0045, sin(a) * 0.0345) * SIZE)      # the curve between the rim and the bottom
		if i % 7 == 0: _bowl.append(Vector3(cos(a) * 0.016, -0.0085, sin(a) * 0.024) * SIZE)
	_bowl.append(Vector3(0, -0.0116, 0) * SIZE)
	var seen := {}                                 # and every corner of the bowl itself, for its underside
	for v: Vector3 in (sp as MeshInstance3D).mesh.get_faces():
		var k := (v * 2000.0).round()
		if v.z < -0.030 or v.y > 0.0045 or seen.has(k): continue
		seen[k] = true
		_bowl.append(v * SIZE)
	for i in HANDLE.size() - 1:
		var a := Vector3(HANDLE[i][0], HANDLE[i][1], HANDLE[i][2]); var c := Vector3(HANDLE[i + 1][0], HANDLE[i + 1][1], HANDLE[i + 1][2])
		for k in 3:
			var q := a.lerp(c, k / 3.0) * SIZE
			_shaft.append(q); _shaft.append(Vector3(-q.x, q.y, q.z))
	heap = Node3D.new()
	heap.visible = false
	g.add_child(heap)
	ball = Geo.mesh(Geo.lumpy(1, 14, 10), ball_mat)
	heap.add_child(ball)
	return g

func _process(dt: float) -> void:
	if spoon.visible and _posed and not eating: _pose(dt)

## How the spoon sits for a handle angle and a steepness, in the pint's own space
func _turned(yaw: float, pitch: float, roll: float) -> Basis:
	var u := Vector3(cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch))      # along the handle, up out of the pint
	var n := (Vector3.UP - u * u.y).normalized()
	return Basis(n.cross(-u), n, -u) * Basis(Vector3.BACK, roll)

## Is this point of the spoon in the ice, or in the carton's side?
func _blocked(p: Vector3) -> bool:
	var r := Vector2(p.x, p.z).length()
	if r > ice.r_edge(p.y) - 0.005: return p.y < RIM
	return p.y < ice.height_at(p.x, p.z) + 0.002

## Ease toward the spot under the mouse, then make room: in from the carton, up off the ice, and steeper till
## the handle clears them both
func _pose(dt: float) -> void:
	var go := 1.0 - exp(-dt * 16.0) if _posed else 1.0
	var digging: bool = ice.active
	_way *= exp(-dt * 3.0)
	var hand := (HAND - Vector2(_want.x, _want.z)).normalized() + _way * 0.75
	_yaw = lerp_angle(_yaw, hand.angle(), go * 0.6 if _posed else 1.0)
	var full: float = ice.fullness() if digging else 0.0
	var t0 := Time.get_ticks_usec()
	_pitch = lerpf(_pitch, lerpf(1.0, 0.62, full) if digging else 0.78, go * 0.5 if _posed else 1.0)
	var roll := clampf(_way.rotated(-_yaw).y * 0.3, -0.3, 0.3)          # it tips a little into the way it's going
	var b := _turned(_yaw, _pitch, roll)
	var at := Vector3(lerpf(_at.x, _want.x, go), 0, lerpf(_at.z, _want.z, go))
	# (the ice under the mouse can be a whole layer below or above where the bowl was)
	var y := lerpf(_at.y, _want.y + 0.022, go)
	var steep := _pitch
	for turn in 14:
		b = _turned(_yaw, steep, roll)
		for pass_n in 3:
			var moved := false
			for q in _bowl:                        # in from the carton
				var p := b * q
				var flat := Vector2(at.x + p.x, at.z + p.z)
				var out: float = flat.length() - (ice.r_edge(clampf(y + p.y, ice.WALL_BOT, ice.WALL_TOP)) - 0.012)
				if out > 0 and y + p.y < RIM:
					var pull := flat.normalized() * out
					at.x -= pull.x; at.z -= pull.y
					moved = true
			# sideways from ice that stands well above it, so it settles into the hollow instead of floating over
			var shove := Vector2.ZERO
			for q in _bowl:
				var p := b * q
				if ice.height_at(at.x + p.x, at.z + p.z) - p.y > y + 0.012: shove -= Vector2(p.x, p.z)
			if shove.length() > 0.001:
				shove = shove.normalized() * 0.005
				at.x += shove.x; at.z += shove.y
				moved = true
			var low := -1.0
			for q in _bowl:                        # up off the ice
				var p := b * q
				low = maxf(low, ice.height_at(at.x + p.x, at.z + p.z) - BITE - p.y)
			y = maxf(low, minf(y, low + 0.05))
			if not moved: break
		var hit := false
		for q in _shaft:
			if _blocked(Vector3(at.x, y, at.z) + b * q):
				hit = true
				break
		if not hit or steep > 1.36: break
		steep += 0.05
	_pitch = steep
	_at = Vector3(at.x, y, at.z)
	_posed = true
	slowest = maxi(slowest, Time.get_ticks_usec() - t0)
	spoon.transform = cam.global_transform.affine_inverse() * (ice.global_transform * Transform3D(b.scaled(Vector3.ONE * SIZE), _at))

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
	if not spoon.visible: _posed = false            # it comes in where the mouse is, not from where it left
	spoon.visible = not eating
	var by := Vector2(lp.x - _want.x, lp.z - _want.z)
	_want = lp
	if _posed and not start: _way = (_way + by * 14.0).limit_length(1.0)
	if not _posed:
		_way = Vector2.ZERO
		_pose(0.0)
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
	# up out of the pint first, then down to your mouth, so it doesn't cut through the carton
	var over: Vector3 = p0 + cam.global_basis.inverse() * (ice.global_basis * Vector3(0, maxf(0.05, 0.26 - _at.y), 0))
	# and it turns as it comes, handle down to your right hand, so the handle doesn't swing past your eyes
	var q0 := s.basis.get_rotation_quaternion()
	var u := Vector3(0.72, -0.66, -0.2).normalized()
	var n := (Vector3(0, 0.7, 0.7) - u * Vector3(0, 0.7, 0.7).dot(u)).normalized()
	var q1 := Basis(n.cross(-u), n, -u).get_rotation_quaternion()
	tw.tween(0.5, func(k: float):
		var e := Geo.ease_in_out(k)
		s.position = p0.lerp(over, e).lerp(over.lerp(Vector3(-0.02, -0.2, -0.2), e), e)
		s.basis = Basis(q0.slerp(q1, smoothstep(0.0, 0.7, k))).scaled(Vector3.ONE * SIZE * (1 - e * 0.35)),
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
