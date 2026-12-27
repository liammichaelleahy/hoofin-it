extends RefCounted
## The people in the shop: made in Blender (blender/family_people/build.py) and drawn in big painted pixels.
## person.gd is what the ending talks to; it hands the moving over to this file.
##
## The models are loose parts that hang from each other (thigh > shin > foot, upper arm > forearm > hand,
## body > head). This file moves them. The trick it uses is called IK ("inverse kinematics"): instead of
## turning a hip and a knee by hand, you say WHERE the foot should be, and the sums work out the angles.
## So feet stay planted on the floor, and mom's hand stays on the kid's shoulder even when the kid hops.
##
## Poses are at the top (STAND, ASK, HOLD). A hand is described by:
##   w: where the wrist is (metres, from between the feet; x = their left, y = up, z = forward)
##   f: which way the fingers point,  t: which way the thumb points,  e: which way the elbow points

const Pix := preload("res://scripts/look/pix.gd")
const BODY_PX := 1.25        # painted pixels per cm on bodies, and (about half the size) on faces
const FACE_PX := 2.7
const FACE_ROW := {"open": 0.0, "blink": 1.0 / 3.0, "grin": 2.0 / 3.0}   # where each face is in the face picture

## Each person's own way of standing. yaw: turned a little (radians, + = to their left); lean: which leg takes the
## weight (+1 = their left); tilt: head tipped; cycle: metres walked in two steps; r / l: their right and left hand;
## head: how big the head is, against its model
const WAYS := {
	"kid": {"yaw": -0.10, "lean": -1.0, "tilt": 0.07, "cycle": 0.95, "head": 0.88,
		"r": {"w": Vector3(-0.245, 0.45, 0.05), "f": Vector3(0.1, -1, 0.35), "t": Vector3(0.35, 0.2, 1), "e": Vector3(-0.6, 0, -1)},
		"l": {"w": Vector3(0.245, 0.45, 0.05), "f": Vector3(-0.1, -1, 0.35), "t": Vector3(-0.35, 0.2, 1), "e": Vector3(0.6, 0, -1)}},
	"mom": {"yaw": 0.22, "lean": 1.0, "tilt": -0.05, "cycle": 1.25, "head": 0.99,
		"r": {"w": Vector3(-0.225, 1.02, 0.03), "f": Vector3(0.8, -0.35, 0.8), "t": Vector3(-0.3, 0.3, -1), "e": Vector3(-1, 0, -0.5)},
		"l": {"w": Vector3(0.23, 0.80, 0.08), "f": Vector3(0, -1, 0.2), "t": Vector3(-0.2, 0.2, 1), "e": Vector3(0.4, 0, -1)}},
	"dad": {"yaw": -0.20, "lean": -1.0, "tilt": 0.05, "cycle": 1.4, "head": 0.96,
		"r": {"w": Vector3(-0.30, 0.86, 0.07), "f": Vector3(0.05, -1, 0.15), "t": Vector3(0.3, 0.1, 1), "e": Vector3(-0.6, 0, -1)},
		"l": {"w": Vector3(0.185, 0.93, 0.065), "f": Vector3(-0.22, -1, 0.05), "t": Vector3(-0.6, 0.1, 1), "e": Vector3(1, 0, -0.5)}},
}
const SIZE := 1.02           # how tall everyone is, against their models
const FIST_SHADE := Color(0.88, 0.77, 0.79)
## The kid's left hand reaching out for the cone, thumb up, so it can come down beside the palm; then closed round it, up by the cheek
const ASK := {"w": Vector3(0.215, 0.865, 0.235), "f": Vector3(-0.35, 0.0, 1), "t": Vector3(0, 1, 0), "e": Vector3(1, -0.8, -0.1)}
const HOLD := {"w": Vector3(0.235, 0.865, 0.13), "f": Vector3(-0.45, 0.0, 1), "t": Vector3(0, 1, 0), "e": Vector3(1, -0.7, -0.2)}

var p: Node3D                   # the person (person.gd)
var who := "kid"
var way: Dictionary
var rig: Node3D                 # the whole model; p itself is only moved about by the ending
var part := {}                  # every part by name
var rest := {}                  # where each part sits when nothing is bent
var face_mat: ShaderMaterial
var hand_mesh: Mesh = null      # the open hand's shape and paint, kept while the fist shows
var hand_paint: Material = null
var fist_paint: ShaderMaterial  # the fist's own paint (tinted, see animate)
var fist := 0.0                 # 1 = the left hand is closed round the cone
var friend: RefCounted = null   # mom: the kid, whose shoulder her hand goes on
var look_at = null              # a point in the room to look at (Vector3), or null
var t := 0.0
var gait := 0.0                 # 0 = standing, 1 = walking
var step := 0.0                 # how far through the two-step cycle, 0..1
var turn := 0.0
var last := Vector3.INF
var head_q := Quaternion.IDENTITY


