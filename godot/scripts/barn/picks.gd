extends RefCounted
## The hoof picks you can own, one model each: four in every act (see Game.TOOLS.pick).
## The spot each pick cuts with ("bite") sits at its origin, which is put right under the mouse.
##   const Picks := preload("res://scripts/barn/picks.gd")

const Spinner := preload("res://scripts/barn/spinner.gd")
const Kit := preload("res://scripts/shoes/kit.gd")
const ActSwap := preload("res://scripts/look/act_swap.gd")


## The pick line, Liam's call (Dec 1): hoof pick → loop knife → hoof knife → hoof grinder (a
## Hoof Boss-style disc grinder), all on the shared wooden handle wood. Each is made in Blender
## (blender/<model>/build.py, painted with blender/lib/paint.py since Dec 23; exported to
## models/<model>.glb). Acts 2 and 3 have their own four, in the same order of strength: the field
## tools (dark wood, iron, rope), then bronze, silver and gold.
## Each model was built with its working edge at the origin and its handle along -Z
## (Blender's +Y), and is scaled to fit the hand view. They're all held in the one pose every tool
## shares (kit.gd posed(), Liam, Dec 4).
##   face: which side shows: "x" for a hook or curved blade (its curve side-on; the starter pick's
##     hook opens down and left, Liam), "y" for a flat working end that faces you, "-y" for the
##     grinder, held turned over so its underside shows (Liam)
##   bite: where on the blade it cuts, in sole grid steps right and up from the model's tip: the bend of
##     a hook, the middle of a loop or a disc (Liam, Dec 26: mud should come off where the blade is
##     rounded, not at the tip). That spot is what sits under the mouse. None: the tip or edge itself.
##   spin: the name of a part that spins about its own Z (the grinder's disc); spin_with: parts
##     that turn with it
const GRID := 0.00639       # one step of the sole's grid, in the hoof's units (hoof.gd: 240 / 119 / 300 * HS)
const PICKS := [
	{"name": "wooden hoof pick", "bite": Vector2(-4, 9), "file": "res://models/hoof_pick_wood.glb", "scale": 2.3, "face": "x"},
	{"name": "loop knife", "bite": Vector2(5, -6), "file": "res://models/loop_knife.glb", "scale": 2.2, "face": "y"},
	{"name": "hoof knife", "file": "res://models/hoof_knife.glb", "scale": 2.2, "face": "x"},
	{"name": "hoof grinder", "bite": Vector2(8, -7), "file": "res://models/hoof_grinder.glb", "scale": 1.6, "face": "-y",
		"spin": "disc", "spin_with": ["washer"]},
]
const PICKS_ACT2 := [
	{"name": "trail pick", "bite": Vector2(-4, 9), "file": "res://models/trail_pick.glb", "scale": 2.3, "face": "x"},
	{"name": "ice chisel", "file": "res://models/ice_chisel.glb", "scale": 2.2, "face": "y"},
	{"name": "mud scraper", "file": "res://models/mud_scraper.glb", "scale": 2.2, "face": "y"},
	{"name": "steam plow", "bite": Vector2(8, -7), "file": "res://models/steam_plow.glb", "scale": 1.6, "face": "y",
		"spin": "disc", "spin_with": ["washer"]},
]
const PICKS_ACT3 := [
	{"name": "bronze pick", "bite": Vector2(-4, 9), "file": "res://models/bronze_pick.glb", "scale": 2.3, "face": "x"},
	{"name": "silver pick", "bite": Vector2(6, 4), "file": "res://models/silver_pick.glb", "scale": 2.2, "face": "x"},
	{"name": "golden scraper", "file": "res://models/golden_scraper.glb", "scale": 2.2, "face": "y"},
	{"name": "trident", "bite": Vector2(3, -4), "file": "res://models/trident.glb", "scale": 1.6, "face": "y", "spin": "gem"},
]

## An act's four picks
static func line(act: int) -> Array:
	return [PICKS, PICKS_ACT2, PICKS_ACT3][clampi(act, 1, 3) - 1]

## This act's four picks under one node; show one with show_tier(). A new act swaps all four.
static func make_all() -> Node3D:
	var g := Node3D.new()
	g.name = "Pick"
	for t in PICKS.size(): g.add_child(Node3D.new())
	ActSwap.add(g, func(act: int):
		for t in PICKS.size():
			var hold := g.get_child(t)
			for c in hold.get_children(): c.queue_free()
			hold.remove_meta("spinner")
			_blender(hold, line(act)[t])
			Kit.as_hand_tool(hold))
	show_tier(g, 0)
	return g

static func show_tier(pick: Node3D, tier: int) -> void:
	for i in PICKS.size():
		pick.get_child(i).visible = i == tier

## Run (or stop) the motor of the pick you own, if it has one (the grinder)
static func set_running(pick: Node3D, tier: int, on: bool) -> void:
	if tier < 0 or tier >= PICKS.size(): return
	var g := pick.get_child(tier)
	if g.has_meta("spinner"): g.get_meta("spinner").on = on

## A Blender pick, with its working edge at the origin, held in the shared pose (kit.gd posed())
static func _blender(g: Node3D, spec: Dictionary) -> void:
	var m: Node3D = load(spec.file).instantiate()
	if spec.has("spin"):
		var part := m.find_child(spec.spin, true, false) as Node3D
		if part:
			var sp := Spinner.new()
			sp.shake_node = m
			part.add_child(sp)
			g.set_meta("spinner", sp)
			# parts that turn with it (the washer and bolt on the disc), keeping where they are
			for name in spec.get("spin_with", []):
				var rider := m.find_child(name, true, false) as Node3D
				if rider:
					var at := rider.transform
					rider.get_parent().remove_child(rider)
					rider.owner = null
					part.add_child(rider)
					rider.transform = part.transform.affine_inverse() * at
	m.basis = Kit.posed(spec.face, spec.scale)
	var bite: Vector2 = spec.get("bite", Vector2.ZERO) * GRID
	m.position = -Vector3(bite.x, bite.y, 0.0)
	g.add_child(m)
