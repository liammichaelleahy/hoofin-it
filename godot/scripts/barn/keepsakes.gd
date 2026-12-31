extends Node3D
## The barn fills up as you play (Liam, Dec 27: "each time you discover a new animal you get something new that hangs
## in the back", "the old tools hanging up", and a little of the season).
## - A keepsake from each kind of animal, once you've finished its first hoof (PLACES says where each one goes).
## - Every tool you replace goes up on the board under the shelf, where you can swap back to it (tool_rack.gd).
## - A small touch of the season each day (_season), only round the edges, so the wall stays dark behind the hoof.
## Which things, and where, are Claude's stand-ins. Models: blender/keepsakes/build.py.
##
## Nothing here is saved by itself: it's all worked out from the animals met and the tools owned. The scene viewer shows everything up to the day it's on.

const Pix := preload("res://scripts/look/pix.gd")
const ToolRack := preload("res://scripts/barn/tool_rack.gd")

const POST := -3.185               # the front of the posts
const WALL := -3.585               # the back wall
## animal id -> [where, how it's turned (degrees), size]
const PLACES := {
	"quarter": [Vector3(-1.62, 0.665, WALL), Vector3(0, 0, 3), 1.0],       # its old shoe over a nail, under the drawing (Liam, Dec 30: nothing overlaps)
	"pony": [Vector3(-1.62, 1.04, WALL), Vector3(0, 0, -2), 0.92],         # a drawing of it, by the left post
	"clyde": [Vector3(2.94, 0.46, WALL + 0.06), Vector3(0, 0, 4), 0.9],    # one of its giant shoes, over the stall
	"donkey": [Vector3(-1.93, 0.0, -2.46), Vector3(3, 12, 0), 0.74],     # a straw hat, on the hay (at the far left a MacBook-shaped window cut it off)
	"goat": [Vector3(1.38, 0.37, -3.46), Vector3(0, -12, 0), 0.82],         # a tin can with a bite out of it, on the sill
	"cow": [Vector3(-1.30, 1.36, -3.06), Vector3(0, 12, 3), 0.95],         # a cowbell, on the beam
	"ox": [Vector3(1.80, 1.36, -3.40), Vector3.ZERO, 0.84],                # a yoke, over the window
	"reindeer": [Vector3(2.32, 1.10, POST), Vector3.ZERO, 0.95],           # sleigh bells, on the right post, above day 5's ivy
	"bison": [Vector3(-2.27, -0.02, -2.235), Vector3(0, -5, 0), 0.95],      # a blanket, over the hay
	"buffalo": [Vector3(-0.98, 1.36, -3.06), Vector3(0, 10, 0), 0.8],      # a paper lantern, on the beam
	"moose": [Vector3(0.85, 1.06, -3.50), Vector3.ZERO, 0.68],             # antlers, between the leg and the window
	"centaur": [Vector3(2.02, -1.05, -2.98), Vector3(0, -14, 0), 0.95],    # a shield, against the right post
	"satyr": [Vector3(2.32, 0.03, POST), Vector3.ZERO, 0.9],               # reed pipes, on the right post
	"pegasus": [Vector3(-1.60, 0.30, WALL + 0.08), Vector3.ZERO, 1.0],            # a feather, under the horseshoe
	"hippocampus": [Vector3(1.60, 0.37, -3.46), Vector3(0, 14, 0), 0.62],  # a conch, on the sill
	"unicorn": [Vector3(1.92, 1.22, -3.47), Vector3.ZERO, 0.95],           # a string of coloured glass, in the window
	"minotaur": [Vector3(-1.93, -1.03, -1.78), Vector3(0, -8, 0), 0.85],    # the maze's ball of thread, on the floor by the hay
}
var barn: Node3D
var things := {}                   # animal id -> its keepsake, all of them, shown or not
var rack: Node3D                   # your old tools (tool_rack.gd)
var season_day := 0
var season: Node3D
var _late := false                 # tools changed while the shed was open: they go up when it shuts


