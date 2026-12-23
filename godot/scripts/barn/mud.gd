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
##   wet     (optional) how much it shines, 0..1;  clod: how lumpy it is, in hoof units
##   stalks  (optional) its specks lie in long strands (feathers, seaweed), not little clumps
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
	"crust": {"name": "Dry crust", "color": Color("a0876a"), "sound": "crust", "pick": "normal", "finds": true},
	"packed": {"name": "Packed mud", "color": Color("5f3f25"), "wet": 0.12, "sound": "packed", "pick": "normal", "finds": false},
	"muck": {"name": "Wet muck", "color": Color("33221c"), "wet": 0.75, "clod": 0.004, "sound": "muck", "pick": "normal", "finds": false},
	"grit": {"name": "Dry grit", "color": Color("b59d78"), "sound": "grit_sand", "pick": "normal", "finds": true},
	# the reindeer's snow and ice (Liam, Dec 13): pale blue-white, three layers to chip through, which
	# the ice chisel cracks in one pass (hoof.gd scrape_at). Gravel's crunch stands in for an ice sound.
	# the bison's dry prairie clay (Liam, Dec 13): baked hard. A stroke cracks it; the next breaks it out
	# in a chunk wider than the pick (hoof.gd scrape_at). Packed mud's thud stands in for its sound.
	"clay": {"name": "Dry clay", "color": Color("b8835a"), "sound": "packed", "pick": "crack", "finds": true, "grain": 0.08, "pebbles": 0.04},
	# the satyr's forest moss (Liam, Dec 13): soft green, with little mushroom caps and bits of dark vine
	# in it ("specks": what the straw and pebble bits look like where it's the top layer; hoof.gd).
	"moss": {"name": "Forest moss", "color": Color("5f7a3a"), "sound": "muck", "pick": "normal", "finds": true, "grain": 0.14, "pebbles": 0.0,
		"specks": [Color("e8dcc2"), Color("2f3f1c")]},
	# the pegasus's rooftop shingle grit (Liam, Dec 13): slate grey, with stray white feathers and dark
	# tar-paper bits in it (specks). Gravel's crunch fits it.
	"shingle": {"name": "Shingle grit", "color": Color("6d7178"), "sound": "grit_gravel", "pick": "normal", "finds": true, "grain": 0.18, "pebbles": 0.06,
		"stalks": true, "specks": [Color("fbf8f0"), Color("2b2d31")]},
	# the water buffalo's wet rice-paddy mud (Liam, Dec 13): dark grey-brown and glossy (pale specks as
	# glints, a sheen in hoof.gd vertex_look; the layer under it wetter and darker). The pick smears it onto the mud beside it, unless it's
	# the mud scraper (hoof.gd scrape_at). Wet muck's squelch stands in for its sound.
	"wet": {"name": "Wet paddy mud", "wet": 0.85, "clod": 0.004, "color": Color("4a4037"), "deep_col": Color("2a221b"), "sound": "muck", "pick": "smear", "finds": true, "grain": 0.05, "pebbles": 0.05},
	# the hippocampus's sea mess (Liam, Dec 13): a crust of barnacles that takes two strokes (one cracks the
	# shell; the silver pick pops them in one tap, hoof.gd scrape_at) over wet sand with green seaweed in it.
	"barnacle": {"name": "Barnacles", "color": Color("d9d4c7"), "sound": "grit_gravel", "pick": "crack", "finds": true, "grain": 0.2, "pebbles": 0.12,
		"specks": [Color("3a3a36"), Color("8e8a80")]},
	"sand": {"name": "Sea sand", "color": Color("c8b48a"), "sound": "grit_sand", "pick": "normal", "finds": true, "grain": 0.1, "pebbles": 0.0,
		"stalks": true, "specks": [Color("3f6b3a"), Color("2a4a2e")]},
	# the unicorn's glittery rainbow crust (Liam, Dec 13): its colour is worked out per point in hoof.gd
	# vertex_look, its crumbs sparkle in every colour (barn.gd layer_mat). The golden scraper peels it
	# off in a sheet wider than the pick (hoof.gd scrape_at, like the bison's chunks).
	"rainbow": {"name": "Rainbow crust", "color": Color("f0c8e8"), "sound": "crust", "pick": "normal", "finds": true},
	# the minotaur's labyrinth stone dust (Liam, Dec 13): pale grey-gold, caked four layers deep.
	"stonedust": {"name": "Labyrinth dust", "color": Color("b3a68c"), "sound": "grit_sand", "pick": "normal", "finds": true, "grain": 0.12, "pebbles": 0.08},
	# the moose's bog muck (Liam, Dec 13): wet, peaty, very dark green-brown, four layers deep (more than
	# any other animal) with strands of pond weed tangled in it (barn/stuck.gd). Only a shade darker per
	# layer ("deep_dark"), since it starts so dark; the light flecks are wet glints. Wet muck's squelch
	# stands in for its sound. The steam plow clears it like everything else.
	"bog": {"name": "Bog muck", "wet": 0.7, "clod": 0.005, "color": Color("3b3a22"), "sound": "muck", "pick": "normal", "finds": true, "grain": 0.1, "pebbles": 0.025, "deep_dark": 0.07},
	"ice": {"name": "Ice", "wet": 0.7, "clod": 0.009, "color": Color("f2f8fc"), "deep_col": Color("9cc8e6"), "sound": "grit_gravel", "pick": "chip", "finds": true, "grain": 0.06, "pebbles": 0.0},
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
