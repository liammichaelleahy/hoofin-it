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
##   pick    how it behaves under the pick: normal, crack, chip, smear or push (hoof.gd scrape_at)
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
	"packed": {"name": "Packed mud", "color": Color("6d472b"), "wet": 0.12, "sound": "packed", "pick": "normal", "finds": false},
	"muck": {"name": "Wet muck", "color": Color("55382a"), "wet": 0.6, "clod": 0.004, "sound": "muck", "pick": "normal", "finds": false},
	"grit": {"name": "Dry grit", "color": Color("b59d78"), "sound": "grit_sand", "pick": "normal", "finds": true},
	# the reindeer's snow and ice (Liam, Dec 13): pale blue-white, three layers. The pick only
	# skids over it: tap to crack it, tap again to work it loose, then it scrapes off (Liam, Dec 26: a pain until
	# you upgrade). The ice chisel goes straight through (hoof.gd tap_at, scrape_at). Gravel's crunch stands in for an ice sound.
	# the bison's dry prairie clay (Liam, Dec 13): baked hard. A stroke cracks it; the next breaks it out
	# in a chunk wider than the pick (hoof.gd scrape_at). Packed mud's thud stands in for its sound.
	"clay": {"name": "Dry clay", "color": Color("b8835a"), "sound": "packed", "pick": "crack", "finds": true, "grain": 0.08, "pebbles": 0.04},
	# the donkey's sun-baked ground (Liam, Dec 26): like the bison's clay but easier: one layer of it, and it
	# breaks away in much bigger pieces (hoof.gd CRACKS)
	"hardpan": {"name": "Baked ground", "color": Color("c9a26a"), "sound": "crust", "pick": "crack", "finds": true, "grain": 0.07, "pebbles": 0.03},
	# the centaur's battlefield (Dec 26): dusty earth with laurel leaves trodden into it
	"battle": {"name": "Battlefield earth", "color": Color("b97f4e"), "sound": "crust", "pick": "normal", "finds": true, "grain": 0.1, "pebbles": 0.02,
		"specks": [Color("6f8f3a"), Color("d9b552")]},
	# the pegasus's cloud (Dec 26): white and puffy, pushed along instead of scraped off (barn/twists.gd)
	"cloud": {"name": "Cloud", "color": Color("f6f8ff"), "deep_col": Color("c6d3ee"), "sound": "grit_dust", "pick": "push", "finds": false, "clod": 0.022, "grain": 0.02, "pebbles": 0.0,
		"specks": [Color("ffffff"), Color("ffffff")]},
	# the hippocampus's sea silt (Dec 26): dark blue-green and wet, with strands of kelp
	"silt": {"name": "Sea silt", "color": Color("2f6468"), "deep_col": Color("1f474e"), "wet": 0.7, "clod": 0.005, "sound": "muck", "pick": "normal", "finds": true, "grain": 0.08, "pebbles": 0.02,
		"stalks": true, "specks": [Color("7fae3c"), Color("c9d6c8")]},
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
	"bog": {"name": "Bog muck", "wet": 0.7, "clod": 0.005, "color": Color("57552f"), "sound": "muck", "pick": "normal", "finds": true, "grain": 0.1, "pebbles": 0.025, "deep_dark": 0.07},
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