func _ready() -> void:
	Game.changed.connect(_season)      # (the day can jump, in the scene viewer say, without a refresh)
	var all := Pix.model("res://models/keepsakes.glb", 0.95, {"spec": 0.25, "rough": 0.75, "dither": 0.42, "levels": 12.0})
	for id in PLACES:
		var n: Node3D = all.get_node(id)
		n.get_parent().remove_child(n)
		add_child(n)
		_put(n, PLACES[id])
		n.visible = false
		things[id] = n
	rack = ToolRack.new()
	rack.barn = barn
	rack.setup(all)
	add_child(rack)
	all.free()
	Game.tools_changed.connect(_tools_changed)
	Game.tool_shed_toggled.connect(func(open): if not open and _late: _late = false; refresh(true))
	refresh()

func _put(n: Node3D, place: Array) -> void:
	n.position = place[0]
	n.rotation_degrees = place[1]
	n.scale = Vector3.ONE * place[2]

func _tools_changed() -> void:
	if Game.shed_open: _late = true
	else: refresh()


# ---------- what's up ----------

## Has this animal left its keepsake? Once its first hoof is done (the scene viewer: everything up to its day)
static func has(id: String) -> bool:
	if Game.viewing or "--full-barn" in OS.get_cmdline_user_args():
		for d in mini(Game.day, Game.rules.DAY_ANIMALS.size()):
			if id in Game.rules.DAY_ANIMALS[d]: return true
		return false
	return Game.animals_met.get(Game.ANIMALS[Game.animal_index(id)].breed, 0) >= 1

## Put up what should be up. show: anything new arrives with a little sparkle.
func refresh(show := false) -> void:
	for id in things:
		var want := has(id)
		if want and not things[id].visible and show: _arrive(things[id], PLACES[id][2])
		things[id].visible = want
	for key in rack.refresh():
		if show: _arrive(rack.hung[key].node, rack.hung[key].node.scale.x)
	_season()

## Your first hoof of this animal is done: its keepsake turns up (barn.gd, a moment after you're paid)
func hoof_done() -> void:
	var before := things.values().filter(func(n): return n.visible).size()
	refresh(true)
	if things.values().filter(func(n): return n.visible).size() > before: Game.teach("keepsake")

func _arrive(n: Node3D, size: float) -> void:
	n.scale = Vector3.ONE * size * 0.01
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * size, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("ding", 0.45, 1.25)
	Sfx.play("settle", 0.35)
	var at := n.global_position + Vector3(0, -0.12, 0.12)
	for i in 3: get_tree().create_timer(0.12 + 0.14 * i).timeout.connect(func():
		if is_instance_valid(barn) and barn.magic: barn.magic.glitter(at, Color("ffe07a"), 5, 0.16))


# ---------- the season ----------

## Day 2 meadow flowers, day 3 pumpkins, day 4 icicles and a little snow, day 5 ivy with star flowers
func _season() -> void:
	if season_day == Game.day: return
	season_day = Game.day
	if barn and barn.has_node("Set"): barn.get_node("Set").set_season(Game.day)      # ... and out of the window
	if season: season.queue_free(); season = null
	if Game.day < 2: return
	season = Node3D.new(); add_child(season)
	var all := Pix.model("res://models/barn_seasons.glb", 0.95, {"spec": 0.2, "rough": 0.8, "dither": 0.42, "levels": 12.0})
	var put := func(n: String, at: Vector3, turn := 0.0, size := 1.0) -> void:
		var c: Node3D = all.get_node(n).duplicate()
		season.add_child(c)
		_put(c, [at, Vector3(0, turn, 0), size])
	match Game.day:
		2:
			put.call("flowers", Vector3(1.98, -1.05, -2.92), 0.0, 1.15)
			put.call("flowers", Vector3(1.10, -1.05, -3.05))
			put.call("flowers", Vector3(2.62, -1.05, -2.75), 160.0, 1.1)
			put.call("flowers", Vector3(-1.42, -1.05, -2.35), 40.0, 0.9)
		3:
			put.call("pumpkin", Vector3(1.18, -1.05, -2.45), -20.0, 1.0)
			put.call("pumpkin", Vector3(-1.62, -1.05, -2.0), 40.0, 0.8)
		4:
			for i in 7: put.call("icicles", Vector3(-3.0 + i * 1.0, 1.42, -3.13), 180.0 * (i % 2))
			put.call("drift", Vector3(1.7, 0.36, -3.42), 0.0, 1.35)
			put.call("drift", Vector3(1.12, -1.05, -2.9), 0.0, 1.3)
			put.call("drift", Vector3(2.75, -1.05, -2.6), 0.0, 1.5)
			put.call("drift", Vector3(-2.1, -1.05, -1.95), 0.0, 1.4)
		_:
			put.call("ivy", Vector3(-2.05, -0.12, POST), 0.0, 1.0)
			put.call("ivy", Vector3(2.32, -1.05, POST), 0.0, 1.0)
	all.free()


