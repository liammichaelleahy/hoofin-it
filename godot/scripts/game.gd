extends Node
## Game: the shared state of a run, and the data tables. Loaded once for the whole game
## (an "autoload"), so every scene can reach it as `Game`.
##
## Ported from the HTML demo's S, HORSES (now ANIMALS), FEET, FINDS, UPG, TOOLS and LINES, plus its day flow
## (say, goHome, enterKitchen, goToBed, startDay, enterBarn, offerHome, endShift, startEnding,
## nightActions, openTack/closeTack and the tool-shed purchase).
## The numbers live in scripts/data/full.gd. (The demo and its rules were cut on Dec 26, 2026; a new one
## gets made when the game is done. The old one is in git: commit 068eda1.)
##
## Ownership while the port is split across agents:
## - The front-end agent owns this file and main.gd. Others only append functions in their own
##   marked section at the very bottom ("# --- added by <area> ---"), never edit above it.

# ---------- talking between parts of the game ----------
# Anyone can emit these; the HUD (front end) listens and shows them.
signal changed                                   # coins/day/tools/etc. changed: refresh the HUD
signal said(key: String)                         # Old Hollis says LINES[key] (use Game.say(key), which says each once a run)
signal talk_started(lines: Array, after: Callable)   # Hollis's big talks (ui/day_talk.gd shows them); after runs once you've read the last line
signal hint(text: String)                        # small instruction at the bottom ("" hides it); day 1 only
signal toast(text: String)                       # short notice. A FINDS key ("ring") shows the find card with its icon and value
signal paid(text: String, kind: String, medicine: int, spots: int, world_pos: Vector3)   # a hoof's pay, and what the medicine cost in all, under it in red
signal float_text(text: String, world_pos: Vector3, kind: String)   # "+$12" rising from a point; kind: "", "gold", "cool", "bad"
signal actions(list: Array)                      # bottom-right buttons: [{"label": "Tool shed", "fn": Callable, "primary": bool, "pulse": bool}]
signal tools_changed                             # a tool was bought in the tool shed: swap the model in your hand
signal animal_arrived(index: int, at: Vector3)   # an animal's first hoof this run is up: the sunburst moment (ui/unlock.gd)
signal hoof_up(breed: String)                    # a new hoof is up in the barn (the level card follows it)
signal leveled(breed: String, level: int)        # an animal just reached a new level (the level card flashes)

# The front end listens to these to show its overlays (call the functions below, don't emit them)
signal card_shown(kicker: String, title: String, body: String)   # the full-screen day card fades in
signal card_hidden                                                # ... and fades out again
signal end_card_shown                                             # "The end" card with Play again
signal choice_shown(kicker: String, title: String, body: String, options: Array)   # a card with buttons: [{"label", "fn", "primary"}]
signal tool_shed_toggled(open: bool)

# ---------- the run ----------
var coins := 0
var viewing := false           # the scene viewer is open (ui/scene_viewer.gd): nothing saves, animals stay put
var practice := false          # started from the title's Kitchen or Ending test button: this run never saves
var today := 0                 # earned today
var hooves := 0                # hooves done today
var day := 1
var scene := "cover"           # "cover", "barn", "kitchen", "ending"
var paused := false            # the barn stops (pause menu or tool shed open)
var muted := false
var ending := false            # opening day has started
var shed_open := false         # the tool shed is showing
var finds_today: Array[String] = []
var talk_day := 0              # the day Hollis last gave his start-of-day talk
var talking := false           # ... and he's giving it now (his other lines wait)
var talk_style := "moment"     # how it shows: "moment" (the barn stops, big in the middle; Liam picked it, Dec 13) or "card" (his corner card, kept to compare)
var say_hold_ms := 4500        # how long the HUD keeps his card up for the line it's showing
var horse := 0                 # index into ANIMALS: the animal whose hoof is up
var brand := "Prairie Creamery"    # the shop's name, typed on the title screen
var flavor := 0                # which pint tonight (kitchen agent decides how this advances)

# the whole run: these don't reset each morning, only when a new run starts
var hooves_total := 0          # every hoof finished this run
var animals_met := {}          # breed -> hooves finished on it; a breed is "met" once it has a key
var finds_found := {}          # find key ("ring") -> how many pulled out this run (the field guide)

