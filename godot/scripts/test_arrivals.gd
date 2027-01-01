extends Node
## Self-test for who comes in next (no window needed). Run with:
##   Godot --headless --path godot -- --test-arrivals
## Checks the chance arrivals (Game.arrival_shares, Liam, Dec 5) against the design doc's
## table, plays 2,000 pretend days to see when each animal first turns up and that the guarantee
## holds.

var fails := 0

func _ready() -> void:
	Game.reset_run()
	var A: Array = Game.ANIMALS

	# the chances by hoof, as in the design doc's table (4 steps)
	var want := {1: [99.2, 0.8, 0.0, 0.0], 2: [97.5, 2.5, 0.0, 0.0], 5: [88.7, 11.3, 0.0, 0.0],
		10: [64.4, 30.1, 5.5, 0.0], 20: [26.3, 46.9, 23.5, 3.4], 30: [11.7, 46.4, 29.9, 12.0]}
	for n in want:
		var got: Array = Game.arrival_shares(n, 4).map(func(x): return snappedf(x * 100.0, 0.1))
		var ok := true
		for k in 4: ok = ok and absf(got[k] - want[n][k]) < 0.15
		_check(ok, "after hoof %d: %s (the table says %s)" % [n, str(got), str(want[n])])

	# day 1 (Dec 26): only the Quarter Horse, however long you stay
	Game.day = 1
	var only := {}
	for h in 60:
		Game.hooves = h
		for n in 20: only[A[Game.pick_next_animal()].id] = true
	_check(only.keys() == ["quarter"], "day 1 is only Quarter Horses (%s)" % str(only.keys()))
	# day 2: the Quarter Horse first, then the pony and the Clydesdale climbing in (no Draft Cross, Dec 9)
	Game.day = 2
	var ladder := Game.day_ladder()
	_check(ladder.map(func(s): return s.map(func(i): return A[i].id)) == [["quarter"], ["pony"], ["clyde"]],
		"day 2's ladder is the Quarter Horse, pony, Clydesdale (%s)" % str(ladder))
	Game.animals_met = {"Quarter Horse": 4}
	Game.hooves = 0
	var seen := {}
	for n in 200: seen[A[Game.pick_next_animal()].id] = true
	_check(seen.keys() == ["quarter"], "at the start of day 2 only the Quarter Horse comes (%s)" % str(seen.keys()))

	# the pony comes in at the latest when the Quarter Horse's card says Lv 3 (Liam, Dec 26): 7 hooves in all
	var latest := 0
	for r in 2000:
		Game.animals_met = {"Quarter Horse": 4}
		Game.hooves = 0
		while true:
			Game.count_hoof("Quarter Horse")
			if A[Game.pick_next_animal()].id == "pony" or Game.hooves > 40: break
		latest = maxi(latest, Game.level("Quarter Horse") + 1)
	_check(latest <= 3, "day 2: the pony is in by the time the Quarter Horse is Lv 3 (latest: Lv %d)" % latest)

	# 1,000 pretend day 2s of 26 hooves, as long as Liam's (Jan 1: 16 Quarter Horses, 6 ponies, 4 Clydesdales, too many
	# of the same): each newcomer now comes about as often as the Quarter Horse
	var mix := {"Quarter Horse": 0.0, "Pony": 0.0, "Clydesdale": 0.0}
	var worst := []
	for r in 1000:
		Game.animals_met = {"Quarter Horse": 6}; Game.hooves = 0
		var i: int = Game.animal_index("quarter"); var streak := 0; var longest := 0; var was := -1
		for n in 26:
			streak = streak + 1 if i == was else 1
			longest = maxi(longest, streak); was = i
			Game.meet(A[i].breed); Game.count_hoof(A[i].breed)
			mix[A[i].breed] += 1
			i = Game.pick_next_animal()
		worst.append(longest)
	for k in mix: mix[k] = snappedf(mix[k] / 1000.0, 0.1)
	worst.sort()
	print("DAY 2 of 26 hooves, on average: ", mix, "; longest run of one animal: ", worst[500], " usually, ", worst[950], " in 1 day of 20")
	_check(mix.Pony >= 7 and mix.Clydesdale >= 7, "day 2: the pony and the Clydesdale each come 7 times or more")

	# 2,000 pretend days of 40 hooves (10 animals): when does each one first come?
	_simulate(2, 40, "Quarter Horse")
	# day 3: a third of what comes in is horses (Dec 26); of the rest the donkey's the basic step, and goat,
	# cow and ox climb in
	Game.day = 3
	ladder = Game.day_ladder()
	_check(ladder.map(func(s): return s.map(func(i): return A[i].id)) == [["donkey"], ["goat"], ["cow"], ["ox"]],
		"day 3: the donkey first, then goat, cow, ox (%s)" % str(ladder))
	for d in [2, 3, 4, 5]:
		Game.day = d; Game.hooves = 5
		for a in A: Game.animals_met[a.breed] = 4
		var horses := 0
		for n in 4000: horses += 1 if A[Game.pick_next_animal()].id in Game.rules.HORSES else 0
		if d in [3, 4]: _check(absf(horses / 4000.0 - [0.33, 0.5][d - 3]) < 0.03, "day %d: %d%% of what comes in is horses" % [d, roundi(horses / 40.0)])
	Game.day = 3; Game.animals_met = {"Quarter Horse": 3, "Donkey": 3}
	_check(Game.level("Quarter Horse") == 3 and is_equal_approx(Game.level_pay("Quarter Horse"), 1.9) and is_equal_approx(Game.level_pay("Donkey"), 1.1),
		"horses gain levels overnight, worth more each (level %d, pay x%.1f)" % [Game.level("Quarter Horse"), Game.level_pay("Quarter Horse")])
	_simulate(3, 40, "")
	_simulate(4, 50, "")
	_simulate(5, 50, "")
	# every new animal of every day has its own "comes in by" hoof (Dec 13: the minotaur had none)
	for d in range(1, 6):
		var newcomers: int = Game.rules.DAY_ANIMALS[d - 1].size() - (1 if d in [1, 3] else 0)
		_check(Game.rules.GUARANTEE_BY[d - 1].size() == newcomers, "day %d: a 'comes in by' hoof for each of its %d new animals" % [d, newcomers])

	# day 4 (Dec 13): half horses (Dec 26), then the farm animals and the ox, then reindeer, bison, water buffalo, moose
	Game.day = 4
	ladder = Game.day_ladder()
	var wild := []
	for st in range(1, ladder.size()): wild.append(Game.ANIMALS[ladder[st][0]].id)
	_check(ladder[0].size() == 4 and wild == Game.rules.DAY_ANIMALS[3] and wild.slice(0, 3) == ["reindeer", "bison", "buffalo"],
		"day 4: day 3's four animals, then %s (%s)" % [", ".join(wild), str(ladder)])
	# act 2's tool shed: day 4 sells its own tools, and the tools you own start over at the bottom
	Game.day = 3
	for k in Game.tools: Game.tools[k] = 2
	Game.start_day()
	_check(Game.day == 4 and Game.TOOLS.pick.tiers[0].name == "Trail pick" and Game.tools.pick == 0 and Game.tools.hammer == 0,
		"day 4: act 2's shed (%s) and the tools start over (%s)" % [Game.TOOLS.pick.tiers[0].name, str(Game.tools)])
	Game.start_day()
	_check(Game.day == 5 and Game.TOOLS.pick.tiers[0].name == "Bronze pick" and Game.tools.pick == 0,
		"day 5: act 3's shed (%s), the tools start over again" % Game.TOOLS.pick.tiers[0].name)
	ladder = Game.day_ladder()
	var myths := []
	for st in range(1, ladder.size()): myths.append(Game.ANIMALS[ladder[st][0]].id)
	_check(ladder[0].size() == 7 + Game.rules.DAY_ANIMALS[3].size() and myths == ["centaur", "satyr", "pegasus", "hippocampus", "unicorn", "minotaur"],
		"day 5: everything before, then %s (%s)" % [", ".join(myths), str(ladder)])
	for k in Game.tools: Game.tools[k] = 0
	Game.day = 4

	# what's in their hooves (Liam, Dec 9): finds by day and by animal
	_test_finds()

	print("ARRIVALS TEST DONE, %d failed" % fails)
	get_tree().quit()

