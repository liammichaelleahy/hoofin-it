extends Node3D
## A person in the shop (the kid, mom and dad on opening day), built from simple shapes:
## tapered legs and arms with knees and elbows, shoes, a spun torso, a sphere head with a painted
## face that blinks and grins, a nose and ears, and one of three hair styles.
## Ported from the demo's makePerson, blinkPeople and the people part of updateShop.
##
##   var kid = PersonScript.new()
##   kid.build({"h": 1.32, "kid": true, "skin": Color("e8b48f"), ...}, painter)
##
## Feet stand at y = 0; the person faces +z.
##
## This file builds look A, the first people. Looks B and C (the low-poly PS2-style people, Dec 14)
## are built by person_lowpoly.gd into the same joints; `look` says which one build() makes, and the
## P key in the ending (or -- --people=b) switches (person_looks.gd).
## Look D, "painted" (Dec 23, the default), is made in Blender and moved by person_painted.gd, which this
## file hands over to wherever you see `painted`.

const Geo = preload("res://scripts/kitchen/geo.gd")
const ST = preload("res://scripts/ending/shop_textures.gd")
const PainterScript = preload("res://scripts/kitchen/painter.gd")
const LowPoly = preload("res://scripts/ending/person_lowpoly.gd")
const Painted = preload("res://scripts/ending/person_painted.gd")

static var look := "e"    # which look build() makes: "e" (natural), "f" (in between), "d" (cartoon), or the old "a", "b", "c"

var painted: Painted = null   # look D's own code (null in the other looks)
var pose_name := "stand"  # "stand", "ask" (a hand out for the cone) or "hold" (the cone up by the face)
var pose_k := 1.0         # how far into that pose, 0..1

var legs := []            # the two thigh joints
var s_ := 1.0             # the body scale, kept for grip()
var arms := []            # the two shoulder joints (each has meta "hand" and "elbow")
var head: Node3D
var head_top := 0.0       # height of the top of the head
var phase := 0.0          # walking rhythm
var base := 0.0           # extra height (for hopping)
var floor_y := 0.0        # how high the thing under their feet is (the kid's step stool)
var walk := 0.0           # walking speed (0 = standing)
var faces := {}           # "open", "blink", "grin" -> texture
var head_mat: StandardMaterial3D
var blink_t := 0.0
var blinking := false
var mood := "open"
var desc := {}            # the description it was built from (to rebuild it in another look)
var built_look := "a"
var leg_len := 0.0        # looks B and C: how high the hips are, so the feet stay down while walking
# how a closed hand is made (grip): the hand's size against look A's, the gap between fingers,
# how thick the curled fingers are and how many sides they have. Look A's numbers by default.
var hand_k := {"hs": 1.0, "spread": 0.017, "tube": 0.0085, "rs": 8, "ts": 16}
var grip_args := []       # the last grip() call [i, k, radii], to pose a rebuilt person the same way


## A tube hanging down from its joint (demo: taper)
func _taper(r0: float, r1: float, length: float, seg: int, mat: Material) -> MeshInstance3D:
	var m := Geo.mesh(Geo.cyl(r0, r1, length, seg), mat)
	m.position.y = -length / 2
	return m

func _put(parent: Node3D, node: Node3D, pos := Vector3.ZERO) -> Node3D:
	node.position = pos
	parent.add_child(node)
	return node