# the pint's mix-ins (Liam, Dec 13): level in each line (0-3), points left to spend, the
# day whose pint has already given its points
var mix := {"swirl": 0, "crunch": 0, "special": 0}
var mix_points := 0
var pint_day := 0
# tool tier owned in each line (index into TOOLS[line].tiers), bought in the tool shed
var tools := {"pick": 0, "trim": 0, "hammer": 0}      # the tier in your hand, by line
var best_tools := {}           # ... and the best you own, once you've swapped back to an old one (barn/tool_rack.gd)

# ---------- the rules ----------
# The numbers ARE the mechanics. They live in scripts/data/full.gd, and everything reads them through
# these names (Game.ANIMALS, Game.TOOLS ...).
var rules: GDScript = preload("res://scripts/data/full.gd")

var day_goal: int:             # money to earn today before you can head home
	get: return rules.DAY_GOALS[clampi(day - 1, 0, rules.DAY_GOALS.size() - 1)]
var ANIMALS: Array:            # every animal that can come in (see the fields in data/full.gd)
	get: return rules.ANIMALS
var FINDS: Dictionary:
	get: return rules.FINDS
var MIX_LINES: Array:          # the pint's mix-in lines
	get: return rules.MIX_LINES
var TOOLS: Dictionary:         # tools sold in the tool shed: today's act's (act 2 on day 4, act 3 on day 5)
	get:
		if act() >= 3: return rules.TOOLS_ACT3
		if act() >= 2: return rules.TOOLS_ACT2
		return rules.TOOLS
var LINES: Dictionary:         # everything Old Hollis says
	get: return rules.LINES


## The window: fullscreen or a normal window you can drag to any size (Dec 1, Liam asked).
## The pause menu's button and the keys (F11, Cmd+Ctrl+F on a Mac, Alt+Enter) all come here.
func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

func toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_fullscreen() else DisplayServer.WINDOW_MODE_FULLSCREEN)

## The animal whose hoof is up now, e.g. animal().pay
func animal() -> Dictionary:
	return ANIMALS[horse]

## The list position of the animal with this id (or the fallback position if there's none)
func animal_index(id: String, fallback := 0) -> int:
	for i in ANIMALS.size():
		if ANIMALS[i].id == id: return i
	return clampi(fallback, 0, ANIMALS.size() - 1)


# ---------- who comes in next ----------
# (Liam, Dec 5) Each day starts with its most basic animal at 100% (days 1 and 2: the Quarter
# Horse; later days: any animal from the days before, as a breather). With every hoof you finish today
# the next animal up gets a little likelier, by a growing step (1%, 3%, 6%, 10%... of the weights),
# and once it's about 15% of what comes in, the one after it starts climbing too. Older ones fade on
# their own. A guarantee (Liam, Dec 9; it was a loose one): each of today's new animals comes in by a
# set hoof at the latest (GUARANTEE_BY in data/full.gd). The numbers are first guesses, to tune on
# the balancing page.
const BASE_WEIGHT := 100.0       # the day's first step; each new animal's weight is CLIMB x 1, 3, 6, 10... on top
# How fast new animals climb (Liam, Dec 9: a new one about every 8 hooves). Each hoof is its own
# animal now, a roll every hoof; at 0.85 a typical day meets its 2nd animal at hoof 8, the 3rd at
# about 16 (4 when an animal stayed for four feet and rolls came every 4 hooves).
const CLIMB := 0.85
const NEXT_STARTS_AT := 0.15     # share at which the next animal up starts to climb

## Today's ladder: the steps that can come in, each a list of indexes into ANIMALS. Step 0 is the
## basic step (day 1's only animal; on later days every animal from the days before), then each of
## today's new animals in order.
func day_ladder(d := -1) -> Array:
	if d < 0: d = day
	var days: Array = rules.DAY_ANIMALS
	var di := clampi(d - 1, 0, days.size() - 1)
	var ladder := []
	var today_new: Array = days[di].duplicate()
	if di == 0:
		ladder.append([animal_index(today_new.pop_front())])
	else:
		var old := []
		for k in di:
			for id in days[k]:
				if horse_share(d) > 0.0 and id in rules.HORSES: continue      # they come in on their own share
				old.append(animal_index(id))
		if old.is_empty(): old.append(animal_index(today_new.pop_front()))
		ladder.append(old)
	for id in today_new: ladder.append([animal_index(id)])
	return ladder