## Play `runs` days of `hooves` hooves, picking an animal after every hoof (each hoof its own animal,
## Dec 9), and print when each of the day's new animals first came: the median hoof, the latest, how
## many days it never came, and how often it came before the day's goal was earned (adding up each
## hoof's pay with the starter tools, plus the $4 neat-trim extra).
func _simulate(d: int, hooves: int, already: String, runs := 2000) -> void:
	var A: Array = Game.ANIMALS
	Game.day = d
	var ladder := Game.day_ladder()
	var first := {}           # id -> list of the hoof it first came at, one per day it came
	var in_day := {}          # id -> how many days it came before the goal was earned
	var counts := {}
	var lengths := []         # hooves it took to earn the goal, one per day
	for r in runs:
		Game.animals_met = {}
		for s in ladder[0]: Game.animals_met[A[s].breed] = 4      # the basic step is old news
		if already != "": Game.animals_met[already] = 4
		var cur: int = ladder[0][randi() % ladder[0].size()]
		var earned := 0.0
		var length := -1
		for n in range(1, hooves + 1):
			earned += A[cur].pay + 4.0
			if length < 0 and earned >= Game.day_goal: length = n
			Game.hooves = n
			var i := Game.pick_next_animal()
			var id: String = A[i].id
			counts[id] = counts.get(id, 0) + 1
			if not Game.animals_met.has(A[i].breed):
				Game.animals_met[A[i].breed] = 4
				first[id] = first.get(id, []) + [n]
				if length < 0: in_day[id] = in_day.get(id, 0) + 1
			cur = i
		lengths.append(length if length > 0 else hooves)
	lengths.sort()
	print("DAY %d (goal $%d, usually %d hooves), %d pretend days of %d hooves: animals in, %s" % [d, Game.day_goal, lengths[lengths.size() / 2], runs, hooves, str(counts)])
	for k in range(1, ladder.size()):
		var id: String = A[ladder[k][0]].id
		var at: Array = first.get(id, [])
		at.sort()
		var never := runs - at.size()
		if at.is_empty():
			print("  %s: never came" % id)
			continue
		print("  %s: first came at hoof %d on a typical day (median), %d at the latest; never in %d of %d days; before the goal on %d%% of days" % [id, at[at.size() / 2], at[-1], never, runs, roundi(100.0 * in_day.get(id, 0) / runs)])
	# the guarantee: each new animal always comes by its set hoof (GUARANTEE_BY)
	for k in range(1, ladder.size()):
		var id: String = A[ladder[k][0]].id
		var by := Game.guarantee_by(k, d)
		var at: Array = first.get(id, [])
		var on_time := at.filter(func(h): return h <= by).size()
		_check(on_time == runs, "day %d: the %s always comes by hoof %d (%d of %d days)" % [d, id, by, on_time, runs])

