extends Node
## The extraction tool: tweezers (milestone 3, Dec 1). Full game only.
## In the full game a find no longer pops out by itself once it's scraped bare: it sits there
## glinting (finds.gd) until you pull it. Grab it and drag away: it holds and wiggles harder the
## further you pull, then pops free (the shoe's nails have the same feel). Let go too soon and it
## settles back.
## Stuck stones (barn/stuck.gd) come out the same way, but they're wedged harder (their "need").
## How the tweezers get into your hand: Liam chose A, auto (Dec 1). B and C are kept (X flips them in the barn):
##   A  auto   the pick turns into tweezers while you hover a bare find
##   B  key    T swaps between the pick and the tweezers
##   C  tray   a little tool tray at the bottom of the screen: click the pick or the tweezers
## Wired up by barn.gd: it hands every mouse event here first (on_input), and calls reset() for
## each new hoof.

const Kit := preload("res://scripts/shoes/kit.gd")
const Look := preload("res://scripts/ui/look.gd")

static var look := 0          # A, auto
const LOOKS := ["A · auto", "B · key (T)", "C · tray"]

const REACH := 42.0          # how close (pixels) the mouse has to be to a bare find to grab it
const NEED := 120.0          # how far (pixels) you drag before it comes free
const HOLD := 0.08           # how far (in the hoof's units) the find leans after the mouse before it gives

var barn: Node3D
var model: Node3D            # the tweezers, in the camera like the other hand tools
var held := false            # B and C: the tweezers are the tool in hand (instead of the pick)
var grip = null              # the find being pulled (a finds.buried entry), or null
var grip_mouse := Vector2.ZERO
var grip_world := Vector3.ZERO
var pull := 0.0              # 0..1 of the way to coming free
var snap := 0.0              # seconds the tips stay shut after a click on nothing
var creak_at := 0.0
var time := 0.0
var tray: Control            # C's tool tray
var tray_pick: Button
var tray_tweez: Button


func _ready() -> void:
	model = make_model()
	barn.cam.add_child(model)
	_build_tray()


## A new hoof: the pick back in hand, nothing gripped
func reset() -> void:
	held = false
	grip = null
	pull = 0.0
	_hide()


# ---------- the mouse ----------

## barn.gd hands every mouse event here first. Returns true if the tweezers used it.
func on_input(e: InputEvent) -> bool:
	if not usable():
		_hide()
		return false
	if not (e is InputEventMouseButton or e is InputEventMouseMotion): return false
	var left_up: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed
	if grip != null:
		if left_up: _let_go()
		elif e is InputEventMouseMotion: _tug(e.position)
		return true
	if left_up: return false                 # a pick stroke ending: the barn's
	if not _in_hand(e.position):
		_hide()
		return false
	_show_at(e.position)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		var f = nearest(e.position)
		if f != null: _grab(f, e.position)
		else:
			snap = 0.15
			Sfx.play("click")
	return true

## The tweezers can be used now: from scraping until the last nail is in
## (Liam, Dec 1: anything still bare can be pulled right up to then), hoof not finished
func usable() -> bool:
	return (barn.phase in ["pick", "wipe", "trim", "shoeOn"] or barn.phase == "mend" and barn.phases.mend.step < 2) and not barn.done

func _in_hand(mouse: Vector2) -> bool:
	if look == 0: return not barn.down and nearest(mouse) != null
	return held

## The bare find or stuck stone nearest the mouse, if one is within reach
func nearest(mouse: Vector2):
	var best = null
	var bd := REACH
	for f in barn.finds.buried + barn.stuck.items:
		if f.popped or f.get("tap", false) or not (f.get("exposed", false) or f.get("stuck", false)): continue
		var d: float = barn.cam.unproject_position(f.mesh.global_position).distance_to(mouse)
		if d > f.get("reach", REACH): d = INF
		for g in f.get("grab", []):      # a long strand of pond weed: anywhere along it, but closer in (barn/stuck.gd)
			var dg: float = barn.cam.unproject_position(f.mesh.to_global(g)).distance_to(mouse)
			if dg < REACH * 0.6: d = minf(d, dg)
		if d < bd: bd = d; best = f
	return best

func _show_at(mouse: Vector2) -> void:
	var p = Kit.plane_hit(barn, mouse)
	if p == null:
		model.visible = false
		return
	model.visible = true
	Kit.place_tool(model, barn.cam, p)
	barn.pick.visible = false
	var rag = barn.phases.wipe.rag
	if rag: rag.visible = false
	if barn.phase == "trim": barn.phases.trim.hide_tools()
	if barn.phase == "shoeOn": barn.phases.shoeOn.hammer.visible = false
	barn.phases.mend.hide_tools()

func _hide() -> void:
	if model: model.visible = false


# ---------- pulling ----------

func _grab(f: Dictionary, mouse: Vector2) -> void:
	grip = f
	grip_mouse = mouse
	grip_world = f.mesh.global_position
	pull = 0.0
	Sfx.play("click")
	Game.hint.emit("")