## How much of what comes in is horses (Liam, Dec 26: a fixed part of days 3 and 4)
func horse_share(d := -1) -> float:
	return rules.HORSE_SHARE[clampi((day if d < 0 else d) - 1, 0, rules.HORSE_SHARE.size() - 1)]

func is_horse(breed: String) -> bool:
	return breed in rules.HORSE_BREEDS

## Each step's share of what comes in after n hooves today (they add up to 1)
func arrival_shares(n: int, steps: int) -> Array:
	var starts := []                 # the hoof count each step started climbing at (-1: not yet)
	for k in steps: starts.append(0 if k <= 1 else -1)
	var shares := []
	for m in n + 1:
		var w := [BASE_WEIGHT]
		for k in range(1, steps):
			if starts[k] < 0 and k >= 2 and not shares.is_empty() and shares[k - 1] >= NEXT_STARTS_AT:
				starts[k] = m - 1
			var j: int = m - starts[k] if starts[k] >= 0 else 0
			w.append(CLIMB * j * (j + 1) / 2.0)
		var total := 0.0
		for x in w: total += x
		shares = []
		for x in w: shares.append(x / total)
	return shares

## The latest hoof today's ladder step k can come in by (GUARANTEE_BY; none: never forced)
func guarantee_by(k: int, d := -1) -> int:
	if d < 0: d = day
	var all: Array = rules.GUARANTEE_BY
	var byday: Array = all[clampi(d - 1, 0, all.size() - 1)]
	return byday[k - 1] if k >= 1 and k <= byday.size() else 1 << 30

## The index of the animal that comes in next, after every hoof (Liam, Dec 9: each hoof its own animal). Never the
## same one three times running, if there's any other (Liam, Jan 1).
var _came := [-1, -1]             # the last two that were picked
func pick_next_animal() -> int:
	if viewing: return horse                      # the scene viewer: the same animal again
	var i := _draw_animal()
	for again in 8:
		if i != _came[0] or i != _came[1]: break
		i = _draw_animal()
	_came = [_came[1], i]
	return i

func _draw_animal() -> int:
	var ladder := day_ladder()
	# the guarantee: a new animal not met by its set hoof comes next
	for k in range(1, ladder.size()):
		var i: int = ladder[k][0]
		if animals_met.has(ANIMALS[i].breed): continue
		var by_level: Array = rules.MEET_BY_LEVEL.get(ANIMALS[i].id, [])
		if hooves >= guarantee_by(k) or (not by_level.is_empty() and level(by_level[0]) + 1 >= by_level[1]):
			return i
	if randf() < horse_share(): return animal_index(rules.HORSES[randi() % rules.HORSES.size()])
	var shares := arrival_shares(hooves, ladder.size())
	# a new animal that's been in keeps coming (MET_WEIGHT)
	var total := 0.0
	for k in shares.size():
		if k >= 1 and animals_met.has(ANIMALS[ladder[k][0]].breed): shares[k] = maxf(shares[k], rules.MET_WEIGHT)
		total += shares[k]
	var r := randf() * total
	for k in ladder.size():
		r -= shares[k]
		if r <= 0.0: return ladder[k][randi() % ladder[k].size()]
	return ladder[-1][0]

# the order the tool shed lists them (no Hoof care line: the crunch mix-in took it over)
const TOOL_LINES := ["pick", "trim", "hammer"]

## The tier you're using in a tool line, e.g. tool_tier("pick").r
func tool_tier(line: String) -> Dictionary:
	return TOOLS[line].tiers[tools[line]]

## The best tier you own in a line: what the tool shed goes by. You may be using an older one.
func owned(line: String) -> int:
	return maxi(int(tools[line]), int(best_tools.get(line, 0)))

## Swap to another tool you own (Liam, Dec 30: click an old one on the wall)
func take_tool(line: String, tier: int) -> void:
	if tier < 0 or tier > owned(line): return
	best_tools[line] = owned(line)
	tools[line] = tier
	tools_changed.emit()
	changed.emit()


