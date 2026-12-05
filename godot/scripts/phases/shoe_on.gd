extends Node3D
## Barn phase: ShoeOn. A shiny new shoe drops onto the trimmed wall and settles. Six glowing spots
## show where the nails go; tap each one with the hammer until its nail is driven home. The
## Farrier's hammer takes three hits a nail, the Driving hammer two, the Power nailer one. Each tap
## rings a little higher as the nail sinks. When the last nail is in, the hoof is done and you're paid.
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
var hammer: Node3D
var shoe: Node3D = null   # the new shoe (shoe.gd), a child of the hoof
var spots := []           # {p (Vector3, shoe space), glow, done, nail, hits}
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
	if shoe != null: shoe.queue_free()
	shoe = null
	spots.clear()
	active = false
	hammer.visible = false

## (demo: startShoeOn)
func begin() -> void:
	_wire()
	Game.hint.emit("")
	var hoof: Node3D = barn.hoof
	if shoe != null: shoe.queue_free()
	shoe = ShoeScript.new()
	hoof.add_child(shoe)
	shoe.build(rim, func(n): return rim.h[n], ShoeScript.shoe_mat(Kit.shoe_tex(false), Color("a9b3be"), 0.3, 0.45))
	# it drops in from above and settles onto the wall
	var z1: float = hoof.z0
	shoe.position.z = z1 + 0.5
	var tw := shoe.create_tween()
	tw.tween_property(shoe, "position:z", z1, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Sfx.play("settle", 0.5))
	# glowing spots where the nails go
	spots.clear()
	var pts: PackedVector3Array = shoe.pts
	for f in Kit.NAIL_AT:
		var p := pts[roundi(f * (pts.size() - 1))]
		var g := Kit.glow(0.07)
		g.position = p + Vector3(0, 0, 0.012)
		shoe.add_child(g)
		spots.append({"p": p, "glow": g, "done": false, "nail": null, "hits": 0})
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
	Kit.box(g, Vector3(0.016, 0.016, 0.01), m)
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
	if not press or not active or Game.shift_done: return
	hammer.set_meta("swing", 0.16)
	var lp := shoe.to_local(p)
	var best = null; var bd := 0.07
	for s in spots:
		if s.done: continue
		var d := Vector2(s.p.x - lp.x, s.p.y - lp.y).length()
		if d < bd: bd = d; best = s
	if best == null:
		Sfx.play("click")
		return
	Game.hint.emit("")
	# each nail takes a few hits to drive home (fewer with a better hammer)
	var need: int = Game.tool_tier("hammer").hits
	if best.nail == null:
		best.nail = _nail_mesh()
		best.hits = 0
		shoe.add_child(best.nail)
	best.hits += 1
	var left := 1.0 - float(best.hits) / need
	best.nail.position = best.p + Vector3(0, 0, 0.004 + 0.032 * left)
	best.glow.material_override.albedo_color.a = 0.35 + 0.65 * left
	Sfx.play("nail", 0.5, 1.0 + 0.12 * (best.hits - 1))
	fx.jolt(0.06 + (0.04 if left <= 0 else 0.0))
	if left <= 0:
		best.done = true
		best.glow.queue_free()
	for s in spots:
		if not s.done: return
	# every nail is in: the hoof is finished and paid (demo: setTimeout(finishHoof, 250))
	active = false
	await get_tree().create_timer(0.25).timeout
	if barn.phase == "shoeOn" and not barn.done: barn.next_phase()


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
