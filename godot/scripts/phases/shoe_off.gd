extends Node3D
## Barn phase: ShoeOff. Each hoof arrives wearing a rusty old shoe. Grab it at either glowing heel
## with the nippers and peel it off heel to toe in one pull. Each nail holds the shoe until you pull
## a little past it, then pops out. Once the peel reaches the other heel, the shoe flies off.
## The ox's two-piece shoe (Liam, Dec 13) comes off one half at a time: peel one claw's half-shoe
## and it flies off, then the other half's heels glow.
##
## Ports the demo's setupOldShoe, shoeOffHint, handleShoeOff, peelShoe, popNail, releaseNail,
## updatePeel (glow part; the bending is in scripts/shoes/shoe.gd) and shoeComesOff.
## (The demo's "prep" upgrades that pulled nails or shoes ahead were cut: you always peel.)
##
## Version B (Dec 13, from Liam's reference videos; A, the peel, stays the default): pull the
## nails, then pop the shoe, the way a farrier does it. Grab each nail head with the pull-offs
## (shoes/pulloffs.gd) and tug: the nail leans and wiggles after your hand, then gives with a tink
## and stands half out of the shoe, which jumps and settles a little askew. Once every nail is
## loose, a glow at a heel says the shoe is ready: grab it anywhere and pull, it strains and
## trembles, then pops off with a bang and flies to the bucket, nails and all.
## Switch: O in the barn, or start with  -- --shoeoff=b.  Self-test:  -- --full --shoeoff-test
##
## Phase contract (barn.gd drives this):
## - barn: the Barn node (set before begin). barn.hoof is the hoof (hoof.gd), barn.cam the camera.
## - reset(): a new hoof arrived; clear anything this phase left on the hoof.
## - begin(): this phase starts now.
## - on_input(e): mouse events while this phase is active (InputEventMouseButton / InputEventMouseMotion).
## - When done, call barn.next_phase().

const Kit := preload("res://scripts/shoes/kit.gd")
const Tools := preload("res://scripts/shoes/tools.gd")
const Rim := preload("res://scripts/shoes/rim.gd")
const Fx := preload("res://scripts/shoes/fx.gd")
const ShoeScript := preload("res://scripts/shoes/shoe.gd")
const Pulloffs := preload("res://scripts/shoes/pulloffs.gd")

## Which version: 0 = A, peel from a heel (the default); 1 = B, pull the nails, then pop the shoe
static var look := 0
const LOOKS := ["A · peel", "B · pull the nails"]
## Version B's feel. Pixels are on a 720-tall window and grow with a bigger one (_px), so it
## takes the same hand movement on every animal and screen.
## Effort: six tugs of 70 px plus one pull of 110 px, about 6 seconds a hoof like the peel
## (balance.gd SECS.shoe_off).
const B_REACH := 40.0         # how close the mouse has to be to grab a nail or the loose shoe
const B_NAIL_NEED := 70.0     # how far you tug a nail before it gives
const B_POP_NEED := 110.0     # how far you pull the loose shoe before it pops off
const B_NAIL_OUT := 0.03      # how far a loosened nail stands out of the shoe (its shank is 0.05 long)
const B_LOOSE_LIFT := 0.005   # how far the shoe lifts off the wall round each loosened nail

var barn: Node3D
var rim: Node3D
var fx: Node3D
var nippers: Node3D        # the demo pulls the shoe with the nippers too
var shoe: Node3D = null    # the old shoe (shoe.gd) being peeled, a child of the hoof
var nails := []            # its nails: {g (Node3D), base (Vector3), out (bool), idx (sample it sits at)}
var pieces := []           # every piece still on the hoof, {shoe, nails}: one, or the ox's two halves
var glows := []            # the two glowing handholds at the free ends
var fl := 0                # first sample still stuck down, from the left heel
var fr := 0                # last sample still stuck down, from the right heel
var side := 0              # 1 = pulling from the left heel, -1 = from the right, 0 = not holding on
var creak := 0             # samples peeled since the last creak
var active := false
var down := false
var shown_tier := -1       # the trimming tier the nippers model is showing
# version B
var pulloffs: Node3D       # the shoe pull-offs, in your hand instead of the nippers
var grip = null            # what the jaws hold: {nail, piece} or {piece, idx} (the final pull), or null
var grip_mouse := Vector2.ZERO   # where you grabbed it, on screen
var grip_dm := Vector2.ZERO      # how far you've pulled from there
var pull := 0.0            # 0..1 of the way to giving
var creak_at := 0.0
var bite := 0.0            # seconds the jaws stay shut after a click on nothing
var lever := 0.0           # how far the pull-offs are rocked over as you tug
var time := 0.0
var hint2 := false         # the "now the shoe" hint has had its turn on this hoof
var test_fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shoeoff="): look = 1 if a.trim_prefix("--shoeoff=").to_lower() == "b" else 0
	if "--shoeoff-test" in OS.get_cmdline_user_args(): _shoeoff_test.call_deferred()