# ---------- Old Hollis ----------
# (his words are in the rule set: LINES, LESSONS and SHED_LESSON in data/full.gd)
# He teaches each new thing once a run, says each of his few remarks once a run, and is quiet otherwise (Liam,
# Dec 26: "more tutorial and less constant presence").
const SAY_SHOWN_MS := 4500       # how long a remark stays up (the HUD hides his card after this)
var taught := {}                 # what he has taught or said this run (saved): lesson keys, and "say_" + line keys
var _lessons: Array[String] = [] # lessons waiting for him to be free
var _lesson_now := ""
var _lesson_until := 0           # when the lesson that's up has had its time

## Hollis makes a remark, the first time only
func say(key: String) -> void:
	if scene == "kitchen" and not ending: return      # the evening is yours: no commentary at home
	if talking: return                                  # his start-of-day talk comes first
	if viewing or taught.has("say_" + key): return
	if not _lessons.is_empty() or Time.get_ticks_msec() < _lesson_until: return     # not over a lesson; next time, then
	taught["say_" + key] = true
	say_hold_ms = SAY_SHOWN_MS
	said.emit(key)

## Something new has come up: Hollis explains it (LESSONS), once a run. Returns true if he hadn't yet.
func teach(key: String) -> bool:
	if viewing or taught.has(key): return false
	taught[key] = true
	if key.begins_with("step_"): _lessons.assign(_lessons.filter(func(k): return not k.begins_with("step_")))
	_lessons.append(key)
	return true

## Lessons come one at a time, once his talk is over and nothing's paused. A new step of the hoof cuts the last one short.
func _process(_dt: float) -> void:
	if _lessons.is_empty() or scene != "barn" or talking or paused: return
	var now := Time.get_ticks_msec()
	if now < _lesson_until and not (_lesson_now.begins_with("step_") and _lessons[0].begins_with("step_")): return
	_lesson_now = _lessons.pop_front()
	var text: String = rules.LESSONS[_lesson_now]
	var hold := 2500 + text.length() * 60
	_lesson_until = now + hold
	say_text(text, hold)

## The first visit to the tool shed is still to come: its button glows from day 2 on, and Hollis shows you round
## inside (ui/tool_shed.gd). It's taught once you've bought something.
func shed_lesson() -> bool:
	return day >= 2 and not viewing and not taught.has("shed")

## Hollis says this exact text, with his card up for hold_ms (his start-of-day talk)
func say_text(text: String, hold_ms: int) -> void:
	say_hold_ms = hold_ms
	said.emit(text)

## A self-test is running: any command-line flag but the everyday ones (--full, --light, --dark, --day=,
## and --talk... for testing the talk itself)
func _testing() -> bool:
	for a in OS.get_cmdline_user_args():
		if a in ["--full", "--light", "--dark"] or a.begins_with("--day=") or a.begins_with("--talk") \
				or a.begins_with("--font=") or a.begins_with("--text-fx="): continue
		return true
	return false

## Hollis's start-of-day talk, once a day (force: again, e.g. to compare the versions)
func day_talk(force := false) -> void:
	if talk_day == day and not force: return
	if not force and (viewing or _testing()): return                  # the barn self-tests run without him (the moment stops the barn)
	var talks: Array = rules.DAY_TALKS
	if day < 1 or day > talks.size(): return
	talk_day = day
	talk_started.emit(talks[day - 1], Callable())

## Day 1 or 2 is over: Hollis says so, and you go home when you've read it (Liam, Dec 31)
func day_over_talk() -> void:
	var ls: Array = rules.DAY_OVER[day - 1].duplicate()
	# the last hoof was hurt and he's only now explaining the medicine: that comes first, so it isn't lost
	if "medicine" in _lessons or (_lesson_now == "medicine" and Time.get_ticks_msec() < _lesson_until):
		ls.push_front(rules.LESSONS.medicine)
	_lessons.clear()
	_lesson_until = 0
	talk_started.emit(ls, go_home)

func add_coins(n: int) -> void:
	var was := goal_reached()
	coins += n
	if n > 0: today += n
	changed.emit()
	if not was and goal_reached() and scene == "barn": _goal_hit()

## Today's goal is earned, so you can head home (Liam, Dec 5)
func goal_reached() -> bool:
	return today >= day_goal

## Days 1 and 2 end by themselves: the goal's earned, you finish the hoof you're on, Hollis says so and it's home
## (Liam, Dec 26 and Jan 1). Every later day waits for you to press Head home.
func short_day() -> bool:
	return day <= rules.DAY_OVER.size()

