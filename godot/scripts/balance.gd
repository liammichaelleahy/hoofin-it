extends Node
## The balancing test (milestone 6, Dec 13): plays pretend runs of all five days with the game's
## real numbers and reports how long each day takes, and what day goals would hit the target
## lengths (TARGET_MIN; Liam, Dec 26: the whole game about 2 and a half hours, and well over 2). No window needed:
##   Godot --headless --path godot -- --balance
## Or, to try act 3's tool prices at several levels (with today's goals):
##   Godot --headless --path godot -- --balance --price-sweep
## Or, for each animal's time and base pay per hoof as it really comes in (with today's goals):
##   Godot --headless --path godot -- --balance --pay-table
## Or, to try ways of evening out the pint's mix-in lines:
##   Godot --headless --path godot -- --balance --mix-sweep
##
## What's real: who comes in (Game.pick_next_animal), each animal's pay, levels and mud, the finds
## (barn/finds.gd roll, at the special mix-in's level), the mix-in perks, each act's tool shed and
## prices, the shed starting over on days 4 and 5, and the day goals (data/full.gd).
## What's guessed: how many seconds each step of a hoof takes (SECS), and how much slower each mess
## is to pick (MESS). These are the numbers to check against a real play-test: time a few hooves
## and change them here.
## Slips that hurt the sole are a guess too (HURT_CHANCE): how often a hoof gets a gouge, which the
## crunch mix-in makes rarer. Not modelled: the pegasus's flutter, and time in the tool shed.

const Finds := preload("res://scripts/barn/finds.gd")

# Seconds per step for a horse-sized hoof with the classic three layers (guesses, Dec 13). Picking
# scales with the hoof's area and its mess (MESS), trimming with its rim; a cloven hoof has two rims.
# Each act's tools sit on the same rungs, so one list covers all three sheds.
const SECS := {
	"shoe_off": 6.0,                          # peel the old shoe
	"pick": [24.0, 17.0, 12.0, 6.0],          # the four pick tiers (hoof pick ... hoof grinder)
	"rag": 5.0,
	"trim": [16.0, 11.0, 6.0],                # the three trimming tiers
	"shoe_on": {3: 15.0, 2: 10.0, 1: 5.0},    # by how many hits a nail takes
	"mend": 9.0,                              # spray, powder and bandage, if you slipped
	"between": 4.0,                           # the hoof swings away, the next one comes in
	"tug": 4.0,                               # pulling out a find or a stone
	"evening": 120.0,                         # the kitchen: spend the points, eat the pint
}
# How long one layer of each material takes to pick, against an ordinary layer (guesses, Dec 13):
# [without the right tool, with it, the tool flag that helps].
const MESS := {
	"ice": [1.2, 0.34, "ice"],                # two rounds of taps, then it scrapes off; the ice chisel takes it in one pass
	"clay": [1.5, 1.5, ""],                   # a stroke to crack, a stroke to break (the chunk helps)
	"hardpan": [1.2, 1.2, ""],                # the same, in bigger pieces
	"moss": [1.2, 1.2, ""],                   # some of it grows back
	"cloud": [0.8, 0.8, ""],                  # swept, not scraped
	"wet": [1.35, 1.0, "mud"],                # it smears back; the mud scraper lifts it clean
	"rainbow": [1.15, 0.7, "sheet"],          # band by band; the golden scraper peels a sheet
	"stonedust": [0.9, 0.9, ""],              # round the maze, but the walls fall by themselves
}
# Seconds for each stuck thing (guesses, Dec 26)
const STUCK := {"weed": 4.0, "arrow": 4.0, "mushroom": 2.0, "barnacle": 1.4}
# Guess (Dec 13): 1 hoof in 8 gets a gouge with no crunch; each crunch level takes a third of that away.
const HURT_CHANCE := 0.125
const SPLIT_SHOE := 1.4                       # a shod cloven hoof (the ox) has two half-shoes to nail
const CLOVEN_TRIM := 1.3
const STONE_CHANCE := 0.33
const NEAT_CHANCE := 0.7                      # a hoof finished with no slips earns the +$4 neat bonus
var RUNS := 300                               # --runs=60 for a quick look
var act3_x := 1.0                             # the price sweep: act 3's prices times this
var tally := {}
var tool_at := []                             # per day: {tool name: the minute it was bought}, for the run being played
var now_secs := 0.0
var swirl_try := []                           # the mix sweep: a swirl table to try instead of SWIRL_PAY
var find_x := [1.0, 1.0, 1.0]
var crunch_try := []                          # the mix sweep: crunch also pays this much more on a hoof with no gouge                 # the mix sweep: finds worth this much more in acts 1-3                               # the pay table: id -> [hooves, seconds, base pay]
const TARGET_MIN := [5.0, 20.0, 32.0, 40.0, 45.0]  # days 1-5 (from Liam's 2 and a half hours, Dec 26, with 8 for the evenings)