func _wire() -> void:
	if fx != null: return
	rim = Rim.of(barn)
	fx = Fx.of(barn)
	nippers = Tools.nippers()
	barn.cam.add_child(nippers)
	pulloffs = Pulloffs.make()
	barn.cam.add_child(pulloffs)


# ---------- phase contract ----------

func reset() -> void:
	_wire()
	for pc in pieces:
		if pc.shoe.get_parent() == barn.hoof: pc.shoe.queue_free()
	pieces.clear()
	shoe = null
	nails = []; glows.clear()
	active = false
	down = false
	nippers.visible = false
	pulloffs.visible = false
	grip = null; pull = 0.0; lever = 0.0; hint2 = false

## The old shoe goes on the hoof (demo: setupOldShoe; called when the hoof arrives)
func begin() -> void:
	_wire()
	_setup_old_shoe()
	active = true
	var first: bool = Game.day == 1 and Game.hooves < 1       # how-to hints on the run's first hoof only
	if look == 1: Game.hint.emit("Tug each nail loose" if first else "")
	else: Game.hint.emit("Peel the shoe off from a glowing heel" if first else "")

func on_input(e: InputEvent) -> void:
	if look == 1:
		_b_input(e)
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		down = e.pressed
		if e.pressed: _move(e.position, true)
		else: side = 0            # let go (demo: releaseNail)
	elif e is InputEventMouseMotion:
		_move(e.position, false)


# ---------- the old shoe ----------

func _setup_old_shoe() -> void:
	var hoof: Node3D = barn.hoof
	# an old flat shoe sits level on the overgrown wall (both halves of a two-piece one at one height)
	var top := 0.0
	var np: int = ShoeScript.pieces(rim)
	for l in np:
		for n in rim.shoe_order(l): top = maxf(top, rim.h[n])
	pieces.clear()
	for l in np:
		var sh := ShoeScript.new()
		sh.position.z = hoof.z0
		hoof.add_child(sh)
		sh.build(rim, func(_n): return top - 0.004, ShoeScript.shoe_mat(Kit.shoe_tex(true, ShoeScript.nail_fracs(rim, l)), Color.WHITE, 0.8, 0.0), l)
		pieces.append({"shoe": sh, "nails": _old_nails(sh)})
	if look == 1: _b_arm()
	else: _arm(0)

## The old nails in a shoe, heads standing a little proud of it
func _old_nails(sh: Node3D) -> Array:
	var pts: PackedVector3Array = sh.pts
	var nm := Kit.steel(Color("8f7f74"), 0.6)
	var out := []
	for f in sh.nail_at:
		var i := roundi(f * (pts.size() - 1))
		var g := Node3D.new()
		Kit.cyl(g, 0.011, 0.0165, 0.016, 4, nm).basis = Basis(Vector3(0, 0, 1), PI / 4) * Basis(Vector3.RIGHT, PI / 2)   # a square head, worn round
		Kit.box(g, Vector3(0.007, 0.007, 0.05), nm, Vector3(0, 0, -0.027))                # shank
		g.position = pts[i] + Vector3(0, 0, 0.004)
		sh.add_child(g)
		out.append({"g": g, "base": g.position, "out": false, "idx": i})
	return out

## Piece i is the one to peel next
func _arm(i: int) -> void:
	shoe = pieces[i].shoe
	nails = pieces[i].nails
	fl = 0; fr = shoe.pts.size() - 1; side = 0; creak = 0
	# glowing handholds at both heels show where to grab
	glows = [Kit.glow(0.15), Kit.glow(0.15)]
	for g in glows: shoe.add_child(g)
	_place_glows()