## The short day's goal is earned, so the hoof you're on is its last (barn.gd finish_hoof asks)
func home_time() -> bool:
	return short_day() and goal_reached() and not viewing

## The moment you reach it: Head home appears and glows; you can still keep working.
## On the last day the day doesn't end: the golden nail is in the next hoof.
func _goal_hit() -> void:
	Sfx.play("dayBell", 0.6)
	if golden_day():
		toast.emit("Goal reached!")
		offer_home(false)
		return
	if short_day():
		return                     # just the bell: Hollis tells you once the hoof's done (day_over_talk)
	toast.emit("Goal reached! Head home any time")
	offer_home(true)


# ---------- the golden nail (the last day) ----------
var golden_found := false      # pulled: the choice is on

## The last day: reaching its goal brings the golden nail instead of Head home
func golden_day() -> bool:
	return day >= rules.DAY_GOALS.size()

## Should the hoof coming up hold the golden nail? (finds.gd asks as it buries)
func golden_due() -> bool:
	return golden_day() and goal_reached() and not golden_found and not ending

## Pulled out: the barn's golden moment takes over (barn/golden.gd), and its buttons call
## return_nail or ascend. It can't be missed: a hoof finished with it still in lifts it out.
func golden_pulled() -> void:
	golden_found = true
	ending = true
	actions.emit([])
	hint.emit("")

## Return it: the reward pays for the shop, and opening day begins
func return_nail() -> void:
	start_ending()

## Ascend: the Olympus ending (scenes/olympus_sky.tscn), which ends with olympus_card_shown
func ascend() -> void:
	ending = true
	actions.emit([])
	hint.emit("")
	scene = "olympus"
	goto("olympus")
	changed.emit()

signal olympus_card_shown                                         # Olympus's "The end" card

## "$1,500" style money text (demo: '$' + n.toLocaleString('en-US'))
func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-$" if n < 0 else "$") + s + out


# ---------- scene switching (main.gd does the work) ----------
signal goto_requested(name: String)
## Ask Main to switch scenes: "title", "barn", "kitchen", "ending"
func goto(name: String) -> void:
	goto_requested.emit(name)


# ---------- the day ----------
## The barn's buttons (demo: barnActions, offerHome). urgent: Head home pulses.
## Head home is only there once today's goal is earned (and never on day 1, which ends by itself).
func barn_actions(urgent := false) -> Array:
	var list: Array = []
	if day >= 2 or viewing: list.append({"label": "Tool shed", "fn": open_tool_shed, "pulse": shed_lesson()})     # day 1 has nothing you could buy (Dec 26)
	if goal_reached() and not golden_day() and not short_day():     # the last day ends with the golden nail
		list.append({"label": "Head home", "fn": go_home, "primary": true, "pulse": urgent})
	return list

## Offer the way home (demo: offerHome)
func offer_home(urgent := true) -> void:
	actions.emit(barn_actions(urgent))

## Show the full-screen day card: it fades in, `mid` runs once it covers the screen, then it
## holds for `hold` seconds and fades out (demo: cover(html, ms, mid))
var _card_busy := false
var _card_no := 0
func cover(kicker: String, title: String, body: String, hold: float, mid: Callable = Callable()) -> void:
	if _card_busy: return          # a second click while a card is up doesn't run it twice
	_card_busy = true
	card_shown.emit(kicker, title, body)
	_card_no += 1
	var n := _card_no
	await get_tree().create_timer(0.6).timeout
	if n != _card_no: return       # called off (drop_card)
	if mid.is_valid(): mid.call()
	_card_busy = false
	await get_tree().create_timer(hold).timeout
	if n == _card_no: card_hidden.emit()

## Call off a card that's on its way (the scene viewer jumping somewhere else)
func drop_card() -> void:
	_card_no += 1
	_card_busy = false
	card_hidden.emit()

# ---------- the pint's mix-ins ----------
## The first night's pint is plain vanilla: no mix-ins to choose yet (Liam, Dec 26)
func plain_night() -> bool:
	return rules.PINT_POINTS[clampi(day - 1, 0, rules.PINT_POINTS.size() - 1)] == 0

## Tonight's pint gives its points, once per evening
func give_pint_points() -> void:
	if pint_day == day: return
	pint_day = day
	var points: Array = rules.PINT_POINTS
	mix_points += points[clampi(day - 1, 0, points.size() - 1)]
	changed.emit()

