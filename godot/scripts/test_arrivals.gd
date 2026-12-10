extends Node
## Self-test for who comes in next (no window needed). Run with:
##   Godot --headless --path godot -- --test-arrivals
## Checks the full game's chance arrivals (Game.arrival_shares, Liam, Dec 5) against the design doc's
## table, plays 2,000 pretend days to see when each animal first turns up and that the loose guarantee
## holds, and that the demo still takes turns.

var fails := 0

func _ready() -> void:
	Game.reset_run()
	Game.set_mode("full")
	var A: Array = Game.ANIMALS

	# the chances by hoof, as in the design doc's table (4 steps: day 1's horses)
	var want := {1: [96.2, 3.8, 0.0, 0.0], 2: [89.3, 10.7, 0.0, 0.0], 5: [58.1, 34.9, 7.0, 0.0],
		10: [21.9, 48.2, 24.6, 5.3], 20: [5.2, 43.8, 31.9, 19.0], 30: [2.2, 40.6, 33.0, 24.1]}
	for n in want:
		var got: Array = Game.arrival_shares(n, 4).map(func(x): return snappedf(x * 100.0, 0.1))
		var ok := true
		for k in 4: ok = ok and absf(got[k] - want[n][k]) < 0.15
		_check(ok, "after hoof %d: %s (the table says %s)" % [n, str(got), str(want[n])])

	# day 1: the Quarter Horse first, then the pony and the Clydesdale climbing in (no Draft Cross, Dec 9)
	Game.day = 1
	var ladder := Game.day_ladder()
	_check(ladder.map(func(s): return s.map(func(i): return A[i].id)) == [["quarter"], ["pony"], ["clyde"]],
		"day 1's ladder is the Quarter Horse, pony, Clydesdale (%s)" % str(ladder))
	Game.animals_met = {"Quarter Horse": 4}
	Game.hooves = 0
	var seen := {}
	for n in 200: seen[A[Game.pick_next_animal()].id] = true
	_check(seen.keys() == ["quarter"], "at the start of day 1 only the Quarter Horse comes (%s)" % str(seen.keys()))

	# 2,000 pretend days of 40 hooves (10 animals): when does each one first come?
	_simulate(1, 40, "Quarter Horse")
	# day 2: the horses are the basic step; donkey, goat and cow climb in
	Game.day = 2
	ladder = Game.day_ladder()
	_check(ladder.size() == 4 and ladder[0].size() == 3 and A[ladder[1][0]].id == "donkey",
		"day 2: the three horses first, then donkey, goat, cow (%s)" % str(ladder))
	_simulate(2, 40, "")

	# days 3 and 4 have no creatures of their own yet: everything from days 1 and 2
	Game.day = 3
	ladder = Game.day_ladder()
	_check(ladder.size() == 1 and ladder[0].size() == 6, "day 3 (nothing new built yet): all six act 1 animals")

	# what's in their hooves (Liam, Dec 9): finds by day and by animal
	_test_finds()

	# the demo: they take turns
	Game.set_mode("demo")
	Game.horse = 0
	var order := []
	for n in 4:
		Game.horse = Game.pick_next_animal()
		order.append(Game.ANIMALS[Game.horse].id)     # the demo's own list (it still has the Draft Cross)
	_check(order == ["draft", "clyde", "quarter", "draft"], "demo takes turns (%s)" % str(order))

	print("ARRIVALS TEST DONE, %d failed" % fails)
	get_tree().quit()

## Play `runs` days of `hooves` hooves, picking an animal every 4, and print when each of the day's
## new animals first came: the median hoof, the latest, and how many days it never came at all.
func _simulate(d: int, hooves: int, already: String, runs := 2000) -> void:
	var A: Array = Game.ANIMALS
	Game.day = d
	var ladder := Game.day_ladder()
	var first := {}           # id -> list of the hoof it first came at, one per day it came
	var counts := {}
	for r in runs:
		Game.animals_met = {}
		for s in ladder[0]: Game.animals_met[A[s].breed] = 4      # the basic step is old news
		if already != "": Game.animals_met[already] = 4
		for n in range(4, hooves + 1, 4):
			Game.hooves = n
			var i := Game.pick_next_animal()
			var id: String = A[i].id
			counts[id] = counts.get(id, 0) + 1
			if not Game.animals_met.has(A[i].breed):
				Game.animals_met[A[i].breed] = 4
				first[id] = first.get(id, []) + [n]
	print("DAY %d, %d pretend days of %d hooves: animals in, %s" % [d, runs, hooves, str(counts)])
	for k in range(1, ladder.size()):
		var id: String = A[ladder[k][0]].id
		var at: Array = first.get(id, [])
		at.sort()
		var never := runs - at.size()
		if at.is_empty():
			print("  %s: never came" % id)
			continue
		var by18 := at.filter(func(h): return h < 18).size()      # an 18-hoof day (day 1's $300) picks after hooves 4..16
		print("  %s: first came at hoof %d on a typical day (median), %d at the latest; never in %d of %d days; within an 18-hoof day %d%%" % [id, at[at.size() / 2], at[-1], never, runs, roundi(100.0 * by18 / runs)])
	# the guarantee: each new animal always comes by its set hoof (GUARANTEE_BY)
	for k in range(1, ladder.size()):
		var id: String = A[ladder[k][0]].id
		var by := Game.guarantee_by(k, d)
		var at: Array = first.get(id, [])
		var on_time := at.filter(func(h): return h <= by).size()
		_check(on_time == runs, "day %d: the %s always comes by hoof %d (%d of %d days)" % [d, id, by, on_time, runs])

## What's in the hooves (Liam, Dec 9): 2 hooves in 5, only a nail, a bottle cap or a coin, coin rarest.
## Rolls 3,000 finds and prints the mix.
func _test_finds() -> void:
	const Finds := preload("res://scripts/barn/finds.gd")
	_check(is_equal_approx(Game.rules.FIND_CHANCE, 0.4), "a hoof holds something 2 times in 5 (%.2f)" % Game.rules.FIND_CHANCE)
	var counts := {}
	for n in 3000:
		var kind := Finds.roll()
		counts[kind] = counts.get(kind, 0) + 1
	var parts := []
	for kind in counts: parts.append("%s %d%%" % [kind, roundi(counts[kind] / 30.0)])
	print("FINDS, 3,000 rolled: ", ", ".join(parts))
	_check(counts.keys().all(func(k): return k in ["nail", "cap", "coin"]), "only a nail, a bottle cap or a coin (%s)" % str(counts.keys()))
	_check(counts.get("nail", 0) > counts.get("cap", 0) and counts.get("cap", 0) > counts.get("coin", 0), "the nail most common, the coin rarest")

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)
