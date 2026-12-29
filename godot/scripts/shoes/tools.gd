extends RefCounted
## The hand tools for shoes and trimming, built from simple parts. Each tool's working tip sits
## at its origin (where the mouse points) and they're meant to be added to the camera.
##   const Tools := preload("res://scripts/shoes/tools.gd")
##   var nip := Tools.nippers()
##
## Ports the demo's nippers, electric trimmer and hammerTool (all three Shoeing tiers), with a
## little extra shaping (rounded grip ends, a rivet on the pivot, a vent band on the trimmer).

const Kit := preload("res://scripts/shoes/kit.gd")

const ActSwap := preload("res://scripts/look/act_swap.gd")

## The Blender models (blender/<model>/build.py, painted since Dec 23), one for each act: act 1's farm
## tools, act 2's field tools, act 3's bronze, silver and gold. B in the barn while trimming or shoeing
## flips between them and the old code-built tools below (blender = false).
## scale: its size in hand. glow: parts that shine by themselves, and the colour they add
const NIPPERS := [
	{"file": "res://models/nippers.glb", "scale": 1.25},
	{"file": "res://models/field_nippers.glb", "scale": 1.25},
	{"file": "res://models/bronze_shears.glb", "scale": 1.4},
]
const RASPS := [
	{"file": "res://models/hoof_rasp.glb", "scale": 1.1},
	{"file": "res://models/draw_rasp.glb", "scale": 1.1},
	{"file": "res://models/silver_rasp.glb", "scale": 1.1},
]
const ELECTRICS := [
	{"file": "res://models/electric_trimmer.glb", "scale": 1.15},
	{"file": "res://models/angle_grinder.glb", "scale": 1.15},
	{"file": "res://models/lightning_trimmer.glb", "scale": 1.15, "glow": {"teeth": Color(0.05, 0.22, 0.5)}},
]
## The shoeing line, three tiers for each act (four in act 2: the steam nailer, Liam, Dec 26). hand: where the hand holds it, in the Blender file's cm
## (Blender X, Y, Z), which the tap swings about; face: which side shows (kit.gd posed())
const HAMMERS := [
	[{"file": "res://models/rounding_hammer.glb", "hand": Vector3(0, 23.0, 5.6), "scale": 1.45, "face": "x"},
	{"file": "res://models/driving_hammer.glb", "hand": Vector3(0, 23.0, 6.0), "scale": 1.45, "face": "x"},
	{"file": "res://models/power_nailer.glb", "hand": Vector3(0, 17.8, -6.4), "scale": 1.05, "face": "grip"}],
	[{"file": "res://models/iron_hammer.glb", "hand": Vector3(0, 23.0, 5.6), "scale": 1.45, "face": "x"},
	{"file": "res://models/sledge.glb", "hand": Vector3(0, 24.0, 6.1), "scale": 1.45, "face": "x"},
	{"file": "res://models/steam_nailer.glb", "hand": Vector3(0, 17.8, -6.4), "scale": 1.05, "face": "grip"},
	{"file": "res://models/twin_nailer.glb", "hand": Vector3(0, 17.8, -6.4), "scale": 1.05, "face": "grip"}],
	[{"file": "res://models/bronze_hammer.glb", "hand": Vector3(0, 22.0, 5.6), "scale": 1.45, "face": "x"},
	{"file": "res://models/silver_hammer.glb", "hand": Vector3(0, 22.0, 6.0), "scale": 1.45, "face": "x"},
	{"file": "res://models/hephaestus_hammer.glb", "hand": Vector3(0, 21.0, 6.5), "scale": 1.45, "face": "x", "glow": {"ember": Color(0.42, 0.1, 0.0)}}],
]
## Every Blender tool is held in the pose they all share (kit.gd posed(), Liam, Dec 4): for the
## hammers, the head runs up and to the right from the striking face (under the mouse), the handle
## down and to the right, and the gold plate faces you, so the head reads side-on.
static var blender := true

