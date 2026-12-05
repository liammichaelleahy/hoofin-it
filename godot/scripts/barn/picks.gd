extends RefCounted
## The four hoof picks you can own, one model each (see Game.TOOLS.pick).
## The working tip of every pick sits at its origin, which is put right under the mouse.
##   const Picks := preload("res://scripts/barn/picks.gd")

const Spinner := preload("res://scripts/barn/spinner.gd")
const Kit := preload("res://scripts/shoes/kit.gd")


## The pick line, Liam's call (Dec 1): hoof pick → loop knife → hoof knife → hoof grinder (a
## Hoof Boss-style disc grinder), all on the shared wooden handle wood. Each is made in Blender
## (blender/<model>/: parts.json, build.py; exported to models/<model>.glb). Older tries (code-built
## picks, the red-grip pick, wide pick, broad scraper, hoof plow, power drill) were deleted once Liam
## approved these; they're in git's history.
## Each model was built at real size with its working edge at the origin and its handle along -Z
## (Blender's +Y), and is scaled to fit the hand view. They're all held in the one pose every tool
## shares (kit.gd posed(), Liam, Dec 4).
##   face: which side shows: "x" for a hook or curved blade (its curve side-on; the starter pick's
##     hook opens down and left, Liam), "y" for a flat working end that faces you, "-y" for the
##     grinder, held turned over so its underside shows (Liam)
##   spin: the name of a part that spins about its own Z (the grinder's disc); spin_with: parts
##     that turn with it
const PICKS := [
	{"name": "wooden hoof pick", "file": "res://models/hoof_pick_wood.glb", "scale": 2.0, "face": "x"},
	{"name": "loop knife", "file": "res://models/loop_knife.glb", "scale": 1.9, "face": "y"},
	{"name": "hoof knife", "file": "res://models/hoof_knife.glb", "scale": 1.9, "face": "x"},
	{"name": "hoof grinder", "file": "res://models/hoof_grinder.glb", "scale": 1.0, "face": "-y",
		"spin": "disc", "spin_with": ["washer"]},
]

## All four picks under one node; show one with show_tier()
static func make_all() -> Node3D:
	var g := Node3D.new()
	g.name = "Pick"
	for t in PICKS.size():
		var m := make(t)
		m.visible = t == 0
		g.add_child(m)
	return g

static func show_tier(pick: Node3D, tier: int) -> void:
	for i in pick.get_child_count():
		pick.get_child(i).visible = i == tier

## Run (or stop) the motor of the pick you own, if it has one (the grinder)
static func set_running(pick: Node3D, tier: int, on: bool) -> void:
	if tier < 0 or tier >= pick.get_child_count(): return
	var g := pick.get_child(tier)
	if g.has_meta("spinner"): g.get_meta("spinner").on = on

static func make(tier: int) -> Node3D:
	var g := Node3D.new()
	_blender(g, PICKS[tier])
	return g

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
	g.add_child(m)
