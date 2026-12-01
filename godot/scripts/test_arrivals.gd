extends Node
## Self-test for who comes in next (no window needed). Run with:
##   Godot --headless --path godot -- --test-arrivals
## Checks the full game's unlocks and weighting, and that the demo still takes turns.

var fails := 0

func _ready() -> void:
	Game.reset_run()
	Game.set_mode("full")
	var A: Array = Game.ANIMALS
	var ids := func(i: int) -> String: return A[i].id

	# only the Quarter Horse at the start
	Game.animals_met = {"Quarter Horse": 4}
	Game.hooves_total = 4
	var counts := {}
	var seen := {}
	for n in 200: seen[ids.call(Game.pick_next_animal())] = true
	_check(seen.keys() == ["quarter"], "start: only the Quarter Horse (%s)" % str(seen.keys()))

	# crossing an unlock: the new animal comes next, every time
	Game.hooves_total = _unlock("pony")
	_check(ids.call(Game.pick_next_animal()) == "pony", "at %d hooves the pony arrives next" % Game.hooves_total)
	Game.animals_met["Pony"] = 4
	counts = _count(3000)
	var r_pony: float = float(counts.get("pony", 0)) / maxf(1.0, counts.get("quarter", 0))
	_check(r_pony > 2.5 and r_pony < 3.6, "then the pony is about 3x as common (pony/quarter = %.2f)" % r_pony)

	Game.hooves_total = _unlock("donkey")
	_check(ids.call(Game.pick_next_animal()) == "donkey", "at %d hooves the donkey arrives next" % Game.hooves_total)
	Game.animals_met["Donkey"] = 4

	Game.hooves_total = _unlock("goat")
	_check(ids.call(Game.pick_next_animal()) == "goat", "at %d hooves the goat arrives next" % Game.hooves_total)
	Game.animals_met["Goat"] = 4

	Game.hooves_total = _unlock("draft")
	_check(ids.call(Game.pick_next_animal()) == "draft", "at %d hooves the Draft horse arrives next" % Game.hooves_total)

	# once met: the newest comes about 3x as often as each older one
	Game.animals_met["Draft Cross"] = 4
	counts = _count(3000)
	var ratio: float = float(counts.get("draft", 0)) / maxf(1.0, counts.get("quarter", 0))
	_check(ratio > 2.5 and ratio < 3.6, "newest about 3x as common (draft/quarter = %.2f, %s)" % [ratio, str(counts)])

	Game.hooves_total = _unlock("cow")
	_check(ids.call(Game.pick_next_animal()) == "cow", "at %d hooves the cow arrives next" % Game.hooves_total)
	Game.animals_met["Cow"] = 4

	# the Clydesdale
	Game.hooves_total = _unlock("clyde")
	_check(ids.call(Game.pick_next_animal()) == "clyde", "at %d hooves the Clydesdale arrives next" % Game.hooves_total)
	Game.animals_met["Clydesdale"] = 4
	counts = _count(3000)
	_check(counts.get("clyde", 0) > counts.get("draft", 0) * 2 and counts.get("draft", 0) > 0 and counts.get("quarter", 0) > 0, "all three come, the Clydesdale most (%s)" % str(counts))

	# the demo: they take turns
	Game.set_mode("demo")
	Game.horse = 0
	var order := []
	for n in 4:
		Game.horse = Game.pick_next_animal()
		order.append(ids.call(Game.horse))
	_check(order == ["draft", "clyde", "quarter", "draft"], "demo takes turns (%s)" % str(order))

	print("ARRIVALS TEST DONE, %d failed" % fails)
	get_tree().quit()

func _unlock(id: String) -> int:
	return int(Game.ANIMALS[Game.animal_index(id)].unlock)

func _count(n: int) -> Dictionary:
	var c := {}
	for k in n:
		var id: String = Game.ANIMALS[Game.pick_next_animal()].id
		c[id] = c.get(id, 0) + 1
	return c

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)