## Put this act's model in a tool's root, in place of the last act's. Returns the model.
static func _swap_in(root: Node3D, spec: Dictionary, face := "y") -> Node3D:
	if root.has_meta("model"): root.get_meta("model").queue_free()
	var m: Node3D = load(spec.file).instantiate()
	m.basis = Kit.posed(face, spec.scale)
	root.add_child(m)
	root.set_meta("model", m)
	return m

## Let the named parts shine by themselves (after as_hand_tool has given them their painted materials)
static func _glow(m: Node3D, spec: Dictionary) -> void:
	for part in spec.get("glow", {}):
		var mi := m.find_child(part, true, false) as MeshInstance3D
		if mi == null: continue
		var mat: ShaderMaterial = mi.get_surface_override_material(0).duplicate()
		mat.set_shader_parameter("emission", spec.glow[part])
		mi.set_surface_override_material(0, mat)


# ---------- hoof nippers ----------

static func nippers() -> Node3D:
	if blender: return _nippers_blender()
	return _nippers_code()

## The Blender nippers: half_a and half_b turn about the bolt, which is their local Y in Godot
## (half_a opens with +, half_b with -)
static func _nippers_blender() -> Node3D:
	var root := Node3D.new()
	root.set_meta("axis", 1)
	root.set_meta("snap", 0.0)
	root.visible = false
	ActSwap.add(root, func(act: int):
		var m := _swap_in(root, NIPPERS[act - 1])
		root.set_meta("a", m.find_child("half_a", true, false))
		root.set_meta("b", m.find_child("half_b", true, false))
		Kit.as_hand_tool(root))
	return root

## Two steel halves crossing at a pivot, with red rubber grips (blue on the Wide nippers).
## The jaws open and close by turning the halves: see anim_nippers().
static func _nippers_code() -> Node3D:
	var root := Node3D.new()
	var frame := Node3D.new()
	# Polish: the demo's halves opened mostly away from the camera and overlapped on screen;
	# a quarter turn about the handle makes them open across the screen so you see the jaws work.
	frame.quaternion = Quaternion(Vector3.UP, Kit.TOOL_DIR.normalized()) * Quaternion(Vector3.UP, PI / 2)
	root.add_child(frame)
	var steel := Kit.steel()
	var edge_m := Kit.steel(Color("f2f4f6"), 0.22)
	var grip_red := Kit.mat(Color.WHITE, 0.6, 0.0, Kit.grip_tex())
	grip_red.uv1_scale = Vector3(1, 3, 1)
	var grip_blue := Kit.mat(Color("2f5f9e"), 0.55)
	var halves := []
	for sign in [1.0, -1.0]:
		var g := Node3D.new()
		g.position = Vector3(0, 0.05, 0)
		frame.add_child(g)
		Kit.box(g, Vector3(0.014, 0.052, 0.012), steel, Vector3(sign * 0.009, -0.026, 0), Vector3(0, 0, -sign * 0.12))       # jaw
		Kit.box(g, Vector3(0.004, 0.05, 0.013), edge_m, Vector3(sign * 0.002, -0.026, 0), Vector3(0, 0, -sign * 0.12))     # cutting edge
		Kit.box(g, Vector3(0.01, 0.16, 0.009), steel, Vector3(sign * 0.022, 0.08, 0), Vector3(0, 0, -sign * 0.2))          # arm
		var hand := Node3D.new()                                                                                            # grip
		hand.position = Vector3(sign * 0.05, 0.22, 0); hand.rotation = Vector3(0, 0, -sign * 0.2)
		g.add_child(hand)
		var red := Kit.cyl(hand, 0.011, 0.013, 0.14, 8, grip_red)
		var blue := Kit.cyl(hand, 0.011, 0.013, 0.14, 8, grip_blue)
		Kit.ball(hand, 0.011, grip_red, Vector3(0, 0.07, 0)).set_meta("red", true)
		Kit.ball(hand, 0.011, grip_blue, Vector3(0, 0.07, 0)).set_meta("blue", true)
		red.set_meta("red", true); blue.set_meta("blue", true)
		halves.append(g)
	var piv_m := Kit.steel(Color("8c939b"), 0.35)
	Kit.cyl(frame, 0.009, 0.009, 0.02, 10, piv_m, Vector3(0, 0.05, 0), Vector3(PI / 2, 0, 0))
	Kit.cyl(frame, 0.004, 0.004, 0.024, 8, Kit.steel(Color("d6dade"), 0.25), Vector3(0, 0.05, 0), Vector3(PI / 2, 0, 0))   # rivet
	root.set_meta("a", halves[0]); root.set_meta("b", halves[1])
	root.set_meta("snap", 0.0)
	root.visible = false
	Kit.as_hand_tool(root)
	return root