## Dragging while holding a find: it leans after the mouse and wiggles, then pops free
func _tug(mouse: Vector2) -> void:
	var f: Dictionary = grip
	pull = clampf(mouse.distance_to(grip_mouse) / f.get("need", NEED), 0.0, 1.0)
	var a = Kit.plane_hit(barn, grip_mouse)
	var b = Kit.plane_hit(barn, mouse)
	var lean := Vector3.ZERO
	if a != null and b != null:
		var v: Vector3 = b - a
		lean = v.normalized() * minf(v.length(), HOLD) * pull if v.length() > 0.0001 else Vector3.ZERO
	f.mesh.global_position = grip_world + lean
	f.mesh.position.z = f.base.z + 0.012 + pull * 0.03          # lifting out of the sole
	if f.has("axis"):
		# an arrow (the centaur): it only slides out along its own shaft, however you pull
		var here: Vector2 = barn.cam.unproject_position(grip_world)
		var way: Vector2 = (barn.cam.unproject_position(barn.hoof.global_transform * (f.base + f.axis * 0.2)) - here).normalized()
		pull = clampf((mouse - grip_mouse).dot(way) / f.need, 0.0, 1.0)
		f.mesh.position = f.base + f.axis * 0.07 * pull
	model.visible = true
	Kit.place_tool(model, barn.cam, f.mesh.global_position)      # the tips stay on it
	if pull - creak_at > 0.22:
		creak_at = pull
		Sfx.play("creak", 0.25, 1.6)
	if pull >= 1.0:
		var g = grip
		grip = null
		creak_at = 0.0
		f.mesh.rotation.z = f.rot
		if f.get("stuck", false): barn.stuck.pull_out(g)
		else: barn.finds.pop(g)
		Sfx.play("nailOut", 0.5)
		pull = 0.0
		_show_at(mouse)

## Let go too soon: it settles back where it was
func _let_go() -> void:
	var f: Dictionary = grip
	grip = null
	pull = 0.0
	creak_at = 0.0
	f.mesh.position = f.base
	f.mesh.rotation.z = f.rot
	Sfx.play("click")


func _process(dt: float) -> void:
	time += dt
	snap = maxf(0.0, snap - dt)
	# the tips close on a find (or a click), and spring open again
	var shut := grip != null or snap > 0.0
	for k in ["a", "b"]:
		var arm: Node3D = model.get_meta(k)
		var want: float = (-arm.get_meta("sign") * 0.09) if shut else 0.0
		arm.rotation.z += (want - arm.rotation.z) * minf(1.0, dt * 25.0)
	if grip != null:
		grip.mesh.rotation.z = grip.rot + sin(time * 38.0) * 0.35 * pull     # wiggling as it gives
	_update_tray()


# ---------- switching (B and C) ----------

## Testing: X flips between the versions. B: T swaps the pick and the tweezers.
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed) or Game.scene != "barn": return
	if e.keycode == KEY_X:
		set_look((look + 1) % LOOKS.size())
	elif e.keycode == KEY_T and look == 1:
		set_held(not held)
	else:
		return
	get_viewport().set_input_as_handled()

func set_look(n: int) -> void:
	look = n
	set_held(false)
	Game.toast.emit("Tweezers: " + LOOKS[n])

func set_held(on: bool) -> void:
	held = on
	if grip != null: _let_go()
	if not on: _hide()
	else: barn.pick.visible = false

## C: two small buttons at the bottom of the screen
func _build_tray() -> void:
	tray = HBoxContainer.new()
	tray.add_theme_constant_override("separation", 8)
	tray_pick = Look.button("Pick", "mini")
	tray_tweez = Look.button("Tweezers", "mini")
	for b in [tray_pick, tray_tweez]:
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(96, 36)
		tray.add_child(b)
	tray_pick.pressed.connect(func(): Sfx.play("click"); set_held(false))
	tray_tweez.pressed.connect(func(): Sfx.play("click"); set_held(true))
	tray.visible = false
	var ui := get_tree().current_scene.get_node_or_null("UI")
	if ui: ui.add_child(tray)
	else: tray.queue_free(); tray = null

func _update_tray() -> void:
	if tray == null: return
	tray.visible = look == 2 and usable() and Game.scene == "barn" and not Game.paused
	if not tray.visible: return
	Look.style_button(tray_pick, "primary" if not held else "mini")
	Look.style_button(tray_tweez, "primary" if held else "mini")
	tray.size = Vector2.ZERO
	var vp := tray.get_viewport_rect().size
	tray.position = Vector2((vp.x - tray.size.x) / 2.0, vp.y - 14.0 - tray.size.y)


# ---------- the model ----------

## Long steel tweezers (blender/tweezers/build.py): two arms joined at the back, the tips at the origin
static func make_model() -> Node3D:
	var root := Node3D.new()
	# frame: the space the model was drawn in, Blender's (Z toward you), so each arm bends about its Z
	var stand := Basis(Vector3.RIGHT, -PI / 2)        # Blender's Z up -> Godot's Y up
	var frame := Node3D.new()
	frame.basis = Kit.posed("y", 1.65) * stand
	root.add_child(frame)
	var m: Node3D = load("res://models/tweezers.glb").instantiate()
	m.basis = stand.inverse()
	frame.add_child(m)
	for k in ["a", "b"]:
		var part := m.find_child("arm_" + k, true, false) as Node3D
		var g := Node3D.new()                          # they bend from the joined end
		g.position = m.basis * part.position
		g.set_meta("sign", 1.0 if k == "a" else -1.0)
		frame.add_child(g)
		part.get_parent().remove_child(part)
		part.owner = null
		g.add_child(part)
		part.transform = Transform3D(m.basis * part.basis, Vector3.ZERO)
		root.set_meta(k, g)
	root.visible = false
	Kit.as_hand_tool(root)
	return root
