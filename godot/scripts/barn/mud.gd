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
##   deep_dark (optional) how much darker each layer down is (0.14 if not given)
##
## Dry grit (the donkey's): Liam chose A, sand (Dec 1). B gravel and C red dust are kept;
## in the barn, G flips between them.

static var grit_look := 0        # A, sand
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
	# the reindeer's snow and ice (Liam, Dec 13): pale blue-white, three layers to chip through, which
	# the ice chisel cracks in one pass (hoof.gd scrape_at). Gravel's crunch stands in for an ice sound.
	# the bison's dry prairie clay (Liam, Dec 13): baked hard. A stroke cracks it; the next breaks it out
	# in a chunk wider than the pick (hoof.gd scrape_at). Packed mud's thud stands in for its sound.
	"clay": {"name": "Dry clay", "color": Color("b8835a"), "sound": "packed", "pick": "crack", "finds": true, "grain": 0.08, "pebbles": 0.04},
	# the moose's bog muck (Liam, Dec 13): wet, peaty, very dark green-brown, four layers deep (more than
	# any other animal) with strands of pond weed tangled in it (barn/stuck.gd). Only a shade darker per
	# layer ("deep_dark"), since it starts so dark; the light flecks are wet glints. Wet muck's squelch
	# stands in for its sound. The steam plow clears it like everything else.
	"bog": {"name": "Bog muck", "color": Color("3b3a22"), "sound": "muck", "pick": "normal", "finds": true, "grain": 0.1, "pebbles": 0.025, "deep_dark": 0.07},
	"ice": {"name": "Ice", "color": Color("f2f8fc"), "deep_col": Color("9cc8e6"), "sound": "grit_gravel", "pick": "chip", "finds": true, "grain": 0.06, "pebbles": 0.0},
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
