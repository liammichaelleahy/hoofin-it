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

const MATERIALS := {
	"crust": {"name": "Dry crust", "color": Color("64574a"), "sound": "crust", "pick": "normal", "finds": true},
	"packed": {"name": "Packed mud", "color": Color("45301c"), "sound": "packed", "pick": "normal", "finds": false},
	"muck": {"name": "Wet muck", "color": Color("24180e"), "sound": "muck", "pick": "normal", "finds": false},
}

const DEFAULT := ["crust", "packed", "muck"]     # top to bottom

## The layers an animal's hooves come in with, top first
static func stack_for(animal: Dictionary) -> Array:
	return animal.get("mud", DEFAULT)

static func color(id: String) -> Color:
	return MATERIALS[id].color

## The scrape sound for a material (or for anything else, like "pared" sole: packed mud's)
static func sound(id: String) -> String:
	return MATERIALS[id].sound if MATERIALS.has(id) else "packed"