## What's in the hooves (Liam, Dec 13): 2 hooves in 5 at every special mix-in level; each level
## brings a better tier and the older ones fade. Rolls 3,000 finds per level and prints the mix and
## the average find.
func _test_finds() -> void:
	const Finds := preload("res://scripts/barn/finds.gd")
	_check(is_equal_approx(Game.rules.FIND_CHANCE, 0.4), "a hoof holds something 2 times in 5 (%.2f)" % Game.rules.FIND_CHANCE)
	var want := [2.0, 7.0, 17.0, 42.0]
	var allowed := [["nail", "cap"], ["nail", "cap", "coin", "arrow"]]
	for lv in 4:
		Game.mix.special = lv
		var counts := {}
		var total := 0
		for n in 3000:
			var kind := Finds.roll()
			counts[kind] = counts.get(kind, 0) + 1
			total += Game.FINDS[kind].v
		var parts := []
		for kind in counts: parts.append("%s %d%%" % [kind, roundi(counts[kind] / 30.0)])
		var avg := total / 3000.0
		print("FINDS at special level %d, 3,000 rolled: %s; average $%.1f" % [lv, ", ".join(parts), avg])
		_check(absf(avg - want[lv]) < want[lv] * 0.15, "special level %d: the average find is about $%d ($%.1f)" % [lv, want[lv], avg])
		if lv < 2:
			_check(counts.keys().all(func(k): return k in allowed[lv]), "special level %d: only %s" % [lv, ", ".join(allowed[lv])])
	Game.mix.special = 0
	# finds by type of animal (Liam, Dec 13): a wild animal's finds come from the wild set, a mythical one's
	# from the myth set, and a horse keeps horse finds even on day 5
	var keep_horse := Game.horse
	Game.mix.special = 3
	for pair in [["reindeer", 1, 3.0], ["unicorn", 2, 6.0], ["quarter", 0, 1.0]]:
		Game.horse = Game.animal_index(pair[0])
		var set_: Array = []
		for tier in Game.rules.FIND_TIERS[pair[1]]: set_.append_array(tier)
		var ok := true; var total := 0
		for n in 3000:
			var kind := Finds.roll()
			ok = ok and kind in set_
			total += Game.FINDS[kind].v
		var avg := total / 3000.0
		_check(ok and absf(avg - 42.0 * pair[2]) < 42.0 * pair[2] * 0.15, "the %s's finds come from its own set, worth about x%d ($%.1f)" % [pair[0], pair[2], avg])
	Game.mix.special = 0
	Game.horse = keep_horse
	# the other two perks (Liam, Dec 13): swirl's pay and crunch's sole layers, by level
	var pays := []; var soles := []
	for lv in 4:
		Game.mix.swirl = lv; Game.mix.crunch = lv
		pays.append(Game.mix_pay()); soles.append(Game.sole_extra())
	Game.mix.swirl = 0; Game.mix.crunch = 0
	_check(pays == [1.0, 1.6, 2.2, 2.8], "swirl pays x1, x1.6, x2.2, x2.8 (%s)" % str(pays))
	_check(soles == [0, 1, 2, 3], "crunch gives the sole 0, 1, 2, 3 extra layers (%s)" % str(soles))
	_check(not ("hard" in Game.TOOL_LINES), "no Hoof care line in the tool shed (%s)" % str(Game.TOOL_LINES))

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)