## Build the person from a description o (see ending.gd for the three people)
func build(o: Dictionary, painter: PainterScript) -> void:
	rotation_order = EULER_ORDER_XYZ
	desc = o
	built_look = look
	if look in ["d", "e", "f"]:
		painted = Painted.new()
		painted.build(self, o)
		blink_t = randf_range(1, 4)
		return
	if look != "a":
		LowPoly.build(self, o, painter, look)
		phase = randf_range(0, 6)
		blink_t = randf_range(1, 4)
		return
	var H: float = o.h
	var kid: bool = o.get("kid", false)
	# proportions: kids get a big head and short legs
	var hip_y := H * 0.45 if kid else H * 0.525
	var sh_y := H * 0.745 if kid else H * 0.81
	var head_r := H * 0.098 if kid else H * 0.066
	var s := H / 1.2 if kid else H / 1.75
	s_ = s
	var knee_y := hip_y * 0.52
	var waist_y := hip_y + (sh_y - hip_y) * 0.32
	var chest_y := hip_y + (sh_y - hip_y) * 0.72
	var shorts: bool = kid and o.get("shorts", false)

	var skin_m := Geo.lam(o.skin)
	var shirt_t := painter.paint(256, 256, func(c): ST.fabric(c, o.shirt, o.get("top", {})))
	var shirt_m := Geo.lam(Color.WHITE, shirt_t)
	var sleeve_m := Geo.lam(Color.WHITE, painter.paint(256, 256, func(c): ST.fabric(c, o.shirt, {})))
	var pants_t: ImageTexture
	if o.get("denim", false): pants_t = painter.paint(128, 256, func(c): ST.denim(c, o.pants))
	else: pants_t = painter.paint(256, 256, func(c): ST.fabric(c, o.pants, {}))
	var pants_m := Geo.lam(Color.WHITE, pants_t)
	var hair_m := Geo.lam(Color.WHITE, painter.paint(128, 128, func(c): ST.hair(c, o.hair)), Vector2(2, 2))
	var shoe_m := Geo.phong(o.get("shoe", Color("3a2a20")), 30)
	var sole_m := Geo.lam(o.get("sole", Color("e8e2d6")))

	# legs and shoes
	var fs := 0.72 if kid else 1.0
	for sd: int in [-1, 1]:
		var hx: float = sd * 0.085 * s
		var thigh := _put(self, Geo.group(), Vector3(hx, hip_y, 0))
		legs.append(thigh)
		thigh.add_child(_taper(0.078 * s, 0.058 * s, hip_y - knee_y, 12, pants_m))
		_put(thigh, Geo.mesh(Geo.sphere(0.058 * s, 10, 8), pants_m), Vector3(0, -(hip_y - knee_y), 0))
		var shin := _put(thigh, Geo.group(), Vector3(0, -(hip_y - knee_y), 0))
		var shin_len := knee_y - 0.075 * s
		shin.add_child(_taper(0.04 * s if shorts else 0.055 * s, 0.034 * s if shorts else 0.046 * s, shin_len, 12, skin_m if shorts else pants_m))
		if shorts:
			_put(shin, Geo.mesh(Geo.cyl(0.062 * s, 0.06 * s, 0.08 * s, 12), pants_m), Vector3(0, 0.04 * s, 0))
			_put(shin, Geo.mesh(Geo.cyl(0.037 * s, 0.036 * s, 0.06 * s, 10), Geo.lam(Color("f4efe6"))), Vector3(0, -shin_len + 0.03 * s, 0))
		var shoe := _put(self, Geo.group(), Vector3(hx, 0, 0.03 * s))
		shoe.scale = Vector3.ONE * fs
		_put(shoe, Geo.mesh(Geo.box(0.1 * s, 0.022 * s, 0.27 * s), sole_m), Vector3(0, 0.011 * s, 0))
		var upper := _put(shoe, Geo.mesh(Geo.sphere(1, 12, 8, 0, TAU, 0, PI * 0.55), shoe_m), Vector3(0, 0.02 * s, 0))
		upper.scale = Vector3(0.05 * s, 0.07 * s, 0.13 * s)
		var toe := _put(shoe, Geo.mesh(Geo.sphere(0.048 * s, 10, 6), shoe_m), Vector3(0, 0.035 * s, 0.08 * s))
		toe.scale = Vector3(1, 0.7, 1.1)
		if o.has("stripeShoe"):
			_put(shoe, Geo.mesh(Geo.box(0.104 * s, 0.012 * s, 0.16 * s), Geo.lam(o.stripeShoe)), Vector3(0, 0.04 * s, 0))

	# hips, torso, belt
	var pel := _put(self, Geo.mesh(Geo.lathe([Vector2(0.15 * s, -0.06 * s), Vector2(0.168 * s, 0.02 * s), Vector2(0.162 * s, 0.11 * s)], 16), pants_m), Vector3(0, hip_y - 0.02 * s, 0))
	pel.scale.z = 0.7
	if o.get("belt", false):
		var belt := _put(self, Geo.mesh(Geo.cyl(0.163 * s, 0.165 * s, 0.035 * s, 16, true), Geo.phong(Color("3a2416"), 20)), Vector3(0, hip_y + 0.085 * s, 0))
		belt.scale.z = 0.7
		_put(self, Geo.mesh(Geo.box(0.04 * s, 0.03 * s, 0.01 * s), Geo.phong(Color("c9ced4"), 90)), Vector3(0, hip_y + 0.085 * s, 0.118 * s))
	var prof := [[0.158, hip_y + 0.07 * s], [0.146, waist_y], [0.17, chest_y], [0.182, sh_y - 0.06 * s], [0.16, sh_y - 0.01 * s], [0.11, sh_y + 0.02 * s], [0.05, sh_y + 0.035 * s]]
	var pts := []
	for p in prof: pts.append(Vector2(p[0] * s * (1.05 if kid else 1.0), p[1]))
	var torso := _put(self, Geo.mesh(Geo.lathe(pts, 20), shirt_m))
	torso.scale.z = 0.66
	torso.rotation.y = PI         # the shirt's front (middle of its picture) faces forward
	if o.get("chest", false):
		var bust := _put(self, Geo.mesh(Geo.sphere(0.15 * s, 14, 10), shirt_m), Vector3(0, chest_y + 0.01 * s, 0.04 * s))
		bust.scale = Vector3(1.05, 0.6, 0.55)

	# neck and head
	_put(self, Geo.mesh(Geo.cyl(0.042 * s * (1.1 if kid else 1.0), 0.05 * s, 0.11 * s, 10), skin_m), Vector3(0, sh_y + 0.05 * s, 0))
	var head_y := sh_y + 0.09 * s + head_r * 1.02
	head = _put(self, Geo.group(), Vector3(0, head_y, 0))
	# a sphere squeezed into a head: narrower jaw, longer face, a little chin
	var hd := Geo.sphere_data(head_r, 26, 20)
	var verts: PackedVector3Array = hd.v
	for i in verts.size():
		var v: Vector3 = verts[i]
		var t := v.y / head_r
		var jaw := 1 + t * (0.18 if kid else 0.3) if t < 0 else 1 - t * t * 0.05
		v.x *= jaw * (1.0 if kid else 0.92)
		v.z *= jaw * (1.04 if v.z < 0 else 1.0)
		if t < -0.2 and v.z > 0: v.z += (-t - 0.2) * head_r * 0.1
		verts[i] = Vector3(v.x, v.y * (1.04 if kid else 1.14), v.z)
	hd.v = verts
	for mode in ["open", "blink", "grin"]:
		var m: String = mode
		faces[m] = painter.paint(512, 256, func(c): ST.face(c, o, m))
	head_mat = Geo.lam(Color.WHITE, faces.open)
	head.add_child(Geo.mesh(Geo.from_data(hd), head_mat))
	var nose := _put(head, Geo.mesh(Geo.cone(head_r * 0.14, head_r * 0.34, 5), skin_m), Vector3(0, -head_r * 0.12, head_r * 0.98))
	nose.rotation.x = PI / 2 + 0.35
	_put(head, Geo.mesh(Geo.sphere(head_r * 0.1, 8, 6), skin_m), Vector3(0, -head_r * 0.2, head_r * 1.08))
	for sd: int in [-1, 1]:
		var ear := _put(head, Geo.mesh(Geo.sphere(head_r * 0.22, 8, 6), skin_m), Vector3(sd * head_r * (0.98 if kid else 0.9), -head_r * 0.02, -head_r * 0.05))
		ear.scale = Vector3(0.4, 1, 0.75)
	# hair
	var cap := _put(head, Geo.mesh(Geo.sphere(head_r * 1.08, 22, 14, 0, TAU, 0, PI * 0.5), hair_m), Vector3(0, head_r * 0.06, 0))
	cap.scale = Vector3(1.0 if kid else 0.94, 1.08, 1.04)
	cap.rotation.x = -0.32
	var back := _put(head, Geo.mesh(Geo.sphere(head_r * 1.06, 18, 12, PI * 0.88, PI * 1.24, PI * 0.35, PI * 0.37), hair_m))
	back.scale = Vector3(1.0 if kid else 0.94, 1.1, 1.04)
	var style: String = o.get("hairStyle", "short")
	if style == "long":
		Geo.two_sided(hair_m)
		var fall := _put(head, Geo.mesh(Geo.cyl(head_r * 1.02, head_r * 1.25, head_r * 2.6, 18, true, PI * 0.3, PI * 1.4, 3), hair_m), Vector3(0, -head_r * 0.95, -head_r * 0.08))
		fall.scale.z = 0.9
		var part := _put(head, Geo.mesh(Geo.box(head_r * 1.1, head_r * 0.35, head_r * 0.25), hair_m), Vector3(head_r * 0.22, head_r * 0.72, head_r * 0.72))
		part.rotation = Vector3(0.5, 0, -0.45)
	elif style == "mop":
		for b in 5:
			var tuft := _put(head, Geo.mesh(Geo.sphere(head_r * 0.28, 8, 6), hair_m), Vector3((b - 2) * head_r * 0.3, head_r * 0.62 - absf(b - 2) * head_r * 0.06, head_r * 0.8 - absf(b - 2) * head_r * 0.08))
			tuft.scale = Vector3(1, 0.6, 0.7)
	else:
		for sd: int in [-1, 1]:
			_put(head, Geo.mesh(Geo.box(head_r * 0.12, head_r * 0.42, head_r * 0.2), hair_m), Vector3(sd * head_r * 0.9, -head_r * 0.08, head_r * 0.18))
		var fringe := _put(head, Geo.mesh(Geo.box(head_r * 1.2, head_r * 0.2, head_r * 0.3), hair_m), Vector3(0, head_r * 0.8, head_r * 0.62))
		fringe.rotation.x = 0.55

	# arms: shoulder, elbow, wrist, a hand with a thumb and four fingers
	var short_sleeve: bool = o.get("shortSleeve", false)
	var rolled: bool = o.get("rolled", false)
	for sd: int in [-1, 1]:
		var sh := _put(self, Geo.group(), Vector3(sd * 0.205 * s, sh_y - 0.035 * s, 0))
		_put(sh, Geo.mesh(Geo.sphere(0.062 * s, 12, 8), sleeve_m))
		var up_len := (0.24 if kid else 0.3) * s
		var fo_len := (0.2 if kid else 0.26) * s
		sh.add_child(_taper(0.056 * s, 0.05 * s, up_len * 0.45 if short_sleeve else up_len, 10, sleeve_m))
		if short_sleeve:
			var bare := _taper(0.044 * s, 0.04 * s, up_len * 0.6, 10, skin_m)
			bare.position.y = -up_len * 0.4 - up_len * 0.3
			sh.add_child(bare)
		var el := _put(sh, Geo.group(), Vector3(0, -up_len, 0))
		_put(el, Geo.mesh(Geo.sphere(0.045 * s, 10, 8), skin_m if short_sleeve else sleeve_m))
		el.add_child(_taper(0.044 * s, 0.034 * s, fo_len, 10, skin_m if (rolled or short_sleeve) else sleeve_m))
		if not short_sleeve and not rolled:
			_put(el, Geo.mesh(Geo.cyl(0.038 * s, 0.038 * s, 0.03 * s, 10), sleeve_m), Vector3(0, -fo_len + 0.015 * s, 0))
		var hand := _put(el, Geo.group(), Vector3(0, -fo_len - 0.01 * s, 0))
		_put(hand, Geo.mesh(Geo.box(0.07 * s, 0.08 * s, 0.03 * s), skin_m), Vector3(0, -0.04 * s, 0))
		# each finger bends at the knuckle and again halfway, so the hand can close round a cone (grip)
		var fingers := []
		for f in 4:
			var fl := (0.065 if f == 1 or f == 2 else 0.055) * s
			var knuckle := _put(hand, Geo.group(), Vector3((f - 1.5) * 0.017 * s, -0.08 * s, 0.004 * s))
			_put(knuckle, Geo.mesh(Geo.box(0.015 * s, fl * 0.48, 0.018 * s), skin_m), Vector3(0, -fl * 0.24, 0))
			var mid := _put(knuckle, Geo.group(), Vector3(0, -fl * 0.48, 0))
			_put(mid, Geo.mesh(Geo.box(0.014 * s, fl * 0.54, 0.017 * s), skin_m), Vector3(0, -fl * 0.25, 0))
			knuckle.rotation.x = 0.25
			fingers.append([knuckle, mid])
		var th := _put(hand, Geo.mesh(Geo.box(0.018 * s, 0.05 * s, 0.02 * s), skin_m), Vector3(-sd * 0.04 * s, -0.045 * s, 0.014 * s))
		th.rotation.z = sd * 0.6
		hand.set_meta("fingers", fingers)
		hand.set_meta("thumb", th)
		hand.set_meta("side", sd)
		hand.set_meta("skin", skin_m)
		sh.rotation.z = sd * 0.1
		el.rotation.x = -0.18
		sh.set_meta("hand", hand)
		sh.set_meta("elbow", el)
		arms.append(sh)

	head_top = head_y + head_r * 1.2
	phase = randf_range(0, 6)
	blink_t = randf_range(1, 4)

