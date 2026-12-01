extends Node
## Game: the shared state of a run, and the data tables. Loaded once for the whole game
## (an "autoload"), so every scene can reach it as `Game`.
##
## Ported from the HTML demo's S, HORSES, FEET, FINDS, UPG, TOOLS and LINES.
## The numbers here ARE the mechanics: keep them in step with the demo (index.html).
##
## Ownership while the port is split across agents:
## - The front-end agent owns this file and main.gd. Others only append functions in their own
##   marked section at the very bottom ("# --- added by <area> ---"), never edit above it.

# ---------- talking between parts of the game ----------
# Anyone can emit these; the HUD (front end) listens and shows them.
signal changed                                   # coins/day/tools/etc. changed: refresh the HUD
signal said(key: String)                         # Old Hollis says LINES[key]
signal hint(text: String)                        # small instruction at the bottom ("" hides it); day 1 only
signal toast(text: String)                       # short notice (e.g. a find's name)
signal float_text(text: String, world_pos: Vector3, kind: String)   # "+$12" rising from a point; kind: "", "gold", "bad"
signal meter(label: String, title: String, frac: float)            # the progress card: e.g. ("Buttercup · Quarter Horse · front left", "Clean", 0.4)
signal actions(list: Array)                      # bottom-right buttons: [{"label": "Tool shed", "fn": Callable, "primary": bool}]
signal shift_ended                               # the farm bell rang (clock ran out)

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
var paused := false
var muted := false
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
	{"name": "Moose", "breed": "Draft Cross", "tier": 1.6, "leg": Color("4a3020"), "scale": 1.08, "feather": false},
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

## The tier you own in a tool line, e.g. tool_tier("pick").r
func tool_tier(line: String) -> Dictionary:
	return TOOLS[line].tiers[tools[line]]

# Old Hollis's lines. The front-end agent ports the full LINES table from index.html here.
var LINES := {
	"intro": "Heel to toe. That shop won't pay for itself.",
}

## Hollis says a line (at most once a day per key, except where the front end decides otherwise)
func say(key: String) -> void:
	said.emit(key)

func add_coins(n: int) -> void:
	coins += n
	if n > 0: today += n
	changed.emit()


# ---------- scene switching (main.gd does the work) ----------
signal goto_requested(name: String)
## Ask Main to switch scenes: "title", "barn", "kitchen", "ending"
func goto(name: String) -> void:
	goto_requested.emit(name)

# ---------- day flow (the front-end agent fills these in: evening/morning cards, resets) ----------
## Barn -> kitchen ("Head home" button, after the shift). Front end shows the Evening card first.
func go_home() -> void:
	goto("kitchen")

## Kitchen -> next morning ("Go to bed" button). Front end shows the Morning card first.
func go_to_bed() -> void:
	start_day()
	goto("barn")

## A new day starts (demo: startDay)
func start_day() -> void:
	day += 1; clock = 0.0; shift_over = false; shift_done = false
	finds_today.clear(); today = 0; hooves = 0; said_today = {}
	changed.emit()
