extends Node
## Game: the shared state of a run, and the data tables. Loaded once for the whole game
## (an "autoload"), so every scene can reach it as `Game`.
##
## Ported from the HTML demo's S, HORSES (now ANIMALS), FEET, FINDS, UPG, TOOLS and LINES, plus its day flow
## (say, goHome, enterKitchen, goToBed, startDay, enterBarn, offerHome, endShift, startEnding,
## nightActions, openTack/closeTack and the tool-shed purchase).
## The numbers live in scripts/data/ (demo.gd and full.gd); the demo set stays in step with index.html.
##
## Ownership while the port is split across agents:
## - The front-end agent owns this file and main.gd. Others only append functions in their own
##   marked section at the very bottom ("# --- added by <area> ---"), never edit above it.

# ---------- talking between parts of the game ----------
# Anyone can emit these; the HUD (front end) listens and shows them.
signal changed                                   # coins/day/tools/etc. changed: refresh the HUD
signal said(key: String)                         # Old Hollis says LINES[key] (use Game.say(key), which applies the once-a-day rules)
signal talk_started(lines: Array)                # Hollis's start-of-day talk (ui/day_talk.gd shows it)
signal hint(text: String)                        # small instruction at the bottom ("" hides it); day 1 only
signal toast(text: String)                       # short notice. A FINDS key ("ring") shows the find card with its icon and value
signal float_text(text: String, world_pos: Vector3, kind: String)   # "+$12" rising from a point; kind: "", "gold", "cool", "bad"
signal meter(label: String, title: String, frac: float)            # the progress card: e.g. ("Buttercup · Quarter Horse · front left", "Clean", 0.4)
signal actions(list: Array)                      # bottom-right buttons: [{"label": "Tool shed", "fn": Callable, "primary": bool, "pulse": bool}]
signal shift_ended                               # the farm bell rang (clock ran out)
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
var coins := 40
var viewing := false           # the scene viewer is open (ui/scene_viewer.gd): nothing saves, animals stay put
var fresh := true              # nothing earned or spent yet this run, so the mode sets the starting money
var today := 0                 # earned today
var hooves := 0                # hooves done today
var day := 1
var clock := 0.0               # seconds into the shift
var scene := "cover"           # "cover", "barn", "kitchen", "ending"
var shift_over := false        # the bell has rung (you still finish the hoof you're on)
var shift_done := false        # finished for the day
var paused := false            # the clock and the barn stop (pause menu or tool shed open)
var muted := false
var ending := false            # opening day has started
var shed_open := false         # the tool shed is showing
var finds_today: Array[String] = []
var said_today := {}           # Hollis lines already said today
var talk_day := 0              # the day Hollis last gave his start-of-day talk
var talking := false           # ... and he's giving it now (his other lines wait)
var talk_style := "moment"     # how it shows: "moment" (the barn stops, big in the middle; Liam picked it, Dec 13) or "card" (his corner card, kept to compare)
var say_hold_ms := 4500        # how long the HUD keeps his card up for the line it's showing
var horse := 0                 # index into ANIMALS: the animal whose hoof is up
var foot := 0                  # index into FEET
var brand := "Prairie Creamery"    # the shop's name, typed on the title screen
var flavor := 0                # which pint tonight (kitchen agent decides how this advances)

# the whole run: these don't reset each morning, only when a new run starts
var hooves_total := 0          # every hoof finished this run
var animals_met := {}          # breed -> hooves finished on it; a breed is "met" once it has a key
var finds_found := {}          # find key ("ring") -> how many pulled out this run (the field guide)

# recipes (mix-ins) owned, bought at the freezer; some change the barn's pay and luck
var up := {"dough": false, "caramel": false, "honey": false, "marsh": false}
# the full game's pint mix-ins (Liam, Dec 13): level in each line (0-3), points left to spend, the
# day whose pint has already given its points, and which look the choice uses (kitchen keys 1, 2, 3)
var mix := {"swirl": 0, "crunch": 0, "special": 0}
var mix_points := 0
var pint_day := 0
var mix_look := 0
# tool tier owned in each line (index into TOOLS[line].tiers), bought in the tool shed
var tools := {"pick": 0, "trim": 0, "hard": 0, "hammer": 0}

