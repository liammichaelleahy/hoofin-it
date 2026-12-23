extends Node3D
## What holds the hoof up in the barn. Liam (Dec 13): the legs "shouldn't just be hanging in the air".
## Versions to compare side by side (L in the barn flips through them, or start with -- --legs=b):
##   A: nothing, the hoof floats as before (the default until Liam picks)
##   B: the farrier's knees: you hold the hoof between your knees, in a leather farrier's apron,
##      seen from your own eyes looking down at the sole (how farriers hold a front foot to work on it)
##   C: a modern hoof stand: a tripod base, a post that slides up and down with a clamp knob, and a
##      rubber-covered cradle the hoof sits in (like the HoofJack and Tough-1 stands)
##   D: an old blacksmith-made tripod stand: three forged iron legs and a leather-lined cup on top
##   E: the farrier's legs again, rebuilt in Blender from photos (blender/farrier_legs/, Dec 14) after Liam
##      found B's knees "weird nubs": the hips are up past the heels, the thighs come down either side of
##      the hoof in stiff leather apron panels, knees just past the toe, with a knee pad and a knife pocket
## Shift+L (or -- --leg-detail=2) flips the animal's leg itself to the more detailed version (hoof.gd).
##
## Everything is built in the hoof's own space (x across, +y toward the toe, which is the bottom of
## the screen, +z out of the sole toward you), and this node follows the hoof's place but not its
## size, because the farrier's knees and the stand are the same size whatever the animal: only the
## gap between the knees and the cradle grow with the hoof. Nothing here touches the hoof itself,
## and it all sits behind the sole, so it never covers what you're working on.
## Self-test: -- --full --legs-test  shoots the versions on a few animals (user://legs_<v>_<id>.png).

const Shapes := preload("res://scripts/barn/shapes.gd")
const Tex := preload("res://scripts/barn/tex.gd")
const HoofScript := preload("res://scripts/hoof.gd")

const LOOKS := ["A · floating", "B · farrier's knees", "C · hoof stand", "D · iron tripod", "E · farrier's legs", "F · cast-iron stand"]
const LEGS_GLB := "res://models/farrier_legs_painted.glb"
const STAND_GLB := "res://models/hoof_stand.glb"
const Pix := preload("res://scripts/look/pix.gd")
const KNIFE_GLB := "res://models/hoof_knife.glb"
const GLB_SCALE := 6.25        # the models are in metres at real size; 1 hoof unit is 16 cm
const LEGS_HW := 0.389         # the half width the legs were built to grip (the horse's hoof, wall included)
const LETTERS := "abcdef"
const REST_ROT := Vector3(0.22, -0.12, PI)  # how barn.gd turns the hoof (hoof.gd TURN puts the heels up)
const FLOOR_Y := -1.05                      # the barn floor's height (barn_set.gd _room)
const SOLE_Z := 0.276                       # how far the sole sits out from the back of the wall (hoof.gd z0)

static var look := 5           # F, the cast-iron stand; which version shows; kept when you leave the barn and come back

var barn: Node3D
var built_for := []           # [look, hoof size, cloven] the parts were last built for
var parts: Node3D
var hw := 0.4                 # the hoof's half width, wall included, at this animal's size (_measure)
var toe := 0.4                # how far its toe (or toes) reach from the middle


func _ready() -> void:
	barn = get_parent().get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--legs="):
			look = clampi(LETTERS.find(a.trim_prefix("--legs=").to_lower()), 0, LOOKS.size() - 1)
		if a.begins_with("--leg-detail="): HoofScript.leg_detail = clampi(int(a.trim_prefix("--leg-detail=")), 1, 3)
	if "--legs-test" in OS.get_cmdline_user_args(): _legs_test.call_deferred()
	if "--legs-check" in OS.get_cmdline_user_args(): _legs_check.call_deferred()

