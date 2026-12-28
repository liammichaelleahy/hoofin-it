extends Node3D
## The pail of carrots on the barn's shelf (Liam, Dec 26: "grab a carrot and feed it to the horse to be nice").
## Click the pail to take one; the animal whose hoof you're holding leans its head in from the left; hold the
## carrot out to it and it eats. Click anywhere else to put the carrot back. It's only for being nice: no pay,
## no bonus, and as many as you like.
##
## Made by barn.gd, which hands it every mouse event first (on_input) and calls new_animal() for each new hoof.
## The models come from blender/carrots/build.py. The heads are painted pale and tinted here (HEADS).

const Pix := preload("res://scripts/look/pix.gd")
const KitchenSfx := preload("res://scripts/kitchen/kitchen_sfx.gd")

const PAIL_AT := Vector3(-2.975, 0.70, -3.47)     # on the shelf (blender/barn_set/build.py: x -352..-286, z 68)
const CM := 0.0178                                # the head's size: units for each of its real cm
const HEAD_FAR := 2.5                             # how far from the camera the head is
const HAND_FAR := 1.45                            # ...and the carrot in your hand
## Each animal's head: which model, its coat, mane and nose. One with a person's top half (the centaur, the
## satyr) has no entry: someone out of sight takes the carrot.
const HEADS := {
	"quarter": ["horse", "b5703f", "f3ead8", "6b4436"], "clyde": ["horse", "8a5230", "3a2620", "d9b5a4"], "pony": ["horse", "c9a26b", "f0dfb8", "6b4a34"],
	"donkey": ["horse", "8a7f74", "4f4745", "e6dccb"], "pegasus": ["horse", "f2efe8", "fffdf6", "dcb8ae"], "unicorn": ["horse", "f6d3dc", "fff3f8", "e79ab4"],
	"hippocampus": ["horse", "5e8f8a", "a5dcc4", "3f6f78"],
	"goat": ["cow", "d9cfbf", "f0e8d8", "a08078"], "cow": ["cow", "ebe7df", "35302f", "e8a79c"], "ox": ["cow", "8a4a2c", "ecdcc2", "dba88a"],
	"reindeer": ["cow", "8d7b68", "efe8da", "4a3c38"], "bison": ["cow", "4a3426", "5b3f2c", "2f2528"], "buffalo": ["cow", "4c5358", "2f3336", "2a2b30"],
	"moose": ["cow", "4f4036", "7d7063", "3a3030"], "minotaur": ["cow", "503a2d", "2a1c17", "241a1c"],
}

var barn: Node3D
var pail: Node3D
var carrot: Node3D                  # the one in your hand
var heads := {}                     # "horse" / "cow": the models, made when first needed
var head: Node3D                    # the one that's in, or null
var held := false
var eating := false
var over := false                   # the mouse is on the pail
var lean := 0.0                     # 0 the head is out of sight, 1 it's right in
var chew := 0.0                     # how far the jaw is open
var time := 0.0
var mouse := Vector2.ZERO
var _tint := ""                     # whose colours the head has on
var _run := 0                       # goes up each time, so an old meal's timers can tell they're stale
static var _heart: Texture2D


func _ready() -> void:
	KitchenSfx.bake_all()
	Sfx.bake("carrot_bite", func():
		Sfx.noise("bandpass", 2300, 1.4, 0.30, 0.09, 0.004)
		Sfx.noise("lowpass", 800, 1.0, 0.24, 0.12, 0.004))
	Sfx.bake("snuffle", func(): Sfx.noise("bandpass", 420, 0.9, 0.20, 0.24, 0.05))
	pail = Pix.model("res://models/carrot_pail.glb", 0.95, {"spec": 0.3, "rough": 0.7, "dither": 0.45, "levels": 12.0})
	pail.position = PAIL_AT
	pail.rotation.y = 0.25
	add_child(pail)
	carrot = Pix.model("res://models/carrot.glb", 6.0, {"on_top": true})
	carrot.visible = false
	add_child(carrot)


# ---------- the mouse ----------

## barn.gd hands every mouse event here first. Returns true if it was for the carrots.
func on_input(e: InputEvent) -> bool:
	mouse = e.position
	var press: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed
	if held:
		_carry()
		if _reaches(): _feed()
		elif press: _put_back()
		return true
	if eating and mouse.distance_to(_lips()) < _size().y * 0.18: return true      # (nothing in the way of a good bite)
	var was := over
	over = not barn.down and not eating and _on_pail(mouse)
	if over != was: Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over else Input.CURSOR_ARROW)
	if not over: return false
	if press: _take()
	return true