func _place_glows() -> void:
	if glows.is_empty(): return
	glows[0].position = shoe.pts[fl] + Vector3(0, 0, 0.012)
	glows[1].position = shoe.pts[fr] + Vector3(0, 0, 0.012)


# ---------- peeling ----------

## The mouse moved or was pressed (demo: handleShoeOff)
func _move(mouse: Vector2, press: bool) -> void:
	if not active:
		nippers.visible = false
		return
	var p = Kit.plane_hit(barn, mouse)
	if p == null:
		nippers.visible = false
		return
	nippers.visible = true
	Kit.place_tool(nippers, barn.cam, p)
	if barn.done or Game.shift_done or shoe == null: return
	_peel(shoe.to_local(p), press)

## Follow the hand along the shoe from the heel you grabbed (demo: peelShoe)
func _peel(lp: Vector3, press: bool) -> void:
	var pts: PackedVector3Array = shoe.pts
	var L := pts.size()
	if press:
		var dl := Vector2(pts[fl].x - lp.x, pts[fl].y - lp.y).length()
		var dr := Vector2(pts[fr].x - lp.x, pts[fr].y - lp.y).length()
		side = (1 if dl <= dr else -1) if minf(dl, dr) < 0.1 else 0
		Sfx.play("click")
		if side == 0: return
		nippers.set_meta("snap", 0.3)
		Game.hint.emit("")
		return
	if side == 0 or not down: return
	nippers.set_meta("snap", 0.3)        # keep the jaws shut on the shoe while you pull
	var lo := fl if side == 1 else maxi(0, fr - 14)
	var hi := mini(L - 1, fl + 14) if side == 1 else fr
	var near := -1; var bd := 0.14
	for i in range(lo, hi + 1):
		var d := Vector2(pts[i].x - lp.x, pts[i].y - lp.y).length()
		if d < bd: bd = d; near = i
	if near < 0: return
	var moved := 0
	while (fl < near) if side == 1 else (fr > near):
		var idx := fl + 1 if side == 1 else fr - 1
		var nail = null
		for n in nails:
			if not n.out and n.idx == idx: nail = n
		if nail != null:
			# a nail holds the shoe until you pull a little past it, then it pops
			if absi(near - idx) < 4:
				nail.g.position.z = nail.base.z + 0.012
				nail.g.rotation.x = 0.25 * side
				break
			_pop_nail(nail)
		if side == 1: fl += 1
		else: fr -= 1
		moved += 1
	if moved == 0: return
	creak += moved
	if creak >= 7:
		creak = 0
		Sfx.play("creak", 0.4, 1.0, false, 0.0, 0.4)
	shoe.bend(fl, fr)
	_place_glows()
	if fl >= fr - 3: _comes_off()

## A nail pops out and flies off (demo: popNail)
func _pop_nail(n: Dictionary) -> void:
	n.out = true
	var g: Node3D = n.g
	var wp := g.global_position
	g.queue_free()
	fx.crumb(wp, Vector3(randf_range(-0.5, 0.5), randf_range(0.6, 1.1), randf_range(0.4, 0.8)), Kit.steel())
	Sfx.play("nailOut", 0.5)
	fx.jolt(0.05)

## The shoe comes free and goes flying off over your shoulder, bouncing on the floor
## (demo: shoeComesOff and sfx.shoeBounce)
func _comes_off() -> void:
	active = false
	down = false
	side = 0
	nippers.visible = false
	var s := shoe
	shoe = null
	for pc in pieces:
		if pc.shoe == s: pieces.erase(pc); break
	Sfx.play("shoeOff", 0.5)
	fx.jolt(0.2)
	for g in glows: g.queue_free()
	glows.clear()
	# any nails still in it scatter
	for n in nails:
		if n.out: continue
		n.out = true
		var wp: Vector3 = n.g.global_position
		n.g.queue_free()
		fx.crumb(wp, Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 1.3), randf_range(0.4, 0.9)), Kit.steel())
	_fly_to_bucket(s, false)
	# the other half of a two-piece shoe is next: its heels light up
	if not pieces.is_empty():
		_arm(0)
		active = true
		return
	# a moment later, on to the pick
	await get_tree().create_timer(0.35).timeout
	if barn.phase == "shoeOff": barn.next_phase()