## Change the face: "open", "blink" or "grin"
func set_mood(m: String) -> void:
	mood = m
	_face(m)

func _face(m: String) -> void:
	if painted: painted.set_face(m)
	else: head_mat.albedo_texture = faces[m]

## Take up a pose, k of the way (0..1). "ask" follows "stand", and "hold" follows "ask"
func strike(name: String, k := 1.0) -> void:
	pose_name = name
	pose_k = k
	if painted: return                       # (person_painted.gd reads these every frame)
	var arm: Node3D = arms[1]
	var el: Node3D = arm.get_meta("elbow")
	var h := hand(1)
	if name == "ask":
		# a hand held out low for the cone, elbow bent (Liam, Dec 13: a straight arm held up read as a salute)
		arm.rotation.x = -0.7 * k
		el.rotation.x = lerpf(-0.18, -0.7, k)
	elif name == "hold":
		# the cone hugged up by the face, elbow bent (Liam, Dec 13: no straight arm up)
		arm.rotation.x = lerpf(-0.7, -1.1, k)
		arm.rotation.z = lerpf(0.1, -0.25, k)
		el.rotation.x = lerpf(-0.7, -1.3, k)
		# the fist: knuckles stacked up and down so the fingers wrap a standing cone, pointing out at you
		h.basis = Basis()
		var q0 := h.global_basis.get_rotation_quaternion()
		var q1 := Basis(Vector3.UP, Vector3(1, 0, 0), Vector3(0, 0, -1)).get_rotation_quaternion()
		h.global_basis = Basis(q0.slerp(q1, k))

