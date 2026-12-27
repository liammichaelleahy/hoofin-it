extends RefCounted
## The full game's rule set (Start on the title). Same names as demo.gd; numbers from
## docs/ladder-draft.md and the design doc's pacing table. Only the parts today's game can use
## are filled in; the rest arrives milestone by milestone (see docs/build-plan.md):
## - LINES borrows the demo's for now.
## - ANIMALS has the act 1 animals built so far; the rest of the ladder joins one at a time.
## - The extraction line (tweezers, forceps, grabber) joins TOOLS with milestone 3.
## - SHOP_GOAL is a placeholder: in the full game the reward from the gods pays for the shop.

const Demo = preload("res://scripts/data/demo.gd")

const START_COINS := 0        # money at the start of a run (Liam, Dec 5: was $40)
# Four days, each ended by earning its goal (Liam, Dec 5): money earned that day, not in your pocket.
# Day 1 is a short tutorial day. From the four-day balancing test (balance.gd), Liam, Dec 13: days of
# about 27, 40, 55 and 69 minutes. Days 2 and 3 were raised from $2,500 and $12,500 once the even swirl
# and the wild and myth finds made them shorter.
const DAY_GOALS := [500, 3500, 17500, 60000]   # Liam, Dec 13 (day 2 was $3,000: raised Dec 26 to keep it about 40 minutes now horses and the ox pay more there). Was $300, $600 (and $120 before Dec 9)
# Animal pay, days 3 and 4 (Liam, Dec 13: a climbing ladder): each new animal of the day pays about 15%
# more per minute of work than the one before (balance.gd --pay-table), so the big messy ones are a
# step up. Each act's pay was then scaled together to keep day 3 about 55 minutes and day 4 about 78.
# Each day's new animals, by id, from the most basic up (Liam, Dec 5): day 1 horses only, day 2 the
# farm animals. They arrive by chance (Game.arrival_shares). Days 3 and 4's creatures aren't built yet.
# The ox moved from day 3 to the end of day 2 (Liam, Dec 26: plain mud, so it fits better there).
# Day 3 (Liam, Dec 13): reindeer, bison, water buffalo, moose, in that order (all built). Day 4:
# centaur, satyr, pegasus, hippocampus, unicorn, minotaur (all built).
const DAY_ANIMALS := [["quarter", "pony", "clyde"], ["donkey", "goat", "cow", "ox"], ["reindeer", "bison", "buffalo", "moose"], ["centaur", "satyr", "pegasus", "hippocampus", "unicorn", "minotaur"]]
# The latest hoof (hooves done today) each of the day's new animals can come in by, in DAY_ANIMALS
# order after the first (Liam, Dec 9: closer than the old loose guarantee). Before that it's chance.
const GUARANTEE_BY := [[12, 24], [12, 18, 24], [12, 20, 26, 32], [12, 20, 24, 28, 32, 36]]
# Horses keep coming (Liam, Dec 26): this share of each day's arrivals, until day 4, when the mythical
# animals take over. To keep them worth doing they gain levels overnight (HORSE_LEVELS: how many they've
# gained by each day), and each of a horse's levels is worth more (HORSE_LEVEL_PAY).
const HORSES := ["quarter", "pony", "clyde"]
const HORSE_BREEDS := ["Quarter Horse", "Pony", "Clydesdale"]
const HORSE_SHARE := [0.0, 0.33, 0.5, 0.0]
const HORSE_LEVELS := [0, 2, 8, 8]
const HORSE_LEVEL_PAY := 0.3
# Animal levels (Liam, Dec 9): each kind of animal levels up as you finish its hooves, the first
# level after 3, the next after 4 more, then 5 more..., and each level adds 10% of its pay (Game.level).
const LEVEL_FIRST := 3
# Which act (tool shed) each day uses (Liam, Dec 5): days 1 and 2 share act 1's, day 3 gets act 2's,
# day 4 act 3's. The shed starts over at the bottom whenever the act changes.
const DAY_ACT := [1, 1, 2, 3]
const LEVEL_PAY := 0.10
const SHIFT_LEN := 540.0      # a shift lasts 9 real minutes (the pacing table)
const SHOP_GOAL := 1500        # placeholder (see above)