func build(person: Node3D, name: String) -> void:
	p = person
	who = name
	way = WAYS[who].duplicate()
	rig = load("res://models/family_%s.glb" % who).instantiate()
	rig.scale = Vector3.ONE * SIZE
	p.add_child(rig)
	for n in rig.find_children("*", "Node3D", true, false):
		part[String(n.name)] = n
		rest[String(n.name)] = n.position
	for n in rig.find_children("*", "MeshInstance3D", true, false):
		var is_face := String(n.name) == "face"
		Pix.paint_model(n, FACE_PX if is_face else BODY_PX, {"rough": 0.9, "spec": 0.15, "dither": 0.2 if is_face else 0.4,
			"levels": 16.0 if is_face else 12.0, "of": who if is_face else "body"})
		if is_face: face_mat = n.get_surface_override_material(0)
	part.head.scale = Vector3.ONE * float(way.head)
	if part.has("fist_l"):
		part.fist_l.visible = false
		fist_paint = part.fist_l.get_surface_override_material(0).duplicate()
		part.fist_l.set_surface_override_material(0, fist_paint)
	for side in ["r", "l"]:
		p.legs.append(part["thigh_" + side])
		var arm: Node3D = part["upper_" + side]
		arm.set_meta("elbow", part["fore_" + side])
		arm.set_meta("hand", part["hand_" + side])
		p.arms.append(arm)
	p.head = part.head
	p.head_top = (part.head.position.y + part.body.position.y + (part.head_top.position.y * float(way.head))) * SIZE + 0.03
	t = randf_range(0, 6)
	turn = way.yaw
	pose(0.0)

func set_face(m: String) -> void:
	face_mat.set_shader_parameter("uv_offset", Vector2(0, FACE_ROW[m]))

## Where the middle of a held cone goes, in the room
func grip_at() -> Vector3:
	return part.grip_l.global_position

func close_fist(k: float) -> void:
	fist = k
	if part.has("fist_l"):
		part.fist_l.visible = k > 0.35
		if hand_mesh == null: hand_mesh = part.hand_l.mesh; hand_paint = part.hand_l.get_surface_override_material(0)
		var open: bool = k <= 0.35
		if (part.hand_l.mesh != null) != open:          # (its shape is taken away, not hidden: the cone hangs from this hand)
			part.hand_l.mesh = hand_mesh if open else null
			if open: part.hand_l.set_surface_override_material(0, hand_paint)

## Every frame
func animate(dt: float) -> void:
	t += dt
	# the fist is painted lighter than the open hand (it's right for up by the cheek), so as it closes it starts
	# in the open hand's shade and brightens on the way up
	if fist_paint != null:
		fist_paint.set_shader_parameter("tint", FIST_SHADE.lerp(Color.WHITE, p.pose_k if p.pose_name == "hold" else 0.0))
	var moved := Vector3.ZERO
	if last != Vector3.INF: moved = p.position - last
	moved.y = 0
	last = p.position
	if dt > 0.0:
		step = fposmod(step + moved.length() / float(way.cycle), 1.0)
		var going: bool = moved.length() / dt > 0.06 and p.walk > 0
		gait = move_toward(gait, 1.0 if going else 0.0, dt * 5.0)
		# face the way you're walking, then turn back to the counter
		var want: float = atan2(moved.x, maxf(0.001, moved.z)) * 0.85 if going else float(way.yaw)
		turn = lerp_angle(turn, want, 1.0 - exp(-dt * 7.0))
	else:                                       # (the picture sheet asks for one frozen step)
		gait = 1.0 if p.walk > 0 else 0.0
		step = 0.08
	p.position.y = p.base + p.floor_y
	pose(dt)