## L flips through the versions of what holds the hoof; Shift+L flips the animal's leg between the
## painted ones and the two older versions (hoof.gd leg_detail)
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	if e.keycode != KEY_L or Game.scene != "barn": return
	if e.shift_pressed:
		HoofScript.leg_detail = HoofScript.leg_detail % 3 + 1
		barn.hoof.set_horse()
		Game.toast.emit("Legs: " + ["1 · the old ones", "2 · old, more detail", "3 · painted"][HoofScript.leg_detail - 1])
	else:
		set_look((look + 1) % LOOKS.size())
		Game.toast.emit("Holding the hoof: " + LOOKS[look])
	get_viewport().set_input_as_handled()

func set_look(n: int) -> void:
	look = n
	_rebuild()

## Every frame: follow the hoof as it swings away and back between hooves (but not its gentle
## sway, so the stand stays upright), and rebuild if the animal's size changed
func _process(_dt: float) -> void:
	var hoof: Node3D = barn.hoof
	if [look, hoof.scale.x, hoof.cloven] != built_for: _rebuild()
	transform = Transform3D(Basis.from_euler(REST_ROT, EULER_ORDER_XYZ), hoof.position)

func _rebuild() -> void:
	var s: float = barn.hoof.scale.x
	built_for = [look, s, barn.hoof.cloven]
	_measure(s)
	if parts: parts.queue_free()
	parts = Node3D.new()
	parts.name = "Parts"
	add_child(parts)
	match look:
		1: _build_knees(s)
		2: _build_stand(s)
		3: _build_tripod(s)
		4: _build_legs_blender()
		5: _build_stand_painted(s)


## How wide the hoof is and how far its toe reaches, from its real outline (one claw or two),
## so the knees and cradles fit the goat's little claws and the moose's big splayed ones alike
func _measure(s: float) -> void:
	var hoof: Node3D = barn.hoof
	hw = 0.0; toe = 0.0
	for claw in hoof.claws:
		for p in hoof.outline(claw.outer, 6):
			var q: Vector2 = hoof.T(p.x, p.y)
			hw = maxf(hw, absf(q.x)); toe = maxf(toe, q.y)
	hw = (hw + 0.008) * s; toe = (toe + 0.008) * s       # the wall's rounded edge bulges out a touch


# ---------- B: the farrier's knees ----------

## Your two legs in a leather farrier's apron, knees pressed in against each side of the hoof.
## The thighs come up toward you and off the bottom corners of the screen (you're bent over the
## hoof), and the shins drop away below the knees. Real farriers' aprons are split chaps of
## thick leather with a padded knee, strapped round each thigh and ending a hand below the knee.
func _build_knees(s: float) -> void:
	var leather := Shapes.mat(Color.WHITE, 0.8, 0.0, _leather_tex(Color("553521")), Vector2(3, 6))
	var pad_m := Shapes.mat(Color.WHITE, 0.85, 0.0, _leather_tex(Color("86603c")), Vector2(2, 2))
	var stitch := Shapes.mat(Color("e6d2a8"), 0.9)
	var strap_m := Shapes.mat(Color("2e1c12"), 0.7)
	var brass := Shapes.mat(Color("c8a046"), 0.35, 0.35)
	var denim := Shapes.mat(Color("4a5a78"), 0.95, 0.0, _denim_tex(), Vector2(2, 2))
	for side in [1, -1]:
		var knee := Vector3(side * (hw + 0.25), 0.22 * s, SOLE_Z * s - 0.5)   # kept behind the sole
		var hip := knee + Vector3(side * 0.55, 1.55, 1.6)
		var foot := knee + Vector3(side * 0.12, 0.45, -2.6)
		var up := (hip - knee).normalized()
		var dn := (foot - knee).normalized()
		var front := -(up + dn).normalized()           # the way the kneecap faces
		var outward := Vector3(side, 0, 0)
		# the thigh in its chap, swelling toward the hip
		_rod(parts, knee, hip, 0.34, 0.6, leather, 14)
		# the knee: a rounded joint, with the apron's paler leather pad over the kneecap, stitched round
		_blob(parts, knee, Vector3(0.36, 0.36, 0.36), leather)
		_blob(parts, knee + front * 0.24, Vector3(0.25, 0.17, 0.25), pad_m, front).name = "KneePad"
		var seam := Shapes.add(parts, Shapes.ring(0.255, 0.008, 4, 24), stitch, knee + front * 0.255)
		seam.basis = _along(front) * Basis(Vector3.RIGHT, PI / 2)   # the ring's flat side across the kneecap
		# the shin in jeans, dropping away under the knee, and the apron's hem a hand below the knee
		_rod(parts, knee, foot, 0.29, 0.22, denim, 12)
		_rod(parts, knee + dn * 0.1, knee + dn * 0.55, 0.375, 0.4, leather, 14)
		# the strap round the thigh with its brass buckle on the outside
		var at := knee + up * 0.8
		var r := lerpf(0.34, 0.6, 0.8 / knee.distance_to(hip)) + 0.012
		_rod(parts, at - up * 0.07, at + up * 0.07, r, r, strap_m, 14)
		var bk := Shapes.add(parts, Shapes.box(Vector3(0.16, 0.2, 0.06)), brass, at + outward * r)
		bk.basis = Basis(outward.cross(up), up, outward).orthonormalized()


