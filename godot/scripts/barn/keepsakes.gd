extends Node3D
## The barn fills up as you play (Liam, Dec 27: "each time you discover a new animal you get something new that hangs
## in the back", "the old tools hanging up", and a little of the season).
## - A keepsake from each kind of animal, once you've finished its first hoof (PLACES says where each one goes).
## - Every tool you replace goes up on the peg rail under the shelf. When the tool shed starts over, that shed's old
##   tools come down and the best three you had go up on the favourites' rail under the window.
## - A small touch of the season each day (_season), only round the edges, so the wall stays dark behind the hoof.
## Which things, and where, are Claude's stand-ins. Models: blender/keepsakes/build.py.
##
## Nothing here is saved by itself: it's all worked out from the animals met and the tools owned (Game.old_best
## remembers the last ones of each shed). The scene viewer shows everything up to the day it's on.

const Pix := preload("res://scripts/look/pix.gd")
const Tools := preload("res://scripts/shoes/tools.gd")
const Picks := preload("res://scripts/barn/picks.gd")

const POST := -3.185               # the front of the posts
const WALL := -3.585               # the back wall
## animal id -> [where, how it's turned (degrees), size]
const PLACES := {
	"quarter": [Vector3(-1.72, 0.77, WALL), Vector3(0, 0, -3), 1.0],       # its old shoe, by the left post (Liam, Dec 29)
	"pony": [Vector3(-1.60, 1.02, WALL), Vector3(0, 0, -2), 0.92],         # a drawing of it, by the left post
	"clyde": [Vector3(2.94, 0.46, WALL + 0.06), Vector3(0, 0, 4), 0.9],    # one of its giant shoes, over the stall
	"donkey": [Vector3(-2.72, -0.03, -2.44), Vector3(6, 20, 0), 0.78],     # a straw hat, on the hay
	"goat": [Vector3(1.37, 0.37, -3.46), Vector3(0, -10, 0), 0.95],        # a chewed tin of daisies, on the sill
	"cow": [Vector3(-1.30, 1.36, -3.06), Vector3(0, 12, 3), 0.95],         # a cowbell, on the beam
	"ox": [Vector3(1.80, 1.36, -3.40), Vector3.ZERO, 0.84],                # a yoke, over the window
	"reindeer": [Vector3(2.32, 0.62, POST), Vector3.ZERO, 0.95],           # sleigh bells, on the right post
	"bison": [Vector3(-2.27, -0.02, -2.235), Vector3(0, -5, 0), 0.95],      # a blanket, over the hay
	"buffalo": [Vector3(-0.98, 1.36, -3.06), Vector3(0, 10, 0), 0.8],      # a paper lantern, on the beam
	"moose": [Vector3(0.97, 1.06, -3.50), Vector3.ZERO, 0.72],             # antlers, between the leg and the window
	"centaur": [Vector3(2.02, -1.05, -2.98), Vector3(0, -14, 0), 0.95],    # a shield, against the right post
	"satyr": [Vector3(2.32, 0.03, POST), Vector3.ZERO, 0.9],               # reed pipes, on the right post
	"pegasus": [Vector3(-1.62, 0.46, WALL + 0.08), Vector3.ZERO, 1.0],            # a feather, under the horseshoe
	"hippocampus": [Vector3(1.60, 0.37, -3.46), Vector3(0, 14, 0), 0.62],  # a conch, on the sill
	"unicorn": [Vector3(1.92, 1.22, -3.47), Vector3.ZERO, 0.95],           # a string of coloured glass, in the window
	"minotaur": [Vector3(-1.98, -0.03, -2.50), Vector3(0, -8, 0), 0.8],    # the maze's ball of thread, on the hay
}
const RAIL := Vector3(-3.07, 0.38, WALL)          # the rail for the tools you've replaced: 8 pegs
const PEGS := 8
const PEG_STEP := 0.134
const BEST_RAIL := Vector3(1.70, 0.13, WALL)      # ... and for your favourites from the last sheds: 6
const BEST_STEP := 0.146
const CLEAR := 0.045               # the backs of the tools hang this far off the wall, in front of the rail's board (Liam, Dec 29)
const LINES := ["pick", "trim", "hammer"]

var barn: Node3D
var things := {}                   # animal id -> its keepsake, all of them, shown or not
var rails := []                    # [the rail for replaced tools, the favourites' rail]
var hung := {}                     # "act line tier" -> the tool on its peg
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
	for r in [["rail_tools", RAIL], ["rail_best", BEST_RAIL]]:
		var n: Node3D = all.get_node(r[0])
		n.get_parent().remove_child(n)
		add_child(n)
		n.position = r[1]
		rails.append(n)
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

## The old tools that belong on the wall now: [[act, line, tier, rail (0 or 1)], ...]
static func old_tools() -> Array:
	var out := []
	var act := Game.act()
	for line in LINES:
		for t in int(Game.tools[line]): out.append([act, line, t, 0])
	for a in range(1, act):
		var best: Dictionary = Game.old_best.get(a, {})
		for line in LINES:
			if Game.viewing or "--full-barn" in OS.get_cmdline_user_args(): out.append([a, line, _shed(a)[line].tiers.size() - 1, 1])
			elif best.has(line): out.append([a, line, int(best[line]), 1])
	return out

static func _shed(act: int) -> Dictionary:
	return [Game.rules.TOOLS, Game.rules.TOOLS_ACT2, Game.rules.TOOLS_ACT3][act - 1]

