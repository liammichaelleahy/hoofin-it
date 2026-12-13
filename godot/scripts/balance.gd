extends Node
## The balancing test (milestone 6, Dec 13): plays pretend runs of days 1 and 2 with the game's
## real numbers and reports how long each day takes, and what day goals would hit the target
## lengths (Liam, Dec 13: about 20 and 40 minutes; the whole game about 3 hours, and well over 2).
## No window needed:
##   Godot --headless --path godot -- --balance
##
## What's real: who comes in (Game.pick_next_animal), each animal's pay and levels, the finds
## (barn/finds.gd roll, at the special mix-in's level), the mix-in perks, the tool prices and the
## day goals (data/full.gd).
## What's guessed: how many seconds each step of a hoof takes (SECS below). These are the numbers
## to check against a real play-test: time a few hooves and change them here.
## Not modelled: slips that hurt the sole (so the crunch mix-in shows no gain here), and how long
## you spend in the tool shed.

const Finds := preload("res://scripts/barn/finds.gd")

# Seconds per step for a horse-sized hoof (guesses, Dec 13). Picking scales with the hoof's area,
# trimming with its rim; a cloven hoof has two rims to trim.
const SECS := {
	"shoe_off": 6.0,                          # peel the old shoe
	"pick": [24.0, 17.0, 12.0, 6.0],          # hoof pick, loop knife, hoof knife, hoof grinder
	"rag": 5.0,
	"trim": [16.0, 11.0, 6.0],                # nippers, hoof rasp, electric trimmer
	"shoe_on": [15.0, 10.0, 5.0],             # rounding hammer, driving hammer, power nailer
	"between": 4.0,                           # the hoof swings away, the next one comes in
	"tug": 4.0,                               # pulling out a find or a stone
	"evening": 120.0,                         # the kitchen: spend the points, eat the pint
}
const CLOVEN_TRIM := 1.3
const STONE_CHANCE := 0.33
const NEAT_CHANCE := 0.7                      # a hoof finished with no slips earns the +$4 neat bonus
const RUNS := 400
const TARGET_MIN := [20.0, 40.0]              # day 1 and day 2 (Liam, Dec 13)

# Ways to spend the first pint's 3 points (only the first pint matters for days 1 and 2). A point a
# line can't take yet (MIX_CAP) goes to the next line that can.
const PLANS := {
	"pay first (3 swirl)": ["swirl", "swirl", "swirl"],
	"one of each": ["swirl", "crunch", "special"],
	"finds first (3 special)": ["special", "special", "special"],
}


func _ready() -> void:
	await get_tree().process_frame
	Game.set_mode("full")
	print("\nBALANCE: days 1 and 2, %d pretend runs each. Hoof times are guesses (SECS in balance.gd)." % RUNS)
	var goals: Array = Game.rules.DAY_GOALS
	print("\n1) With today's goals ($%d, $%d):" % [goals[0], goals[1]])
	for plan in PLANS: _report(plan, [goals[0], goals[1]])

	# what goals would hit the targets: earnings by the target minute, day 1 then day 2
	print("\n2) Goals that would hit about %d and %d minutes:" % [TARGET_MIN[0], TARGET_MIN[1]])
	var g1 := _median(_many(func(): return _earned_by(1, TARGET_MIN[0] * 60.0, [], 0)))
	print("   day 1: about $%d (what a player has earned at %d minutes, the middle run)" % [g1, TARGET_MIN[0]])
	for plan in PLANS:
		var g2 := _median(_many(func(): return _earned_by(2, TARGET_MIN[1] * 60.0, PLANS[plan], g1)))
		print("   day 2, %s: about $%d" % [plan, g2])
	print("\n3) Checking those goals:")
	var g2_even := _median(_many(func(): return _earned_by(2, TARGET_MIN[1] * 60.0, PLANS["one of each"], g1)))
	for plan in PLANS: _report(plan, [g1, g2_even])
	get_tree().quit()


## Many runs of f, its results in a list
func _many(f: Callable) -> Array:
	var out := []
	for i in RUNS: out.append(f.call())
	return out

func _median(a: Array) -> int:
	var s := a.duplicate(); s.sort()
	return roundi(s[s.size() / 2])

func _pct(a: Array, p: float) -> float:
	var s := a.duplicate(); s.sort()
	return s[clampi(roundi(p * (s.size() - 1)), 0, s.size() - 1)]