# ---------- photos:  -- --day=1 --hoof=quarter --full-barn --keepsake-photos ----------
# A close-up of every keepsake where it hangs, on the day it turns up, with the hoof and the menus out of the way, and both
# sides of the wall with all of them up. Pictures: user://photo_<animal>.png, photo_wall_left.png, photo_wall_right.png

func take_photos() -> void:
	await get_tree().create_timer(1.0).timeout
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	barn.done = true
	barn.hoof.visible = false
	barn.pick.visible = false
	for n in barn.get_node("Set").get_children():
		if n.get_script() == preload("res://scripts/barn/holder.gd"): n.visible = false
	for d in Game.rules.DAY_ANIMALS.size():
		Game.day = d + 1
		refresh()
		for id in Game.rules.DAY_ANIMALS[d]:
			if not things.has(id): continue
			var box := AABB(); var first := true
			for mi in things[id].find_children("*", "MeshInstance3D", true, false) + ([things[id]] if things[id] is MeshInstance3D else []):
				var b: AABB = mi.global_transform * mi.get_aabb()
				box = b if first else box.merge(b); first = false
			var far: float = barn.cam_pos.distance_to(box.get_center())
			await _photo(id, box.get_center(), rad_to_deg(2.0 * atan(maxf(box.size.y, box.size.x * 0.75) * 0.95 / far)))
	await _photo("wall_left", Vector3(-1.95, 0.5, -3.4), 26.0)
	await _photo("wall_right", Vector3(2.0, 0.35, -3.4), 28.0)
	print("PHOTOS DONE")
	get_tree().quit()

func _photo(n: String, at: Vector3, fov: float) -> void:
	barn.cam.fov = fov
	barn.cam_look = at
	await get_tree().create_timer(0.25).timeout
	await Game.drawn()
	get_viewport().get_texture().get_image().save_png("user://photo_%s.png" % n)


# ---------- photos of each animal with its keepsake:  -- --day=1 --hoof=quarter --full-barn --keepsake-boards ----------
# (add --only=cow,ox for just those). For the review doc (Liam, Dec 30): the animal leaning in, its face, its hoof, the
# keepsake by itself from two sides, and the barn with and without the hoof. tools/art/keepsake_boards.py puts them
# together, and circles the keepsake at the place printed here. Pictures: user://<animal>_<what>.png

func take_boards() -> void:
	await get_tree().create_timer(1.0).timeout
	var only: Array = Game.rules.DAY_ANIMALS.reduce(func(a, b): return a + b, [])
	for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
	var holders: Array = barn.get_node("Set").get_children().filter(func(n): return n.get_script() == preload("res://scripts/barn/holder.gd"))
	var fov: float = barn.cam.fov
	var look: Vector3 = barn.cam_look
	var carrots: Node3D = barn.carrots
	for d in Game.rules.DAY_ANIMALS.size():
		for id in Game.rules.DAY_ANIMALS[d]:
			if id not in only: continue
			Game.day = d + 1
			Game.horse = Game.animal_index(id)
			barn.hoof.set_horse()
			barn.new_hoof()
			refresh()
			barn.done = true
			carrots._hide_tools()
			for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
			await get_tree().create_timer(1.1).timeout         # the old mud bits fall away
			var box := _box(things[id])
			var on := Rect2(barn.cam.unproject_position(box.get_center()), Vector2.ZERO)
			for i in 8: on = on.expand(barn.cam.unproject_position(box.get_endpoint(i)))
			var whole: Vector2 = barn.get_viewport().get_visible_rect().size
			print("PLACE %s %.4f %.4f %.4f %.4f" % [id, on.position.x / whole.x, on.position.y / whole.y, on.end.x / whole.x, on.end.y / whole.y])
			await _save(id + "_with")
			barn.cam_look = Vector3(0, 0, 0.1)
			barn.cam.fov = fov * 0.72
			await _save(id + "_hoof")
			barn.cam_look = look
			barn.cam.fov = fov
			carrots.set_process(false)
			carrots._call_head()
			carrots.lean = 1.0
			carrots._place_head()
			await _save(id + "_animal")
			await _studio(id + "_face", carrots.head, [-76.0 if carrots.person else -55.0], 0.06, 0.62 if carrots.person else 0.8, not carrots.person)
			carrots.head.visible = false
			carrots.set_process(true)
			barn.hoof.visible = false
			for n in holders: n.visible = false
			await _save(id + "_without")
			barn.hoof.visible = true
			for n in holders: n.visible = true
			await _studio(id + "_thing", things[id], [0.0, 50.0], 0.3, 1.1)
	print("BOARDS DONE")
	get_tree().quit()