## Hand the shoe over to the barn so it can fly free of the hoof, into the bucket.
## wild (version B's pop): a higher arc and a full tumble on the way.
func _fly_to_bucket(s: Node3D, wild: bool) -> void:
	var xf := s.global_transform
	s.get_parent().remove_child(s)
	barn.add_child(s)
	s.global_transform = xf
	var p0 := s.position
	var p1 := Vector3(1.97 + 0.08 * pieces.size(), -0.74, -2.2)     # just inside the bucket's rim (rim top is -0.69)
	var q0 := s.quaternion
	var q1 := Quaternion.from_euler(Vector3(-1.2, 0.5, 2.6))
	var ctrl := p0.lerp(p1, 0.5) + Vector3(0, 1.3 if wild else 0.9, 0)
	var spin := Vector3(0.3, 1.0, 0.2).normalized()
	# The hoof is shown up close, so the shoe is far wider than the bucket (0.48 across).
	# Shrink it on the way so it lands about 0.3 wide, inside the rim.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in s.pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var s0 := s.scale
	var wide := maxf(hi.x - lo.x, hi.y - lo.y) * s.global_transform.basis.get_scale().x
	var s1 := s0 * minf(1.0, 0.3 / maxf(wide, 0.001))
	var tw := s.create_tween()
	tw.tween_method(func(k: float):
		s.position = p0 * (1 - k) * (1 - k) + ctrl * 2 * (1 - k) * k + p1 * k * k
		s.quaternion = q0.slerp(q1, k) * (Quaternion(spin, k * TAU) if wild else Quaternion.IDENTITY)
		s.scale = s0.lerp(s1, k), 0.0, 1.0, 0.95 if wild else 0.85)
	tw.tween_callback(func():
		Sfx.play("shoeOff", 0.3)
		s.queue_free())


# ---------- version B: pull the nails, then pop the shoe ----------

## Every piece gets ready to pull: a small glow on each nail head (what to grab first)
func _b_arm() -> void:
	for pc in pieces:
		pc.p0 = pc.shoe.position
		pc.rot = 0.0                 # how askew it has settled as nails came loose
		pc.off = Vector3.ZERO        # how far it has shifted
		pc.kick = 0.0                # 1 right after a nail gives: the shoe jumps and settles
		pc.strain = 0.0              # 0..1 as you pull the loose shoe
		# where the final pull has hold of it: till you grab, the outside heel (where a farrier starts;
		# on the ox's half-shoes, the end the nails run from, not the one by the cleft)
		var L: int = pc.shoe.pts.size()
		pc.gi = mini(2, L - 1) if pc.shoe.nail_at[0] < 0.5 else maxi(0, L - 3)
		pc.pop_glow = null
		for n in pc.nails:
			n.loose = false
			n.rise = 0.0             # how far it's drawn out of the shoe
			n.tilt = Vector3.ZERO    # its lean once loose
			var gl := Kit.glow(0.07)
			gl.position = n.base + Vector3(0, 0, 0.012)
			pc.shoe.add_child(gl)
			n.glow = gl
	shoe = pieces[0].shoe

## Pixels grow with the window, so the reach and the pulls feel the same on any screen
func _px() -> float:
	return maxf(0.5, get_viewport().get_visible_rect().size.y / 720.0)

func _b_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		down = e.pressed
		if e.pressed: _b_move(e.position, true)
		elif grip != null: _b_let_go()
	elif e is InputEventMouseMotion:
		_b_move(e.position, false)

## The pull-offs follow the mouse, opening wide over something you can grab; or, holding on, tug
func _b_move(mouse: Vector2, press: bool) -> void:
	if not active:
		pulloffs.visible = false
		return
	if grip != null:
		if down: _b_tug(mouse)
		return
	var p = Kit.plane_hit(barn, mouse)
	if p == null:
		pulloffs.visible = false
		return
	pulloffs.visible = true
	Kit.place_tool(pulloffs, barn.cam, p)
	if barn.done or Game.shift_done: return
	var t = _b_nearest(mouse)
	if bite <= 0.0: pulloffs.set_meta("want", Pulloffs.OPEN if t != null else Pulloffs.REST)
	if not press: return
	if t == null:
		bite = 0.15                  # a bite on nothing
		Sfx.play("click")
		return
	_b_grab(t, mouse)