## Starter nippers vs Wide nippers: the wide ones are 1.3x bigger with blue grips (demo: syncToolFlags)
static func set_nippers_tier(nip: Node3D, wide: bool) -> void:
	nip.scale = Vector3.ONE * (1.3 if wide else 1.0)
	_show_by_meta(nip, "blue" if wide else "red", "red" if wide else "blue")

static func _show_by_meta(n: Node, on: String, off: String) -> void:
	for c in n.get_children():
		if c.has_meta(on): c.visible = true
		elif c.has_meta(off): c.visible = false
		_show_by_meta(c, on, off)

## Jaws snap shut while "snap" time is left, then spring back open (demo: animNippers)
static func anim_nippers(nip: Node3D, dt: float) -> void:
	var snap: float = maxf(0.0, nip.get_meta("snap") - dt)
	nip.set_meta("snap", snap)
	var a: Node3D = nip.get_meta("a"); var b: Node3D = nip.get_meta("b")
	var ax: int = nip.get_meta("axis", 2)       # the code-built halves turn about z, the Blender ones about y
	var open := 0.0 if snap > 0 else 0.16
	a.rotation[ax] += (open - a.rotation[ax]) * minf(1.0, dt * (40.0 if snap > 0 else 10.0))
	b.rotation[ax] = -a.rotation[ax]


# ---------- hoof rasp (trimming tier 1) ----------

## The rasp: its toothed face toward you, the middle of the teeth under the mouse
static func rasp() -> Node3D:
	var root := Node3D.new()
	root.visible = false
	ActSwap.add(root, func(act: int):
		_swap_in(root, RASPS[act - 1])
		Kit.as_hand_tool(root))
	return root


# ---------- electric trimmer ----------

static func electric() -> Node3D:
	if blender: return _electric_blender()
	return _electric_code()

## The Blender trimmer: an angle grinder whose disc spins about its own Z, with its teeth and
## nut moved onto the disc so they turn with it
static func _electric_blender() -> Node3D:
	var root := Node3D.new()
	root.set_meta("disc_axis", Vector3(0, 0, 1))
	root.set_meta("spin", 0.0)
	root.set_meta("kick", 0.0)
	root.visible = false
	ActSwap.add(root, func(act: int):
		var spec: Dictionary = ELECTRICS[act - 1]
		var m := _swap_in(root, spec)
		var disc := m.find_child("disc", true, false) as Node3D
		for name in ["teeth", "nut"]:
			var rider := m.find_child(name, true, false) as Node3D
			if disc and rider:
				var at := rider.transform
				rider.get_parent().remove_child(rider)
				rider.owner = null
				disc.add_child(rider)
				rider.transform = disc.transform.affine_inverse() * at
		root.set_meta("disc", disc)
		Kit.as_hand_tool(root)
		_glow(m, spec))
	return root