## The ideas for the Pony's and the Clydesdale's (Liam, Dec 30: "give me options"):  -- --day=1 --hoof=quarter --full-barn --keepsake-options
## Each one by itself and where it would go, with and without the hoof. Only for pictures: none of them is in the game.
const IDEAS := {
	"pony_a": [Vector3(-1.5, -1.05, -2.0), Vector3(0, 0, 17), 0.95],
	"pony_b": [Vector3(-1.52, -1.05, -2.1), Vector3(0, 14, 0), 1.1],
	"pony_c": [Vector3(-1.50, -1.05, -2.1), Vector3(0, 0, 0), 1.0],
	"clyde_a": [Vector3(-1.98, -1.05, -1.74), Vector3(0, 8, 0), 0.8],
	"clyde_b": [Vector3(-1.62, 1.24, WALL), Vector3.ZERO, 0.72],
	"clyde_c": [Vector3(1.55, -1.05, -2.3), Vector3(0, 0, 0), 0.95],
}

func take_options() -> void:
	await get_tree().create_timer(1.0).timeout
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var all := Pix.model("res://models/keepsake_options.glb", 0.95, {"spec": 0.25, "rough": 0.75, "dither": 0.42, "levels": 12.0})
	Game.day = 1
	refresh()
	barn.done = true
	barn.carrots._hide_tools()
	for id in IDEAS:
		var n: Node3D = all.get_node(id)
		n.get_parent().remove_child(n)
		add_child(n)
		_put(n, IDEAS[id])
		things.pony.visible = false; things.clyde.visible = false
		var box := _box(n)
		var on := Rect2(barn.cam.unproject_position(box.get_center()), Vector2.ZERO)
		for i in 8: on = on.expand(barn.cam.unproject_position(box.get_endpoint(i)))
		var whole: Vector2 = barn.get_viewport().get_visible_rect().size
		print("IDEA %s %.4f %.4f %.4f %.4f" % [id, on.position.x / whole.x, on.position.y / whole.y, on.end.x / whole.x, on.end.y / whole.y])
		await _save(id + "_with")
		await _studio(id + "_thing", n, [0.0, 50.0], 0.3, 1.1)
		n.visible = false
	all.free()
	print("OPTIONS DONE")
	get_tree().quit()

func _box(of: Node3D) -> AABB:
	var box := AABB(); var first := true
	for mi in of.find_children("*", "MeshInstance3D", true, false) + ([of] if of is MeshInstance3D else []):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b); first = false
	return box

func _save(n: String) -> void:
	await get_tree().create_timer(0.15).timeout
	await Game.drawn()
	get_viewport().get_texture().get_image().save_png("user://%s.png" % n)

