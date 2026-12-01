extends RefCounted
## The full game's rule set (Start on the title). Same names as demo.gd; numbers from
## docs/ladder-draft.md and the design doc's pacing table. Only the parts today's game can use
## are filled in; the rest arrives milestone by milestone (see docs/build-plan.md):
## - HORSES, FINDS and LINES borrow the demo's until the animal list (milestone 1) replaces them.
## - The extraction line (tweezers, forceps, grabber) joins TOOLS with milestone 3.
## - SHOP_GOAL is a placeholder: in the full game the reward from the gods pays for the shop.

const Demo = preload("res://scripts/data/demo.gd")

const SHIFT_LEN := 540.0       # a shift lasts 9 real minutes (the pacing table)
const SHOP_GOAL := 1500        # placeholder (see above)

const HORSES := Demo.HORSES
const FINDS := Demo.FINDS
const LINES := Demo.LINES

# recipes sold in the freezer (ladder: dough and caramel in act 1, honeycomb and marshmallow in act 2)
const UPG := [
	{"id": "dough", "name": "Cookie dough", "effect": "Pay +15% per hoof", "price": 60},
	{"id": "caramel", "name": "Caramel swirl", "effect": "Neat-trim bonus x3", "price": 150},
	{"id": "honey", "name": "Honeycomb", "effect": "Better find luck", "price": 400},
	{"id": "marsh", "name": "Marshmallow shoes", "effect": "Full-horse bonus x1.5", "price": 500},
]

# the act 1 tool shed (ladder: about $1,300 for everything once extraction is in)
const TOOLS := {
	"pick": {"title": "Hoof pick", "tiers": [
		{"name": "Hoof pick", "r": 5.2},
		{"name": "Wide pick", "r": 6.8, "price": 50, "effect": "Scrapes a wider path"},
		{"name": "Broad scraper", "r": 9.5, "price": 150, "effect": "Scrapes a broad swath"},
		{"name": "Hoof plow", "r": 20, "price": 300, "effect": "Clears every layer in one sweep", "plow": true}]},
	"trim": {"title": "Trimming", "tiers": [
		{"name": "Nippers"},
		{"name": "Wide nippers", "price": 60, "effect": "Bigger bite per snip"},
		{"name": "Electric trimmer", "price": 180, "effect": "Hold and glide around the wall"}]},
	"hard": {"title": "Hoof care", "tiers": [
		{"name": "No treatment"},
		{"name": "Hoof hardener", "price": 50, "effect": "Sole takes an extra pass before it thins", "extra": 1},
		{"name": "Tough hoof balm", "price": 120, "effect": "Three extra passes before it thins", "extra": 3}]},
	"hammer": {"title": "Shoeing", "tiers": [
		{"name": "Farrier’s hammer", "hits": 3},
		{"name": "Driving hammer", "price": 70, "effect": "Drives each nail in two hits", "hits": 2},
		{"name": "Power nailer", "price": 160, "effect": "One hit per nail", "hits": 1}]},
}
