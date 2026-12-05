extends Node
## The act 1 balancing simulator (build plan milestone 6, step 3). No window, about a second:
##   C:\Godot\Godot_console.exe --headless --path godot -- --sim-act1
## (from the project folder; on the Mac: /Applications/Godot.app/Contents/MacOS/Godot instead)
##
## It plays act 1 of the full game "on paper": day by day, hoof by hoof, with a pretend player
## who takes a set number of seconds per hoof (depending on the tools they own) and buys the
## next tool the moment they can afford it. It prints a summary and writes:
##   tools/act1-sim.json      every number, for anyone (or any script) to read
##   tools/act1-sim-data.js   the same numbers, for the chart page tools/act1-sim.html
## Open tools/act1-sim.html straight from the folder (double-click); no server needed.
##
## It only REPORTS. It never changes a game number. What comes from the game itself:
##   - animals, their pay, full-horse bonus, shoes, unlock thresholds   (data/full.gd ANIMALS)
##   - tool tiers, prices, hammer taps per nail                         (data/full.gd TOOLS)
##   - recipe prices                                                    (data/full.gd UPG)
##   - the shift length and starting money                              (data/full.gd SHIFT_LEN, Game.reset_run)
##   - who comes in next                       (the real Game.pick_next_animal(), weights and all)
##   - what a find is and what it's worth      (the real finds.gd roll() and FINDS values)
##   - how a hoof pays                         (a copy of barn.gd finish_hoof()'s formula, below)
## Everything in ASSUMPTIONS is a guess, written down so it can be tuned. Change a number,
## run it again, reload the page.

const Finds := preload("res://scripts/barn/finds.gd")

# ============================== ASSUMPTIONS (tune these) ==============================

# --- How long one hoof takes a steady player, in real seconds, by the tier owned ---
const SECS_PICK := [30.0, 22.0, 14.0, 7.0]   # hoof pick, loop knife, hoof knife, hoof grinder
const SECS_RAG := [5.0, 4.0, 3.0, 1.0]       # the rag after each pick (a wider pick leaves less)
const SECS_TRIM := [18.0, 12.0, 6.0]         # nippers, hoof rasp, electric trimmer
const SECS_SHOE_OFF := 4.0                   # peel the old shoe (shod animals only)
const SECS_SHOE_SET := 3.0                   # lift the new shoe into place before nailing
const NAILS := 6                             # nails per shoe (shoes/kit.gd NAIL_AT has six)
const SECS_PER_TAP := 0.6                    # one hammer tap; taps per nail come from TOOLS (3, 2, 1)
const SECS_PER_FIND := 3.0                   # tugging one find out with the tweezers
const SECS_BETWEEN_HOOVES := 2.3             # barn.gd: 1.3 s after the pay, then the next hoof swings up (1 s); the clock runs
# Does a bigger animal mean more work? Today the whole hoof model is scaled up, grid and all,
# so a Clydesdale's hoof is the same work as a pony's: 0 matches the game as it is.
# 2.0 would make picking grow with the hoof's area (and trimming with its rim).
const SIZE_WORK_EXPONENT := 0.0
const CLOVEN_WORK := 1.0                     # two claws vs one hoof (goat, cow): the same work for now

# --- Care and luck ---
const HURT_CHANCE := [0.25, 0.12, 0.05]      # chance a hoof gets one slip that hurts (pay x0.85), by hoof-care tier
const NEAT_CHANCE := [0.5, 0.7, 0.85]        # chance a hoof with no hurt is also neat (under 3 pink strokes), by hoof-care tier
const FIND_PULLED := 0.9                     # share of finds the player spots and tugs out (the rest are lost)

# --- Shopping ---
const ACT1_RECIPES := ["dough", "caramel"]   # bought in the evening when there's money left (act 1's two)
const SECS_SHOPPING := 15.0                  # real time in the tool shed per purchase (the clock stops)
const SECS_EVENING := 90.0                   # evening card, kitchen, pint, morning card (design doc: a day is about 10.5 min)

# --- The runs ---
const ACT1_END_HOOVES := 70                  # act 1 ends when act 2's first animal (the reindeer) arrives (docs/ladder-draft.md)
const MAX_DAYS := 40                         # give up after this many days
const SLOW_FACTOR := 1.3                     # the slow player: every hoof's work takes 30% longer
const SEED := 0                              # the random seed for the charted runs (same seed = same run); 0 = a typical one:
                                             # the seed whose steady run ends act 1 at the median of all the seeds tried
