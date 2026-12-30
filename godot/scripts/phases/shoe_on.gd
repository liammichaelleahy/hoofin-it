extends Node3D
## Barn phase: ShoeOn. A shiny new shoe drops onto the trimmed wall and settles. Six glowing spots
## show where the nails go; tap each one with the hammer until its nail is driven home. The
## Farrier's hammer takes three hits a nail, the Driving hammer two, the Power nailer one. Each tap
## rings a little higher as the nail sinks. When the last nail is in, the hoof is done and you're paid.
## The ox (Liam, Dec 13) gets a two-piece shoe, a half-shoe on each claw with three nails each. Most
## hammers nail each half separately; the twin nailer ("twin" in its tier) sets both halves at once:
## each hit drives the nail you hit and the matching nail in the other half together.
##
## Ports the demo's startShoeOn, nailMesh, handleNail, hammerTool (all three tiers, in
## scripts/shoes/tools.gd), animHammer, syncHammerModel and sfx.nailTap / sfx.shoeSettle.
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
var drops := []                   # the new shoe's fall onto the hoof
var hammer: Node3D
var shoe: Node3D = null   # the new shoe (shoe.gd), a child of the hoof (the first half of a two-piece one)
var shoes := []           # every piece: [shoe], or the ox's two halves
var spots := []           # {p (Vector3, its shoe's space), shoe, glow, done, nail, hits, pair (the other half's matching spot)}
var active := false
var shown_tier := -1      # the Shoeing tier the hammer model is showing


func _wire() -> void:
	if fx != null: return
	rim = Rim.of(barn)
	fx = Fx.of(barn)
	hammer = Tools.hammer()
	barn.cam.add_child(hammer)

## Swap in fresh hammers (B in the barn flips Blender/code, see shoes/tools.gd)
func rebuild_hammer() -> void:
	if hammer == null: return
	var was := hammer.visible; var at := hammer.position
	hammer.queue_free()
	hammer = Tools.hammer()
	barn.cam.add_child(hammer)
	shown_tier = -1
	hammer.visible = was; hammer.position = at


# ---------- phase contract ----------

func reset() -> void:
	_wire()
	for sh in shoes: sh.queue_free()
	shoes.clear()
	shoe = null
	spots.clear()
	active = false
	hammer.visible = false