## Put up what should be up. show: anything new arrives with a little sparkle.
func refresh(show := false) -> void:
	for id in things:
		var want := has(id)
		if want and not things[id].visible and show: _arrive(things[id], PLACES[id][2])
		things[id].visible = want
	var want := {}
	var small := {}                # the ones on the crowded rail
	var at := [0, 0]
	for t in old_tools():
		var key := "%d %s %d" % [t[0], t[1], t[2]]
		var rail: int = t[3]
		if rail == 0: small[key] = true
		var n: int = at[rail]; at[rail] += 1
		var x := (n - (PEGS - 1) / 2.0) * PEG_STEP if rail == 0 else (n - 2.5) * BEST_STEP
		want[key] = (RAIL if rail == 0 else BEST_RAIL) + Vector3(x, 0, CLEAR)
	for key in hung.keys():
		if not want.has(key):
			hung[key].queue_free()
			hung.erase(key)
	for key in want:
		var fresh: bool = not hung.has(key)
		if fresh:
			var k: PackedStringArray = key.split(" ")
			hung[key] = _hang(int(k[0]), k[1], int(k[2]), Vector2(0.125, 0.31) if key in small else Vector2(0.165, 0.38))
			add_child(hung[key])
		hung[key].position = want[key]
		if fresh and show: _arrive(hung[key], 1.0)
	rails[0].visible = at[0] > 0
	rails[1].visible = at[1] > 0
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


# ---------- the old tools ----------

static func _file(act: int, line: String, tier: int) -> String:
	match line:
		"pick": return [Picks.PICKS, Picks.PICKS_ACT2, Picks.PICKS_ACT3][act - 1][tier].file
		"trim": return [Tools.NIPPERS, Tools.RASPS, Tools.ELECTRICS][tier][act - 1].file
	return Tools.HAMMERS[act - 1][tier].file

## A tool hung from its peg: long side up and down, its working end at the bottom, its flat side to the wall
func _hang(act: int, line: String, tier: int, most: Vector2) -> Node3D:
	var g := Node3D.new()
	var n: Node3D = load(_file(act, line, tier)).instantiate()
	var box := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D(); var p: Node = mi
		while p != n: t = p.transform * t; p = p.get_parent()
		var b: AABB = t * mi.mesh.get_aabb()
		box = b if first else box.merge(b); first = false
	var s := box.size
	var up := s.max_axis_index(); var thin := s.min_axis_index(); var side := 3 - up - thin
	var ax := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	ax[up] = Vector3.UP; ax[thin] = Vector3.BACK; ax[side] = Vector3.RIGHT
	var b := Basis(ax[0], ax[1], ax[2])
	if b.determinant() < 0: b = Basis(Vector3.RIGHT if side != 0 else Vector3.LEFT, 0) * Basis(ax[0] * (-1 if side == 0 else 1), ax[1] * (-1 if side == 1 else 1), ax[2] * (-1 if side == 2 else 1))
	if up == 2: b = Basis(Vector3.BACK, PI) * b
	var size := minf(most.y / s[up], most.x / s[side])
	Pix.paint_model(n, snappedf(0.95 * size, 0.05), {"dither": 0.42, "spec": 0.3, "levels": 12.0})
	n.transform = Transform3D(b.scaled(Vector3.ONE * size), -(b * box.get_center()) * size - Vector3(0, s[up] * size * 0.5 - 0.03, -s[thin] * size * 0.5))
	g.add_child(n)
	g.rotation.z = 0.05 * sin(tier * 9.0 + act * 4.0 + LINES.find(line) * 2.0)
	return g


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
	check.call(up.call().is_empty() and hung.is_empty() and not rails[0].visible, "a new barn has nothing extra on the wall")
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
	check.call(hung.is_empty(), "nothing goes up while the tool shed is open")
	Game.close_tool_shed()
	await wait.call(0.8)
	check.call(hung.keys() == ["1 pick 0", "1 pick 1", "1 hammer 0"] and rails[0].visible and not rails[1].visible, "the three tools you replaced are on the rail")
	await shot.call("tools")
	# the tool shed starts over on day 4: the best three move under the window
	Game.day = 3; Game.start_day()
	await wait.call(0.2)
	check.call(Game.old_best == {1: {"pick": 2, "trim": 0, "hammer": 1}}, "the game remembers what you had")
	check.call(hung.keys() == ["1 pick 2", "1 trim 0", "1 hammer 1"] and not rails[0].visible and rails[1].visible, "day 4: the best three are the favourites")
	# saved and loaded
	Game.autosave(); Game.reset_run()
	check.call(Game.old_best.is_empty() and not has("pony"), "a new run starts bare")
	Game.load_game(); refresh()
	check.call(Game.old_best == {1: {"pick": 2, "trim": 0, "hammer": 1}} and up.call() == ["pony"] and hung.size() == 3, "it all comes back from the save")
	# everything there is, on its own spot, with no more tools than pegs
	for a in Game.ANIMALS: check.call(PLACES.has(a.id), "%s has a keepsake" % a.breed)
	for d in [2, 3, 4, 5]:
		Game.day = d
		for k in Game.tools: Game.tools[k] = Game.TOOLS[k].tiers.size() - 1
		var n := old_tools().filter(func(t): return t[3] == 0).size()
		check.call(n <= PEGS, "day %d: %d old tools, %d pegs" % [d, n, PEGS])
	print("KEEPSAKE TEST: %d failed" % bad[0])
	get_tree().quit()