const SPREAD_RUNS := 300                     # more runs with other seeds, for the range of results

# The design doc's act 1 targets ("Pacing: a 4–5 hour game"), to compare against
const TARGET := {"days": "1–7", "hours": 1.2, "secs_per_hoof": "75 → 35", "hooves_per_shift": "6 → 14",
	"hooves": 70, "pay": "$12 → $30", "earned": 1500, "shed": 1300}

# ======================================================================================

var shift_len := 540.0


func _ready() -> void:
	Game.set_mode("full")
	shift_len = Game.shift_len
	# the same players over many seeds: how much luck (which animals come, which finds) moves things
	var spread := {}
	var steady_ends := []           # [day_frac, seed] for the steady player, to find a typical seed
	for r in [["steady", 1.0, FIND_PULLED], ["slow", SLOW_FACTOR, FIND_PULLED], ["nofinds", 1.0, 0.0]]:
		var days := []
		var hours := []
		var tools_done := []
		for s in range(1, SPREAD_RUNS + 1):
			var res := simulate("", r[1], r[2], s)
			if res.act_end.is_empty(): continue
			days.append(res.act_end.day_frac)
			hours.append(res.act_end.hours)
			if r[0] == "steady": steady_ends.append([res.act_end.day_frac, s])
			if not res.all_tools.is_empty(): tools_done.append(res.all_tools.day_frac)
		spread[r[0]] = {"runs": days.size(), "days": _stats(days), "hours": _stats(hours), "all_tools_day": _stats(tools_done)}
	var seed_n := SEED
	if seed_n == 0:
		steady_ends.sort()
		seed_n = steady_ends[steady_ends.size() / 2][1]
	var runs := [
		simulate("Steady player", 1.0, FIND_PULLED, seed_n),
		simulate("Slow player (hooves 30% slower)", SLOW_FACTOR, FIND_PULLED, seed_n),
		simulate("Steady player, no finds", 1.0, 0.0, seed_n),
	]
	runs[0].key = "steady"; runs[1].key = "slow"; runs[2].key = "nofinds"

	var out := {
		"made": Time.get_datetime_string_from_system(false, true),
		"shift_len": shift_len,
		"act1_end_hooves": ACT1_END_HOOVES,
		"target": TARGET,
		"assumptions": _assumptions(),
		"data": _data_snapshot(),
		"runs": runs,
		"spread": spread,
	}
	_report(runs, spread)
	_write(out)
	get_tree().quit()