## Where the middle of the cone goes while hand 1 holds it, and how big the cone is drawn
func cone_spot() -> Vector3:
	return painted.grip_at() if painted else hand(1).to_global(grip_point()) + Vector3(0, 0.012, 0)

func cone_size() -> float:
	return 1.5 if painted else 1.0

## Close hand i round something (k from 0 = open to 1 = a fist round a cone). The thing held sits at
## grip_point(i).
## radii: how thick the held thing is at each finger (4 numbers); the fingers curl into rings that fit it.
func grip(i: int, k: float, radii: Array = []) -> void:
	grip_args = [i, k, radii]
	if painted:
		painted.close_fist(k)
		return
	var h := hand(i)
	var fingers: Array = h.get_meta("fingers")
	# looks B and C build the hand inside a node scaled hs times (look A: the hand itself, hs = 1),
	# so the rings and the thumb are placed in that node's own sizes
	var inner: Node3D = h.get_meta("inner", h)
	var hs: float = hand_k.hs
	var gp := grip_point() / hs
	var sp: float = hand_k.spread * s_
	var tube: float = hand_k.tube * s_
	# the ending works out the radii for fingers 0.017 * scale apart; bigger hands spread them further,
	# so stretch the radii about their middle to match (no change for look A)
	var rr := []
	if not radii.is_empty():
		var mean := 0.0
		for r in radii: mean += r
		mean /= radii.size()
		for r in radii: rr.append((mean + (r - mean) * hand_k.spread * hs / 0.017) / hs)
	if not rr.is_empty() and not h.has_meta("rings"):
		var rings := []
		var skin: Material = h.get_meta("skin")
		for f in 4:
			var ring := MeshInstance3D.new()
			ring.mesh = Geo.torus(rr[f] + tube * 0.7, tube, hand_k.rs, hand_k.ts)
			ring.material_override = skin
			inner.add_child(ring)
			ring.position = gp + Vector3((f - 1.5) * sp, 0, 0)
			ring.rotation.y = PI / 2                     # the ring's hole runs along the knuckles
			rings.append(ring)
		h.set_meta("rings", rings)
	var closed := k > 0.6 and h.has_meta("rings")
	for fg in fingers:
		fg[0].rotation.x = 0.25 + (1.3 - 0.25) * k
		fg[1].rotation.x = 1.4 * k
		fg[0].visible = not closed
	if h.has_meta("rings"):
		for r in h.get_meta("rings"): r.visible = closed
	var th: Node3D = h.get_meta("thumb")
	var sd: int = h.get_meta("side")
	# the thumb folds over the top finger, across the front of the fist
	var r_top: float = (rr[3] if rr.size() > 3 else 0.02) + tube * 1.7
	var wide: float = hand_k.spread / 0.017
	var rest: Array = h.get_meta("thumb_rest", [Vector3(-sd * 0.04 * s_, -0.045 * s_, 0.014 * s_), Vector3(0, 0, sd * 0.6)])
	th.position = (rest[0] as Vector3).lerp(gp + Vector3(0.032 * s_ * wide, 0.008 * s_, -r_top * 0.8), k)
	th.rotation = (rest[1] as Vector3).lerp(Vector3(0, 0, 0), k)