# ---------- the rules: demo or full game ----------
# The numbers ARE the mechanics. They live in scripts/data/: demo.gd (Play demo, today's compressed
# numbers) and full.gd (Start, the full game). Everything reads them through these names, so
# Game.ANIMALS, Game.TOOLS etc. always mean "the active rule set's".
const DemoRules = preload("res://scripts/data/demo.gd")
const FullRules = preload("res://scripts/data/full.gd")
var mode := "demo"             # "demo" or "full"
var rules: GDScript = DemoRules

## Switch rule sets. Call before a run starts (the title's Start / Play demo).
func set_mode(m: String) -> void:
	mode = m
	rules = FullRules if m == "full" else DemoRules
	if fresh: coins = rules.START_COINS
	changed.emit()

var shift_len: float:          # real seconds per shift (9:00 AM to 5:00 PM on the clock)
	get: return rules.SHIFT_LEN
var day_goal: int:             # money to earn today before you can head home; 0 = the demo's clock
	get: return 0 if rules.DAY_GOALS.is_empty() else rules.DAY_GOALS[clampi(day - 1, 0, rules.DAY_GOALS.size() - 1)]
var SHOP_GOAL: int:            # savings needed to open the shop (the ending)
	get: return rules.SHOP_GOAL
var ANIMALS: Array:            # every animal that can come in (see the fields in data/demo.gd)
	get: return rules.ANIMALS
var FINDS: Dictionary:
	get: return rules.FINDS
var UPG: Array:                # recipes sold in the freezer
	get: return rules.UPG
var MIX_LINES: Array:          # the pint's mix-in lines (full game only; empty in the demo)
	get: return rules.MIX_LINES
var TOOLS: Dictionary:         # tools sold in the tool shed: today's act's (full game: act 2 from day 3)
	get:
		if act() >= 3 and "TOOLS_ACT3" in rules: return rules.TOOLS_ACT3
		if act() >= 2 and "TOOLS_ACT2" in rules: return rules.TOOLS_ACT2
		return rules.TOOLS
var LINES: Dictionary:         # everything Old Hollis says
	get: return rules.LINES

const FEET := ["front left", "front right", "hind left", "hind right"]

## The animal whose hoof is up now, e.g. animal().pay
## The window: fullscreen or a normal window you can drag to any size (Dec 1, Liam asked).
## The pause menu's button and the keys (F11, Cmd+Ctrl+F on a Mac, Alt+Enter) all come here.
func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

func toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_fullscreen() else DisplayServer.WINDOW_MODE_FULLSCREEN)

func animal() -> Dictionary:
	return ANIMALS[horse]

## The list position of the animal with this id (or the fallback position if there's none)
func animal_index(id: String, fallback := 0) -> int:
	for i in ANIMALS.size():
		if ANIMALS[i].id == id: return i
	return clampi(fallback, 0, ANIMALS.size() - 1)


# ---------- who comes in next ----------
# Full game (Liam, Dec 5): each day starts with its most basic animal at 100% (day 1: the Quarter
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
## basic step (day 1's first animal; on later days every animal from the days before), then each of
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

## How much of what comes in is horses (Liam, Dec 26: a fixed part of days 2 and 3)
func horse_share(d := -1) -> float:
	if mode != "full" or not "HORSE_SHARE" in rules: return 0.0
	return rules.HORSE_SHARE[clampi((day if d < 0 else d) - 1, 0, rules.HORSE_SHARE.size() - 1)]

func is_horse(breed: String) -> bool:
	return mode == "full" and breed in rules.HORSE_BREEDS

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

