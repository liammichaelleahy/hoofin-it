extends RefCounted
## What can be caked on a hoof: every mud material, and which ones each animal brings in.
## The hoof (hoof.gd) holds a stack of layers at each point of the sole; this says what each
## layer is made of. An animal lists its own stack in ANIMALS as "mud", top layer first;
## without one it gets the classic three (dry crust over packed mud over wet muck).
## Milestone 2, step 1 (Dec 1). New materials (grit, ice, clay, ...) are added here one at a time.
##
## Each material:
##   name    what it's called
##   color   its colour on the sole (and its crumbs)
##   sound   which scrape sound it makes (Sfx.bake names in sfx.gd)
##   pick    how it behaves under the pick. Only "normal" so far; ice that chips in flakes,
##           clay that sticks and glitter that sparkles off come with those materials
##   finds   true if finds hide where this is the top layer still on
##   grain   (optional) how speckled it is: each point a little lighter or darker, 0..1
##   pebbles (optional) the share of points that show a light pebble
##
## Dry grit (the donkey's, Dec 1) has three versions for Liam to choose from; in the barn,
## G flips between them: A sand, B gravel, C red dust.

static var grit_look := 0
const GRIT_LOOKS := [
	{"look": "A · sand", "color": Color("b59d78"), "grain": 0.12, "pebbles": 0.0, "sound": "grit_sand"},
	{"look": "B · gravel", "color": Color("8c857a"), "grain": 0.16, "pebbles": 0.09, "sound": "grit_gravel"},
	{"look": "C · red dust", "color": Color("9a5f3c"), "grain": 0.1, "pebbles": 0.03, "sound": "grit_dust"},
]

const MATERIALS := {
	"crust": {"name": "Dry crust", "color": Color("64574a"), "sound": "crust", "pick": "normal", "finds": true},
	"packed": {"name": "Packed mud", "color": Color("45301c"), "sound": "packed", "pick": "normal", "finds": false},
	"muck": {"name": "Wet muck", "color": Color("24180e"), "sound": "muck", "pick": "normal", "finds": false},
	"grit": {"name": "Dry grit", "color": Color("b59d78"), "sound": "grit_sand", "pick": "normal", "finds": true},
}

const DEFAULT := ["crust", "packed", "muck"]     # top to bottom

## The layers an animal's hooves come in with, top first
static func stack_for(animal: Dictionary) -> Array:
	return animal.get("mud", DEFAULT)

## Everything about a material (grit: with the version being tried out)
static func info(id: String) -> Dictionary:
	if id == "grit": return MATERIALS.grit.merged(GRIT_LOOKS[grit_look], true)
	return MATERIALS[id]

static func color(id: String) -> Color:
	return info(id).color

## The scrape sound for a material (or for anything else, like "pared" sole: packed mud's)
static func sound(id: String) -> String:
	return info(id).sound if MATERIALS.has(id) else "packed"