## A copy of this by itself on a plain background, turned each of these ways (degrees), seen from a little above
func _studio(n: String, what: Node3D, turns: Array, above: float, near: float, face := false) -> void:
	for i in turns.size():
		var vp := SubViewport.new()
		vp.size = Vector2i(960, 800); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var we := WorldEnvironment.new(); we.environment = Environment.new()
		we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color("6b7a86")
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color("dfe3f2"); we.environment.ambient_light_energy = 0.55
		vp.add_child(we)
		var sun := DirectionalLight3D.new(); sun.light_energy = 0.9; sun.light_color = Color("fff0d4"); vp.add_child(sun)
		sun.look_at_from_position(Vector3(-1.9, 2.6, 1.9), Vector3.ZERO)
		var c: Node3D = what.duplicate()
		c.visible = true
		c.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turns[i])), Vector3.ZERO)
		vp.add_child(c)
		var box := _box(c)
		if face:                              # only the head, not the long neck (its lips are at the middle of the model)
			var low := -0.3; var tall := box.end.y - low
			box = AABB(Vector3(-0.17 - tall * 0.5, low, -0.1), Vector3(tall, tall, 0.2))
		var r := box.size.length() * 0.5
		var cam := Camera3D.new(); cam.fov = 28.0; cam.near = r * 0.05; cam.far = r * 40.0
		vp.add_child(cam)
		cam.look_at_from_position(box.get_center() + Vector3(0, above, 1).normalized() * r / tan(deg_to_rad(14.0)) * near, box.get_center())
		for f in 6: await get_tree().process_frame
		await Game.drawn()
		vp.get_texture().get_image().save_png("user://%s%s.png" % [n, i if turns.size() > 1 else ""])
		vp.queue_free()


# ---------- self-test:  -- --day=2 --hoof=pony --keepsake-test ----------
# Finishes hooves, buys tools and sleeps, and checks the wall after each. Pictures: user://keepsake_*.png