## The index of the animal that comes in next: after every hoof in the full game (Liam, Dec 9: each
## hoof its own animal), after all four feet in the demo
func pick_next_animal() -> int:
	if viewing: return horse                      # the scene viewer: the same animal again
	if mode != "full":
		return (horse + 1) % ANIMALS.size()       # the demo: they take turns
	var ladder := day_ladder()
	# the guarantee: a new animal not met by its set hoof comes next
	for k in range(1, ladder.size()):
		var i: int = ladder[k][0]
		if not animals_met.has(ANIMALS[i].breed) and hooves >= guarantee_by(k):
			return i
	if randf() < horse_share(): return animal_index(rules.HORSES[randi() % rules.HORSES.size()])
	var shares := arrival_shares(hooves, ladder.size())
	var r := randf()
	for k in ladder.size():
		r -= shares[k]
		if r <= 0.0: return ladder[k][randi() % ladder[k].size()]
	return ladder[-1][0]

# the order the tool shed lists them; the full game has no Hoof care line (the crunch mix-in took it over)
var TOOL_LINES: Array:
	get: return ["pick", "trim", "hammer"] if mode == "full" else ["pick", "trim", "hard", "hammer"]

## The tier you own in a tool line, e.g. tool_tier("pick").r
func tool_tier(line: String) -> Dictionary:
	return TOOLS[line].tiers[tools[line]]


# ---------- Old Hollis ----------
# (his lines are in the rule set: LINES above)
# He speaks on milestones, not every action: some lines at most once a day, the rest wait
# 12 seconds after his last line, except the important ones (demo: SAY_ONCE, SAY_ALWAYS)
const SAY_ONCE := ["trim", "fast", "pink", "frog", "find", "horse"]
const SAY_ALWAYS := ["bellHome", "ending", "proud", "intro", "hurt", "rare", "clyde", "lastHoof", "quit", "buy"]
const SAY_GAP_MS := 12000
const SAY_SHOWN_MS := 4500       # how long his card stays up (the HUD hides it after this)
var _last_line := ""
var _last_say_ms := -1000000

## Hollis says a line, if the rules allow (demo: say)
func say(key: String) -> void:
	if scene == "kitchen" and not ending: return      # the evening is yours: no commentary at home
	if talking: return                                  # his start-of-day talk comes first
	if key in SAY_ONCE:
		if said_today.has(key): return
		said_today[key] = true
	var now := Time.get_ticks_msec()
	if not (key in SAY_ALWAYS) and now - _last_say_ms < SAY_GAP_MS: return
	var text: String = LINES.get(key, key)
	# don't repeat the line that's still showing
	if text == _last_line and now - _last_say_ms < SAY_SHOWN_MS: return
	_last_line = text
	_last_say_ms = now
	say_hold_ms = SAY_SHOWN_MS
	said.emit(key)

## Hollis says this exact text, with his card up for hold_ms (his start-of-day talk)
func say_text(text: String, hold_ms: int) -> void:
	_last_line = text
	_last_say_ms = Time.get_ticks_msec()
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

## Hollis's start-of-day talk, once a day in the full game (force: again, e.g. to compare the versions)
func day_talk(force := false) -> void:
	if mode != "full" or not ("DAY_TALKS" in rules): return
	if talk_day == day and not force: return
	if not force and (viewing or _testing()): return                  # the barn self-tests run without him (the moment stops the barn)
	var talks: Array = rules.DAY_TALKS
	if day < 1 or day > talks.size(): return
	talk_day = day
	talk_started.emit(talks[day - 1])

func add_coins(n: int) -> void:
	fresh = false
	var was := goal_reached()
	coins += n
	if n > 0: today += n
	changed.emit()
	if not was and goal_reached() and scene == "barn": _goal_hit()

## The full game: today's goal is earned, so you can head home (Liam, Dec 5)
func goal_reached() -> bool:
	return day_goal > 0 and today >= day_goal