## The next level of a mix-in line ({name, effect}), or {} once it's full
func mix_next(line: Dictionary) -> Dictionary:
	var lv: int = mix[line.id]
	return line.levels[lv] if lv < line.levels.size() else {}

## The highest level a line can reach with tonight's pint (MIX_CAP: level 3 opens with the second mix-in pint)
func mix_cap() -> int:
	var caps: Array = rules.MIX_CAP
	return caps[clampi(pint_day - 1, 0, caps.size() - 1)] if not caps.is_empty() else 3

## Spend a point on a line. Returns false if there's no point, the line is full, or its next level
## doesn't open until a later pint.
func spend_mix(line_id: String) -> bool:
	if mix_points <= 0 or mix.get(line_id, 3) >= mini(3, mix_cap()): return false
	mix[line_id] += 1
	mix_points -= 1
	changed.emit()
	return true

## The swirl mix-in's pay: 1.0, then 1.25, 1.75, 3.0
func mix_pay() -> float:
	if mix.swirl == 0: return 1.0
	return 1.0 + rules.SWIRL_PAY[mix.swirl - 1]

## What the medicine for this many sore spots costs, out of a hoof that pays this much: the first is dear, the
## second less, and each one after that less again (Liam, Dec 29: $3, $2, then $1 each on a $12 hoof)
## base: the animal's pay before levels and mix-ins. The $3 least is a share of that, so the medicine grows with the
## pay and a slip costs the same part of it at any level (Liam, Jan 1).
func med_cost(pay: int, spots: int, base: float) -> int:
	var first := pay * maxf(rules.MEDICINE, rules.MEDICINE_MIN / base)
	var total := 0
	for n in spots: total += roundi(first * rules.MEDICINE_STEPS[mini(n, rules.MEDICINE_STEPS.size() - 1)])
	return total

## Extra layers of sole before a slip hurts: the crunch mix-in
func sole_extra() -> int:
	return 0 if mix.crunch == 0 else rules.CRUNCH_SOLE[mix.crunch - 1]


## Barn -> kitchen ("Head home" button), through a plain fade (Liam, Dec 5).
func go_home() -> void:
	close_tool_shed()
	cover("", "", "", 0.2, enter_kitchen)

func enter_kitchen() -> void:
	scene = "kitchen"
	hint.emit("")
	goto("kitchen")
	changed.emit()

## Kitchen -> next morning ("Go to bed" button), through the same plain fade.
func go_to_bed() -> void:
	cover("", "", "", 0.2, _morning)

func _morning() -> void:
	start_day()
	enter_barn()

## An animal's hoof is up. Returns true the first time this run (a new animal).
func meet(breed: String) -> bool:
	if animals_met.has(breed): return false
	animals_met[breed] = 0
	return true

## A hoof is finished: today's count and the run's
func count_hoof(breed: String) -> void:
	hooves += 1
	hooves_total += 1
	var before := level(breed)
	animals_met[breed] = animals_met.get(breed, 0) + 1
	if level(breed) > before: leveled.emit(breed, level(breed))

## An animal's level (Liam, Dec 9): from the hooves finished on
## that kind of animal this run, LEVEL_FIRST for the first level, one more for each level after
## (3, then 4 more, then 5 more...). frac = how far to the next level, 0..1.
func level_info(breed: String) -> Dictionary:
	var n: int = animals_met.get(breed, 0)
	var need: int = rules.LEVEL_FIRST
	var lv := 0
	while n >= need:
		n -= need
		lv += 1
		need += 1
	if is_horse(breed): lv += rules.HORSE_LEVELS[clampi(day - 1, 0, rules.HORSE_LEVELS.size() - 1)]    # gained overnight
	return {"level": lv, "frac": float(n) / need}

func level(breed: String) -> int:
	return level_info(breed).level

## What an animal's level does to its pay: +LEVEL_PAY (10%) a level, more for a horse
func level_pay(breed: String) -> float:
	return 1.0 + (rules.HORSE_LEVEL_PAY if is_horse(breed) else rules.LEVEL_PAY) * level(breed)

## Has the player never pulled anything out of a hoof? The "drag it out" hints only show then
## (Liam, Dec 13: no extra text after the first time)
func first_pull() -> bool:
	return finds_found.is_empty() and not get_meta("pulled_any", false)