# Every animal that can come into the barn. Fields:
#   id      short name the code uses          name, breed   shown as "Buttercup · Quarter Horse"
#   act     1, 2 or 3                          scale         size of the hoof and leg (1 = a horse)
#   leg     hair colour of the leg             feather       long hair round the hoof (Clydesdale)
#   pay     $ per hoof, before recipes/damage  (no full-horse bonus: each hoof is its own animal, Dec 9)
#   shod    wears shoes (shoe off/on steps)    cloven        two-part hoof (goat, cow ...)
#   bulbs   (optional) soft heel bulbs drawn in each claw's sole (the goat; Liam, Dec 5: not the cow)
# Pay is the ladder draft's.
const ANIMALS := [
	{"id": "quarter", "name": "Buttercup", "breed": "Quarter Horse", "act": 1, "scale": 1.0, "leg": Color("b5703f"), "feather": false,
		"pay": 12.0, "shod": true, "cloven": false},
	# (the Draft Cross is gone from the full game, Liam, Dec 9: too like the Quarter Horse; the
	# Clydesdale is the big horse. The demo keeps it.)
	{"id": "clyde", "name": "Duchess", "breed": "Clydesdale", "act": 1, "scale": 1.18, "leg": Color("e9e3d6"), "feather": true,
		"pay": 30.0, "shod": true, "cloven": false},
	# new animals go on the end (the save stores the id; the order they arrive in is DAY_ANIMALS)
	{"id": "pony", "name": "Placeholder", "breed": "Pony", "act": 1, "scale": 0.85, "leg": Color("c9a26b"), "feather": false,
		"pay": 10.0, "shod": true, "cloven": false},
	# the donkey's dry grit and small upright hoof come with milestone 2 (hoof variety)
	{"id": "donkey", "name": "Placeholder", "breed": "Donkey", "act": 1, "scale": 0.82, "leg": Color("8a7f74"), "feather": false,
		"pay": 14.0, "shod": true, "cloven": false,
		"mud": ["hardpan", "grit", "packed"]},   # sun-baked ground, an easier version of the bison's clay (Liam, Dec 26), over dry grit (barn/mud.gd)
	# the goat has no shoes, so no shoe steps; its two-part (cloven) hoof comes with milestone 2
	{"id": "goat", "name": "Placeholder", "breed": "Goat", "act": 1, "scale": 0.7, "leg": Color("d9cfbf"), "feather": false,
		"pay": 16.0, "shod": false, "cloven": true, "bulbs": true},
	# the cow: big, no shoes; a white leg like Liam's photos of dairy cows (Dec 5; it was near-black 2f2a27)
	{"id": "cow", "name": "Placeholder", "breed": "Cow", "act": 1, "scale": 1.12, "leg": Color("ebe7df"), "feather": false,
		"pay": 25.0, "shod": false, "cloven": true},
	# act 2, day 3's first (Liam, Dec 13): cloven, in split shoes (Liam, Dec 26), its hooves packed with snow and ice to
	# chip out: three ice layers over packed mud (barn/mud.gd). Pay is a stand-in: act 2's first animal
	# pays about 1.5x act 1's best (the design doc), to be tuned with the balancing test.
	{"id": "reindeer", "name": "Placeholder", "breed": "Reindeer", "act": 2, "scale": 0.8, "leg": Color("8d7b68"), "feather": false,
		"pay": 38.0, "shod": true, "cloven": true,
		"mud": ["ice", "ice", "ice", "packed"]},
	# day 3's second (Liam, Dec 13): big, cloven, never shod; dry prairie clay baked hard, two layers over
	# packed mud. A stroke cracks the clay, the next breaks it out in a chunk. Pay is a stand-in.
	{"id": "bison", "name": "Placeholder", "breed": "Bison", "act": 2, "scale": 1.1, "leg": Color("4a3426"), "feather": false,
		"pay": 65.0, "shod": false, "cloven": true,
		"mud": ["clay", "clay", "packed"]},
	# day 3's third (Liam, Dec 13): big, cloven, never shod, a dark slate-grey leg; wet rice-paddy mud,
	# two layers over packed mud. The bison's clay is dry and cracks off; this is the opposite: it
	# smears onto the mud beside the pick, so it takes more passes (hoof.gd scrape_at). Pay is a stand-in.
	{"id": "buffalo", "name": "Placeholder", "breed": "Water buffalo", "act": 2, "scale": 1.15, "leg": Color("3e4448"), "feather": false,
		"pay": 75.0, "shod": false, "cloven": true,
		"mud": ["wet", "wet", "packed"]},
	# day 2's last (Liam, Dec 26; it was day 3's fourth): big, cloven, and the first cloven animal that wears shoes. An ox is
	# shod with a pair of "cues", one half-shoe per claw, each with its own three nails (shoes/shoe.gd
	# halves; the twin nailer sets both halves at once). Ordinary mud. Pay is a stand-in.
	{"id": "ox", "name": "Placeholder", "breed": "Ox", "act": 1, "scale": 1.2, "leg": Color("8a4a2c"), "feather": false,
		"pay": 36.0, "shod": true, "cloven": true},
	# day 3's fifth and last, its big messy finale (Liam, Dec 13): huge hooves, cloven, never shod, a
	# dark brown-black leg. Four layers of bog muck over packed mud, with strands of pond weed tangled
	# across it that block the pick until you grab and drag them out (barn/stuck.gd; "stuck" is what,
	# then the fewest and the most: about 4, Liam, Dec 26). Pay is a stand-in.
	{"id": "moose", "name": "Placeholder", "breed": "Moose", "act": 2, "scale": 1.35, "leg": Color("2b211a"), "feather": false,
		"pay": 155.0, "shod": false, "cloven": true,
		"mud": ["bog", "bog", "bog", "bog", "packed"], "stuck": ["weed", 3, 5]},
	# act 3, day 4's first (Liam, Dec 13): a horse hoof, a familiar start to the mythical day. Fresh from
	# battle (Dec 26): dusty earth and laurel leaves, and broken arrows that only come out along their shafts. Pay is a stand-in: act 3's first pays about 1.5x act 2's best.
	{"id": "centaur", "name": "Placeholder", "breed": "Centaur", "act": 3, "scale": 1.05, "leg": Color("9a5a32"), "feather": false,
		"pay": 130.0, "shod": true, "cloven": false,
		"mud": ["battle", "packed", "muck"], "stuck": ["arrow", 2, 3]},
	# day 4's second (Liam, Dec 13): small cloven hooves, never shod, full of forest moss with little
	# mushrooms and bits of vine in it (barn/mud.gd "moss"). It's alive (Dec 26): it creeps back over what
	# you've picked until you pluck its mushrooms (barn/stuck.gd).
	{"id": "satyr", "name": "Placeholder", "breed": "Satyr", "act": 3, "scale": 0.68, "leg": Color("6b5440"), "feather": false,
		"pay": 75.0, "shod": false, "cloven": true, "bulbs": true,
		"mud": ["moss", "moss", "moss"], "stuck": ["mushroom", 4, 5]},
	# day 4's third (Liam, Dec 13): lands on rooftops, so its hooves hold slate-grey shingle grit with
	# stray white feathers in it, and over that a bank of cloud, too light to scrape: you sweep it off the edge
	# (Dec 26, barn/twists.gd). Work too fast and it flutters its wings ("flutter", barn.gd _flutter).
	{"id": "pegasus", "name": "Placeholder", "breed": "Pegasus", "act": 3, "scale": 1.0, "leg": Color("f2efe8"), "feather": false,
		"pay": 165.0, "shod": true, "cloven": false, "flutter": true,
		"mud": ["cloud", "cloud", "shingle", "packed"], "twist": true},
	# day 4's fourth (Liam, Dec 13): ordinary hooves (no webbing) with real barnacles to knock off, over dark
	# sea silt and seaweed (Dec 26: sand was too close to the colour of a clean hoof). Its finds are to be pearls (not built yet). Pay is a stand-in.
	{"id": "hippocampus", "name": "Placeholder", "breed": "Hippocampus", "act": 3, "scale": 1.0, "leg": Color("5e8f8a"), "feather": false,
		"pay": 180.0, "shod": true, "cloven": false,
		"mud": ["silt", "silt", "silt"], "stuck": ["barnacle", 7, 9]},
	# day 4's fifth (Liam, Dec 13): a glittery rainbow crust that sparkles as it comes off; its finds are to
	# be gemstones (not built yet). Its colours come off in order, red first (Dec 26, barn/twists.gd).
	# Pay is a stand-in.
	# a light pink coat (Liam, Dec 13; it was white)
	{"id": "unicorn", "name": "Placeholder", "breed": "Unicorn", "act": 3, "scale": 1.0, "leg": Color("f6d3dc"), "feather": false,
		"pay": 205.0, "shod": true, "cloven": false,
		"mud": ["rainbow", "rainbow", "packed"], "twist": true},
	# day 4's last, the finale (Liam, Dec 13): huge cloven bull hooves, never shod, caked in labyrinth
	# stone dust with a maze standing in it (Dec 26, barn/twists.gd): clear the passages and the walls fall; gruff, so a gouge is scary: it costs more pay
	# ("hurt_cost", 25% not 15%) and the hoof stamps harder ("hurt_shake"). Pay is a stand-in.
	{"id": "minotaur", "name": "Placeholder", "breed": "Minotaur", "act": 3, "scale": 1.3, "leg": Color("3b2a20"), "feather": false,
		"pay": 315.0, "shod": false, "cloven": true, "hurt_cost": 0.25, "hurt_shake": 2.0,
		"mud": ["stonedust", "stonedust", "stonedust", "packed"], "twist": true},
]
# What's buried in the mud, with the full game's own prices (Liam, Dec 13; stand-ins). Four tiers of
# two finds each (FIND_TIERS); prices set so the average find is about $2, $7, $17, $42 at special
# levels 0-3. The "tier" is the name shown on the find card.
const FINDS := {
	"goldnail": {"n": "Golden horseshoe nail", "v": 0, "tier": "From the gods"},   # the ending's nail (never rolled)
	"nail": {"n": "Horseshoe nail", "v": 1, "tier": "Junk"},
	"cap": {"n": "Bottle cap", "v": 3, "tier": "Junk"},
	"coin": {"n": "Old coin", "v": 8, "tier": "Small find"},
	"arrow": {"n": "Arrowhead", "v": 16, "tier": "Small find"},
	"earring": {"n": "Lost earring", "v": 20, "tier": "Keepsake"},
	"locket": {"n": "Locket", "v": 32, "tier": "Keepsake"},
	"ring": {"n": "Antique ring", "v": 50, "tier": "Treasure"},
	"nugget": {"n": "Gold nugget", "v": 80, "tier": "Treasure"},
	# the wild animals' finds, day 3 (Liam, Dec 13): three times act 1's
	"pinecone": {"n": "Pine cone", "v": 3, "tier": "Junk"},
	"pebble": {"n": "River pebble", "v": 9, "tier": "Junk"},
	"tooth": {"n": "Wolf tooth", "v": 24, "tier": "Small find"},
	"compass": {"n": "Brass compass", "v": 48, "tier": "Small find"},
	"bell": {"n": "Sleigh bell", "v": 60, "tier": "Keepsake"},
	"knife": {"n": "Trapper's knife", "v": 96, "tier": "Keepsake"},
	"spur": {"n": "Silver spur", "v": 150, "tier": "Treasure"},
	"pannugget": {"n": "Gold pan nugget", "v": 240, "tier": "Treasure"},
	# the mythical animals' finds, day 4 (Liam, Dec 13): six times act 1's
	"seaglass": {"n": "Sea glass", "v": 6, "tier": "Junk"},
	"olivepit": {"n": "Olive pit", "v": 18, "tier": "Junk"},
	"drachma": {"n": "Bronze drachma", "v": 48, "tier": "Small find"},
	"feather": {"n": "Golden feather", "v": 96, "tier": "Small find"},
	"pearl": {"n": "Pearl", "v": 120, "tier": "Keepsake"},
	"laurel": {"n": "Laurel wreath", "v": 192, "tier": "Keepsake"},
	"gemstone": {"n": "Gemstone", "v": 300, "tier": "Treasure"},
	"fleece": {"n": "Tuft of golden fleece", "v": 480, "tier": "Treasure"},
}
# How often a hoof has something caught in it: at most one thing, 2 times in 5 (Liam, Dec 9), and the
# special mix-in never changes that (Liam, Dec 13): it makes finds better, not commoner.
const FIND_CHANCE := 0.4
# The tiers, worst first, and the odds of each tier at special levels 0-3 (Liam, Dec 13): each level
# brings in a better tier and the older ones fade. The two finds in a tier are equally likely.
# Finds by type of animal (Liam, Dec 13): the horses and farm animals (act 1) share one set, the wild
# animals (act 2) and the mythical ones (act 3) each have their own, worth 3 and 6 times as much.
# An animal's act picks the set, so a horse on day 4 still has horse finds.
const FIND_TIERS := [
	[["nail", "cap"], ["coin", "arrow"], ["earring", "locket"], ["ring", "nugget"]],
	[["pinecone", "pebble"], ["tooth", "compass"], ["bell", "knife"], ["spur", "pannugget"]],
	[["seaglass", "olivepit"], ["drachma", "feather"], ["pearl", "laurel"], ["gemstone", "fleece"]]]