## Is the mouse on the pail (or its carrots)? A little generous: it's small, up on its shelf.
func _on_pail(at: Vector2) -> bool:
	var mid: Vector2 = barn.cam.unproject_position(PAIL_AT + Vector3(0, 0.13, 0))
	var edge: Vector2 = barn.cam.unproject_position(PAIL_AT + Vector3(0, 0.36, 0))
	return at.distance_to(mid) < mid.distance_to(edge)

func _take() -> void:
	held = true
	over = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Sfx.play("k_pop", 0.7)
	_hide_tools()
	_show(true)
	_carry()
	_call_head()
	if not Game.taught.has("carrot"):              # the first time, say what it's for
		Game.taught["carrot"] = true
		Game.hint.emit("Hold it out to the %s" % Game.animal().breed.to_lower())

func _put_back() -> void:
	held = false
	carrot.visible = false
	Game.hint.emit("")
	Sfx.play("k_thud", 0.5)
	_tools_back()

## The tool you had is out of sight while you hold a carrot...
func _hide_tools() -> void:
	barn._drop_all()
	barn.break_chunk(false)
	barn.pick.visible = false
	barn.tweezers._hide()
	var rag = barn.phases.wipe.rag
	if rag: rag.visible = false
	for t in [barn.phases.shoeOff.nippers, barn.phases.shoeOff.pulloffs]:
		if t: t.visible = false
	if barn.phase == "trim": barn.phases.trim.hide_tools()
	if barn.phase == "shoeOn" and barn.phases.shoeOn.hammer: barn.phases.shoeOn.hammer.visible = false
	barn.phases.mend.hide_tools()

## ...and back in your hand after
func _tools_back() -> void:
	barn.mouse_at = mouse
	barn._in_hand()

## Whole or bitten, and drawn in front (in your hand) or in its place (in the animal's mouth)
func _show(whole: bool) -> void:
	carrot.visible = true
	for n in carrot.find_children("carrot_*", "MeshInstance3D", true, false): n.visible = (n.name == "carrot_whole") == whole

func _carry() -> void:
	carrot.global_transform = Transform3D(barn.cam.global_basis * Basis(Vector3.BACK, 0.12 + sin(time * 2.0) * 0.03) * Basis.from_scale(Vector3.ONE * 1.25),
		barn.cam.project_position(mouse, HAND_FAR))

func _size() -> Vector2:
	return barn.get_viewport().get_visible_rect().size

## Where the lips are on the screen when the head's right in
func _lips() -> Vector2:
	var s := _size()
	return Vector2(s.x * 0.5 - s.y * 0.465, s.y * 0.535)

func _reaches() -> bool:
	var tip: Vector2 = barn.cam.unproject_position(carrot.global_transform * Vector3(-0.15, 0, 0))
	return lean > 0.8 and (tip.distance_to(_lips()) < _size().y * 0.07 or mouse.x < _lips().x + _size().y * 0.06 and absf(mouse.y - _lips().y) < _size().y * 0.16)


# ---------- the head ----------

func _call_head() -> void:
	var id: String = Game.animal().get("id", "")
	if head: head.visible = false
	head = null
	lean = 0.0
	if not HEADS.has(id):
		lean = 1.0                                  # nobody to see: hold it out to the left
		return
	var h: Array = HEADS[id]
	if not heads.has(h[0]):
		heads[h[0]] = load("res://models/head_%s.glb" % h[0]).instantiate()
		add_child(heads[h[0]])
	head = heads[h[0]]
	head.visible = true
	if _tint != id:
		_tint = id
		for n in head.find_children("*", "MeshInstance3D", true, false):
			var sm: StandardMaterial3D = n.mesh.surface_get_material(0)
			var cm := sm.resource_name.trim_prefix("painted_").replace("_", ".").to_float()
			var part := String(n.name).get_slice("_", 1)
			var col: Color = {"coat": Color(h[1]), "hair": Color(h[2]), "skin": Color(h[3])}.get(part, Color.WHITE)
			# the paint is a light grey: lift the tint a little so the coat comes out its own colour
			n.set_surface_override_material(0, Pix.mat(sm.albedo_texture, roundf(cm * 5.0), {"tint": col.lightened(0.06) if part != "own" else col, "rough": 0.85, "spec": 0.2}))
	Sfx.play("snuffle", 0.8)
	_place_head()