# ---------- E: the farrier's legs, from Blender ----------

## The Blender model (blender/farrier_legs/): each leg (leg_r on the hoof's +X, leg_l on -X) is its own
## piece, swung out from its hip so the panels grip a bigger hoof (Liam wanted the thighs to meet at a
## crotch, so the hips stay put and the seat of the jeans, seat_c, doesn't move). The
## picture on it is painted by blender/farrier_legs/painted.py; the game's hoof knife goes in the pocket
func _build_legs_blender() -> void:
	if not ResourceLoader.exists(LEGS_GLB): return
	var n: Node3D = load(LEGS_GLB).instantiate()
	n.name = "FarrierLegs"
	n.basis = Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)).scaled(Vector3.ONE * GLB_SCALE)
	parts.add_child(n)
	Pix.paint_model(n, 9.0, {"rough": 0.9})
	var grow := hw - LEGS_HW
	for side in ["r", "l"]:
		var leg := n.find_child("leg_" + side, true, false) as Node3D
		var grip := n.find_child("grip_" + side, true, false) as Node3D
		if leg and grip and absf(grow) > 0.0001:
			# in the glb's own space (metres): the leg's origin is the hip, grip is where the panel meets
			# the hoof's widest point. Turn the leg about the hip so that point moves sideways by grow
			var v := grip.position
			var dx := (grow if side == "r" else -grow) / GLB_SCALE
			var axis := v.cross(Vector3.RIGHT).normalized()
			var turn := Basis(axis, asin(clampf(dx / v.length(), -0.5, 0.5)))
			if signf((turn * v).x - v.x) != signf(dx): turn = turn.inverse()
			leg.basis = turn * leg.basis
	var sock := n.find_child("knife_socket_l", true, false) as Node3D
	if sock and ResourceLoader.exists(KNIFE_GLB):
		var knife: Node3D = load(KNIFE_GLB).instantiate()
		Pix.paint_model(knife, 6.0)
		sock.add_child(knife)


# ---------- F: the painted cast-iron stand ----------

