extends Node
## Game: the shared state of a run, and the data tables. Loaded once for the whole game
## (an "autoload"), so every scene can reach it as `Game`.
##
## Ported from the HTML demo's S, HORSES, FEET, FINDS, UPG, TOOLS and LINES, plus its day flow
## (say, goHome, enterKitchen, goToBed, startDay, enterBarn, offerHome, endShift, startEnding,
## nightActions, openTack/closeTack and the tool-shed purchase).
## The numbers here ARE the mechanics: keep them in step with the demo (index.html).
##
## Ownership while the port is split across agents:
## - The front-end agent owns this file and main.gd. Others only append functions in their own
##   marked section at the very bottom ("# --- added by <area> ---"), never edit above it.

# ---------- talking between parts of the game ----------
# Anyone can emit these; the HUD (front end) listens and shows them.
signal changed                                   # coins/day/tools/etc. changed: refresh the HUD
signal said(key: String)                         # Old Hollis says LINES[key] (use Game.say(key), which applies the once-a-day rules)
signal hint(text: String)                        # small instruction at the bottom ("" hides it); day 1 only
signal toast(text: String)                       # short notice. A FINDS key ("ring") shows the find card with its icon and value
signal float_text(text: String, world_pos: Vector3, kind: String)   # "+$12" rising from a point; kind: "", "gold", "cool", "bad"
signal meter(label: String, title: String, frac: float)            # the progress card: e.g. ("Buttercup · Quarter Horse · front left", "Clean", 0.4)
signal actions(list: Array)                      # bottom-right buttons: [{"label": "Tool shed", "fn": Callable, "primary": bool, "pulse": bool}]
signal shift_ended                               # the farm bell rang (clock ran out)
signal tools_changed                             # a tool was bought in the tool shed: swap the model in your hand

# The front end listens to these to show its overlays (call the functions below, don't emit them)
signal card_shown(kicker: String, title: String, body: String)   # the full-screen day card fades in
signal card_hidden                                                # ... and fades out again
signal end_card_shown                                             # "The end" card with Play again
signal tool_shed_toggled(open: bool)

# ---------- the run ----------
var coins := 40
var today := 0                 # earned today
var hooves := 0                # hooves done today
var day := 1
var clock := 0.0               # seconds into the shift
var shift_len := 240.0         # a shift lasts 4 real minutes (7:00 AM to 6:00 PM on the clock)
var scene := "cover"           # "cover", "barn", "kitchen", "ending"
var shift_over := false        # the bell has rung (you still finish the hoof you're on)
var shift_done := false        # finished for the day
var paused := false            # the clock and the barn stop (pause menu or tool shed open)
var muted := false
var ending := false            # opening day has started
var shed_open := false         # the tool shed is showing
var finds_today: Array[String] = []
var said_today := {}           # Hollis lines already said today
var horse := 0                 # index into HORSES
var foot := 0                  # index into FEET
var brand := "Prairie Creamery"    # the shop's name, typed on the title screen
var flavor := 0                # which pint tonight (kitchen agent decides how this advances)

# recipes (mix-ins) owned, bought at the freezer; some change the barn's pay and luck
var up := {"dough": false, "caramel": false, "honey": false, "marsh": false}
# tool tier owned in each line (index into TOOLS[line].tiers), bought in the tool shed
var tools := {"pick": 0, "trim": 0, "hard": 0, "hammer": 0}

const SHOP_GOAL := 1500        # savings needed to open the shop (the ending)

const HORSES := [
	{"name": "Buttercup", "breed": "Quarter Horse", "tier": 1.0, "leg": Color("b5703f"), "scale": 1.0, "feather": false},
	{"name": "Bramble", "breed": "Draft Cross", "tier": 1.6, "leg": Color("4a3020"), "scale": 1.08, "feather": false},
	{"name": "Duchess", "breed": "Clydesdale", "tier": 2.4, "leg": Color("e9e3d6"), "scale": 1.18, "feather": true},
]
const FEET := ["front left", "front right", "hind left", "hind right"]

const FINDS := {
	"nail": {"n": "Horseshoe nail", "v": 2, "tier": "Junk"},
	"cap": {"n": "Bottle cap", "v": 5, "tier": "Junk"},
	"coin": {"n": "Old coin", "v": 40, "tier": "Find"},
	"arrow": {"n": "Arrowhead", "v": 95, "tier": "Find"},
	"earring": {"n": "Lost earring", "v": 120, "tier": "Find"},
	"ring": {"n": "Antique ring", "v": 300, "tier": "Rare find"},
	"nugget": {"n": "Gold nugget", "v": 450, "tier": "Rare find"},
}

# recipes sold in the freezer (the kitchen agent owns how they're shown and bought)
const UPG := [
	{"id": "dough", "name": "Cookie dough", "effect": "Pay +15% per hoof", "price": 60},
	{"id": "caramel", "name": "Caramel swirl", "effect": "Neat-trim bonus x3", "price": 120},
	{"id": "honey", "name": "Honeycomb", "effect": "Better find luck", "price": 200},
	{"id": "marsh", "name": "Marshmallow shoes", "effect": "Full-horse bonus x1.5", "price": 150},
]

