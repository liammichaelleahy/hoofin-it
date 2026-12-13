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


func _wire() -> void:
	if fx != null: return
	rim = Rim.of(barn)
	fx = Fx.of(barn)
	nippers = Tools.nippers()
	barn.cam.add_child(nippers)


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

## The old shoe goes on the hoof (demo: setupOldShoe; called when the hoof arrives)
func begin() -> void:
	_wire()
	_setup_old_shoe()
	active = true
	Game.hint.emit("Peel the shoe off from a glowing heel" if Game.day == 1 and Game.hooves < 1 else "")

func on_input(e: InputEvent) -> void:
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
		sh.build(rim, func(_n): return top - 0.004, ShoeScript.shoe_mat(Kit.shoe_tex(true, ShoeScript.nail_fracs(rim, l)), Color.WHITE, 0.82, 0.0), l)
		pieces.append({"shoe": sh, "nails": _old_nails(sh)})
	_arm(0)

## The old nails in a shoe, heads standing a little proud of it
func _old_nails(sh: Node3D) -> Array:
	var pts: PackedVector3Array = sh.pts
	var nm := Kit.steel(Color("b4aca2"), 0.45)
	var out := []
	for f in sh.nail_at:
		var i := roundi(f * (pts.size() - 1))
		var g := Node3D.new()
		Kit.box(g, Vector3(0.016 * 1.35, 0.016 * 1.35, 0.01 * 1.2), nm)                  # head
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
	# hand the shoe over to the barn so it can fly free of the hoof
	var xf := s.global_transform
	s.get_parent().remove_child(s)
	barn.add_child(s)
	s.global_transform = xf
	var p0 := s.position
	var p1 := Vector3(1.97 + 0.08 * pieces.size(), -0.74, -2.2)     # just inside the bucket's rim (rim top is -0.69)
	var q0 := s.quaternion
	var q1 := Quaternion.from_euler(Vector3(-1.2, 0.5, 2.6))
	var ctrl := p0.lerp(p1, 0.5) + Vector3(0, 0.9, 0)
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
		s.quaternion = q0.slerp(q1, k)
		s.scale = s0.lerp(s1, k), 0.0, 1.0, 0.85)
	tw.tween_callback(func():
		Sfx.play("shoeOff", 0.3)
		s.queue_free())
	# the other half of a two-piece shoe is next: its heels light up
	if not pieces.is_empty():
		_arm(0)
		active = true
		return
	# a moment later, on to the pick
	await get_tree().create_timer(0.35).timeout
	if barn.phase == "shoeOff": barn.next_phase()


# ---------- every frame ----------

func _process(dt: float) -> void:
	if nippers == null: return
	if Game.tools.trim != shown_tier:      # Wide nippers bought: bigger, with blue grips
		shown_tier = Game.tools.trim
		Tools.set_nippers_tier(nippers, shown_tier >= 1)
	if Game.paused: nippers.visible = false
	Tools.anim_nippers(nippers, dt)

## The mouse left the window: hide the nippers (demo: pointerleave)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT and nippers != null:
		nippers.visible = false