## blender/hoof_stand/, after Liam's photo of a Clydesdale's hoof on one (clyde_held_up_shod.png): a steel
## cradle with leather grips, sized to the hoof, on a post that slides in a worn green column. The column
## stands straight down from the cradle to its foot on the floor
func _build_stand_painted(s: float) -> void:
	if not ResourceLoader.exists(STAND_GLB): return
	var n: Node3D = load(STAND_GLB).instantiate()
	n.name = "HoofStand"
	parts.add_child(n)
	Pix.paint_model(n, 9.0, {"rough": 0.7, "spec": 0.4})
	var cm := 1.0 / 16.0
	var turn := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)).scaled(Vector3.ONE * GLB_SCALE)
	var k := Vector3(hw / LEGS_HW, maxf(hw / LEGS_HW, toe / 0.395), s)      # the cradle grows with the hoof
	var cradle := n.find_child("cradle", true, false) as Node3D
	cradle.transform = Transform3D(Basis.from_scale(k) * turn, Vector3.ZERO)
	var down := basis_inv() * Vector3.DOWN
	var joint := Vector3(0, 9.6 * k.y, 1.8 * k.z) * cm
	var x := down.cross(Vector3.BACK).normalized()
	var up_right := Basis(x, down, x.cross(down))           # the column's own +Y runs down to the floor
	(n.find_child("column", true, false) as Node3D).transform = Transform3D(up_right * turn, joint)
	(n.find_child("foot", true, false) as Node3D).transform = Transform3D(up_right * turn, _to_floor(joint))


# ---------- C: the modern hoof stand ----------

## A HoofJack-style stand: a black rubber cradle hugging the toe end of the hoof, on a red post that
## goes down to a tripod base on the floor, with a steel collar and a clamp knob where the post's
## height is set. The cradle sits behind the sole, round the outside of the wall.
func _build_stand(s: float) -> void:
	var rubber := Shapes.mat(Color("26221f"), 0.75)
	rubber.cull_mode = BaseMaterial3D.CULL_DISABLED
	var paint := Shapes.mat(Color("a8322a"), 0.45, 0.1)
	var steel := Shapes.steel(Color("7d8288"))
	var black := Shapes.mat(Color("1c1a18"), 0.6)
	# the cradle: a wide curved strap round the toe half of the hoof, and its rolled rubber lips
	var r := maxf(hw, toe) + 0.05
	var z0 := -0.04 * s; var z1 := SOLE_Z * s * 0.85
	var strap := Shapes.add(parts, Shapes.tube_part(r, z1 - z0, 18, PI - PI * 0.62, PI * 1.24), rubber, Vector3(0, 0, (z0 + z1) / 2))
	strap.rotation = Vector3(PI / 2, 0, 0)          # its axis along the hoof's depth, the gap toward the heels
	for z in [z0, z1]:
		var lip := Shapes.add(parts, Shapes.ring(r, 0.035, 6, 18, PI * 1.24), rubber, Vector3(0, 0, z))
		lip.rotation.z = PI / 2 - PI * 0.62
	# under the cradle: a short stem down into the collar, then the post to the floor
	var down := basis_inv() * Vector3.DOWN
	var top := Vector3(0, r + 0.02, (z0 + z1) / 2)
	var col := top + down * 0.16
	_rod(parts, top, col, 0.05, 0.05, steel, 10)
	_rod(parts, col, col + down * 0.16, 0.085, 0.085, steel, 12)
	var knob_dir := basis_inv() * Vector3(0.7, 0, 0.7).normalized()
	_rod(parts, col + down * 0.08, col + down * 0.08 + knob_dir * 0.2, 0.02, 0.02, steel, 6)
	_rod(parts, col + down * 0.08 + knob_dir * 0.2 - down * 0.07, col + down * 0.08 + knob_dir * 0.2 + down * 0.07, 0.035, 0.035, black, 8)
	var foot := _to_floor(col)
	_rod(parts, col + down * 0.14, foot - down * 0.12, 0.07, 0.075, paint, 12)
	# the tripod base: three legs out from the bottom of the post, rubber feet on the floor
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2
		var out := basis_inv() * Vector3(cos(a), 0, sin(a))
		var end := foot + out * 0.85
		_rod(parts, foot - down * 0.12, end, 0.05, 0.04, paint, 8)
		_blob(parts, end, Vector3(0.07, 0.04, 0.07), black)


