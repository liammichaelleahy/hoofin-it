extends RefCounted
## The demo's rule set: today's compressed numbers, kept in step with the HTML demo (index.html).
## "Play demo" on the title runs on these. The full game uses full.gd, which has the same names.
## Game reads whichever set is active (Game.rules), so the rest of the code just says Game.ANIMALS etc.

const START_COINS := 40       # money at the start of a run
const DAY_GOALS := []         # the demo's days end on the clock, not a money goal
const DAY_ANIMALS := []       # the demo's horses take turns
const SHIFT_LEN := 240.0       # a shift lasts 4 real minutes (9:00 AM to 5:00 PM on the clock)
const SHOP_GOAL := 1500        # savings needed to open the shop (the ending)

# Every animal that can come into the barn. Fields:
#   id      short name the code uses          name, breed   shown as "Buttercup · Quarter Horse"
#   act     1, 2 or 3                          scale         size of the hoof and leg (1 = a horse)
#   leg     hair colour of the leg             feather       long hair round the hoof (Clydesdale)
#   pay     $ per hoof, before recipes/damage  bonus         $ extra once all four feet are done
#   shod    wears shoes (shoe off/on steps)    cloven        two-part hoof (goat, cow ...)
# The demo's three horses take turns, with its original pay (12 + 8 x (tier - 1), and 20 x tier).
const ANIMALS := [
	{"id": "quarter", "name": "Buttercup", "breed": "Quarter Horse", "act": 1, "scale": 1.0, "leg": Color("b5703f"), "feather": false,
		"pay": 12.0, "bonus": 20.0, "shod": true, "cloven": false},
	{"id": "draft", "name": "Bramble", "breed": "Draft Cross", "act": 1, "scale": 1.08, "leg": Color("4a3020"), "feather": false,
		"pay": 16.8, "bonus": 32.0, "shod": true, "cloven": false},
	{"id": "clyde", "name": "Duchess", "breed": "Clydesdale", "act": 1, "scale": 1.18, "leg": Color("e9e3d6"), "feather": true,
		"pay": 23.2, "bonus": 48.0, "shod": true, "cloven": false},
]

const FINDS := {
	"nail": {"n": "Horseshoe nail", "v": 2, "tier": "Junk"},
	"cap": {"n": "Bottle cap", "v": 5, "tier": "Junk"},
	"coin": {"n": "Old coin", "v": 40, "tier": "Find"},
	"arrow": {"n": "Arrowhead", "v": 95, "tier": "Find"},
	"earring": {"n": "Lost earring", "v": 120, "tier": "Find"},
	"ring": {"n": "Antique ring", "v": 300, "tier": "Rare find"},
	"nugget": {"n": "Gold nugget", "v": 450, "tier": "Rare find"},
}

# recipes sold in the freezer
const UPG := [
	{"id": "dough", "name": "Cookie dough", "effect": "Pay +15% per hoof", "price": 60},
	{"id": "caramel", "name": "Caramel swirl", "effect": "Neat-trim bonus x3", "price": 120},
	{"id": "honey", "name": "Honeycomb", "effect": "Better find luck", "price": 200},
	{"id": "marsh", "name": "Marshmallow shoes", "effect": "Full-horse bonus x1.5", "price": 150},
]

# the full game's pint mix-in lines (data/full.gd); the demo buys recipes instead
const MIX_POINTS := 0
const MIX_CAP := []
const MIX_LINES := []

# tools sold in the tool shed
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

# everything Old Hollis says
const LINES := {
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