## One whole act 1. speed multiplies each hoof's work (1.3 = the slow player).
func simulate(label: String, speed: float, find_pulled: float, seed_n: int) -> Dictionary:
	seed(seed_n)
	Game.reset_run()
	Game.set_mode("full")
	var coins: int = Game.coins
	var events := []
	var series := [{"min": 0.0, "day": 1, "hoof": 0, "coins": coins, "earned": 0}]
	var days := []
	var real_before := 0.0          # real seconds in the days already finished
	var earned := 0
	var src := {"pay": 0, "neat": 0, "bonus": 0, "finds": 0}
	var act_end := {}
	var all_tools := {}
	var spent := {"tools": 0, "recipes": 0}

	for day in range(1, MAX_DAYS + 1):
		Game.day = day
		var clock := 0.0            # seconds into the shift (stops while shopping)
		var shop := 0.0             # real seconds spent shopping today
		var d := {"day": day, "start_coins": coins, "hooves": 0, "earned": 0, "pay": 0, "neat": 0, "bonus": 0,
			"finds": 0, "bought": [], "work_secs": 0.0}
		while clock < shift_len:                    # the bell hasn't rung: another hoof comes up
			var h: Dictionary = Game.animal()
			var a_new := Game.meet(h.breed)
			if a_new and Game.hooves_total > 0:
				events.append(_event("animal", h.breed, day, Game.hooves_total + 1, real_before + clock + shop, coins,
					"unlocks at %d hooves" % int(h.unlock)))
			var work := hoof_work(h) * speed
			# finds: two tries, 50% each (finds.gd bury), worth Game.FINDS (finds.gd roll)
			var find_cash := 0
			var luck := 0.7 if Game.up.honey else 0.5
			for n in 2:
				if randf() > luck: continue
				var kind: String = Finds.roll()
				if randf() < find_pulled:
					find_cash += int(Game.FINDS[kind].v)
					work += SECS_PER_FIND * speed
			clock += work
			d.work_secs += work
			# the pay: a copy of barn.gd finish_hoof()
			var tier_care: int = Game.tools.hard
			var hurt := 1 if randf() < HURT_CHANCE[tier_care] else 0
			var neat: bool = hurt == 0 and randf() < NEAT_CHANCE[tier_care]
			var pay_mult := maxf(0.4, 1.0 - 0.15 * hurt)
			var base := roundi(h.pay * pay_mult * (1.15 if Game.up.dough else 1.0))
			var neat_cash: int = (12 if Game.up.caramel else 4) if neat else 0
			var bonus := 0
			if Game.foot == 3: bonus = roundi(h.bonus * (1.5 if Game.up.marsh else 1.0))
			var got := base + neat_cash + bonus + find_cash
			coins += got
			earned += got
			src.pay += base; src.neat += neat_cash; src.bonus += bonus; src.finds += find_cash
			d.pay += base; d.neat += neat_cash; d.bonus += bonus; d.finds += find_cash; d.earned += got
			d.hooves += 1
			Game.count_hoof(h.breed)
			Game.foot += 1
			if Game.foot > 3:
				Game.foot = 0
				Game.horse = Game.pick_next_animal()
			for a in Game.ANIMALS:
				if int(a.act) == 1 and int(a.unlock) == Game.hooves_total and Game.hooves_total > 0:
					events.append(_event("unlock", a.breed, day, Game.hooves_total, real_before + clock + shop, coins, ""))
			series.append({"min": _r((real_before + clock + shop) / 60.0), "day": day, "hoof": Game.hooves_total,
				"coins": coins, "earned": earned, "animal": h.breed, "secs": _r(work)})
			if Game.hooves_total >= ACT1_END_HOOVES and act_end.is_empty():
				act_end = _moment(day, clock, real_before + clock + shop, coins, earned)
				act_end.hoof = Game.hooves_total
				events.append(_event("end", "Act 1 ends (act 2's first animal arrives)", day, Game.hooves_total,
					real_before + clock + shop, coins, ""))
				break
			# the tool shed, between hooves: the cheapest next tier, as long as there's money for it
			while true:
				var line := _cheapest_tool()
				if line == "": break
				var price: int = int(Game.next_tool(line).price)
				if coins < price: break
				coins -= price
				spent.tools += price
				Game.tools[line] += 1
				shop += SECS_SHOPPING
				var name: String = Game.tool_tier(line).name
				d.bought.append(name)
				events.append(_event("tool", name, day, Game.hooves_total, real_before + clock + shop, coins, "$%d" % price))
				series.append({"min": _r((real_before + clock + shop) / 60.0), "day": day, "hoof": Game.hooves_total,
					"coins": coins, "earned": earned, "bought": name})
				if _cheapest_tool() == "" and all_tools.is_empty():
					all_tools = _moment(day, clock, real_before + clock + shop, coins, earned)
					all_tools.hoof = Game.hooves_total
			clock += SECS_BETWEEN_HOOVES

		# the evening: recipes from the freezer, cheapest first, with what's left
		var shift_real := maxf(clock, shift_len) if act_end.is_empty() else clock
		if act_end.is_empty():
			for u in Game.UPG:
				if u.id in ACT1_RECIPES and not Game.up[u.id] and coins >= int(u.price):
					coins -= int(u.price)
					spent.recipes += int(u.price)
					Game.up[u.id] = true
					d.bought.append(u.name)
					events.append(_event("recipe", u.name, day, Game.hooves_total, real_before + shift_real + shop, coins, "$%d" % int(u.price)))
					series.append({"min": _r((real_before + shift_real + shop) / 60.0), "day": day, "hoof": Game.hooves_total,
						"coins": coins, "earned": earned, "bought": u.name})
		d.end_coins = coins
		d.secs_per_hoof = _r(d.work_secs / maxf(1.0, d.hooves) + SECS_BETWEEN_HOOVES)
		d.tools = Game.tools.duplicate()
		d.work_secs = _r(d.work_secs)
		d.partial = not act_end.is_empty()
		days.append(d)
		if not act_end.is_empty(): break
		real_before += shift_real + shop + SECS_EVENING

	var first_hoof_secs := 0.0
	var last_hoof_secs := 0.0
	for p in series:
		if p.has("secs"):
			if first_hoof_secs == 0.0: first_hoof_secs = p.secs
			last_hoof_secs = p.secs
	return {"label": label, "speed": speed, "find_pulled": find_pulled, "seed": seed_n,
		"days": days, "events": events, "series": series, "act_end": act_end, "all_tools": all_tools,
		"earned": earned, "by_source": src, "spent": spent, "end_coins": coins,
		"first_hoof_secs": first_hoof_secs, "last_hoof_secs": last_hoof_secs,
		"tools_at_end": Game.tools.duplicate(), "recipes_at_end": Game.up.duplicate()}


