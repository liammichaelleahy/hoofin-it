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
const CM := 0.0125                                # the head's size: units for each of its real cm (HEADS can say another)
const TURN := 0.16                                # it comes in side on, only this much turned to you (Liam, Dec 29: the goofy side profile)
const HEAD_FAR := 2.5                             # how far from the camera the head is
const HAND_FAR := 1.45                            # ...and the carrot in your hand
## Each animal's head (Liam, Dec 29: each its own): which model, its coat, mane and nose, and its size if not CM.
## The centaur and satyr have people's heads and necks, with their own colours already painted on.
const HEADS := {
	"quarter": ["horse", "b5703f", "f3ead8", "6b4436"], "clyde": ["clyde", "8a5230", "2c2224", "e6b3a6", 0.0134], "pony": ["horse", "c9a26b", "f0dfb8", "6b4a34", 0.0150],
	"donkey": ["donkey", "8a7f74", "4f4745", "e6dccb"], "pegasus": ["pegasus", "f2efe8", "fffdf6", "dcb8ae"], "unicorn": ["unicorn", "f6d3dc", "fff3f8", "e79ab4"],
	"hippocampus": ["hippocampus", "5e8f8a", "a5dcc4", "3f6f78"],
	"goat": ["goat", "d9cfbf", "f0e8d8", "a08078", 0.0147], "cow": ["cow", "ebe7df", "35302f", "e8a79c"], "ox": ["ox", "8a4a2c", "ecdcc2", "dba88a"],
	"reindeer": ["reindeer", "8d7b68", "efe8da", "4a3c38", 0.0129], "bison": ["bison", "4a3426", "5b3f2c", "2f2528"], "buffalo": ["buffalo", "4c5358", "2f3336", "2a2b30"],
	"moose": ["moose", "4f4036", "7d7063", "3a3030", 0.0113], "minotaur": ["minotaur", "503a2d", "2a1c17", "241a1c", 0.0119],
	"centaur": ["centaur", "", "", "", 0.0205], "satyr": ["satyr", "", "", "", 0.0195],
}
## On a wide window these stay near the edge of the screen, so only a little neck shows behind the head (Liam, Dec 30)
const FURTHEST := {"centaur": 0.48, "satyr": 0.48, "minotaur": 0.5}
const PEOPLE := ["centaur", "satyr"]              # their colours are painted on, and their mouths open in the paint too

var barn: Node3D
var pail: Node3D
var carrot: Node3D                  # the one in your hand
var heads := {}                     # the models, made when first needed
var head: Node3D                    # the one that's in, or null
var held := false
var eating := false
var over := false                   # the mouse is on the pail
var lean := 0.0                     # 0 the head is out of sight, 1 it's right in
var chew := 0.0                     # how far the jaw is open
var time := 0.0
var mouse := Vector2.ZERO
var _tint := ""                     # whose colours the head has on
var size := CM                      # how big this head is
var person := false
var furthest := INF                 # how far from the screen's edge its lips may come, in screen heights (FURTHEST)
var face: ShaderMaterial            # a person's face picture: slides between eyes open, a blink and mouth open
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
	var x := s.x * 0.5 - s.y * 0.465
	return Vector2(minf(x, s.y * furthest), s.y * 0.535)

func _reaches() -> bool:
	var tip: Vector2 = barn.cam.unproject_position(carrot.global_transform * Vector3(-0.15, 0, 0))
	return lean > 0.8 and (tip.distance_to(_lips()) < _size().y * 0.07 or mouse.x < _lips().x + _size().y * 0.06 and absf(mouse.y - _lips().y) < _size().y * 0.16)


# ---------- the head ----------