## What's in reach of the mouse: a tight nail, or (once every nail in it is loose) the shoe itself
func _b_nearest(mouse: Vector2):
	var cam: Camera3D = barn.cam
	var best = null
	var bd := B_REACH * _px()
	for pc in pieces:
		var tight := 0
		for n in pc.nails:
			if n.loose: continue
			tight += 1
			var d := cam.unproject_position(n.g.global_position).distance_to(mouse)
			if d < bd: bd = d; best = {"nail": n, "piece": pc}
		if tight > 0: continue
		var pts: PackedVector3Array = pc.shoe.pts
		for i in range(0, pts.size(), 2):
			var d := cam.unproject_position(pc.shoe.to_global(pts[i])).distance_to(mouse)
			if d < bd: bd = d; best = {"piece": pc, "idx": i}
	return best

func _b_grab(t: Dictionary, mouse: Vector2) -> void:
	grip = t
	grip_mouse = mouse
	grip_dm = Vector2.ZERO
	pull = 0.0; creak_at = 0.0
	if t.has("idx"): t.piece.gi = t.idx
	pulloffs.set_meta("want", Pulloffs.SHUT)
	Sfx.play("click")
	Sfx.play("nail", 0.22, 1.5)          # steel jaws closing on steel
	Game.hint.emit("")

## Holding on and pulling away: it holds, then gives. The look of it is in _b_pose.
func _b_tug(mouse: Vector2) -> void:
	var nail_tug: bool = grip.has("nail")
	grip_dm = mouse - grip_mouse
	pull = clampf(grip_dm.length() / ((B_NAIL_NEED if nail_tug else B_POP_NEED) * _px()), 0.0, 1.0)
	# the handles rock over the way you pull, as if levering it out
	lever = (1.0 if grip_dm.x - grip_dm.y >= 0.0 else -1.0) * pull * 0.3
	if pull - creak_at > 0.2:
		creak_at = pull
		if nail_tug: Sfx.play("creak", 0.2, 1.7 + pull * 0.4)
		else: Sfx.play("creak", 0.4, 0.85 + pull * 0.5)
	if pull >= 1.0:
		if nail_tug: _b_loosen(grip.nail, grip.piece)
		else: _b_pop(grip.piece)

## Let go too soon: it settles back where it was (_b_pose eases it home)
func _b_let_go() -> void:
	grip = null
	pull = 0.0; lever = 0.0
	pulloffs.set_meta("want", Pulloffs.REST)
	Sfx.play("click")

## A nail gives: it jumps half out of the shoe with a tink, and the shoe shifts
func _b_loosen(n: Dictionary, pc: Dictionary) -> void:
	grip = null
	pull = 0.0; lever = 0.0
	n.loose = true
	n.tilt = Vector3(randf_range(-0.35, 0.35), randf_range(-0.35, 0.35), randf_range(-0.6, 0.6))
	if n.glow: n.glow.queue_free(); n.glow = null
	pulloffs.set_meta("want", Pulloffs.OPEN)      # the jaws let go of it
	Sfx.play("nailOut", 0.55, 1.15)
	fx.jolt(0.07)
	# a few crumbs of the old wall come away from round the nail hole
	var wp: Vector3 = n.g.global_position
	for i in 3:
		fx.crumb(wp, Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.8), randf_range(0.3, 0.6)), Kit.trim_mat(), null, randf_range(0.5, 0.9))
	# the shoe jumps a little and settles a touch askew
	pc.kick = 1.0
	pc.rot += randf_range(-0.012, 0.012)
	pc.off += Vector3(randf_range(-0.003, 0.003), randf_range(-0.003, 0.003), 0.0)
	for m in pc.nails:
		if not m.loose: return
	# every nail in it is loose: a glow at the heel says it's ready to come off
	var gl := Kit.glow(0.17)
	gl.position = pc.shoe.pts[pc.gi] + Vector3(0, 0, 0.02)
	pc.shoe.add_child(gl)
	pc.pop_glow = gl
	Sfx.play("nail", 0.3, 0.75, false, 0.12)      # a loose, heavier clank as it drops onto the nails
	if not hint2 and Game.day == 1 and Game.hooves < 1:
		hint2 = true
		Game.hint.emit("Now pull the shoe off")