## Seconds of work for one hoof of this animal with the tools owned now (not counting finds)
func hoof_work(h: Dictionary) -> float:
	var size := pow(float(h.scale), SIZE_WORK_EXPONENT)          # area
	var rim := pow(float(h.scale), SIZE_WORK_EXPONENT * 0.5)     # length of the wall
	var claws: float = CLOVEN_WORK if h.cloven else 1.0
	var p: int = Game.tools.pick
	var t: float = (SECS_PICK[p] + SECS_RAG[p]) * size * claws
	t += SECS_TRIM[Game.tools.trim] * rim * claws
	if h.shod:
		t += SECS_SHOE_OFF + SECS_SHOE_SET + NAILS * int(Game.tool_tier("hammer").hits) * SECS_PER_TAP
	return t

## The line whose next tier is cheapest, or "" when everything's bought
func _cheapest_tool() -> String:
	var best := ""
	for line in Game.TOOL_LINES:
		var nxt := Game.next_tool(line)
		if nxt.is_empty(): continue
		if best == "" or int(nxt.price) < int(Game.next_tool(best).price): best = line
	return best

func _event(kind: String, what: String, day: int, hoof: int, real_secs: float, coins: int, note: String) -> Dictionary:
	return {"kind": kind, "what": what, "day": day, "hoof": hoof, "min": _r(real_secs / 60.0), "coins": coins, "note": note}

func _moment(day: int, clock: float, real_secs: float, coins: int, earned: int) -> Dictionary:
	var into := minf(clock / shift_len, 1.0)
	return {"day": day, "day_frac": _r(day - 1 + into), "into_day": _r(into), "min": _r(real_secs / 60.0),
		"hours": _r(real_secs / 3600.0), "coins": coins, "earned": earned}

func _r(x: float) -> float:
	return snappedf(x, 0.01)

func _stats(xs: Array) -> Dictionary:
	if xs.is_empty(): return {}
	var s := xs.duplicate()
	s.sort()
	return {"min": s[0], "median": s[s.size() / 2], "max": s[-1],
		"p10": s[int(s.size() * 0.1)], "p90": s[int(s.size() * 0.9)]}

func _assumptions() -> Dictionary:
	return {"SECS_PICK": SECS_PICK, "SECS_RAG": SECS_RAG, "SECS_TRIM": SECS_TRIM, "SECS_SHOE_OFF": SECS_SHOE_OFF,
		"SECS_SHOE_SET": SECS_SHOE_SET, "NAILS": NAILS, "SECS_PER_TAP": SECS_PER_TAP, "SECS_PER_FIND": SECS_PER_FIND,
		"SECS_BETWEEN_HOOVES": SECS_BETWEEN_HOOVES, "SIZE_WORK_EXPONENT": SIZE_WORK_EXPONENT, "CLOVEN_WORK": CLOVEN_WORK,
		"HURT_CHANCE": HURT_CHANCE, "NEAT_CHANCE": NEAT_CHANCE, "FIND_PULLED": FIND_PULLED, "ACT1_RECIPES": ACT1_RECIPES,
		"SECS_SHOPPING": SECS_SHOPPING, "SECS_EVENING": SECS_EVENING, "ACT1_END_HOOVES": ACT1_END_HOOVES,
		"SLOW_FACTOR": SLOW_FACTOR, "SEED": SEED, "SPREAD_RUNS": SPREAD_RUNS}