## The moment you reach it: Head home appears and glows; you can still keep working.
## On the last day the day doesn't end: the golden nail is in the next hoof.
func _goal_hit() -> void:
	Sfx.play("dayBell", 0.6)
	if golden_day():
		toast.emit("Goal reached!")
		offer_home(false)
		return
	toast.emit("Goal reached! Head home any time")
	offer_home(true)


# ---------- the golden nail (the full game's last day) ----------
var golden_found := false      # pulled: the choice is on

## The last day: reaching its goal brings the golden nail instead of Head home
func golden_day() -> bool:
	return mode == "full" and not rules.DAY_GOALS.is_empty() and day >= rules.DAY_GOALS.size()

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

## Ascend: the Olympus ending (scenes/olympus.tscn), which ends with olympus_card_shown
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

## Minutes after midnight to "7:05 AM" (demo: fmtTime)
func fmt_time(minutes: float) -> String:
	var h := int(minutes / 60.0)
	var m := int(fmod(minutes, 60.0))
	var ap := "PM" if h >= 12 else "AM"
	var hh := ((h + 11) % 12) + 1
	return "%d:%02d %s" % [hh, m, ap]

## The clock on the wall: 9:00 AM at the start of the shift to 5:00 PM at the bell (Liam, Dec 5)
func clock_text() -> String:
	return fmt_time(540.0 + minf(1.0, clock / shift_len) * 480.0)


# ---------- scene switching (main.gd does the work) ----------
signal goto_requested(name: String)
## Ask Main to switch scenes: "title", "barn", "kitchen", "ending"
func goto(name: String) -> void:
	goto_requested.emit(name)


# ---------- the day ----------
## The barn's buttons (demo: barnActions, offerHome). urgent = the shift is over: Head home glows.
## The full game only offers Head home once today's goal is earned.
func barn_actions(urgent := false) -> Array:
	var list: Array = [{"label": "Tool shed", "fn": open_tool_shed}]
	if (day_goal == 0 or goal_reached()) and not golden_day():     # the last day ends with the golden nail
		list.append({"label": "Head home", "fn": go_home, "primary": urgent or goal_reached(), "pulse": urgent})
	return list

## Offer the way home (demo: offerHome)
func offer_home(urgent := true) -> void:
	actions.emit(barn_actions(urgent))

## The bell has rung and the last hoof is done: finished for the day (demo: endShift).
## Safe to call twice.
func end_shift() -> void:
	if shift_done or scene != "barn": return
	shift_done = true
	say("quit")
	hint.emit("")
	offer_home(true)
	changed.emit()

## The clock ticks in the barn (Main calls this every frame; demo: the clock part of loop()). Demo only.
## hoof_done = the barn is between hooves right now.
func tick_clock(dt: float, hoof_done: bool) -> void:
	if scene != "barn" or shift_over or day_goal > 0: return     # the full game has no clock (Liam, Dec 5)
	if not paused: clock += dt
	if clock >= shift_len:
		clock = shift_len
		shift_over = true
		Sfx.play("dayBell", 0.6)
		if hoof_done:
			end_shift()
			say("bellHome")
		else:
			say("lastHoof")
			if day == 1: hint.emit("Finish this hoof")
		shift_ended.emit()
		changed.emit()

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

# ---------- the pint's mix-ins (full game) ----------
## Tonight's pint gives its points, once per evening
func give_pint_points() -> void:
	if mode != "full" or pint_day == day: return
	pint_day = day
	mix_points += rules.MIX_POINTS
	changed.emit()

## The next level of a mix-in line ({name, effect}), or {} once it's full
func mix_next(line: Dictionary) -> Dictionary:
	var lv: int = mix[line.id]
	return line.levels[lv] if lv < line.levels.size() else {}

## The highest level a line can reach with tonight's pint (MIX_CAP: level 3 opens with the second pint)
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

## The swirl mix-in's pay: 1.0, then 1.25, 1.75, 3.0 (full game)
func mix_pay() -> float:
	if mode != "full" or mix.swirl == 0: return 1.0
	return 1.0 + rules.SWIRL_PAY[mix.swirl - 1]