## The loose shoe pops off: a bang, a shake, a flash and a spray of crumbs, and it flies off
## nails and all
func _b_pop(pc: Dictionary) -> void:
	grip = null
	pull = 0.0; lever = 0.0
	pulloffs.set_meta("want", Pulloffs.OPEN)
	var s: Node3D = pc.shoe
	pieces.erase(pc)
	if pc.pop_glow: pc.pop_glow.queue_free()
	var at: Vector3 = s.to_global(s.pts[pc.gi])
	Sfx.play("shoeOff", 0.75, 0.9)
	Sfx.play("nailOut", 0.45, 0.8, false, 0.04)
	fx.jolt(0.3)
	_puff(at)
	for i in 7:
		var j := s.to_global(s.pts[randi() % s.pts.size()])
		fx.crumb(j, Vector3(randf_range(-0.7, 0.7), randf_range(0.4, 1.1), randf_range(0.4, 0.9)), Kit.trim_mat(), null, randf_range(0.6, 1.2))
	_fly_to_bucket(s, true)
	if not pieces.is_empty():
		shoe = pieces[0].shoe        # the other half of a two-piece shoe is still on
		return
	shoe = null
	active = false
	down = false
	await get_tree().create_timer(0.35).timeout
	pulloffs.visible = false
	if barn.phase == "shoeOff": barn.next_phase()

## A quick bright puff where the shoe let go
func _puff(at: Vector3) -> void:
	var g := Kit.glow(0.2)
	fx.add_child(g)
	g.global_position = at
	var m: StandardMaterial3D = g.material_override
	var tw := g.create_tween()
	tw.tween_method(func(k: float):
		g.scale = Vector3.ONE * (1.0 + k * 5.0)
		m.albedo_color = Color(1, 1, 1, 1.0 - k * k), 0.0, 1.0, 0.4)
	tw.tween_callback(g.queue_free)

## Every frame: the shoe lifts where nails are loose, strains as you pull it, jumps when a nail
## gives; the nails ride on it, the one you're tugging leaning and wiggling after your hand
func _b_pose(dt: float) -> void:
	for pc in pieces:
		if not pc.has("p0"): continue        # set up for A (the version was flipped mid-shoe)
		var sh: Node3D = pc.shoe
		var L: int = sh.pts.size()
		var w := maxf(2.0, L * 0.08)
		var lifts := PackedFloat32Array(); lifts.resize(L)
		var all_loose := true
		for n in pc.nails:
			if not n.loose:
				all_loose = false
				continue
			for i in L: lifts[i] += B_LOOSE_LIFT * exp(-pow((i - n.idx) / w, 2))
		if all_loose:
			for i in L: lifts[i] += 0.003           # the whole shoe sits loose on the wall
		var held: bool = grip != null and is_same(grip.piece, pc) and not grip.has("nail")
		pc.strain = pull if held else maxf(0.0, pc.strain - dt * 4.0)
		if pc.strain > 0.0:
			for i in L: lifts[i] += pc.strain * (0.006 + 0.05 * exp(-pow((i - pc.gi) / (L * 0.22), 2)))
		sh.lift(lifts)
		pc.kick = maxf(0.0, pc.kick - dt * 5.0)
		var jump := sin((1.0 - pc.kick) * PI) * 0.008 if pc.kick > 0.0 else 0.0
		var shake: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.0035 * pc.strain * pc.strain
		sh.position = pc.p0 + pc.off + Vector3(0, 0, jump) + shake
		sh.rotation.z = pc.rot
		if pc.pop_glow: pc.pop_glow.scale = Vector3.ONE * (1.0 + 0.22 * sin(time * 6.0))
		for n in pc.nails:
			var lf: float = lifts[n.idx]
			var o: Vector2 = sh.outs[n.idx]
			var tugged: bool = grip != null and is_same(grip.get("nail"), n)
			var want: float = B_NAIL_OUT if n.loose else (pull * 0.008 if tugged else 0.0)
			n.rise += (want - n.rise) * minf(1.0, dt * 22.0)
			n.g.position = n.base + Vector3(o.x * lf * 0.9, o.y * lf * 0.9, lf * 1.4 + n.rise)
			var r: Vector3 = n.tilt
			if tugged:
				var k := B_NAIL_NEED * _px()
				r += Vector3(clampf(grip_dm.y / k, -1, 1), clampf(grip_dm.x / k, -1, 1), 0) * 0.35 * pull
				r.z += sin(time * 38.0) * 0.35 * pull      # wiggling as it gives
			n.g.rotation = r
	# the pull-offs stay clamped on what they hold, rocking with the tug
	if grip != null:
		var at: Vector3
		if grip.has("nail"): at = grip.nail.g.global_position
		else: at = grip.piece.shoe.to_global(grip.piece.shoe.pts[grip.piece.gi])
		pulloffs.visible = true
		Kit.place_tool(pulloffs, barn.cam, at)
		pulloffs.rotation.z = lever + sin(time * 30.0) * 0.04 * pull
	else:
		pulloffs.rotation.z *= maxf(0.0, 1.0 - dt * 12.0)
	bite = maxf(0.0, bite - dt)
	if bite > 0.0: pulloffs.set_meta("want", Pulloffs.SHUT)
	elif grip == null and pulloffs.get_meta("want") == Pulloffs.SHUT: pulloffs.set_meta("want", Pulloffs.REST)
	Pulloffs.anim(pulloffs, dt)