const FIND_ODDS := [[1.0], [0.5, 0.5], [0.2, 0.3, 0.5], [0.05, 0.15, 0.3, 0.5]]
# The other two mix-in perks, by level 1-3 (Liam, Dec 13): swirl adds to every hoof's pay; crunch
# gives the sole extra layers before a slip hurts it (it took over the tool shed's Hoof care line).
# Even steps (Liam, Dec 13; it was +25/+75/+200%): the jump to level 3 let whoever reached it a day
# early race ahead (balance.gd --mix-sweep: the gap between ways of spending the pints, 23 -> 13 minutes).
const SWIRL_PAY := [0.6, 1.2, 1.8]
const CRUNCH_SOLE := [1, 2, 3]
const LINES := Demo.LINES

# Hollis's talk at the start of each day (Liam's story sketch, Dec 13). The words are Claude's stand-ins
# for Liam to rewrite. Day 1: welcome and the stakes; day 2: the farmhands bring their animals; day 3:
# far and wide, fresh tools; day 4: something funny about the mythical creatures. ui/day_talk.gd shows them.
const DAY_TALKS := [
	["Welcome to Hollis' Horse Farm. Glad to have you.",
		"Now, I know you won't be here forever. Soon as you've saved enough, you're off to open that ice cream shop of yours.",
		"Till then, the hooves are yours. Let me show you how it's done."],
	["Word gets around. You've done right by my horses.",
		"So the farmhands down the road are bringing their other animals by. Donkeys, goats, even a cow or two.",
		"A hoof's a hoof. Mostly."],
	["Folks are coming from far and wide now. Saw a fella ride in on a moose this morning.",
		"These are a different kind of job. You'll want a fresh set of tools."],
	["Had a fella at the gate at sunup. Top half was a man. Bottom half wasn't.",
		"Said he'd heard about you. Said all his friends had too.",
		"Don't stare at the back half. He's sensitive about it."],
]