## (demo: startShoeOn)
func begin() -> void:
	_wire()
	Game.hint.emit("Tap each glowing spot" if Game.teach("step_nails") else "")
	var hoof: Node3D = barn.hoof
	for sh in shoes: sh.queue_free()
	shoes.clear()
	spots.clear()
	var halves := []          # each piece's spots, to pair them up
	for l in ShoeScript.pieces(rim):
		var sh := ShoeScript.new()
		hoof.add_child(sh)
		sh.build(rim, func(n): return rim.h[n], ShoeScript.shoe_mat(Kit.shoe_tex(false, ShoeScript.nail_fracs(rim, l)), Color.WHITE, 0.45, 0.15), l)
		shoes.append(sh)
		# it drops in from above and settles onto the wall
		var z1: float = hoof.z0
		sh.position.z = z1 + 0.5
		var tw := sh.create_tween()
		drops.append(tw)
		tw.tween_property(sh, "position:z", z1, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if l == 0: tw.tween_callback(func(): Sfx.play("settle", 0.5))
		# glowing spots where the nails go
		var mine := []
		var pts: PackedVector3Array = sh.pts
		for f in sh.nail_at:
			var p := pts[roundi(f * (pts.size() - 1))]
			var g := Kit.glow(0.07)
			g.position = p + Vector3(0, 0, 0.012)
			sh.add_child(g)
			var sp := {"p": p, "shoe": sh, "glow": g, "done": false, "nail": null, "hits": 0, "pair": null}
			spots.append(sp)
			mine.append(sp)
		halves.append(mine)
	shoe = shoes[0]
	# a two-piece shoe: each half's nails pair up, heel to toe, for the twin nailer
	if halves.size() == 2:
		for i in mini(halves[0].size(), halves[1].size()):
			halves[0][i].pair = halves[1][i]
			halves[1][i].pair = halves[0][i]
	active = true

func on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _move(e.position, true)
	elif e is InputEventMouseMotion:
		_move(e.position, false)


# ---------- nailing ----------

## A new nail: a square head on a square shank (demo: nailMesh)
func _nail_mesh() -> Node3D:
	var g := Node3D.new()
	var m := Kit.steel(Color("d8dde2"), 0.28)
	# a chamfered square head (four sides, narrower on top) on a flat shank
	Kit.cyl(g, 0.0095, 0.0135, 0.013, 4, m).basis = Basis(Vector3(0, 0, 1), PI / 4) * Basis(Vector3.RIGHT, PI / 2)
	Kit.box(g, Vector3(0.006, 0.006, 0.04), m, Vector3(0, 0, -0.022))
	return g

## The mouse moved or was pressed (demo: handleNail)
func _move(mouse: Vector2, press: bool) -> void:
	if shoe == null: return
	var p = Kit.plane_hit(barn, mouse)
	if p == null or barn.done:
		hammer.visible = false
		return
	hammer.visible = true
	# the face sits just above the shoe, right under the mouse
	var hp: Vector3 = barn.cam.to_local(p)
	hp *= 1.0 - 0.012 / hp.length()
	hammer.position = hp
	if not press or not active: return
	hammer.set_meta("swing", 0.16)
	var best = null; var bd := 0.07
	for s in spots:
		if s.done: continue
		var lp: Vector3 = s.shoe.to_local(p)
		var d := Vector2(s.p.x - lp.x, s.p.y - lp.y).length()
		if d < bd: bd = d; best = s
	if best == null:
		Sfx.play("click")
		return
	Game.hint.emit("")
	# each nail takes a few hits to drive home (fewer with a better hammer)
	var tier: Dictionary = Game.tool_tier("hammer")
	var need: int = tier.hits
	var left := _drive(best, need)
	# the twin nailer on a two-piece shoe: the same hit drives the other half's matching nail too,
	# and both flash so you can see they went in together
	if tier.get("twin", false) and best.pair != null and not best.pair.done:
		_drive(best.pair, need)
		_flash(best); _flash(best.pair)
	barn.magic.strike(tier.name, best.shoe.to_global(best.p + Vector3(0, 0, 0.02)), hammer)
	Sfx.play("nail", 0.5, 1.0 + 0.12 * (best.hits - 1))
	fx.jolt(0.06 + (0.04 if left <= 0 else 0.0))
	for s in spots:
		if not s.done: return
	# every nail is in: the hoof is finished and paid (demo: setTimeout(finishHoof, 250))
	active = false
	await get_tree().create_timer(0.25).timeout
	if barn.phase == "shoeOn" and not barn.done: barn.next_phase()


## One hit on spot s: its nail sinks a step (need hits in all). Returns how far it still stands proud (0..1).
## The shoe straight into place, without its drop (the scene viewer)
func land() -> void:
	for t in drops:
		if t.is_valid(): t.custom_step(1.0)
	drops.clear()

func _drive(s: Dictionary, need: int) -> float:
	if s.nail == null:
		s.nail = _nail_mesh()
		s.hits = 0
		s.shoe.add_child(s.nail)
	s.hits += 1
	var left := maxf(0.0, 1.0 - float(s.hits) / need)      # (you can swap hammers halfway through a nail)
	s.nail.position = s.p + Vector3(0, 0, 0.004 + 0.032 * left)
	s.glow.material_override.albedo_color.a = 0.35 + 0.65 * left
	if left <= 0:
		s.done = true
		s.glow.queue_free()
	return left

## A quick bright flash and a couple of sparks where a nail went in (the twin nailer's two at once)
func _flash(s: Dictionary) -> void:
	var g := Kit.glow(0.14)
	g.position = s.p + Vector3(0, 0, 0.014)
	s.shoe.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "scale", Vector3.ONE * 2.0, 0.4)
	tw.parallel().tween_property(g.material_override, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(g.queue_free)
	var wp: Vector3 = s.shoe.to_global(s.p)
	for i in 2:
		fx.crumb(wp, Vector3(randf_range(-0.4, 0.4), randf_range(0.4, 0.9), randf_range(0.3, 0.6)), Kit.steel(Color("ffd27a"), 0.2), null, 0.5)


# ---------- every frame ----------

func _process(dt: float) -> void:
	if hammer == null: return
	if Game.tools.hammer != shown_tier:    # each Shoeing tier has its own model (demo: syncHammerModel)
		shown_tier = Game.tools.hammer
		Tools.set_hammer_tier(hammer, shown_tier)
	Tools.anim_hammer(hammer, dt)
	if barn.phase != "shoeOn" or Game.paused: hammer.visible = false

## The mouse left the window: hide the hammer (demo: pointerleave)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT and hammer != null:
		hammer.visible = false