## A find is pulled out: today's list and the run's tally
func count_find(kind: String) -> void:
	finds_today.append(kind)
	finds_found[kind] = finds_found.get(kind, 0) + 1

## Which act a day belongs to (DAY_ACT)
func act(d := -1) -> int:
	if d < 0: d = day
	var acts: Array = rules.DAY_ACT
	return acts[clampi(d - 1, 0, acts.size() - 1)]

## A new day starts (demo: startDay)
func start_day() -> void:
	var was := act()
	day += 1
	if act() != was:                    # a new act: its tool shed starts over at the bottom (Liam, Dec 5)
		for k in tools: tools[k] = 0
		best_tools = {}
		tools_changed.emit()
	finds_today.clear(); today = 0; hooves = 0; _lessons.clear()
	changed.emit()

## Into the barn for the day (demo: enterBarn). The barn scene does its own hoof,
## Hollis's talk and hint when it loads.
func enter_barn() -> void:
	autosave()
	scene = "barn"
	goto("barn")
	changed.emit()

## The button at home once the pint is done (demo: nightActions). The shop isn't for sale here: the gods'
## reward pays for it on the last day (design doc).
func night_actions() -> Array:
	return [{"label": "Sleep · Start day %d" % (day + 1), "fn": go_to_bed, "primary": true, "pulse": true}]

## Opening day (demo: startEnding). The ending scene takes over after the card.
func start_ending() -> void:
	ending = true
	actions.emit([])
	hint.emit("")
	cover(brand, "Opening day", "", 1.8, enter_ending)

func enter_ending() -> void:
	scene = "ending"
	goto("ending")
	changed.emit()

## The last card: "<shop> is open. Thanks for playing." with Play again (demo: endCard)
func show_end_card() -> void:
	end_card_shown.emit()

## A fresh run, as if the page had been reloaded (demo: toMainMenu reloads the page)
func reset_run() -> void:
	coins = rules.START_COINS; practice = false; today = 0; hooves = 0; day = 1
	hooves_total = 0; animals_met = {}; finds_found = {}
	paused = false; ending = false; shed_open = false
	finds_today.clear(); horse = 0; flavor = 0
	talk_day = 0; talking = false
	brand = "Prairie Creamery"
	for k in tools: tools[k] = 0
	best_tools = {}
	for k in mix: mix[k] = 0
	mix_points = 0; pint_day = 0
	golden_found = false
	taught = {}; _lessons.clear(); _lesson_until = 0
	scene = "cover"
	changed.emit()


# ---------- the tool shed (the barn stops while it's open) ----------
## Open the tool shed (demo: openTack)
func open_tool_shed() -> void:
	if shed_open: return
	shed_open = true
	paused = true
	tool_shed_toggled.emit(true)
	changed.emit()

## Close it (demo: closeTack)
func close_tool_shed() -> void:
	if not shed_open: return
	shed_open = false
	paused = false
	tool_shed_toggled.emit(false)
	changed.emit()

## The next tier you could buy in a line, or {} when it's fully upgraded
func next_tool(line: String) -> Dictionary:
	var tiers: Array = TOOLS[line].tiers
	return tiers[owned(line) + 1] if owned(line) + 1 < tiers.size() else {}

## True when there's a tool in the shed you could buy right now (the dot on the Tool shed button)
func can_buy_tool() -> bool:
	for line in TOOL_LINES:
		var nxt := next_tool(line)
		if not nxt.is_empty() and coins >= nxt.price: return true
	return false

## The tools you could buy right now, cheapest first: [{key, name, price}]
func buyable_tools() -> Array:
	var out := []
	for line in TOOL_LINES:
		var nxt := next_tool(line)
		if not nxt.is_empty() and coins >= nxt.price: out.append({"key": line + str(owned(line) + 1), "name": nxt.name, "price": nxt.price})
	out.sort_custom(func(a, b): return a.price < b.price)
	return out

## How the barn tells you there's a tool you can buy (Liam, Jan 1: the red dot wasn't noticed while working). Trying
## out: "glow" the button lights up, "tag" a card stays over it, "banner" a card drops in at the top, then it glows,
## "dot" the old one. The pause menu flips between them; ui/hud.gd draws them.
const SHED_SIGNS := ["banner", "tag", "glow", "dot"]
var shed_sign := "banner"