## Plays RUNS runs of days 1 and 2 with these goals and prints how they go
func _report(plan: String, goals: Array) -> void:
	var mins := [[], []]; var hooves := [[], []]; var met := []; var tools_at := []
	for i in RUNS:
		var r := _run(goals, PLANS[plan])
		for d in 2:
			mins[d].append(r.secs[d] / 60.0); hooves[d].append(r.hooves[d])
		met.append(r.met); tools_at.append(r.all_tools_min)
	var line := "   %-24s" % plan
	for d in 2:
		line += "  day %d: %d min (%d-%d), %d hooves" % [d + 1, roundi(_pct(mins[d], 0.5)), roundi(_pct(mins[d], 0.1)), roundi(_pct(mins[d], 0.9)), roundi(_pct(hooves[d], 0.5))]
	var bought := tools_at.filter(func(x): return x >= 0.0)
	line += "  | every act 1 tool by %s" % ("minute %d" % roundi(_pct(bought, 0.5)) if bought.size() > RUNS / 2 else "never, in most runs")
	print(line)


# ---------- one pretend run ----------

func _fresh() -> void:
	Game.reset_run()
	Game.set_mode("full")
	Game.day = 1; Game.today = 0; Game.hooves = 0
	Game.horse = Game.animal_index("quarter")

## Days 1 and 2 with these goals; returns seconds and hooves per day, animals met, when the last tool came
func _run(goals: Array, plan: Array) -> Dictionary:
	_fresh()
	var out := {"secs": [], "hooves": [], "met": 0, "all_tools_min": -1.0}
	var clock := 0.0
	for d in 2:
		if d == 1:
			_next_day(plan)
			clock += SECS.evening
		var t := 0.0
		while Game.today < goals[d] and t < 4 * 3600:
			t += _hoof()
			_shop()
			if out.all_tools_min < 0 and _all_tools(): out.all_tools_min = (clock + t) / 60.0
		clock += t
		out.secs.append(t); out.hooves.append(Game.hooves)
	out.met = Game.animals_met.size()
	return out

## How much a player has earned today by this many seconds (for working out goals)
func _earned_by(day: int, secs: float, plan: Array, day1_goal: int) -> float:
	_fresh()
	if day == 2:
		while Game.today < day1_goal: _hoof(); _shop()
		_next_day(plan)
	var t := 0.0
	while t < secs:
		t += _hoof()
		_shop()
	return Game.today

func _next_day(plan: Array) -> void:
	Game.give_pint_points()
	for line in plan:
		if not Game.spend_mix(line):
			for other in ["swirl", "crunch", "special"]:       # capped: the point goes elsewhere
				if Game.spend_mix(other): break
	Game.start_day()
	Game.horse = Game.pick_next_animal()

## One hoof: how long it takes, and its pay and finds go in. Returns seconds.
func _hoof() -> float:
	var h: Dictionary = Game.animal()
	Game.meet(h.breed)
	var s: float = h.scale
	var t: float = SECS.between + SECS.rag
	t += SECS.pick[Game.tools.pick] * s * s
	t += SECS.trim[Game.tools.trim] * s * (CLOVEN_TRIM if h.cloven else 1.0)
	if h.shod: t += SECS.shoe_off + SECS.shoe_on[Game.tools.hammer]
	if randf() < STONE_CHANCE: t += SECS.tug
	var pay := roundi(h.pay * Game.level_pay(h.breed) * Game.mix_pay()) + (4 if randf() < NEAT_CHANCE else 0)
	if randf() < Game.rules.FIND_CHANCE:
		t += SECS.tug
		pay += Game.FINDS[Finds.roll()].v
	Game.add_coins(pay)
	Game.count_hoof(h.breed)
	Game.horse = Game.pick_next_animal()
	return t

## Buy whatever tool you can afford, cheapest first (a greedy player)
func _shop() -> void:
	while true:
		var best := ""; var best_price := 1 << 30
		for line in Game.TOOL_LINES:
			var nxt: Dictionary = Game.next_tool(line)
			if not nxt.is_empty() and nxt.price <= Game.coins and nxt.price < best_price:
				best = line; best_price = nxt.price
		if best == "": return
		Game.coins -= best_price
		Game.tools[best] += 1

func _all_tools() -> bool:
	for line in Game.TOOL_LINES:
		if not Game.next_tool(line).is_empty(): return false
	return true