# ---------- D: the blacksmith's iron tripod ----------

## An old forged stand: a small leather-lined cup under the toe, on three square iron legs that
## splay out to the floor, tied by a ring halfway down
func _build_tripod(s: float) -> void:
	var iron := Shapes.mat(Color("3a3532"), 0.55, 0.3)
	iron.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hide := Shapes.mat(Color.WHITE, 0.85, 0.0, _leather_tex(Color("6e4428")), Vector2(1, 1))
	hide.cull_mode = BaseMaterial3D.CULL_DISABLED
	var down := basis_inv() * Vector3.DOWN
	# the cup: a curved band of iron round the toe, just outside the wall, lined with leather
	var r := maxf(hw, toe) + 0.08
	var c := Vector3(0, 0, SOLE_Z * s * 0.45)
	var wide := SOLE_Z * s * 0.75
	var band := Shapes.add(parts, Shapes.tube_part(r + 0.012, wide, 16, PI - PI * 0.3, PI * 0.6), iron, c)
	band.rotation = Vector3(PI / 2, 0, 0)
	var lining := Shapes.add(parts, Shapes.tube_part(r, wide + 0.02, 16, PI - PI * 0.32, PI * 0.64), hide, c)
	lining.rotation = Vector3(PI / 2, 0, 0)
	for z in [-wide / 2, wide / 2]:                   # a round iron rod along each edge of the band
		var rim := Shapes.add(parts, Shapes.ring(r + 0.012, 0.026, 6, 16, PI * 0.6), iron, c + Vector3(0, 0, z))
		rim.rotation.z = PI / 2 - PI * 0.3
	for k in [-1, 1]:                                 # rolled ends on the band, like a smith would finish it
		var a: float = PI / 2 + k * PI * 0.3
		_blob(parts, c + Vector3(cos(a), sin(a), 0) * (r + 0.012), Vector3(0.03, wide * 0.5, 0.03), iron, Vector3(0, 0, 1))
	# the legs meet under the cup and splay out to the floor; square bars, like a smith would forge
	var hub := c + Vector3(0, r, 0) + down * 0.12
	_rod(parts, c + Vector3(0, r, 0), hub, 0.035, 0.035, iron, 4)
	var foot := _to_floor(hub)
	var span := foot.distance_to(hub)
	var ring_pts := []
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2
		var out := basis_inv() * Vector3(cos(a), 0, sin(a))
		var end := foot + out * span * 0.55
		_rod(parts, hub, end, 0.028, 0.03, iron, 4)
		_blob(parts, end, Vector3(0.055, 0.03, 0.055), iron)
		ring_pts.append(hub.lerp(end, 0.5))
	for k in 3:                                       # the ring tying the legs together halfway down
		_rod(parts, ring_pts[k], ring_pts[(k + 1) % 3], 0.014, 0.014, iron, 4)


# ---------- helpers ----------

## The hoof-space-to-world turn, undone: for directions like straight down
func basis_inv() -> Basis:
	return Basis.from_euler(REST_ROT, EULER_ORDER_XYZ).inverse()

## Straight down from p (hoof space) to the barn floor
func _to_floor(p: Vector3) -> Vector3:
	var b := Basis.from_euler(REST_ROT, EULER_ORDER_XYZ)
	var drop: float = (b * p).y - FLOOR_Y
	return p + basis_inv() * Vector3.DOWN * drop

## A round rod from a to b, radius ra at a and rb at b
func _rod(parent: Node3D, a: Vector3, b: Vector3, ra: float, rb: float, m: Material, segs := 10) -> MeshInstance3D:
	var d := b - a
	var mi := Shapes.add(parent, Shapes.cyl(rb, ra, d.length(), segs, true), m, (a + b) / 2)
	mi.basis = _along(d.normalized())
	return mi