# Ways to spend each pint's 3 points. A point a line can't take (full, or MIX_CAP) goes to the next
# line that can.
const PLANS := {
	"pay first (swirl)": ["swirl", "swirl", "swirl"],
	"one of each": ["swirl", "crunch", "special"],
	"finds first (special)": ["special", "special", "special"],
}


func _ready() -> void:
	await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="): RUNS = int(a.trim_prefix("--runs="))
	var goals: Array = Game.rules.DAY_GOALS
	if "--mix-sweep" in OS.get_cmdline_user_args():
		_mix_sweep(goals)
		get_tree().quit()
		return
	if "--pay-table" in OS.get_cmdline_user_args():
		_pay_table(goals)
		get_tree().quit()
		return
	if "--price-sweep" in OS.get_cmdline_user_args():
		_price_sweep(goals)
		get_tree().quit()
		return
	print("\nBALANCE: all five days, %d pretend runs each. Hoof and mess times are guesses (SECS, MESS in balance.gd)." % RUNS)
	print("\n1) With today's goals (%s):" % ", ".join(goals.map(func(g): return "$%d" % g)))
	for plan in PLANS: _report(plan, goals)

	# what goals would hit the targets, day by day: what's been earned by the target minute
	print("\n2) Goals that would hit about %s minutes (one of each in the pint):" % ", ".join(TARGET_MIN.map(func(m): return str(int(m)))))
	var found := []
	for d in goals.size():
		if d == 0: found.append(goals[0]); continue          # the short first day is set by hand
		var g := _median(_many(func(): return _earned_by(d + 1, TARGET_MIN[d] * 60.0, PLANS["one of each"], found)))
		found.append(g)
		print("   day %d: about $%d" % [d + 1, g])
	print("\n3) Checking those goals:")
	for plan in PLANS: _report(plan, found)
	get_tree().quit()


## Ways of evening out the mix-in lines: the whole game's length with each way of spending the pints
func _mix_sweep(goals: Array) -> void:
	var tries := [
		["today: swirl +25/+75/+200%", [], [1.0, 1.0, 1.0], []],
		["swirl even steps +50/+100/+150%", [0.5, 1.0, 1.5], [1.0, 1.0, 1.0], []],
		["swirl +50/+100/+150%, finds x1, x3, x6", [0.5, 1.0, 1.5], [1.0, 3.0, 6.0], []],
		["swirl +60/+120/+180%", [0.6, 1.2, 1.8], [1.0, 1.0, 1.0], []],
		["swirl +60/+120/+180%, finds x1, x3, x6", [0.6, 1.2, 1.8], [1.0, 3.0, 6.0], []],
	]
	print("\nMIX SWEEP: the whole game's minutes (days 3 and 4 in brackets: where the pints count) with each way of spending the pints")
	for tr in tries:
		swirl_try = tr[1]; find_x = tr[2]; crunch_try = tr[3]
		var line := "   %-58s" % tr[0]
		for plan in PLANS:
			var tot := []; var d2 := []; var d3 := []; var d4 := []
			for i in RUNS:
				var r := _run(goals, PLANS[plan])
				var sum := 0.0
				for s in r.secs: sum += s
				tot.append(sum / 60.0); d2.append(r.secs[2] / 60.0); d3.append(r.secs[3] / 60.0); d4.append(r.secs[4] / 60.0)
			line += " | %s %d (%d, %d, day 5 %d)" % [plan.get_slice(" ", 0), roundi(_pct(tot, 0.5)), roundi(_pct(d2, 0.5)), roundi(_pct(d3, 0.5)), roundi(_pct(d4, 0.5))]
		print(line)
	swirl_try = []; find_x = [1.0, 1.0, 1.0]; crunch_try = []