## A yellow body with a black grip and a cord, and a spinning steel disc half-hidden by a guard.
static func _electric_code() -> Node3D:
	var root := Node3D.new()
	var frame := Node3D.new()
	# Polish: an eighth turn about the handle tips the disc toward you (the demo showed it edge-on)
	frame.quaternion = Quaternion(Vector3.UP, Kit.TOOL_DIR.normalized()) * Quaternion(Vector3.UP, -PI / 4)
	root.add_child(frame)
	var paint := Kit.mat(Color("d4a531"), 0.45)
	var black := Kit.mat(Color("2b2622"), 0.7)
	Kit.cyl(frame, 0.028, 0.032, 0.2, 12, paint, Vector3(0, 0.14, 0))                    # body
	Kit.cyl(frame, 0.03, 0.03, 0.09, 12, black, Vector3(0, 0.2, 0))                      # grip
	Kit.cyl(frame, 0.0305, 0.0305, 0.008, 12, black, Vector3(0, 0.09, 0))                # vent band
	Kit.cyl(frame, 0.016, 0.02, 0.05, 10, Kit.steel(), Vector3(0, 0.035, 0))             # neck
	# the guard: an open, part-round shell over the back of the disc
	var guard := MeshInstance3D.new()
	guard.mesh = _open_ring(0.036, 0.012, 16, PI * 1.3)
	var gm := Kit.mat(Color("55595e"), 0.5, 0.3)
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	guard.material_override = gm
	guard.rotation = Vector3(PI / 2, 0, 0); guard.position = Vector3(0, 0.006, 0.006)
	frame.add_child(guard)
	# the disc: tilted to face out of the tool, spinning about its own axis
	var tilt := Node3D.new()
	tilt.rotation = Vector3(PI / 2, 0, 0)
	frame.add_child(tilt)
	var disc := Node3D.new()
	tilt.add_child(disc)
	Kit.cyl(disc, 0.032, 0.032, 0.005, 16, Kit.steel(Color("e6e9ec"), 0.22))
	var mark := Kit.box(disc, Vector3(0.05, 0.006, 0.0062), Kit.mat(Color("55595e"), 0.6))
	mark.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Kit.cyl(frame, 0.005, 0.005, 0.2, 6, Kit.mat(Color("1d1f22"), 0.8), Vector3(0, 0.34, 0))   # cord
	root.set_meta("disc", disc)
	root.set_meta("spin", 0.0)
	root.set_meta("kick", 0.0)
	root.visible = false
	Kit.as_hand_tool(root)
	return root

const MOST_TURN := 0.34            # radians: a bit over a third of the way from one tooth to the next

## Spin up while you hold the button, buzz in the hand (demo: animElectric, without the hum)
static func anim_electric(el: Node3D, on: bool, dt: float) -> void:
	var spin: float = el.get_meta("spin")
	spin += ((60.0 if on else 0.0) - spin) * minf(1.0, dt * (8.0 if on else 2.0))
	el.set_meta("spin", spin)
	var disc: Node3D = el.get_meta("disc")
	# never more than this far between two pictures: any more and its teeth land on each other's places, so it looks
	# like it's crawling (the lightning trimmer did: Liam, Dec 29)
	var turn := minf(spin * dt, MOST_TURN)
	if el.has_meta("disc_axis"): disc.rotate_object_local(el.get_meta("disc_axis"), turn)
	else: disc.rotation.y += spin * dt
	el.set_meta("kick", maxf(0.0, el.get_meta("kick") - dt))
	if el.visible and on:
		el.position.x += randf_range(-0.0012, 0.0012)
		el.position.y += randf_range(-0.0012, 0.0012)