## Put every part where it should be right now
func pose(dt: float) -> void:
	var g := gait * gait * (3 - 2 * gait)
	var lean: float = way.lean
	var breath := sin(t * 1.7)
	var hop: float = clampf(p.base / 0.18, 0.0, 1.0)
	rig.rotation.y = turn
	# --- hips: shifted over one leg when standing, bobbing when walking
	var hip_h: float = rest.thigh_l.y
	var bob := -0.045 * hip_h + 0.03 * hip_h * cos(step * TAU * 2.0)
	var shift := Vector3(lean * 0.028 * hip_h / 0.6, -0.012 * hip_h + breath * 0.0015, 0).lerp(Vector3(0, bob, 0), g)
	# --- legs
	for side in ["r", "l"]:
		var sd := 1.0 if side == "l" else -1.0
		var ankle: Vector3 = rest["thigh_" + side] + rest["shin_" + side] + rest["foot_" + side]
		var weight: bool = lean == sd
		var stand := ankle + (Vector3(sd * 0.0, 0, -0.01) if weight else Vector3(sd * 0.05, 0, 0.075) * hip_h / 0.6)
		var foot_yaw := sd * (0.12 if weight else 0.34)
		var ph := fposmod(step + (0.5 if side == "l" else 0.0), 1.0)
		var reach: float = float(way.cycle) * 0.5
		var walk_to := ankle
		var pitch := 0.0
		if ph < 0.5:                            # this foot is on the floor: it slides back under the body
			walk_to.z += reach * (0.5 - ph * 2.0)
			pitch = smoothstep(0.36, 0.5, ph) * 0.45
			walk_to.y += pitch * 0.09 * hip_h / 0.6
		else:                                   # this foot swings forward through the air
			var q := (ph - 0.5) * 2.0
			walk_to.z += reach * (-0.5 + smoothstep(0.0, 1.0, q))
			walk_to.y += sin(q * PI) * 0.11 * hip_h + (1 - q) * 0.04 * hip_h / 0.6
			pitch = lerpf(0.45, -0.2, smoothstep(0.0, 0.9, q))
		var to := stand.lerp(walk_to, g)
		to.y += -hop * 0.02
		pitch = lerpf(0.0, pitch, g) + hop * 0.6
		var hip: Vector3 = rest["thigh_" + side] + shift
		part["thigh_" + side].position = hip
		var yaw := lerpf(foot_yaw, 0.0, g)
		_bend(part["thigh_" + side], part["shin_" + side], Basis(), hip, to, Vector3(sin(yaw), 0, cos(yaw)), rest["shin_" + side].length(), rest["foot_" + side].length(), false)
		var shin_b: Basis = part["thigh_" + side].basis * part["shin_" + side].basis
		part["foot_" + side].basis = shin_b.inverse() * (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch))
	# --- the body: tipped against the hips, twisting with the steps
	var twist := sin(step * TAU) * 0.10 * g
	part.body.position = rest.body + shift
	part.body.basis = Basis(Vector3.UP, twist) * Basis(Vector3.BACK, lean * 0.035 * (1 - g)) * Basis(Vector3.RIGHT, 0.05 * g + breath * 0.006 - 0.02 * (1 - g))
	part.body.scale = Vector3(1.0, 1.0, 1.0) + Vector3(0.004, 0.003, 0.010) * breath
	_head(dt, g)
	# --- arms
	for side in ["r", "l"]:
		var sd := 1.0 if side == "l" else -1.0
		var a: Dictionary = (way[side] as Dictionary).duplicate()
		a.w += Vector3(0, breath * 0.004, 0) + shift
		if side == "l" and p.pose_name != "stand":
			var ask := _mix(a, ASK, p.pose_k if p.pose_name == "ask" else 1.0)
			a = ask if p.pose_name == "ask" else _mix(ask, HOLD, p.pose_k)
			a.w += Vector3(0, breath * 0.004 + sin(t * 3.1) * 0.003, 0)
		if g > 0.0:                             # walking: swing opposite the leg on that side
			var sh: Vector3 = rest["upper_" + side] + rest.body
			var arm_len: float = rest["fore_" + side].length() + rest["hand_" + side].length()
			var s := -cos((step + (0.5 if side == "l" else 0.0)) * TAU) * 0.55
			var d := Vector3(sd * 0.20, -cos(s), sin(s) + 0.12).normalized()
			a = _mix(a, {"w": sh + shift + d * arm_len * 0.93, "f": d + Vector3(0, 0, 0.25), "t": Vector3(-sd * 0.3, 0.2, 1), "e": Vector3(sd * 0.5, 0, -1)}, g)
		_arm(side, a)
	if friend and g < 1.0 and is_instance_valid(friend.p): _hand_on_shoulder(1.0 - g)

## Halfway (k) between two hand positions
static func _mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	return {"w": a.w.lerp(b.w, k), "f": a.f.normalized().lerp(b.f.normalized(), k), "t": a.t.normalized().lerp(b.t.normalized(), k), "e": a.e.normalized().lerp(b.e.normalized(), k)}