func _place_head() -> void:
	if head == null: return
	var e := lean * lean * (3.0 - 2.0 * lean)
	var s := _size()
	var at := _lips() + Vector2(-(1.0 - e) * s.y * 0.75, (1.0 - e) * s.y * 0.10 + sin(time * 1.7) * s.y * 0.006)
	var nod := sin(time * 1.7) * 0.02 + (sin(time * 11.0) * 0.02 if chew > 0.01 else 0.0)
	head.global_transform = Transform3D(barn.cam.global_basis * Basis(Vector3.UP, -0.16) * Basis(Vector3.BACK, nod) * Basis.from_scale(Vector3.ONE * CM * 100.0),
		barn.cam.project_position(at, HEAD_FAR))
	var jaw := _jaw()
	for j in jaw: j.rotation.z = -chew * 0.19

func _jaw() -> Array:
	return head.find_children("jaw_*", "MeshInstance3D", true, false) if head else []


# ---------- eating ----------

func _feed() -> void:
	held = false
	eating = true
	_run += 1
	var run := _run
	Game.hint.emit("")
	var from := carrot.global_transform
	var lips: Vector3 = barn.cam.project_position(_lips(), HEAD_FAR - 0.02)
	# into its mouth, the leaves still sticking out
	var to := Transform3D(barn.cam.global_basis * Basis(Vector3.BACK, 0.05) * Basis.from_scale(Vector3.ONE * CM * 100.0),
		lips + barn.cam.global_basis * (Vector3(8.0, -5.6, 0) * CM if head else Vector3(-26.0, -4.0, 0) * CM))
	var tw := create_tween()
	tw.tween_method(func(k: float):
		if run != _run: return
		chew = k
		carrot.global_transform = from.interpolate_with(to, k * k * (3.0 - 2.0 * k)), 0.0, 1.0, 0.28)
	tw.tween_callback(func(): if run == _run: _chomp(1))
	tw.tween_interval(0.55)
	tw.tween_callback(func(): if run == _run: _chomp(2))
	tw.tween_interval(0.95)
	tw.tween_callback(func(): if run == _run: _done())

## A bite: half of it goes, then the rest, leaves and all
func _chomp(n: int) -> void:
	Sfx.play("carrot_bite", 1.0, 1.0 if n == 1 else 0.88)
	var at: Vector3 = barn.cam.project_position(_lips() + Vector2(0, _size().y * 0.03), HEAD_FAR - 0.25)
	for i in 7:
		barn.spawn_crumb(at, barn.cam.global_basis * Vector3(randf_range(-0.2, 0.8), randf_range(0.0, 0.7), randf_range(0.0, 0.3)), _crumb_mat(), randf_range(0.8, 1.5))
	if n == 1 and head: _show(false)
	else:
		carrot.visible = false
		if n == 1: return                           # (nobody to see: just the crunch, then the rest)
		Sfx.play("k_munch", 0.9, 1.0, false, 0.12)
		Sfx.play("k_munch", 0.7, 0.9, false, 0.5)
		for i in 3: _float_heart(i)

var _crumb: Material
func _crumb_mat() -> Material:
	if _crumb == null:
		_crumb = StandardMaterial3D.new()
		_crumb.albedo_color = Color("f5852a")
	return _crumb

func _done() -> void:
	eating = false
	Sfx.play("snuffle", 0.9, 1.2)
	_tools_back()

## A little pixel heart that floats up from its nose
func _float_heart(i: int) -> void:
	if _heart == null:
		var rows := [".kk.kk.", "krrkrrk", "krwrrrk", "krrrrrk", ".krrrk.", "..krk..", "...k..."]
		var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
		for y in 7:
			for x in 7: img.set_pixel(x, y, {"k": Color("5c1430"), "r": Color("ec4f5f"), "w": Color("ffd0c0")}.get(rows[y][x], Color(0, 0, 0, 0)))
		_heart = ImageTexture.create_from_image(img)
	var h := Sprite3D.new()
	h.texture = _heart
	h.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	h.pixel_size = 0.014 - i * 0.002
	h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.visible = false
	add_child(h)
	var up: Vector3 = barn.cam.project_position(_lips() + Vector2(_size().y * (-0.10 + i * 0.07), -_size().y * 0.15), HEAD_FAR - 0.3)
	h.global_position = up
	var tw := create_tween()
	tw.tween_interval(0.15 + i * 0.22)
	tw.tween_callback(func(): h.visible = true)
	tw.tween_method(func(k: float):
		h.global_position = up + Vector3(sin(k * 7.0 + i) * 0.03, k * 0.32, 0)
		h.modulate.a = 1.0 - smoothstep(0.65, 1.0, k), 0.0, 1.0, 1.2)
	tw.tween_callback(h.queue_free)


