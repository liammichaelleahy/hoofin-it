extends Node
## Self-test for the special messes (Dec 26): really plays each one with mouse moves, checks it comes off
## its own way, and that the hoof can be finished. Needs a window for the pictures:
##   Godot --path godot -- --full --test-messes=ice      (ice, crust, weed, arrows, moss, cloud, barnacles, rainbow, maze, magic, hands)
## Pictures: user://<name>_*.png

const Twists := preload("res://scripts/barn/twists.gd")
const WHO := {"ice": ["reindeer", 4], "crust": ["donkey", 3], "weed": ["moose", 4], "arrows": ["centaur", 5], "moss": ["satyr", 5],
	"cloud": ["pegasus", 5], "barnacles": ["hippocampus", 5], "rainbow": ["unicorn", 5], "maze": ["minotaur", 5], "magic": ["centaur", 5], "hands": ["reindeer", 4]}

var main: Node
var barn: Node3D
var hoof: Node3D
var fails := 0
var what := ""

func _ready() -> void:
	await _wait(0.3)
	if is_instance_valid(main.intro): main.intro.skip()
	await _wait(0.4)
	Game.reset_run()
	for a in Game.ANIMALS: Game.animals_met[a.breed] = 1
	main.cover.fade(false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test-messes="): what = a.trim_prefix("--test-messes=")
	Game.day = WHO[what][1]
	Game.horse = Game.animal_index(WHO[what][0])
	Game.enter_barn()
	await _wait(0.8)
	barn = main.world.get_child(0)
	hoof = barn.hoof
	Game.talking = false; Game.paused = false
	fresh()
	await _wait(0.4)
	await _shot("1_fresh")
	await call("_" + what)
	Game.hint.emit("")
	print("MESSES %s DONE, %d failed" % [what, fails])
	get_tree().quit()

## A fresh hoof, at the picking
func fresh(tier := 0) -> void:
	Game.tools.pick = tier
	barn.new_hoof()
	for ph in barn.phases.values(): ph.reset()
	barn._start_phase("pick")
	_away()

func _ice() -> void:
	_pull_stones()             # a tap on a stone grabs it, and the ice under it can only be tapped once it's out, as in play
	var ice0 := _count("ice")
	await _stroke(60, 150, 240, 150)
	_check(_count("ice") == ice0, "a stroke of the pick takes no solid ice")
	_tap_at(95, 150); await _wait(0.1)
	_check(hoof.crack.count(1) > 60, "a tap cracks it (%d points)" % hoof.crack.count(1))
	await _shot("2_cracked")
	for n in 3: _tap_at(95, 130 + n * 8)
	_check(hoof.crack.count(2) > 60, "more taps work it loose (%d points)" % hoof.crack.count(2))
	await _shot("3_loose")
	var before := _layers()    # layers, not points: the ice is three deep, so a scrape often leaves ice below
	await _stroke(70, 140, 120, 150)
	_check(_layers() < before - 40, "loose ice scrapes off (%d layers)" % (before - _layers()))
	_away(); await _shot("4_scraped")
	var taps := 0
	while _count("ice") > 0 and taps < 200:
		var k := _find(func(q): return hoof.layers[q] > 0 and hoof.mat_at(hoof.layers[q]) == "ice" and hoof.crack[q] < 2)
		if k < 0: break
		var p := _px(k); _tap_at(p.x, p.y); taps += 1
		if taps in [20, 40, 80]: print("   after %d taps, points still solid: %d, stones %d, gripping %s" % [taps, hoof.layers.size() if false else _solid(), barn.stuck.items.size(), barn.tweezers.grip != null])
	print("   taps to loosen the rest: ", taps)
	await _sweep_clean("the reindeer")
	fresh(1)
	_pull_stones()
	before = _count("ice")
	await _stroke(60, 170, 130, 170)
	_check(_count("ice") < before - 40, "the ice chisel goes straight through")

## The tool stays in your hand wherever the mouse goes: over the hoof, the gap between its halves, the
## barn round it. Real mouse moves, sent through the window like yours
func _hands() -> void:
	var room := get_viewport().get_visible_rect().size
	var ph: Dictionary = barn.phases
	var hands := {"pick": func(): return barn.pick, "wipe": func(): return ph.wipe.rag, "trim": func(): return ph.trim.tool(), "shoeOn": func(): return ph.shoeOn.hammer}
	for step in hands:
		barn.new_hoof()
		for x in ph.values(): x.reset()
		barn._start_phase(step)
		var lost := []
		var spots := {"the hoof": barn._screen(95, 150), "the gap": barn._screen(150, 190), "the hay": Vector2(room.x * 0.12, room.y * 0.6), "the window": Vector2(room.x * 0.85, room.y * 0.2), "the floor": Vector2(room.x * 0.6, room.y * 0.95)}
		for w in spots:
			var e := InputEventMouseMotion.new()
			e.position = spots[w]
			get_viewport().push_input(e, true)
			await get_tree().process_frame
			await get_tree().process_frame
			var t: Node3D = hands[step].call()
			if t == null or not t.is_visible_in_tree(): lost.append(w)
			if w == "the gap": await _shot("%s_gap" % step)
		_check(lost.is_empty(), "%s: the tool is in your hand everywhere %s" % [step, "" if lost.is_empty() else "(lost over " + ", ".join(lost) + ")"])

func _crust() -> void:
	await _stroke(60, 120, 240, 120)
	await _shot("2_cracked")
	_check(hoof.crack.count(1) > 80, "a stroke cracks the baked ground")
	await _stroke(60, 120, 240, 120)
	_away(); await _shot("3_chunks")
	await _sweep_clean("the donkey")

func _weed() -> void:
	var counts := {}
	for n in 40:
		barn.stuck.place()
		var c: int = barn.stuck.items.size()
		counts[c] = counts.get(c, 0) + 1
	print("   strands on 40 hooves: ", counts)
	_check(counts.keys().all(func(c): return c >= 3 and c <= 5) and counts.size() == 3, "three to five strands")
	await _wait(0.1); await _shot("2_again")

func _arrows() -> void:
	var a: Dictionary = barn.stuck.items[0]
	var at := _at(a)
	var tip: Vector2 = barn.cam.unproject_position(a.mesh.to_global(a.axis * 0.2))
	var way := (tip - at).normalized()
	await _pull(at, way.orthogonal(), 200)
	_check(not a.popped, "pulling an arrow sideways does nothing")
	await _pull(at, way, 90, false)
	await _shot("2_pulling")
	_release()
	await _pull(at, way, 170)
	_check(a.popped, "pulling it along its shaft takes it out")
	_away(); await _shot("3_out")
	await _sweep_clean("the centaur")

func _moss() -> void:
	await _stroke(60, 110, 240, 110); await _stroke(60, 110, 240, 110); await _stroke(60, 110, 240, 110)
	_away(); await _shot("2_picked")
	var before: int = _layers()
	await _wait(3.0)
	_check(_layers() > before, "the moss creeps back (%d layers in 3 s)" % (_layers() - before))
	await _shot("3_grown")
	for s in barn.stuck.items: await _pull(_at(s), Vector2(0.6, -0.8), 110)
	_check(not barn.stuck.has("mushroom"), "the mushrooms pluck out")
	before = _layers()
	await _wait(1.5)
	_check(_layers() == before, "then it stops growing")
	_away(); await _shot("4_plucked")
	await _sweep_clean("the satyr")

func _cloud() -> void:
	var before := _count("cloud")
	for y in [100, 118, 136]: await _stroke(60, y, 244, y)
	_away(); await _shot("2_swept")
	print("   cloud points: %d -> %d after 3 sweeps" % [before, _count("cloud")])
	var n := 3
	while _count("cloud") > before * 0.05 and n < 60:
		var y: float = _px(_find(func(q): return hoof.layers[q] > 0 and hoof.mat_at(hoof.layers[q]) == "cloud")).y
		await barn._drag(barn._screen(50, y), barn._screen(250, y), 14); n += 1
	print("   sweeps to clear the cloud: ", n)
	_check(_count("cloud") < before, "sweeping moves the cloud off")
	await _sweep_clean("the pegasus")

func _barnacles() -> void:
	var b: Dictionary = barn.stuck.items[0]
	_click(_at(b)); _check(not b.popped, "one tap cracks a barnacle")
	for s in barn.stuck.items.slice(2, 5): _click(_at(s))
	_away(); await _wait(0.4); await _shot("2_cracked")
	_click(_at(b)); _check(b.popped, "the next knocks it off")
	Game.tools.pick = 1
	b = barn.stuck.items[1]
	_click(_at(b)); _check(b.popped, "the silver pick takes one tap")
	Game.tools.pick = 0
	for s in barn.stuck.items:
		while not s.popped: _click(_at(s))
	for y in [100, 116]:
		for n in 3: await _stroke(60, y, 244, y)
	_away(); await _shot("3_half")
	await _sweep_clean("the hippocampus")

func _rainbow() -> void:
	var tw = hoof.twists
	var before := _count("rainbow")
	var low := _find(func(q): return hoof.layers[q] > 0 and tw.band[q] == 4)
	var p := _px(low)
	await _stroke(p.x - 12, p.y, p.x + 12, p.y)
	_check(_count("rainbow") == before, "a band that isn't loose won't scrape")
	await _shot("2_held")
	for n in Twists.BANDS:
		if tw.band_now >= Twists.BANDS: break
		var now: int = tw.band_now
		await _scrape_where(func(q): return hoof.layers[q] > 0 and tw.band[q] == now and hoof.mat_at(hoof.layers[q]) == "rainbow", func(): return tw.band_now != now)
		_check(tw.band_now > now, "the %s band comes off" % Twists.BAND_NAMES[now])
		if n in [0, 2]: _away(); await _shot("%d_band" % (n + 3))
	await _sweep_clean("the unicorn")
	fresh(2)
	before = _count("rainbow")
	await _stroke(120, 62, 180, 62)
	_check(_count("rainbow") < before - 100, "the golden scraper peels it")
	fresh(3)
	await _stroke(70, 170, 230, 170)
	_check(hoof.layers[_k(100, 170)] == 0, "the trident takes every band")

func _maze() -> void:
	var tw = hoof.twists
	_check(hoof.blocked.count(Twists.WALL) > 200, "walls stand in the dust (%d points)" % hoof.blocked.count(Twists.WALL))
	for y in [100, 116, 132]: await _stroke(60, y, 244, y)
	_away(); await _shot("2_walls_hold")
	_check(hoof.blocked.count(Twists.WALL) > 200, "the pick can't cut a wall")
	var claws: int = tw.halls_left.size()
	print("   claws with a maze: ", claws)
	var goal := claws - 1
	await _scrape_where(func(q): return tw.area[q] > 0 and hoof.layers[q] > 1, func(): return tw.halls_left.size() <= goal)
	await get_tree().process_frame
	_check(tw.halls_left.size() < claws, "clear a claw's passages and its walls fall")
	_away(); await _shot("3_fallen")
	await _scrape_where(func(q): return tw.area[q] > 0 and hoof.layers[q] > 1, func(): return not tw.walls_left())
	_check(not hoof.blocked.has(Twists.WALL), "no walls left")
	await _sweep_clean("the minotaur")
	fresh(3)
	await _stroke(60, 150, 244, 150)
	_check(hoof.layers[_k(100, 150)] == 0 or hoof.blocked[_k(100, 150)] == 0, "the trident smashes through")


## The tools' steam, lightning, embers and glitter, each caught at work
func _magic() -> void:
	for t in [[4, "pick", 3, "plow"], [5, "pick", 3, "trident"], [5, "pick", 2, "scraper"], [5, "trim", 2, "trimmer"], [4, "hammer", 2, "steam_nailer"], [5, "hammer", 2, "hephaestus"], [5, "hammer", 1, "silver"]]:
		Game.day = t[0]
		fresh()
		for s in barn.stuck.items: if not s.popped: barn.stuck.pull_out(s)
		Game.tools = {"pick": 0, "trim": 0, "hammer": 0}
		Game.tools[t[1]] = t[2]
		if t[1] == "pick":
			var a: Vector2 = barn._screen(90, 130); var b: Vector2 = barn._screen(170, 160)
			_event(a, true, true)
			for n in 14:
				_event(a.lerp(b, n / 13.0)); await _wait(0.03)
			await _shot("2_" + t[3])
			_event(b, true, false)
		else:
			hoof.clear_mud()
			barn._start_phase("trim" if t[1] == "trim" else "shoeOn")
			await _wait(0.6)
			if t[1] == "trim":
				var rim = barn.phases.trim.rim
				var pts := []
				for n in range(40, 56): pts.append(barn.cam.unproject_position(hoof.to_global(Vector3(rim.mid[n].x, rim.mid[n].y, hoof.z0))))
				_event(pts[0], true, true)
				for p in pts: _event(p); await _wait(0.03)
				await _shot("2_" + t[3])
				_event(pts[-1], true, false)
			else:
				var s: Dictionary = barn.phases.shoeOn.spots[2]
				_event(barn.cam.unproject_position(s.shoe.to_global(s.p)))
				await _wait(0.1)
				_event(barn.cam.unproject_position(s.shoe.to_global(s.p)), true, true)
				await _wait(0.12)
				await _shot("2_" + t[3])
		_check(barn.magic.bits.size() > 0, "%s: %d bits in the air" % [t[3], barn.magic.bits.size()])
		await _wait(0.2)


# ---------- helpers ----------

## Scrape wherever this is true until stop() says so, a short stroke at a time
func _scrape_where(want: Callable, stop: Callable) -> void:
	for n in 900:
		if stop.call(): return
		var k := _find(want)
		if k < 0: return
		var p := _px(k)
		barn.stroke_id += 1
		hoof.scrape_seg(k % hoof.N - 3, k / hoof.N, k % hoof.N + 3, k / hoof.N, barn.pick_r(), barn.stroke_id)
		barn._show_twists()
		if n % 60 == 0: await get_tree().process_frame

## Everything else can be scraped off, and the rag comes out: the hoof can be finished
func _pull_stones() -> void:
	for s in barn.stuck.items:
		if not s.popped: barn.stuck.pull_out(s)

func _sweep_clean(who: String) -> void:
	_pull_stones()
	for n in 40:
		if hoof.clean_fraction() >= 0.96: break
		for y in range(20, 120, 5):
			if n % 2 == 0: hoof.scrape_seg(0, y, 119, y, 6.0, 5000 + n * 200 + y)
			else: hoof.scrape_seg(119, y, 0, y, 6.0, 5000 + n * 200 + y)
		await get_tree().process_frame
	print("   %s: %.3f clean" % [who, hoof.clean_fraction()])
	barn._show_twists()
	barn._rag_if_ready()
	_check(barn.phase == "wipe", "%s's hoof comes clean and the rag comes out" % who)

func _layers() -> int:
	var t := 0
	for k in hoof.N * hoof.N: t += hoof.layers[k]
	return t

func _count(material: String) -> int:
	var n := 0
	for k in hoof.N * hoof.N:
		if hoof.inside[k] and hoof.layers[k] > 0 and hoof.mat_at(hoof.layers[k]) == material: n += 1
	return n

func _find(want: Callable) -> int:
	var from: int = randi() % (hoof.N * hoof.N)
	for n in hoof.N * hoof.N:
		var k: int = (from + n * 7) % (hoof.N * hoof.N)
		if hoof.inside[k] and not hoof.blocked[k] and want.call(k): return k
	return -1

func _solid() -> int:
	var n := 0
	for q in hoof.N * hoof.N: n += 1 if hoof.inside[q] and hoof.layers[q] > 0 and hoof.mat_at(hoof.layers[q]) == "ice" and hoof.crack[q] < 2 else 0
	return n

func _px(k: int) -> Vector2: return Vector2(hoof.vpx(k % hoof.N), hoof.vpy(k / hoof.N))
func _k(x: float, y: float) -> int: return barn._grid_k(x, y)
func _at(s: Dictionary) -> Vector2: return barn.cam.unproject_position(s.mesh.global_position)

func _event(at: Vector2, button := false, down := false) -> void:
	var e: InputEvent
	if button: e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
	else: e = InputEventMouseMotion.new()
	e.position = at
	barn._unhandled_input(e)

func _click(at: Vector2) -> void:
	_event(at); _event(at, true, true); _event(at, true, false)

func _tap_at(x: float, y: float) -> void: _click(barn._screen(x, y))
func _away() -> void: _event(Vector2(get_viewport().get_visible_rect().size.x * 0.9, 80))
func _stroke(x0: float, y0: float, x1: float, y1: float) -> void:
	await barn._drag(barn._screen(x0, y0), barn._screen(x1, y1), 26)

func _pull(at: Vector2, way: Vector2, far: float, let_go := true) -> void:
	_event(at); _event(at, true, true)
	for n in 12:
		_event(at + way * far * (n + 1) / 12.0)
		await get_tree().process_frame
	if let_go: _release()

func _release() -> void: _event(Vector2.ZERO, true, false)

func _check(ok: bool, text: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + text)

func _wait(s: float) -> void: await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("user://%s_%s.png" % [what, name])