## Reach one arm to a wrist position given in the rig's space
func _arm(side: String, a: Dictionary) -> void:
	var up: Node3D = part["upper_" + side]; var fo: Node3D = part["fore_" + side]
	var body_b: Basis = part.body.basis.orthonormalized()
	var sh: Vector3 = part.body.position + part.body.basis * rest["upper_" + side]
	_bend(up, fo, body_b, sh, a.w, a.e, rest["fore_" + side].length(), rest["hand_" + side].length(), true)
	var hb := body_b * up.basis * fo.basis
	var want := hand_basis(a.f, a.t)
	for n in ["hand_" + side, "fist_" + side]:
		if part.has(n): part[n].basis = hb.inverse() * want

## A hand's rotation from where its fingers and its thumb point
static func hand_basis(f: Vector3, th: Vector3) -> Basis:
	var y := -f.normalized()
	var x := y.cross(th).normalized()
	return Basis(x, y, x.cross(y))

## Two bones (thigh and shin, or upper arm and forearm) bent so the end lands on `to`. `toward`: which way the
## knee or elbow points. par: the turn of what the first bone hangs from.
static func _bend(a: Node3D, b: Node3D, par: Basis, from: Vector3, to: Vector3, toward: Vector3, l1: float, l2: float, arm: bool) -> void:
	var d := to - from
	var ln := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	d = d.normalized()
	var side := (toward - d * toward.dot(d)).normalized()
	var ca := (l1 * l1 + ln * ln - l2 * l2) / (2 * l1 * ln)          # the law of cosines, from school
	var mid := from + d * l1 * ca + side * l1 * sqrt(maxf(0.0, 1 - ca * ca))
	var end := from + d * ln
	var fwd := -side if arm else side                              # which way the front of the limb faces
	var b1 := _along(mid - from, fwd)
	var b2 := _along(end - mid, fwd)
	a.basis = par.inverse() * b1
	b.basis = b1.inverse() * b2

## A turn that points a hanging limb (-y) along d, with its front (+z) toward fwd
static func _along(d: Vector3, fwd: Vector3) -> Basis:
	var y := -d.normalized()
	var z := (fwd - y * fwd.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

## The head turns toward what it's looking at (not too far), with a little sway
func _head(dt: float, g: float) -> void:
	var tilt: float = float(way.tilt) + sin(t * 0.8) * 0.025
	var yaw := sin(t * 0.37) * 0.05
	var pitch := sin(t * 0.53) * 0.02
	if look_at != null:
		var at: Vector3 = (rig.global_transform * Transform3D(part.body.basis.orthonormalized(), part.body.position)).affine_inverse() * (look_at as Vector3)
		at -= rest.head + Vector3(0, 0.15, 0)
		yaw += clampf(atan2(at.x, maxf(0.05, at.z)), -0.75, 0.75) * 0.62 * (1 - g * 0.6)
		pitch += -clampf(atan2(at.y, Vector2(at.x, at.z).length()), -0.5, 0.4) * 0.75 * (1 - g * 0.6)
	var want := Quaternion.from_euler(Vector3(pitch, yaw, -tilt))
	head_q = want if dt <= 0.0 else head_q.slerp(want, 1.0 - exp(-dt * 5.0))
	part.head.basis = Basis(head_q).scaled(Vector3.ONE * float(way.head))

## Mom's left hand rests on the kid's near shoulder
func _hand_on_shoulder(k: float) -> void:
	var kid: Node3D = friend.part.upper_r
	var kb: Basis = friend.rig.global_basis.orthonormalized()
	var spot: Vector3 = kid.global_position + kb * Vector3(-0.035, 0.062, -0.01)      # the top of the shoulder
	var f := (kb * Vector3(0.72, -0.42, 0.62)).normalized()
	var palm := spot - f * 0.075 + Vector3(0, 0.022, 0)
	var inv := rig.global_transform.affine_inverse()
	var th := (kb * Vector3(-0.5, 0.0, 0.8)).normalized()
	var near: float = 1.0 - smoothstep(0.55, 0.80, (inv * palm).distance_to(part.body.position + rest.upper_l))
	if near * k <= 0.0: return
	var a: Dictionary = (way.l as Dictionary).duplicate()
	a = _mix(a, {"w": inv * palm, "f": inv.basis * f, "t": inv.basis * th, "e": Vector3(0.5, -0.5, -0.8)}, k * near)
	_arm("l", a)