## A new hoof is up: the last animal's head goes, and if you're still holding a carrot the new one leans in
func new_animal() -> void:
	_run += 1
	eating = false
	if not held:
		carrot.visible = false
		if head: head.visible = false
		head = null
		lean = 0.0
	else: _call_head()

func _process(dt: float) -> void:
	time += dt
	if Game.scene != "barn" and (held or eating or lean > 0.0):      # left the barn: put it all away
		held = false
		new_animal()
		return
	if held: _carry()
	# the pail gives a wiggle under your mouse
	var up := 1.0 if over and not Game.paused else 0.0
	pail.scale = pail.scale.lerp(Vector3.ONE * (1.0 + 0.16 * up), minf(1.0, dt * 14.0))
	pail.rotation.z = lerpf(pail.rotation.z, sin(time * 9.0) * 0.07 * up, minf(1.0, dt * 14.0))
	# the head leans in while there's a carrot, and goes when it's gone
	if held or eating: lean = minf(1.0, lean + dt * 1.8)
	else:
		lean = maxf(0.0, lean - dt * 1.5)
		if lean <= 0.0 and head: head.visible = false; head = null
	# chewing
	if eating and not carrot.visible or eating and chew < 0.99: chew = 0.28 + 0.28 * sin(time * 15.0)
	elif not eating: chew = move_toward(chew, 0.0, dt * 4.0)
	_place_head()


# =====================================================================
#   self-test:  -- --day=2 --carrot-test            (--hoof=cow for another animal)
#   Takes a carrot, puts it back, takes another, feeds it, and checks the tool comes back.
# =====================================================================

func run_test() -> void:
	var fails := [0]
	var check := func(ok: bool, what: String):
		print(("PASS " if ok else "FAIL ") + what)
		if not ok: fails[0] += 1
	var mv := func(at: Vector2):
		var e := InputEventMouseMotion.new(); e.position = at
		barn._unhandled_input(e)
	var click := func(at: Vector2):
		for p in [true, false]:
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = p; e.position = at
			barn._unhandled_input(e)
	var wait := func(s: float): await get_tree().create_timer(s).timeout
	var shot := func(n: String):
		if DisplayServer.get_name() == "headless": return
		await Game.drawn()
		barn.get_viewport().get_texture().get_image().save_png("user://carrot_%s.png" % n)
	await wait.call(1.0)
	var money: float = Game.coins
	var at: Vector2 = barn.cam.unproject_position(PAIL_AT + Vector3(0, 0.12, 0))
	var middle := _size() * 0.5
	mv.call(middle)
	check.call(not over, "off the pail: nothing")
	mv.call(at); await wait.call(0.3)
	check.call(over, "the pail notices the mouse")
	await shot.call("1_hover")
	click.call(at); check.call(held and carrot.visible, "a carrot in hand")
	click.call(middle); check.call(not held and not carrot.visible, "a click elsewhere puts it back")
	await wait.call(0.4)
	click.call(at); mv.call(middle * Vector2(1.0, 0.7)); await wait.call(0.8)
	check.call(held and (head != null) == HEADS.has(Game.animal().id), "it leans in")
	var tools: Array = [barn.pick, barn.phases.shoeOff.nippers, barn.phases.shoeOff.pulloffs, barn.phases.wipe.rag]
	check.call(tools.all(func(t): return t == null or not t.visible), "the tool is out of the way")
	await shot.call("2_held")
	var lips := _lips()
	for k in 12:
		mv.call((middle * Vector2(1.0, 0.7)).lerp(lips + Vector2(_size().y * 0.1, 0), (k + 1) / 12.0))
		await get_tree().process_frame
	check.call(eating and not held, "it takes the carrot")
	await wait.call(0.4); await shot.call("3_bite")
	await wait.call(0.85); await shot.call("4_hearts")
	await wait.call(1.9)
	check.call(not eating and lean == 0.0 and head == null, "it goes back to standing")
	mv.call(middle)
	check.call(tools.any(func(t): return t != null and t.visible), "the tool is back in hand")
	check.call(Game.coins == money, "no pay for it: just being nice")
	click.call(at); barn.new_hoof(); await wait.call(0.8)
	check.call(held and carrot.visible, "a new hoof while you hold one: still in your hand")
	Game.paused = true; mv.call(middle); Game.paused = false
	click.call(middle)
	check.call(not held, "put back")
	print("CARROT TEST DONE, %d failed" % fails[0])
	get_tree().quit()