# tools sold in the tool shed (the front-end agent builds the shed; the barn agents use the tiers)
const TOOLS := {
	"pick": {"title": "Hoof pick", "tiers": [
		{"name": "Hoof pick", "r": 5.2},
		{"name": "Wide pick", "r": 6.8, "price": 80, "effect": "Scrapes a wider path"},
		{"name": "Broad scraper", "r": 9.5, "price": 300, "effect": "Scrapes a broad swath"},
		{"name": "Hoof plow", "r": 20, "price": 900, "effect": "Clears every layer in one sweep", "plow": true}]},
	"trim": {"title": "Trimming", "tiers": [
		{"name": "Nippers"},
		{"name": "Wide nippers", "price": 90, "effect": "Bigger bite per snip"},
		{"name": "Electric trimmer", "price": 250, "effect": "Hold and glide around the wall"}]},
	"hard": {"title": "Hoof care", "tiers": [
		{"name": "No treatment"},
		{"name": "Hoof hardener", "price": 120, "effect": "Sole takes an extra pass before it thins", "extra": 1},
		{"name": "Tough hoof balm", "price": 350, "effect": "Three extra passes before it thins", "extra": 3}]},
	"hammer": {"title": "Shoeing", "tiers": [
		{"name": "Farrier’s hammer", "hits": 3},
		{"name": "Driving hammer", "price": 110, "effect": "Drives each nail in two hits", "hits": 2},
		{"name": "Power nailer", "price": 400, "effect": "One hit per nail", "hits": 1}]},
}
const TOOL_LINES := ["pick", "trim", "hard", "hammer"]    # the order the tool shed lists them

## The tier you own in a tool line, e.g. tool_tier("pick").r
func tool_tier(line: String) -> Dictionary:
	return TOOLS[line].tiers[tools[line]]


# ---------- Old Hollis ----------
# Everything he says (demo: LINES)
var LINES := {
	"intro": "Heel to toe. That shop won't pay for itself.",
	"find": "Horses carry half the county in their feet.",
	"rare": "That ain't dirt. That's history.",
	"horse": "All four.",
	"clyde": "Clydesdale next. Bring a shovel.",
	"fast": "Slow down.",
	"pink": "Easy, that sole's thin.",
	"frog": "Mind the frog.",
	"hurt": "Whoa! That comes out of your pay.",
	"lastHoof": "Bell. Finish that one.",
	"quit": "Quittin' time.",
	"bellHome": "That's the bell. Go on home.",
	"trim": "Take that wall down even.",
	"buy": "Man after my own heart.",
	"ending": "Big day, partner.",
	"proud": "Proud of you, partner.",
}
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
	said.emit(key)

func add_coins(n: int) -> void:
	coins += n
	if n > 0: today += n
	changed.emit()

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

## The clock on the wall: 7:00 AM at the start of the shift to 6:00 PM at the bell
func clock_text() -> String:
	return fmt_time(420.0 + minf(1.0, clock / shift_len) * 660.0)


# ---------- scene switching (main.gd does the work) ----------
signal goto_requested(name: String)
## Ask Main to switch scenes: "title", "barn", "kitchen", "ending"
func goto(name: String) -> void:
	goto_requested.emit(name)


# ---------- the day ----------
## The barn's buttons (demo: barnActions, offerHome). urgent = the shift is over: Head home glows.
func barn_actions(urgent := false) -> Array:
	return [
		{"label": "Tool shed", "fn": open_tool_shed},
		{"label": "Head home", "fn": go_home, "primary": urgent, "pulse": urgent},
	]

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

## The clock ticks in the barn (Main calls this every frame; demo: the clock part of loop()).
## hoof_done = the barn is between hooves right now.
func tick_clock(dt: float, hoof_done: bool) -> void:
	if scene != "barn" or shift_over: return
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
func cover(kicker: String, title: String, body: String, hold: float, mid: Callable = Callable()) -> void:
	if _card_busy: return          # a second click while a card is up doesn't run it twice
	_card_busy = true
	card_shown.emit(kicker, title, body)
	await get_tree().create_timer(0.6).timeout
	if mid.is_valid(): mid.call()
	_card_busy = false
	await get_tree().create_timer(hold).timeout
	card_hidden.emit()

## Barn -> kitchen ("Head home" button). The Evening card first (demo: goHome, enterKitchen).
func go_home() -> void:
	close_tool_shed()
	cover("Day %d" % day, "Evening", "+%s today" % money(today), 1.1, enter_kitchen)

func enter_kitchen() -> void:
	scene = "kitchen"
	shift_over = true
	shift_done = true
	hint.emit("")
	goto("kitchen")
	changed.emit()

## Kitchen -> next morning ("Go to bed" button). The Morning card first (demo: goToBed).
func go_to_bed() -> void:
	cover("Day %d" % (day + 1), "Morning", "", 0.8, _morning)

func _morning() -> void:
	start_day()
	enter_barn()

## A new day starts (demo: startDay)
func start_day() -> void:
	day += 1; clock = 0.0; shift_over = false; shift_done = false
	finds_today.clear(); today = 0; hooves = 0; said_today = {}
	changed.emit()

## Into the barn for the shift (demo: enterBarn). The barn scene does its own hoof, meter,
## Hollis's day-1 line and hint when it loads.
func enter_barn() -> void:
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
	coins = 40; today = 0; hooves = 0; day = 1; clock = 0.0
	shift_over = false; shift_done = false; paused = false; ending = false; shed_open = false
	finds_today.clear(); said_today = {}; horse = 0; foot = 0; flavor = 0
	brand = "Prairie Creamery"
	for k in up: up[k] = false
	for k in tools: tools[k] = 0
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

## Buy the next tier in a line (demo: the tool shed's buy button). Returns true if bought.
func buy_tool(line: String) -> bool:
	var nxt := next_tool(line)
	if nxt.is_empty() or coins < nxt.price: return false
	coins -= nxt.price
	tools[line] += 1
	Sfx.play("coin")
	say("buy")
	tools_changed.emit()
	changed.emit()
	return true