func _swirl_pay() -> float:
	if swirl_try.is_empty() or Game.mix.swirl == 0: return Game.mix_pay()
	return 1.0 + swirl_try[Game.mix.swirl - 1]

## Each animal's average hoof time and base pay (before levels and the swirl), with the tools you
## really have when it comes in, over many runs of all five days (one of each in the pint)
func _pay_table(goals: Array) -> void:
	tally = {}
	for i in RUNS: _run(goals, PLANS["one of each"])
	print("\nPAY TABLE: each animal's hoof, as it comes in over %d runs (base pay, before levels and the swirl)" % RUNS)
	print("   'as it comes': the tools you have when it comes in. 'mid tools': its own act's second rung of every tool.")
	print("   %-12s %4s %6s | %9s %8s | %9s %8s %8s" % ["animal", "act", "pay", "as it comes", "pay/min", "mid tools", "pay/min", "x act's first"])
	var first_rate := {}
	for h in Game.ANIMALS:
		if not tally.has(h.id): continue
		var t: Array = tally[h.id]
		var secs: float = t[1] / t[0]
		var mid := _secs_mid(h)
		var rate: float = h.pay / mid * 60.0
		if not first_rate.has(h.act): first_rate[h.act] = rate
		print("   %-12s %4d %6d | %9.1f %8.1f | %9.1f %8.1f %8.2f" % [h.id, h.act, h.pay, secs, h.pay / secs * 60.0, mid, rate, rate / first_rate[h.act]])
	tally = {}

## One hoof's average seconds with its own act's second rung of every tool (stones and finds averaged in)
func _secs_mid(h: Dictionary) -> float:
	var keep_day: int = Game.day; var keep: Dictionary = Game.tools.duplicate()
	Game.day = {1: 2, 2: 4, 3: 5}[int(h.act)]
	Game.tools = {"pick": 1, "trim": 1, "hammer": 1}
	var s: float = h.scale
	var t: float = SECS.between + SECS.rag + Game.rules.FIND_CHANCE * SECS.tug
	t += SECS.pick[1] * s * s * _mess(h)
	t += SECS.trim[1] * s * (CLOVEN_TRIM if h.cloven else 1.0)
	if h.shod: t += SECS.shoe_off + SECS.shoe_on[2] * (SPLIT_SHOE if h.cloven else 1.0)
	t += _stuck_secs(h, true)
	Game.day = keep_day; Game.tools = keep
	return t

## Act 3's shed at several price levels: when on day 5 it's all bought, and how long day 5 takes
func _price_sweep(goals: Array) -> void:
	print("\nPRICE SWEEP: act 3's shed (now $%d in all) at several price levels, with goals %s" % [_act3_total(), str(goals)])
	for x in [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0]:
		act3_x = x
		print("\n   act 3 prices x%d (the shed $%d in all)" % [x, roundi(_act3_total() * x)])
		for plan in ["one of each", "pay first (swirl)"]:
			var d4 := []; var shed := []; var left := []
			for i in RUNS:
				var r := _run(goals, PLANS[plan])
				d4.append(r.secs[4] / 60.0); shed.append(r.shed_min[4]); left.append(r.coins_last)
			var bought: Array = shed.filter(func(v): return v >= 0.0)
			var shed_txt := ("the whole shed bought by minute %d" % roundi(_pct(bought, 0.5))) if bought.size() > RUNS / 2 else "the shed NOT finished in most runs"
			print("      %-18s day 5: %d min; %s (pocket money at day 5's start: $%d)" % [plan, roundi(_pct(d4, 0.5)), shed_txt, roundi(_pct(left, 0.5))])
	act3_x = 1.0