## Extra layers of sole before a slip hurts: the crunch mix-in in the full game, Hoof care in the demo
func sole_extra() -> int:
	if mode == "full": return 0 if mix.crunch == 0 else rules.CRUNCH_SOLE[mix.crunch - 1]
	return tool_tier("hard").get("extra", 0)


## Barn -> kitchen ("Head home" button). The Evening card first (demo: goHome, enterKitchen).
func go_home() -> void:
	close_tool_shed()
	if mode == "full": cover("", "", "", 0.2, enter_kitchen)       # a plain fade (Liam, Dec 5)
	else: cover("Day %d" % day, "Evening", "+%s today" % money(today), 1.1, enter_kitchen)

func enter_kitchen() -> void:
	scene = "kitchen"
	shift_over = true
	shift_done = true
	hint.emit("")
	goto("kitchen")
	changed.emit()

## Kitchen -> next morning ("Go to bed" button). The Morning card first (demo: goToBed).
func go_to_bed() -> void:
	if mode == "full": cover("", "", "", 0.2, _morning)
	else: cover("Day %d" % (day + 1), "Morning", "", 0.8, _morning)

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

## An animal's level (Liam, Dec 9; full game only, the demo has none): from the hooves finished on
## that kind of animal this run, LEVEL_FIRST for the first level, one more for each level after
## (3, then 4 more, then 5 more...). frac = how far to the next level, 0..1.
func level_info(breed: String) -> Dictionary:
	if mode != "full": return {"level": 0, "frac": 0.0}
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
	if mode != "full": return 1.0
	return 1.0 + (rules.HORSE_LEVEL_PAY if is_horse(breed) else rules.LEVEL_PAY) * level(breed)

## Has the player never pulled anything out of a hoof? The "drag it out" hints only show then
## (Liam, Dec 13: no extra text after the first time)
func first_pull() -> bool:
	return finds_found.is_empty() and not get_meta("pulled_any", false)

## A find is pulled out: today's list and the run's tally
func count_find(kind: String) -> void:
	finds_today.append(kind)
	finds_found[kind] = finds_found.get(kind, 0) + 1

## Which act a day belongs to (full game: DAY_ACT; the demo is all act 1)
func act(d := -1) -> int:
	if d < 0: d = day
	if mode != "full" or not "DAY_ACT" in rules: return 1
	var acts: Array = rules.DAY_ACT
	return acts[clampi(d - 1, 0, acts.size() - 1)]

## A new day starts (demo: startDay)
func start_day() -> void:
	var was := act()
	day += 1; clock = 0.0; shift_over = false; shift_done = false
	if act() != was:                    # a new act: its tool shed starts over at the bottom (Liam, Dec 5)
		for k in tools: tools[k] = 0
		tools_changed.emit()
	finds_today.clear(); today = 0; hooves = 0; said_today = {}
	changed.emit()

## Into the barn for the shift (demo: enterBarn). The barn scene does its own hoof, meter,
## Hollis's day-1 line and hint when it loads.
func enter_barn() -> void:
	if clock == 0.0 and not shift_over: autosave()     # a shift is starting: day 1 or a morning
	scene = "barn"
	goto("barn")
	changed.emit()

## The buttons at home once the pint is done (demo: nightActions). With enough saved,
## "Open <your shop>" starts the ending: that's the ending trigger.
func night_actions() -> Array:
	var sleep := {"label": "Sleep · Start day %d" % (day + 1), "fn": go_to_bed, "primary": true, "pulse": true}
	if coins >= SHOP_GOAL:
		sleep.primary = false
		sleep.pulse = false
		return [{"label": "Open " + brand, "fn": start_ending, "primary": true, "pulse": true}, sleep]
	return [sleep]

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
	coins = rules.START_COINS; fresh = true; today = 0; hooves = 0; day = 1; clock = 0.0
	hooves_total = 0; animals_met = {}; finds_found = {}
	shift_over = false; shift_done = false; paused = false; ending = false; shed_open = false
	finds_today.clear(); said_today = {}; horse = 0; foot = 0; flavor = 0
	talk_day = 0; talking = false
	brand = "Prairie Creamery"
	for k in up: up[k] = false
	for k in tools: tools[k] = 0
	for k in mix: mix[k] = 0
	mix_points = 0; pint_day = 0
	golden_found = false
	_last_line = ""; _last_say_ms = -1000000
	scene = "cover"
	changed.emit()