# recipes sold in the freezer (ladder: dough and caramel in act 1, honeycomb and marshmallow in act 2)
const UPG := [
	{"id": "dough", "name": "Cookie dough", "effect": "Pay +15% per hoof", "price": 60},
	{"id": "caramel", "name": "Caramel swirl", "effect": "Neat-trim bonus x3", "price": 150},
	{"id": "honey", "name": "Honeycomb", "effect": "Better find luck", "price": 400},
	{"id": "marsh", "name": "Marshmallow shoes", "effect": "Full-horse bonus x1.5", "price": 500},
]

# The pint's mix-in lines (Liam, Dec 13): each pint gives MIX_POINTS to spend, one level at a time.
# Levels 1 and 2 are ordinary mix-ins, level 3 is ranch-themed. The perks (swirl: pay; crunch: sole
# layers; special: better find tiers) are SWIRL_PAY, CRUNCH_SOLE and FIND_ODDS below.
const MIX_POINTS := 3
# The highest level a line can reach with each pint (Dec 13, Liam: "pay being too strong could be a
# problem, fix"): the themed level 3 mix-ins open with the second pint, so the first pint can't put
# all three points into swirl for pay x3 on day 2 (the balancing test: day 2 went from 40 to 22 minutes).
const MIX_CAP := [2, 3, 3]
const MIX_LINES := [
	{"id": "swirl", "title": "Swirl", "perk": "More pay", "levels": [
		{"name": "Chocolate", "effect": "Pay +60%"},
		{"name": "Caramel", "effect": "Pay +120%"},
		{"name": "Salt lick caramel", "effect": "Pay +180%"}]},
	{"id": "crunch", "title": "Crunch", "perk": "Tougher hoof", "levels": [
		{"name": "Peanut brittle", "effect": "Sole +1 layer"},
		{"name": "Honeycomb", "effect": "Sole +2 layers"},
		{"name": "Horseshoe toffee", "effect": "Sole +3 layers"}]},
	{"id": "special", "title": "Special", "perk": "Better finds", "levels": [
		{"name": "Cookie dough", "effect": "Small finds turn up"},
		{"name": "Marshmallows", "effect": "Keepsakes turn up"},
		{"name": "Mud pie brownies", "effect": "Treasure turns up"}]},
]