## Buy the next tier in a line (demo: the tool shed's buy button). Returns true if bought.
func buy_tool(line: String) -> bool:
	var nxt := next_tool(line)
	if nxt.is_empty() or coins < nxt.price: return false
	coins -= nxt.price
	tools[line] = owned(line) + 1
	Sfx.play("coin")
	if shed_lesson():                   # that was his lesson: the button stops glowing
		taught["shed"] = true
		offer_home(goal_reached())
	tools_changed.emit()
	changed.emit()
	return true


# ---------- saving ----------
# One save, written as the shift starts each day (day 1 and every morning), so Continue picks
# up at the start of that day. Self-tests write to a separate file so they never touch yours.
# Version 2 (Dec 26): the new short day 1 moved every other day back by one, so an older save's days move too.
const SAVE_VERSION := 2
var save_path := "user://save.json"

func _ready() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		# a self-test: use the test file, and start every test run with no save in it
		save_path = "user://save_test.json"
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func autosave() -> void:
	if viewing or practice: return
	var data := {
		"version": SAVE_VERSION, "day": day, "coins": coins, "today": today, "hooves": hooves, "brand": brand, "flavor": flavor,
		"animal": animal().id, "tools": tools, "best_tools": best_tools,
		"mix": mix, "mix_points": mix_points, "pint_day": pint_day,
		"taught": taught, "hooves_total": hooves_total, "animals_met": animals_met, "finds_found": finds_found,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't save to %s" % save_path)
		return
	f.store_string(JSON.stringify(data, "\t"))

## The saved run as a dictionary, or {} if there's none (or it can't be read)
func read_save() -> Dictionary:
	if not FileAccess.file_exists(save_path): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (d is Dictionary): return {}
	if int(d.get("version", 0)) == 1:
		d.version = 2
		d.day = int(d.day) + 1
		if int(d.get("pint_day", 0)) > 0: d.pint_day = int(d.pint_day) + 1
	if int(d.get("version", 0)) != SAVE_VERSION: return {}
	return d

func has_save() -> bool:
	return not read_save().is_empty()

## Load the saved run into the game. Returns false if there's nothing to load.
## JSON gives numbers back as decimals, so whole numbers are turned back into ints here.
func load_game() -> bool:
	var d := read_save()
	if d.is_empty(): return false
	reset_run()
	day = int(d.day); coins = int(d.coins)
	today = int(d.get("today", 0)); hooves = int(d.get("hooves", 0))     # mid-day saves (Dec 5)
	brand = str(d.brand); flavor = int(d.get("flavor", 0))
	horse = animal_index(str(d.get("animal", "")), int(d.get("horse", 0)))
	for k in tools: tools[k] = clampi(int(d.tools.get(k, 0)), 0, TOOLS[k].tiers.size() - 1)
	var most: Dictionary = d.get("best_tools", {})
	for k in most: best_tools[k] = clampi(int(most[k]), 0, TOOLS[k].tiers.size() - 1)
	var m: Dictionary = d.get("mix", {})
	for k in mix: mix[k] = clampi(int(m.get(k, 0)), 0, 3)
	mix_points = int(d.get("mix_points", 0)); pint_day = int(d.get("pint_day", 0))
	hooves_total = int(d.hooves_total)
	animals_met = {}
	for k in d.animals_met: animals_met[k] = int(d.animals_met[k])
	finds_found = {}
	for k in d.finds_found: finds_found[k] = int(d.finds_found[k])
	taught = d.get("taught", {})
	if not d.has("taught") and hooves_total > 0:       # a save from before the lessons: you know the basics
		for k in ["step_shoe", "step_mud", "step_rag", "step_wall", "step_nails", "find", "stone"]: taught[k] = true
		if tools.values().max() > 0: taught["shed"] = true
	changed.emit()
	return true

## Continue on the title: load, then a plain fade into the barn (or home, if day 1 was already done)
func continue_game() -> void:
	if not load_game(): return
	cover("", "", "", 0.2, enter_kitchen if home_time() else enter_barn)


## For the self-tests' pictures: wait until the frame is drawn. A window hidden behind others is never drawn by
## itself (the test would wait for ever), so then it's drawn on the spot.
func drawn() -> void:
	if DisplayServer.window_can_draw(): await RenderingServer.frame_post_draw
	else: RenderingServer.force_draw(false)