# ---------- switching versions ----------

## O in the barn flips between A (peel) and B (pull the nails). A shoe still on comes back whole,
## to take off the new way.
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo) or e.keycode != KEY_O: return
	if barn == null or Game.scene != "barn" or Game.paused: return
	set_look(1 - look)
	get_viewport().set_input_as_handled()

func set_look(n: int) -> void:
	look = n
	Game.toast.emit("Shoe off: " + LOOKS[n])
	if barn.phase == "shoeOff" and active and not barn.done:
		reset()
		begin()


# ---------- every frame ----------

func _process(dt: float) -> void:
	if nippers == null: return
	if Game.tools.trim != shown_tier:      # Wide nippers bought: bigger, with blue grips
		shown_tier = Game.tools.trim
		Tools.set_nippers_tier(nippers, shown_tier >= 1)
	if Game.paused: nippers.visible = false
	Tools.anim_nippers(nippers, dt)
	time += dt
	if Game.paused: pulloffs.visible = false
	if look == 1: _b_pose(dt)
	else: pulloffs.visible = false

## The mouse left the window: hide the nippers (demo: pointerleave)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT and nippers != null:
		nippers.visible = false
		if grip == null: pulloffs.visible = false


# ---------- self-test ----------

## Self-test:  Godot --path godot -- --full --shoeoff-test   (add --headless to skip the pictures)
## Version B played through on a horse, a pony and the ox (two half-shoes): a tug let go too soon,
## every nail tugged loose, then the final pull. Pictures to user://shoeoff_<animal>_<grab|loose|
## strain|pop>.png; PASS/FAIL lines in the output, then it quits.
func _shoeoff_test() -> void:
	look = 1
	var shots := DisplayServer.get_name() != "headless"
	await _t(0.6)
	var ui = get_tree().current_scene.get_node_or_null("UI")
	for id in ["quarter", "pony", "ox"]:
		Game.horse = Game.animal_index(id)
		Game.meet(Game.animal().breed)          # no new-animal moment over the pictures
		barn.hoof.set_horse()
		barn.new_hoof()
		await _t(0.5)
		var total := 0
		for pc in pieces: total += pc.nails.size()
		_check(barn.phase == "shoeOff" and pulloffs != null and not pieces.is_empty(), "%s: arrives shod, pull-offs ready" % id)
		_check(total == 6, "%s: six nails to pull (%d, in %d piece%s)" % [id, total, pieces.size(), "" if pieces.size() == 1 else "s"])
		if ui: ui.visible = id == "quarter"      # the first hoof keeps its hint in the picture
		if id == "quarter":
			# a tug let go too soon: the nail settles back, still tight
			var n0: Dictionary = pieces[0].nails[0]
			var a0 := _scr(n0.g.global_position)
			_ev(a0, false, false); _ev(a0, true, true)
			await _drag(a0, a0 + Vector2(25, -20) * _px(), 5, "")
			_ev(a0 + Vector2(25, -20) * _px(), true, false)
			await _t(0.25)
			_check(not n0.loose and n0.rise < 0.002, "quarter: let go too soon, the nail stays in")
		# every nail, one at a time, pulled away from the middle of the hoof
		var first := true
		var drags := 0.0
		for pc in pieces.duplicate():
			for n in pc.nails:
				var at := _scr(n.g.global_position)
				var away := (at - _scr(pc.shoe.global_position)).normalized()
				var end := at + away * 85.0 * _px()
				_ev(at, false, false); _ev(at, true, true)
				await _drag(at, end, 8, ("shoeoff_%s_grab" % id) if first and shots else "")
				_ev(end, true, false)
				drags += 85.0
				first = false
				await _t(0.12)
				_check(n.loose and n.glow == null, "%s: nail %d tugged loose" % [id, pc.nails.find(n) + 1])
		await _t(0.4)
		for pc in pieces:
			_check(pc.pop_glow != null, "%s: every nail loose, a heel glows" % id)
		if shots: barn._shot("shoeoff_%s_loose" % id)
		# the final pull: grab each shoe where it glows and pull it off
		var k := 0
		while not pieces.is_empty() and k < 3:
			var pc: Dictionary = pieces[0]
			var at := _scr(pc.shoe.to_global(pc.shoe.pts[pc.gi]))
			var away := (at - _scr(pc.shoe.global_position)).normalized()
			if away.length() < 0.5: away = Vector2(0, 1)
			var end := at + away * 130.0 * _px()
			_ev(at, false, false); _ev(at, true, true)
			await _drag(at, end, 12, ("shoeoff_%s_strain" % id) if k == 0 and shots else "")
			_ev(end, true, false)
			drags += 130.0
			await _t(0.09)
			if k == 0 and shots: barn._shot("shoeoff_%s_pop" % id)
			k += 1
		await _t(0.9)
		_check(barn.phase == "pick" and pieces.is_empty() and shoe == null, "%s: shoe off, on to the pick (phase %s)" % [id, barn.phase])
		print("SHOEOFF %s: %d px of tugging (the peel drags about the length of the shoe)" % [id, roundi(drags)])
	# O flips the version, putting a fresh shoe on to take off the other way
	Game.horse = Game.animal_index("quarter")
	barn.hoof.set_horse()
	barn.new_hoof()
	await _t(0.3)
	var key := InputEventKey.new(); key.keycode = KEY_O; key.pressed = true
	_unhandled_key_input(key)
	_check(look == 0 and glows.size() == 2 and not pieces[0].has("p0"), "O: back to A, the peel (heels glowing)")
	_unhandled_key_input(key)
	_check(look == 1 and glows.is_empty() and pieces[0].has("p0") and pieces[0].nails[0].glow != null, "O again: B, the nails glowing")
	print("SHOEOFF test: %s (%d failed)" % ["PASS" if test_fails == 0 else "FAIL", test_fails])
	get_tree().quit()

func _t(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _scr(world: Vector3) -> Vector2:
	return barn.cam.unproject_position(world)

func _check(ok: bool, what: String) -> void:
	if not ok: test_fails += 1
	print(("PASS " if ok else "FAIL ") + what)

## A mouse event straight to this phase (not past the tweezers)
func _ev(at: Vector2, button: bool, pressed: bool) -> void:
	var e: InputEvent
	if button:
		e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed
	else:
		e = InputEventMouseMotion.new()
	e.position = at
	on_input(e)

## Drag from a to b over a few frames; shot: a picture's name, taken three quarters of the way
func _drag(a: Vector2, b: Vector2, steps: int, shot: String) -> void:
	for i in range(1, steps + 1):
		_ev(a.lerp(b, float(i) / steps), false, false)
		await get_tree().process_frame
		if shot != "" and i == steps * 5 / 8:
			await _t(0.05)
			barn._shot(shot)