## Part of an open tube (three.js CylinderGeometry with openEnded and a thetaLength)
static func _open_ring(r: float, h: float, segs: int, arc: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var t0 := arc * i / segs; var t1 := arc * (i + 1) / segs
		var a := Vector3(r * sin(t0), h / 2, r * cos(t0)); var b := Vector3(r * sin(t1), h / 2, r * cos(t1))
		var c := Vector3(r * sin(t0), -h / 2, r * cos(t0)); var d := Vector3(r * sin(t1), -h / 2, r * cos(t1))
		var n0 := Vector3(sin(t0), 0, cos(t0)); var n1 := Vector3(sin(t1), 0, cos(t1))
		for v in [[a, n0], [b, n1], [c, n0], [b, n1], [d, n1], [c, n0]]:
			st.set_normal(v[1]); st.add_vertex(v[0])
	return st.commit()


# ---------- the hammers (one model per Shoeing tier) ----------

## Tier 0 Rounding hammer, 1 Driving hammer, 2 Power nailer. The striking face (the nailer's nose)
## sits exactly at the origin, under the mouse; the swing pivots at the hand.
static func hammer() -> Node3D:
	if blender: return _hammer_blender()
	return _hammer_code()

## The Blender hammers. Each tier has its own pivot at its hand, so the tap swings about the hand.
## In the Blender files the head runs up +Z from the face and the handle along +Y (Godot: +Y and
## -Z); the nailer fires along -Y (Godot +Z) with its grip hanging down -Z (Godot -Y).
static func _hammer_blender() -> Node3D:
	var root := Node3D.new()
	root.set_meta("swing_axis", Kit.strike_face())            # toward you: the side-on view
	root.set_meta("swing", 0.0)
	root.set_meta("bodies", [])
	root.set_meta("tier", 0)
	root.visible = false
	ActSwap.add(root, func(act: int):
		for old in root.get_meta("bodies"): old.queue_free()
		var pivots := []
		for spec in HAMMERS[act - 1]:
			# hammers: head up the model's Y, handle down its -Z; nailers: grip down its -Y
			var b := Kit.posed_strike(spec.face, spec.scale)
			var h: Vector3 = spec.hand
			var hand := b * (Vector3(h.x, h.z, -h.y) * 0.01)   # Blender cm -> Godot metres, then into the hand
			var pivot := Node3D.new()
			pivot.position = hand
			root.add_child(pivot)
			var m: Node3D = load(spec.file).instantiate()
			m.basis = b
			m.position = -hand
			pivot.add_child(m)
			pivots.append(pivot)
			Kit.as_hand_tool(pivot)
			_glow(m, spec)
		root.set_meta("pivots", pivots)
		root.set_meta("bodies", pivots)
		set_hammer_tier(root, root.get_meta("tier"))
		anim_hammer(root, 0.0))
	return root

## The code-built hammers, built so the striking face sits exactly at the origin (the mouse) and
## points into the shoe; the swing pivots at the hand, at the end of the handle. (demo: hammerTool)
## Tier 0 Farrier's hammer (wooden handle), 1 Driving hammer (bigger, black handle), 2 Power nailer.
static func _hammer_code() -> Node3D:
	var root := Node3D.new()
	var D := Vector3(0.35, 0.3, 1).normalized()                 # head axis: from the face back toward the camera
	var Hd := Vector3(1, -0.75, 0)
	Hd = (Hd - D * Hd.dot(D)).normalized()                      # handle runs down and to the right
	var Yd := D.cross(Hd)
	var Q := Basis(Hd, Yd, D)
	var HAND := Vector3(0.29, 0, 0.05)
	var pivot := Node3D.new()
	pivot.position = Q * HAND
	root.add_child(pivot)
	# the demo turns the swing by changing the pivot's "y" Euler angle (three.js order X, Y, Z),
	# so keep Q's other two angles and rebuild the turn from them each frame (see anim_hammer)
	var e := _euler_xyz(Q)
	root.set_meta("ex", e.x); root.set_meta("ez", e.z)
	root.set_meta("pivot", pivot)
	root.set_meta("swing", 0.0)
	var bodies := []
	for tier in 3:
		var body := Node3D.new()
		body.position = -HAND
		pivot.add_child(body)
		_hammer_body(body, tier)
		bodies.append(body)
	root.set_meta("bodies", bodies)
	set_hammer_tier(root, 0)
	anim_hammer(root, 0.0)
	root.visible = false
	Kit.as_hand_tool(root)
	return root

static func _hammer_body(body: Node3D, tier: int) -> void:
	var steel := Kit.steel()
	if tier < 2:
		var big := 1.25 if tier == 1 else 1.0
		var wood: StandardMaterial3D
		if tier == 1:
			wood = Kit.mat(Color("2a2a2a"), 0.6)
		else:
			wood = Kit.mat(Color("c9a070"), 0.9, 0.0, Kit.wood_tex())
			wood.uv1_scale = Vector3(0.3, 1, 1)
		Kit.box(body, Vector3(0.034, 0.034, 0.095) * big, steel, Vector3(0, 0, 0.0575 * big))                                   # head
		Kit.cyl(body, 0.02 * big, 0.02 * big, 0.014, 12, steel, Vector3(0, 0, 0.007), Vector3(PI / 2, 0, 0))                    # face
		Kit.box(body, Vector3(0.024, 0.04, 0.03) * big, steel, Vector3(0, 0, 0.115 * big))                                     # peen
		Kit.cyl(body, 0.011 * big, 0.014 * big, 0.28, 8, wood, Vector3(0.155, 0, 0.05), Vector3(0, 0, PI / 2))                 # handle
		Kit.cyl(body, 0.016 * big, 0.016 * big, 0.03, 8, steel, Vector3(0.03, 0, 0.05), Vector3(0, 0, PI / 2))                  # collar where it meets the head
	else:
		# power nailer: an orange body with a steel nose pressed to the shoe and a grip toward your hand
		var paint := Kit.mat(Color("d9822b"), 0.45)
		var black := Kit.mat(Color("262626"), 0.65)
		Kit.cyl(body, 0.012, 0.016, 0.03, 10, steel, Vector3(0, 0, 0.015), Vector3(PI / 2, 0, 0))     # nose
		Kit.box(body, Vector3(0.06, 0.07, 0.1), paint, Vector3(0, 0, 0.08))                           # shell
		Kit.box(body, Vector3(0.062, 0.012, 0.06), black, Vector3(0, 0.03, 0.09))                     # a dark stripe across the top
		Kit.box(body, Vector3(0.02, 0.1, 0.03), black, Vector3(0, -0.06, 0.05))                       # magazine
		Kit.cyl(body, 0.016, 0.018, 0.2, 10, black, Vector3(0.16, 0, 0.08), Vector3(0, 0, PI / 2))    # grip

## Show the model for the hammer tier you own (demo: syncHammerModel)
static func set_hammer_tier(ham: Node3D, tier: int) -> void:
	var bodies: Array = ham.get_meta("bodies")
	ham.set_meta("tier", tier)
	for i in bodies.size(): bodies[i].visible = i == mini(tier, bodies.size() - 1)

## Resting a little raised; a tap brings the face down onto the nail, then it lifts back (demo: animHammer)
static func anim_hammer(ham: Node3D, dt: float) -> void:
	var swing: float = maxf(0.0, ham.get_meta("swing") - dt)
	ham.set_meta("swing", swing)
	var REST := 0.22
	var t := 1.0 - swing / 0.16 if swing > 0 else 1.0
	var ry := REST * (1.0 - t / 0.3) if t < 0.3 else REST * minf(1.0, (t - 0.3) / 0.7)
	if ham.has_meta("swing_axis"):      # the Blender hammers: lifted about the hand, across the plate
		var axis: Vector3 = ham.get_meta("swing_axis")
		for p in ham.get_meta("pivots"): p.basis = Basis(axis, -ry)
		return
	var pivot: Node3D = ham.get_meta("pivot")
	pivot.basis = Basis(Vector3.RIGHT, ham.get_meta("ex")) * Basis(Vector3.UP, ry) * Basis(Vector3.BACK, ham.get_meta("ez"))

## A rotation's Euler angles in three.js "XYZ" order (Matrix = Rx * Ry * Rz)
static func _euler_xyz(b: Basis) -> Vector3:
	# row r, column c of the matrix is b[c][r] (Godot stores columns)
	var m13 := b.z.x; var m23 := b.z.y; var m33 := b.z.z; var m12 := b.y.x; var m11 := b.x.x
	var m32 := b.y.z; var m22 := b.y.y
	var y := asin(clampf(m13, -1, 1))
	if absf(m13) < 0.9999999:
		return Vector3(atan2(-m23, m33), y, atan2(-m12, m11))
	return Vector3(atan2(m32, m22), y, 0.0)