func _act3_total() -> int:
	var sum := 0
	for line in Game.rules.TOOLS_ACT3:
		for t in Game.rules.TOOLS_ACT3[line].tiers: sum += t.get("price", 0)
	return sum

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

## Plays RUNS runs of all five days with these goals and prints how they go
func _report(plan: String, goals: Array) -> void:
	var mins := []; var hooves := []; var shed := []; var total := []
	var when := []                            # per day: tool name -> the minutes it was bought at, over the runs
	for d in goals.size(): when.append({})
	for d in goals.size(): mins.append([]); hooves.append([]); shed.append([])
	for i in RUNS:
		var r := _run(goals, PLANS[plan])
		var sum := 0.0
		for d in goals.size():
			mins[d].append(r.secs[d] / 60.0); hooves[d].append(r.hooves[d]); shed[d].append(r.shed_min[d])
			sum += r.secs[d] / 60.0
			for x in r.tools[d]: when[d].get_or_add(x[0], []).append(x[1])
		total.append(sum + (goals.size() - 1) * SECS.evening / 60.0)
	print("   %s: the whole game %d min (%d-%d)" % [plan, roundi(_pct(total, 0.5)), roundi(_pct(total, 0.1)), roundi(_pct(total, 0.9))])
	for d in goals.size():
		var bought: Array = shed[d].filter(func(x): return x >= 0.0)
		var shed_txt := ("the whole shed bought by minute %d" % roundi(_pct(bought, 0.5))) if bought.size() > RUNS / 2 else "the shed NOT finished in most runs"
		print("      day %d: %d min (%d-%d), %d hooves; %s" % [d + 1, roundi(_pct(mins[d], 0.5)), roundi(_pct(mins[d], 0.1)), roundi(_pct(mins[d], 0.9)), roundi(_pct(hooves[d], 0.5)), shed_txt])
		# when each tool is bought, on a typical run (only those most runs buy that day)
		var order: Array = when[d].keys().filter(func(k): return when[d][k].size() > RUNS / 2)
		order.sort_custom(func(a, b): return _pct(when[d][a], 0.5) < _pct(when[d][b], 0.5))
		if not order.is_empty(): print("         tools, by minute: " + ", ".join(order.map(func(k): return "%s %d" % [k, roundi(_pct(when[d][k], 0.5))])))


# ---------- one pretend run ----------

func _fresh() -> void:
	Game.reset_run()
	Game.day = 1; Game.today = 0; Game.hooves = 0
	Game.horse = Game.animal_index("quarter")

## All the days with these goals; returns seconds and hooves per day, and the minute of each day the
## whole shed was bought (-1: never; 0: already bought, as on day 3 when day 2 finished act 1's shed)
func _run(goals: Array, plan: Array) -> Dictionary:
	_fresh()
	var out := {"secs": [], "hooves": [], "shed_min": [], "coins_last": 0, "tools": []}
	for d in goals.size():
		if d > 0: _next_day(plan)
		if d == goals.size() - 1: out.coins_last = Game.coins
		var t := 0.0
		var shed_at := 0.0 if _all_tools() else -1.0
		tool_at = []
		while Game.today < goals[d] and t < 4 * 3600:
			t += _hoof()
			now_secs = t
			_shop()
			if shed_at < 0 and _all_tools(): shed_at = t / 60.0
		out.secs.append(t); out.hooves.append(Game.hooves); out.shed_min.append(shed_at); out.tools.append(tool_at)
	return out

## How much a player has earned on this day by this many seconds, having met the goals before it
func _earned_by(day: int, secs: float, plan: Array, goals_before: Array) -> float:
	_fresh()
	for d in day - 1:
		if d > 0: _next_day(plan)
		while Game.today < goals_before[d]: _hoof(); _shop()
	if day > 1: _next_day(plan)
	var t := 0.0
	while t < secs:
		t += _hoof()
		_shop()
	return Game.today

