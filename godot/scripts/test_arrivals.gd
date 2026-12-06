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
	var want := {1: [99.0, 1.0, 0.0, 0.0], 2: [97.1, 2.9, 0.0, 0.0], 5: [87.0, 13.0, 0.0, 0.0],
		10: [60.6, 33.3, 6.1, 0.0], 20: [23.3, 48.8, 24.4, 3.5], 30: [10.2, 47.2, 30.5, 12.2]}
	for n in want:
		var got: Array = Game.arrival_shares(n, 4).map(func(x): return snappedf(x * 100.0, 0.1))
		var ok := true
		for k in 4: ok = ok and absf(got[k] - want[n][k]) < 0.15
		_check(ok, "after hoof %d: %s (the table says %s)" % [n, str(got), str(want[n])])

	# day 1: the Quarter Horse first, then pony, draft horse and Clydesdale climbing in
	Game.day = 1
	var ladder := Game.day_ladder()
	_check(ladder.map(func(s): return s.map(func(i): return A[i].id)) == [["quarter"], ["pony"], ["draft"], ["clyde"]],
		"day 1's ladder is the Quarter Horse, pony, draft, Clydesdale (%s)" % str(ladder))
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
	_check(ladder.size() == 4 and ladder[0].size() == 4 and A[ladder[1][0]].id == "donkey",
		"day 2: the four horses first, then donkey, goat, cow (%s)" % str(ladder))
	_simulate(2, 40, "")

	# days 3 and 4 have no creatures of their own yet: everything from days 1 and 2
	Game.day = 3
	ladder = Game.day_ladder()
	_check(ladder.size() == 1 and ladder[0].size() == 7, "day 3 (nothing new built yet): all seven act 1 animals")

	# the demo: they take turns
	Game.set_mode("demo")
	Game.horse = 0
	var order := []
	for n in 4:
		Game.horse = Game.pick_next_animal()
		order.append(A[Game.horse].id)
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
		print("  %s: first came at hoof %d on a typical day (median), %d at the latest; never in %d of %d days" % [id, at[at.size() / 2], at[-1], never, runs])
	# the loose guarantee: the first new animal of the day always comes within the day
	var id1: String = A[ladder[1][0]].id
	_check(first.get(id1, []).size() == runs, "day %d: the %s always comes by hoof %d (the guarantee)" % [d, id1, hooves])

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)