## The game's own numbers the sim read, so the page can show them next to the results
func _data_snapshot() -> Dictionary:
	Game.reset_run()
	var start_coins: int = Game.coins
	var animals := []
	var hold := Game.tools.duplicate()
	for k in Game.tools: Game.tools[k] = 0
	for a in Game.ANIMALS:
		animals.append({"breed": a.breed, "pay": a.pay, "bonus": a.bonus, "unlock": a.unlock, "shod": a.shod,
			"cloven": a.cloven, "starter_secs": _r(hoof_work(a) + SECS_BETWEEN_HOOVES)})
	for k in Game.tools: Game.tools[k] = Game.TOOLS[k].tiers.size() - 1
	for i in animals.size(): animals[i].maxed_secs = _r(hoof_work(Game.ANIMALS[i]) + SECS_BETWEEN_HOOVES)
	Game.tools = hold
	var tools := []
	for line in Game.TOOL_LINES:
		for t in Game.TOOLS[line].tiers:
			if t.has("price"): tools.append({"line": Game.TOOLS[line].title, "name": t.name, "price": t.price})
	var finds := {}
	for k in Game.FINDS: finds[k] = {"name": Game.FINDS[k].n, "value": Game.FINDS[k].v}
	var recipes := []
	for u in Game.UPG: recipes.append({"name": u.name, "price": u.price, "effect": u.effect})
	return {"animals": animals, "tools": tools, "finds": finds, "recipes": recipes, "start_coins": start_coins}

func _report(runs: Array, spread: Dictionary) -> void:
	print("\n=== ACT 1 SIM (shift %d s; act 1 ends at %d hooves) ===" % [int(shift_len), ACT1_END_HOOVES])
	for r in runs:
		print("\n-- %s --" % r.label)
		for e in r.events:
			print("  day %d, hoof %3d, %6.1f min  %-7s %s %s" % [e.day, e.hoof, e.min, e.kind, e.what, e.note])
		var per_day := []
		for d in r.days: per_day.append(d.hooves)
		print("  hooves per day: %s" % str(per_day))
		print("  seconds per hoof: first %.0f, last %.0f" % [r.first_hoof_secs, r.last_hoof_secs])
		print("  earned $%d (pay %d, neat %d, full-animal bonus %d, finds %d); spent tools $%d, recipes $%d; left $%d" % [
			r.earned, r.by_source.pay, r.by_source.neat, r.by_source.bonus, r.by_source.finds,
			r.spent.tools, r.spent.recipes, r.end_coins])
		if not r.act_end.is_empty():
			print("  ACT 1 ENDS: day %d (%.0f%% into it), %.2f real hours" % [r.act_end.day, r.act_end.into_day * 100, r.act_end.hours])
		if not r.all_tools.is_empty():
			print("  every act 1 tool owned: day %d, hoof %d" % [r.all_tools.day, r.all_tools.hoof])
	print("\n-- over %d seeds (median, 10%%-90%%) --" % SPREAD_RUNS)
	for k in spread:
		var s: Dictionary = spread[k]
		print("  %-8s act 1 ends day %.2f (%.2f-%.2f), %.2f h; all tools day %.2f" % [k, s.days.median, s.days.p10, s.days.p90,
			s.hours.median, s.all_tools_day.get("median", -1.0)])

func _write(out: Dictionary) -> void:
	var dir := ProjectSettings.globalize_path("res://").path_join("../tools").simplify_path()
	var json := JSON.stringify(out, "\t")
	var f := FileAccess.open(dir.path_join("act1-sim.json"), FileAccess.WRITE)
	if f == null:
		push_error("Couldn't write to %s" % dir)
		return
	f.store_string(json)
	f.close()
	f = FileAccess.open(dir.path_join("act1-sim-data.js"), FileAccess.WRITE)
	f.store_string("// Made by the act 1 sim (godot/scripts/sim_act1.gd). Run it again to refresh; don't edit by hand.\nwindow.SIM = " + json + ";\n")
	f.close()
	print("\nwrote %s/act1-sim.json and act1-sim-data.js" % dir)