## A squashed ball at p with half sizes size; its local y points along dir
func _blob(parent: Node3D, p: Vector3, size: Vector3, m: Material, dir := Vector3.UP) -> MeshInstance3D:
	var mi := Shapes.add(parent, Shapes.sphere(1.0, 14, 9), m, p)
	mi.basis = _along(dir.normalized()) * Basis.from_scale(size)
	return mi

## A turn that points +y along dir
static func _along(dir: Vector3) -> Basis:
	var x := dir.cross(Vector3.BACK if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, dir, x.cross(dir))

## Leather in its own colour: mottling, a few creases and scuffs. Painted in colour with the
## material left white, so its shades stay true
static func _leather_tex(base: Color) -> Texture2D:
	var p := Tex.Painter.new(128, 128, base, true)
	p.speckle(1200, [base.lightened(0.18).to_html(), base.darkened(0.25).to_html(), base.lightened(0.08).to_html()], 2, 6, 0.1, 0.3)
	for i in 14:
		var x := randf_range(0, 128); var y := randf_range(0, 128); var a := randf_range(0, PI)
		p.stroke(PackedVector2Array([Vector2(x, y), Vector2(x + cos(a) * 18, y + sin(a) * 6)]), 1.0, base.darkened(0.45), 0.4)
	return p.texture()

## Denim: fine diagonal twill
static func _denim_tex() -> Texture2D:
	var p := Tex.Painter.new(64, 64, Color("c8c8c8"), true)
	for i in range(-64, 64, 3):
		p.stroke(PackedVector2Array([Vector2(i, 0), Vector2(i + 64, 64)]), 1.0, Color(1, 1, 1), 0.3)
	p.speckle(300, ["ffffff", "808080"], 1, 2, 0.1, 0.3)
	return p.texture()


# ---------- self-test ----------

## Run with:  Godot --path godot -- --full --legs-test
## Each version on a spread of animals, small to big, with the UI hidden, to user://legs_<v>_<id>.png:
## <v> is the holder's letter and the leg detail's number, so b2 is the knees with the detailed legs.
## Pick which with --legs-ids=goat,moose and --legs-looks=a1,b2 (--legs-ui keeps the UI showing,
## --legs-tools adds the tools-in-hand shots). Also one contact sheet of them all,
## a row per animal and a column per version (user://legs_sheet.png).
func _legs_test() -> void:
	var ids := ["goat", "quarter", "clyde", "moose", "centaur", "satyr", "minotaur", "cow"]
	var looks := ["a1", "a2", "b2", "c2", "d2"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--legs-ids="): ids = Array(a.trim_prefix("--legs-ids=").split(","))
		if a.begins_with("--legs-looks="): looks = Array(a.trim_prefix("--legs-looks=").split(","))
	for a in Game.ANIMALS: Game.animals_met[a.breed] = 0     # met them all: no arrival badges
	await get_tree().create_timer(0.8).timeout
	# the keys: L steps to the next holder, Shift+L flips the leg detail (and back again)
	var fails := 0
	var was := look
	var key := InputEventKey.new(); key.keycode = KEY_L; key.pressed = true
	_unhandled_key_input(key)
	if look != (was + 1) % LOOKS.size(): fails += 1; print("FAIL L: look went %d -> %d" % [was, look])
	key.shift_pressed = true
	var det: int = HoofScript.leg_detail
	_unhandled_key_input(key)
	if HoofScript.leg_detail == det: fails += 1; print("FAIL Shift+L: leg detail stayed ", det)
	for i in 2: _unhandled_key_input(key)
	if HoofScript.leg_detail != det: fails += 1; print("FAIL Shift+L: leg detail didn't come back")
	set_look(was)
	# nothing here may move the hoof: it must be where barn.gd put it
	if barn.hoof.rotation.x != REST_ROT.x or barn.hoof.position != Vector3.ZERO:
		fails += 1; print("FAIL the hoof moved: ", barn.hoof.position, barn.hoof.rotation)
	print("LEGS KEYS: %d failed" % fails)
	if "--legs-tools" in OS.get_cmdline_user_args(): await _tools_test()
	var cell := Vector2i(640, 360)
	var sheet := Image.create(cell.x * looks.size(), cell.y * ids.size(), false, Image.FORMAT_RGBA8)
	var row := 0
	for id in ids:
		Game.horse = Game.animal_index(id)
		barn.hoof.set_horse()
		seed(1234)
		barn.new_hoof()
		get_tree().current_scene.get_node("UI").visible = "--legs-ui" in OS.get_cmdline_user_args()   # --legs-ui keeps the cards
		for col in looks.size():
			var v: String = looks[col]
			HoofScript.leg_detail = int(v[1])
			barn.hoof.set_horse()
			set_look(LETTERS.find(v[0]))
			await get_tree().create_timer(0.35).timeout
			barn._shot("legs_%s_%s" % [v, id])
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(col * cell.x, row * cell.y))
		row += 1
	sheet.save_png("user://legs_sheet.png")
	print("LEGS TEST DONE")
	get_tree().quit()