func _call_head() -> void:
	var id: String = Game.animal().get("id", "")
	if head: head.visible = false
	head = null
	lean = 0.0
	if not HEADS.has(id): return
	var h: Array = HEADS[id]
	if not heads.has(h[0]):
		heads[h[0]] = load("res://models/head_%s.glb" % h[0]).instantiate()
		add_child(heads[h[0]])
	head = heads[h[0]]
	head.visible = true
	size = h[4] if h.size() > 4 else CM
	person = id in PEOPLE
	furthest = FURTHEST.get(id, INF)
	if person: _dress_person()
	elif _tint != id:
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
	var at := _lips() + Vector2(-(1.0 - e) * maxf(s.y * 0.8, _lips().x + s.y * 0.12), sin(time * 1.7) * s.y * 0.006)
	var nod := sin(time * 1.7) * 0.02 + (sin(time * 11.0) * 0.02 if chew > 0.01 else 0.0)
	# everyone comes in from the side of the screen in profile, nose first
	var turn := Basis(Vector3.UP, -TURN)
	head.global_transform = Transform3D(barn.cam.global_basis * Basis(Vector3.BACK, nod) * turn * Basis.from_scale(Vector3.ONE * size * 100.0),
		barn.cam.project_position(at, HEAD_FAR))
	if person:
		face.set_shader_parameter("uv_offset", Vector2(0, 2.0 / 3.0 if chew > 0.3 or eating and carrot.visible else (1.0 / 3.0 if fmod(time, 3.4) < 0.12 else 0.0)))
	for j in _jaw(): j.rotation.z = -chew * (0.25 if person else 0.19)

func _dress_person() -> void:
	for n in head.find_children("*", "MeshInstance3D", true, false):
		var is_face := String(n.name) == "face"
		if n.get_surface_override_material(0) == null:
			Pix.paint_model(n, 2.0 if is_face else 2.5, {"rough": 0.9, "spec": 0.15, "dither": 0.2 if is_face else 0.4, "levels": 16.0 if is_face else 12.0, "of": String(head.name)})
		if is_face: face = n.get_surface_override_material(0)

func _jaw() -> Array:
	return head.find_children("jaw*", "MeshInstance3D", true, false) if head else []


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
	var to := Transform3D(barn.cam.global_basis * Basis(Vector3.BACK, 0.05) * Basis.from_scale(Vector3.ONE * CM * 128.0),
		lips + barn.cam.global_basis * (Vector3(9.0, -5.2, 1.0) if not person else Vector3(5.8, -0.6, 1.2)) * size)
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
	if n == 1: _show(false)
	else:
		carrot.visible = false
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

## -- --heads-test : a picture of every animal's head as it leans in, and one of it biting
## (add --only=clyde,centaur for just those)
func heads_test() -> void:
	await get_tree().create_timer(1.0).timeout
	var only: Array = []
	for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
	for id in HEADS:
		if only and id not in only: continue
		Game.horse = Game.animal_index(id)
		barn.new_hoof()
		await get_tree().create_timer(0.9).timeout
		held = true
		mouse = _size() * Vector2(0.55, 0.32)
		_show(true); _call_head(); lean = 1.0
		print(id, " starts at ", head.global_position, " on screen ", barn.cam.unproject_position(head.global_position))
		await Game.drawn()                       # the very first frame: it must still be out of sight
		barn.get_viewport().get_texture().get_image().save_png("user://head_%s_first.png" % id)
		await get_tree().process_frame
		lean = 0.7; set_process(false); _place_head()      # held still partway in, or saving the pictures takes so long that it's there already
		await get_tree().process_frame
		await Game.drawn()
		barn.get_viewport().get_texture().get_image().save_png("user://head_%s_in.png" % id)
		set_process(true)
		lean = 1.0
		await get_tree().create_timer(0.1).timeout
		await Game.drawn()
		barn.get_viewport().get_texture().get_image().save_png("user://head_%s.png" % id)
		_feed(); await get_tree().create_timer(0.5).timeout
		await Game.drawn()
		barn.get_viewport().get_texture().get_image().save_png("user://head_%s_bite.png" % id)
		_run += 1; eating = false; carrot.visible = false
	print("HEADS TEST DONE, %d heads" % (only.size() if only else HEADS.size()))
	get_tree().quit()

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
	check.call(held and head != null, "it leans in")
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