# ---------- the tool shed (the clock stops while it's open) ----------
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
	return tiers[tools[line] + 1] if tools[line] + 1 < tiers.size() else {}

## True when there's a tool in the shed you could buy right now (the dot on the Tool shed button)
func can_buy_tool() -> bool:
	for line in TOOL_LINES:
		var nxt := next_tool(line)
		if not nxt.is_empty() and coins >= nxt.price: return true
	return false

## Buy the next tier in a line (demo: the tool shed's buy button). Returns true if bought.
func buy_tool(line: String) -> bool:
	var nxt := next_tool(line)
	if nxt.is_empty() or coins < nxt.price: return false
	coins -= nxt.price; fresh = false
	tools[line] += 1
	Sfx.play("coin")
	say("buy")
	tools_changed.emit()
	changed.emit()
	return true


# ---------- saving (full game only; the demo never saves) ----------
# One save, written as the shift starts each day (day 1 and every morning), so Continue picks
# up at the start of that day. Self-tests write to a separate file so they never touch yours.
const SAVE_VERSION := 1
var save_path := "user://save.json"

func _ready() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		# a self-test: use the test file, and start every test run with no save in it
		save_path = "user://save_test.json"
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func autosave() -> void:
	if mode != "full" or viewing: return
	var data := {
		"version": SAVE_VERSION, "day": day, "coins": coins, "today": today, "hooves": hooves, "brand": brand, "flavor": flavor,
		"animal": animal().id, "foot": foot, "up": up, "tools": tools,
		"mix": mix, "mix_points": mix_points, "pint_day": pint_day,
		"hooves_total": hooves_total, "animals_met": animals_met, "finds_found": finds_found,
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
	if not (d is Dictionary) or int(d.get("version", 0)) != SAVE_VERSION: return {}
	return d

func has_save() -> bool:
	return not read_save().is_empty()

## Load the saved run into the game (full rules). Returns false if there's nothing to load.
## JSON gives numbers back as decimals, so whole numbers are turned back into ints here.
func load_game() -> bool:
	var d := read_save()
	if d.is_empty(): return false
	reset_run()
	set_mode("full")
	day = int(d.day); coins = int(d.coins); fresh = false
	today = int(d.get("today", 0)); hooves = int(d.get("hooves", 0))     # mid-day saves (Dec 5)
	brand = str(d.brand); flavor = int(d.get("flavor", 0))
	horse = animal_index(str(d.get("animal", "")), int(d.get("horse", 0))); foot = clampi(int(d.foot), 0, 3)
	for k in up: up[k] = bool(d.up.get(k, false))
	for k in tools: tools[k] = clampi(int(d.tools.get(k, 0)), 0, TOOLS[k].tiers.size() - 1)
	var m: Dictionary = d.get("mix", {})
	for k in mix: mix[k] = clampi(int(m.get(k, 0)), 0, 3)
	mix_points = int(d.get("mix_points", 0)); pint_day = int(d.get("pint_day", 0))
	hooves_total = int(d.hooves_total)
	animals_met = {}
	for k in d.animals_met: animals_met[k] = int(d.animals_met[k])
	finds_found = {}
	for k in d.finds_found: finds_found[k] = int(d.finds_found[k])
	changed.emit()
	return true

## Continue on the title: load, then the Morning card into the barn
func continue_game() -> void:
	if not load_game(): return
	cover("", "", "", 0.2, enter_barn)