## With --legs-tools: on the Quarter Horse, each holder with the pick mid-scrape and the nippers on
## the wall at the side, where the knees and cradles are closest (user://legs_tool_<pick|trim>_<v>.png)
func _tools_test() -> void:
	Game.horse = Game.animal_index("quarter")
	barn.hoof.set_horse()
	barn.new_hoof()
	get_tree().current_scene.get_node("UI").visible = false
	barn._start_phase("pick")
	for pass_n in 2:
		await barn._drag(barn._screen(60, 150 + 30 * pass_n), barn._screen(240, 150 + 30 * pass_n), 30)
	for n in LOOKS.size():
		set_look(n)
		barn._move(barn._screen(40, 170))
		await get_tree().create_timer(0.3).timeout
		barn.pick.visible = true
		await get_tree().process_frame
		barn._shot("legs_tool_pick_%s" % LETTERS[n])
	barn.phases.shoeOff.reset()
	barn._start_phase("trim")
	await get_tree().create_timer(0.3).timeout
	for n in LOOKS.size():
		set_look(n)
		barn._wipe_hover(barn._screen(262, 170))
		await get_tree().create_timer(0.3).timeout
		barn.phases.trim.tool().visible = true
		await get_tree().process_frame
		barn._shot("legs_tool_trim_%s" % LETTERS[n])

## Run with:  Godot --headless --path godot -- --full --legs-check   (no window needed)
## Every animal with every holder and both legs: builds them all, and checks no part of a holder
## comes out in front of the sole inside the hoof's outline, where it would cover the work
func _legs_check() -> void:
	await get_tree().create_timer(0.5).timeout
	var fails := 0
	var checked := 0
	for a in Game.ANIMALS:
		Game.horse = Game.animal_index(a.id)
		for det in [1, 2, 3]:
			HoofScript.leg_detail = det
			barn.hoof.set_horse()
			for n in LOOKS.size():
				set_look(n)
				var s: float = barn.hoof.scale.x
				for mi in parts.find_children("*", "MeshInstance3D", true, false):
					var to_hoof: Transform3D = parts.global_transform.affine_inverse() * mi.global_transform
					for surf in mi.mesh.get_surface_count():
						for v in mi.mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]:
							var q: Vector3 = to_hoof * v
							checked += 1
							if q.z > SOLE_Z * s + 0.005 and absf(q.x) < hw - 0.02 and absf(q.y) < toe - 0.02:
								fails += 1
								if fails < 10: print("FAIL %s %s: %s covers the sole at %s" % [a.id, LOOKS[n], mi.name, q])
	set_look(0)
	HoofScript.leg_detail = 3
	print("LEGS CHECK: %d points checked, %d failed" % [checked, fails])
	get_tree().quit()