func run_test() -> void:
	var bad := [0]
	var check := func(ok: bool, words: String) -> void:
		print(("PASS " if ok else "FAIL ") + words)
		if not ok: bad[0] += 1
	var up := func() -> Array: return things.keys().filter(func(id): return things[id].visible)
	var shot := func(n: String) -> void:
		await Game.drawn()
		get_viewport().get_texture().get_image().save_png("user://keepsake_%s.png" % n)
	var wait := func(sec: float) -> void: await get_tree().create_timer(sec).timeout
	await wait.call(1.0)
	check.call(up.call().is_empty() and rack.hung.is_empty() and not rack.board.visible, "a new barn has nothing extra on the wall")
	var no: int = barn.hoof_no
	barn.finish_hoof()
	check.call(up.call().is_empty(), "nothing the instant you're paid")
	await wait.call(0.75)
	await shot.call("arrives")
	await wait.call(0.6)
	check.call(up.call() == ["pony"] and Game.taught.has("keepsake"), "the pony's drawing turns up, and Hollis says so")
	check.call(absf(things.pony.scale.x - PLACES.pony[2]) < 0.01, "... at its full size")
	while barn.hoof_no == no or barn.hoof_moving > 0: await wait.call(0.1)
	Game.horse = Game.animal_index("pony"); barn.finish_hoof()
	await wait.call(1.2)
	check.call(up.call() == ["pony"], "a second pony doesn't bring another")
	# tools: up when the shed shuts, one for each you replace
	Game.coins = 100000
	Game.open_tool_shed(); Game.buy_tool("pick"); Game.buy_tool("pick"); Game.buy_tool("hammer")
	check.call(rack.hung.is_empty(), "nothing goes up while the tool shed is open")
	Game.close_tool_shed()
	await wait.call(0.8)
	check.call(rack.hung.keys() == ["1 pick 0", "1 pick 1", "1 hammer 0"] and rack.board.visible, "the three tools you replaced are on the board")
	await shot.call("tools")
	# click the loop knife: you have it, and the hoof knife hangs up instead
	while barn.hoof_moving > 0 or barn.done: await wait.call(0.1)
	var mouse := func(at: Vector2, press := false) -> void:
		var e: InputEvent = InputEventMouseButton.new() if press else InputEventMouseMotion.new()
		if press: e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true
		e.position = at
		barn._unhandled_input(e)
	var knife: Vector2 = rack.screen_box("1 pick 1").get_center()
	var coins: float = Game.coins
	mouse.call(knife); check.call(rack.over == "1 pick 1", "the loop knife notices the mouse")
	await wait.call(0.3); await shot.call("tools_over")
	mouse.call(knife, true)
	await wait.call(0.7)
	check.call(Game.tools.pick == 1 and Game.owned("pick") == 2 and Game.tool_tier("pick").name == "Loop knife", "a click puts it in your hand")
	check.call(rack.hung.has("1 pick 0") and rack.hung.has("1 pick 2") and not rack.hung.has("1 pick 1"), "the hoof knife hangs in its place")
	check.call(barn.pick_tier == 1 and Game.next_tool("pick").name == "Hoof grinder" and Game.coins == coins, "the tool shed still sells the next one up, and swapping is free")
	mouse.call(get_viewport().get_visible_rect().size * 0.5)
	check.call(rack.over == "", "off the rack, it lets go")
	await shot.call("tools_swapped")
	# dragging across the board does nothing, and letting go there still reaches the tool in your hand
	var let_go := func(at: Vector2) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = false; e.position = at
		barn._unhandled_input(e)
	var hoof_knife: Vector2 = rack.screen_box("1 pick 2").get_center()
	mouse.call(get_viewport().get_visible_rect().size * 0.5, true)
	mouse.call(hoof_knife)
	check.call(rack.over == "" and rack.held, "dragging across the board does nothing")
	let_go.call(hoof_knife)
	check.call(not rack.held and Game.tools.pick == 1, "letting go over it doesn't swap")
	# halfway through trimming and nailing
	var tools_now: Dictionary = Game.tools.duplicate(); var phase_now: String = barn.phase
	Game.tools.trim = 2; Game.tools.hammer = 2; refresh()
	barn._start_phase("trim")
	await wait.call(0.2)
	var rasp_at: Vector2 = rack.screen_box("1 trim 1").get_center()
	mouse.call(rasp_at); mouse.call(rasp_at, true); let_go.call(rasp_at)
	await wait.call(0.2)
	var tr: Node3D = barn.phases.trim
	mouse.call(get_viewport().get_visible_rect().size * 0.5)
	check.call(Game.tools.trim == 1 and tr.tool() == tr.rasp and tr.rasp.visible and not tr.electric.visible and not tr.down and rack.hung.has("1 trim 2"), "trimming: the rasp takes over from the electric trimmer")
	barn._start_phase("shoeOn")
	await wait.call(1.0)
	var on: Node3D = barn.phases.shoeOn
	Game.take_tool("hammer", 0)
	on._drive(on.spots[0], 3); on._drive(on.spots[0], 3)
	Game.take_tool("hammer", 2)
	check.call(on._drive(on.spots[0], 1) == 0.0 and on.spots[0].done, "nailing: swapping to a stronger hammer finishes the nail")
	Game.tools = tools_now; Game.best_tools = {"pick": 2}; refresh()
	barn._start_phase(phase_now)
	Game.autosave(); Game.load_game(); refresh()
	check.call(Game.tools.pick == 1 and Game.owned("pick") == 2, "the save remembers both")
	# the tool shed starts over on day 4, and the old ones come down
	Game.day = 3; Game.start_day()
	await wait.call(0.2)
	check.call(rack.hung.is_empty() and not rack.board.visible, "day 4: the old shed's tools are gone")
	check.call(Game.owned("pick") == 0, "... and today's shed starts at the bottom")
	# saved and loaded
	Game.autosave(); Game.reset_run()
	check.call(not has("pony"), "a new run starts bare")
	Game.load_game(); refresh()
	check.call(up.call() == ["pony"] and rack.hung.is_empty(), "it all comes back from the save")
	# everything there is, on its own spot, with no more tools than pegs
	for a in Game.ANIMALS: check.call(PLACES.has(a.id), "%s has a keepsake" % a.breed)
	for d in [2, 3, 4, 5]:
		Game.day = d
		for k in Game.tools: Game.tools[k] = Game.TOOLS[k].tiers.size() - 1
		refresh()
		var today: Array = rack.hung.keys()
		var sizes: Array = rack.hung.values().map(func(h): return snappedf(h.node.scale.x, 0.01))
		today.sort_custom(func(a, b): return rack.hung[a].at.x < rack.hung[b].at.x)
		var last := -INF; var apart := true
		for k in today:
			var r: Rect2 = rack.screen_box(k)
			apart = apart and r.position.x > last - 1.0; last = r.end.x
		check.call(today.size() == 7 + int(d == 4) and sizes.min() > 0.55 and apart and rack.screen_box(today[0]).position.x >= 0.0, "day %d: %d old tools side by side, all on the screen, sizes %s" % [d, today.size(), sizes])
		await wait.call(0.3)
		await shot.call("rack_day%d" % d)
	print("KEEPSAKE TEST: %d failed" % bad[0])
	get_tree().quit()