func _next_day(plan: Array) -> void:
	Game.give_pint_points()
	for line in plan:
		if not Game.spend_mix(line):
			for other in ["swirl", "crunch", "special"]:       # capped or full: the point goes elsewhere
				if Game.spend_mix(other): break
	Game.start_day()
	Game.horse = Game.pick_next_animal()

## How much longer this animal's mud is to pick than the classic three layers, with today's pick
func _mess(h: Dictionary) -> float:
	var tier: Dictionary = Game.tool_tier("pick")
	if tier.get("plow", false): return 1.0          # the top pick clears every layer in one sweep
	var cost := 0.0
	var stack: Array = h.get("mud", ["crust", "packed", "muck"])
	for m in stack:
		if MESS.has(m):
			var e: Array = MESS[m]
			cost += e[1] if (e[2] != "" and tier.get(e[2], false)) else e[0]
		else: cost += 1.0
	return cost / 3.0

## One hoof: how long it takes, and its pay and finds go in. Returns seconds.
func _hoof() -> float:
	var h: Dictionary = Game.animal()
	Game.meet(h.breed)
	var s: float = h.scale
	var t: float = SECS.between + SECS.rag
	t += SECS.pick[Game.tools.pick] * s * s * _mess(h)
	t += SECS.trim[Game.tools.trim] * s * (CLOVEN_TRIM if h.cloven else 1.0)
	if h.shod:
		var on: float = SECS.shoe_on[Game.tool_tier("hammer").hits]
		if h.cloven and not Game.tool_tier("hammer").get("twin", false): on *= SPLIT_SHOE
		t += SECS.shoe_off + on
	t += _stuck_secs(h, false)
	var hurt := 1.0
	var sore: bool = randf() < HURT_CHANCE * (1.0 - Game.mix.crunch / 3.0)
	if sore: t += SECS.mend
	elif not crunch_try.is_empty() and Game.mix.crunch > 0: hurt = 1.0 + crunch_try[Game.mix.crunch - 1]
	var pay := roundi(h.pay * Game.level_pay(h.breed) * _swirl_pay() * hurt) + (4 if not sore and randf() < NEAT_CHANCE else 0)
	if sore: pay = maxi(0, pay - Game.med_cost(pay, 1, h.pay))
	if randf() < Game.rules.FIND_CHANCE:
		t += SECS.tug
		pay += roundi(Game.FINDS[Finds.roll()].v * find_x[Game.act() - 1])
	if tally.has(h.id): tally[h.id][0] += 1; tally[h.id][1] += t; tally[h.id][2] += h.pay
	elif tally is Dictionary and _tallying(): tally[h.id] = [1, t, h.pay]
	Game.add_coins(pay)
	Game.count_hoof(h.breed)
	Game.horse = Game.pick_next_animal()
	return t

## The weed, arrows, mushrooms or barnacles this animal comes with, or now and then a stone
func _stuck_secs(h: Dictionary, average: bool) -> float:
	if h.has("stuck"): return (h.stuck[1] + h.stuck[2]) / 2.0 * STUCK[h.stuck[0]]
	if h.get("twist", false): return 0.0
	return STONE_CHANCE * SECS.tug if average else (SECS.tug if randf() < STONE_CHANCE else 0.0)

func _tallying() -> bool:
	return "--pay-table" in OS.get_cmdline_user_args()

## Buy whatever tool you can afford, cheapest first (a greedy player)
func _shop() -> void:
	while true:
		var best := ""; var best_price := 1 << 30
		for line in Game.TOOL_LINES:
			var nxt: Dictionary = Game.next_tool(line)
			if nxt.is_empty(): continue
			var price: int = roundi(nxt.price * (act3_x if Game.act() >= 3 else 1.0))
			if price <= Game.coins and price < best_price:
				best = line; best_price = price
		if best == "": return
		Game.coins -= best_price
		Game.tools[best] += 1
		tool_at.append([Game.tool_tier(best).name, now_secs / 60.0])

func _all_tools() -> bool:
	for line in Game.TOOL_LINES:
		if not Game.next_tool(line).is_empty(): return false
	return true