## Where something held in hand i's grip sits, in the hand's own space
func grip_point() -> Vector3:
	return Vector3(0, -0.074 * s_, -0.032 * s_) * hand_k.hs

## The hand at the end of arm i (0 = their right, 1 = their left)
func hand(i: int) -> Node3D:
	return arms[i].get_meta("hand")

## Walk cycle, little head sway and blinking, every frame (demo: updateShop + blinkPeople)
func animate(dt: float) -> void:
	if not visible: return
	if painted:
		painted.animate(dt)
		_blink(dt)
		return
	phase += dt * 2
	var sw := sin(phase * walk * 0.5) * 0.42 if walk > 0 else 0.0
	# (looks B and C hang the shoes on the legs, so the body dips as a leg swings to keep feet down)
	position.y = floor_y + base + absf(sin(phase * walk)) * 0.03 - leg_len * (1.0 - cos(sw))
	legs[0].rotation.x = sw
	legs[1].rotation.x = -sw
	if walk > 0:
		arms[0].rotation.x = -sw * 0.7
		arms[1].rotation.x = sw * 0.7
	head.rotation.z = sin(phase * 0.5) * 0.04
	head.rotation.y = sin(phase * 0.23) * 0.08
	_blink(dt)

func _blink(dt: float) -> void:
	if mood == "grin": return
	blink_t -= dt
	if blink_t <= 0 and not blinking:
		_face("blink")
		blink_t = 0.12; blinking = true
	elif blink_t <= 0 and blinking:
		_face("open")
		blinking = false; blink_t = randf_range(2, 5)