# the act 1 tool shed (ladder: about $1,300 for everything once extraction is in)
const TOOLS := {
	"pick": {"title": "Hoof pick", "tiers": [
		{"name": "Hoof pick", "r": 5.2},
		{"name": "Loop knife", "r": 6.8, "price": 50, "effect": "Scrapes a wider path"},
		{"name": "Hoof knife", "r": 9.5, "price": 150, "effect": "Pares a broad swath"},
		# the old plow's power, kept (Liam, Dec 4): clears every layer, never cuts the sole; its motor
		# spins up, buzzes and shakes while you hold the button (barn/spinner.gd)
		{"name": "Hoof grinder", "r": 11, "price": 300, "effect": "Clears every layer in one sweep", "plow": true}]},
	"trim": {"title": "Trimming", "tiers": [
		{"name": "Nippers"},
		{"name": "Hoof rasp", "price": 60, "effect": "File the wall level"},     # scrub back and forth along the wall (trim.gd)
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

# Act 2's tool shed, for day 3 (Liam, Dec 13). It starts over at the bottom. Most tools work like their
# act 1 versions; some are made for day 3's messes ("ice": cracks every ice layer in one pass; "mud":
# the buffalo's wet mud comes off clean instead of smearing). Prices are stand-ins
# (about $5,000 for everything) until the balancing test sets them.
const TOOLS_ACT2 := {
	"pick": {"title": "Hoof pick", "tiers": [
		{"name": "Trail pick", "r": 5.2},
		{"name": "Ice chisel", "r": 6.8, "price": 300, "effect": "Wider, and cracks ice in one pass", "ice": true},
		{"name": "Mud scraper", "r": 9.5, "price": 800, "effect": "Wider still; wet mud comes off clean", "ice": true, "mud": true},
		# the steam plow softens the moose's bog muck too: "plow" clears every layer, bog included (the
		# pond weed still has to be pulled out by hand)
		{"name": "Steam plow", "r": 11, "price": 1500, "effect": "Clears every layer in one sweep", "plow": true}]},
	"trim": {"title": "Trimming", "tiers": [
		{"name": "Field nippers"},
		{"name": "Draw rasp", "price": 350, "effect": "File the wall level"},
		{"name": "Angle grinder", "price": 900, "effect": "Hold and glide around the wall"}]},
	"hard": {"title": "Hoof care", "tiers": [{"name": "No treatment"}]},
	"hammer": {"title": "Shoeing", "tiers": [
		{"name": "Rounding hammer", "hits": 3},
		{"name": "Sledge", "price": 400, "effect": "Drives each nail in two hits", "hits": 2},
		# between the two (Liam, Dec 26): one hit a nail, but one half of a split shoe at a time
		{"name": "Steam nailer", "price": 600, "effect": "One hit per nail", "hits": 1},
		# twin: on a two-piece shoe (the ox, the reindeer) each hit drives the matching nail in both halves (shoe_on.gd)
		{"name": "Twin nailer", "price": 850, "effect": "One hit per nail, both halves of a split shoe", "hits": 1, "twin": true}]},
}

# Act 3's tool shed, for day 4 (Liam, Dec 13): bronze, then silver, then gold. It starts over at the
# bottom again. The silver pick's barnacles and the golden scraper's rainbow crust come with the
# hippocampus and the unicorn; the trident clears every layer like the hoof grinder. Prices (Liam,
# Dec 13): three times the first stand-ins, $30,600 in all, so you're still saving for the last tools
# about halfway through day 4 (balance.gd --price-sweep).
const TOOLS_ACT3 := {
	"pick": {"title": "Hoof pick", "tiers": [
		{"name": "Bronze pick", "r": 5.2},
		{"name": "Silver pick", "r": 6.8, "price": 1800, "effect": "Wider, and pops barnacles in one tap", "barnacle": true},
		{"name": "Golden scraper", "r": 9.5, "price": 4800, "effect": "Wider still; peels rainbow crust in one sheet", "barnacle": true, "sheet": true},
		{"name": "Trident", "r": 11, "price": 9000, "effect": "Three prongs: clears every layer in one sweep", "plow": true}]},
	"trim": {"title": "Trimming", "tiers": [
		{"name": "Bronze shears"},
		{"name": "Silver rasp", "price": 2000, "effect": "File the wall level"},
		{"name": "Lightning trimmer", "price": 5500, "effect": "Hold and glide around the wall"}]},
	"hard": {"title": "Hoof care", "tiers": [{"name": "No treatment"}]},
	"hammer": {"title": "Shoeing", "tiers": [
		{"name": "Bronze hammer", "hits": 3},
		{"name": "Silver hammer", "price": 2500, "effect": "Drives each nail in two hits", "hits": 2},
		{"name": "Hammer of Hephaestus", "price": 5000, "effect": "One hit per nail, glowing hot", "hits": 1}]},
}
