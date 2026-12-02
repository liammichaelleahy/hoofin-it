extends RefCounted
## The four hoof picks you can own, one model each (see Game.TOOLS.pick).
## The working tip of every pick sits at its origin, which is put right under the mouse.
##   const Picks := preload("res://scripts/barn/picks.gd")

const Spinner := preload("res://scripts/barn/spinner.gd")

const DIR := Vector3(0.5, -0.55, 0.67)     # every handle points down, right and toward you

## The pick line, Liam's call (Dec 1): hoof pick → loop knife → hoof knife → hoof grinder (a
## Hoof Boss-style disc grinder), all on the shared wooden handle wood. Each is made in Blender
## (blender/<model>/: parts.json, build.py; exported to models/<model>.glb). Older tries (code-built
## picks, the red-grip pick, wide pick, broad scraper, hoof plow, power drill) were deleted once Liam
## approved these; they're in git's history.
## Each model was built at real size with its working edge at the origin and its handle along -Z
## (Blender's +Y), and is scaled to fit the hand view.
##   side / away: a hook or curved blade, turned so its curve shows side-on (see _blender)
##   blade: a wide or flat working end that faces you, lying across the screen
##   turn_over: rolled half a turn about the handle, so its underside shows (the grinder, Liam)
##   spin: the name of a part that spins about its own Z (the grinder's disc); spin_with: parts
##     that turn with it
const PICKS := [
	{"name": "wooden hoof pick", "file": "res://models/hoof_pick_wood.glb", "scale": 2.0, "side": 0.85, "away": 0.5},
	{"name": "loop knife", "file": "res://models/loop_knife.glb", "scale": 1.9, "blade": true},
	{"name": "hoof knife", "file": "res://models/hoof_knife.glb", "scale": 1.9, "side": 0.85, "away": 0.5},
	{"name": "hoof grinder", "file": "res://models/hoof_grinder.glb", "scale": 1.0, "blade": true, "turn_over": true,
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

static func make(tier: int) -> Node3D:
	var g := Node3D.new()
	_blender(g, DIR.normalized(), PICKS[tier])
	return g

## A Blender pick. Its handle runs along -Z and its working face points down (-Y), with the
## working edge at the origin. Turn it so the handle points along dir and the working face turns
## mostly sideways, so you see its shape side-on (Liam's rule, blender/CLAUDE.md), and a little
## into the hoof (away from the camera, which these tools hang from). The starter pick's hook
## opens down and left (Liam).
static func _blender(g: Node3D, dir: Vector3, spec: Dictionary) -> void:
	var m: Node3D = load(spec.file).instantiate()
	if spec.has("spin"):
		var part := m.find_child(spec.spin, true, false) as Node3D
		if part:
			part.add_child(Spinner.new())
			# parts that turn with it (the washer and bolt on the disc), keeping where they are
			for name in spec.get("spin_with", []):
				var rider := m.find_child(name, true, false) as Node3D
				if rider:
					var at := rider.transform
					rider.get_parent().remove_child(rider)
					rider.owner = null
					part.add_child(rider)
					rider.transform = part.transform.affine_inverse() * at
	if spec.get("blade", false):
		# the edge runs across the screen (as level as the handle allows), the blade rising toward you
		var across := Vector3(1, 0, 0)
		var x := -(across - dir * across.dot(dir)).normalized()
		var y := (-dir).cross(x)
		if spec.get("turn_over", false):
			x = -x
			y = -y
		m.basis = Basis(x, y, -dir).scaled(Vector3.ONE * spec.scale)
		g.add_child(m)
		return
	var away := Vector3(0, 0, -1)
	var side := dir.cross(Vector3(0, 0, 1)).normalized()       # down and left on screen
	var want: Vector3 = side * spec.side + away * spec.away
	var face := (want - dir * want.dot(dir)).normalized()
	var z := -dir
	var y := -face
	m.basis = Basis(y.cross(z), y, z).scaled(Vector3.ONE * spec.scale)
	g.add_child(m)
