extends RefCounted
## The four hoof picks you can own, one model each (demo: pickModel).
## The working tip of every pick sits at its origin, which is put right under the mouse.
## Tier 0 hoof pick, 1 wide pick, 2 broad scraper, 3 hoof plow (see Game.TOOLS.pick).
##   const Picks := preload("res://scripts/barn/picks.gd")

const Shapes := preload("res://scripts/barn/shapes.gd")
const Tex := preload("res://scripts/barn/tex.gd")

const DIR := Vector3(0.5, -0.55, 0.67)     # every handle points down, right and toward you

## All four picks under one node; show one with show_tier()
static func make_all() -> Node3D:
	var g := Node3D.new()
	g.name = "Pick"
	for t in 4:
		var m := make(t)
		m.visible = t == 0
		g.add_child(m)
	return g

static func show_tier(pick: Node3D, tier: int) -> void:
	for i in pick.get_child_count():
		pick.get_child(i).visible = i == tier

static func make(tier: int) -> Node3D:
	var g := Node3D.new()
	var dir := DIR.normalized()
	var steel := Shapes.steel()
	var wood := Shapes.mat(Color("c9a070"), 0.9, 0.0, Tex.wood(), Vector2(0.3, 1))
	if tier == 0:
		# the starter: a thin hook on a ribbed red rubber grip
		_rod(g, dir, 0.0055, 0.0055, 0.09, steel, 0.06)
		_rod(g, dir, 0.017, 0.02, 0.21, Shapes.mat(Color.WHITE, 0.6, 0.0, Tex.grip(), Vector2(1, 3)), 0.205)
		_cap(g, dir, 0.02, Color("6f1c16"), 0.31)
		var hook := Shapes.add(g, Shapes.ring(0.018, 0.005, 6, 10, PI * 1.15), steel, Vector3(0.004, 0.012, 0.012))
		hook.rotation = Vector3(0.6, 0.5, -0.9)
	elif tier == 1:
		# wide pick: a flat spade tip on a blue grip
		_rod(g, dir, 0.0065, 0.0065, 0.09, steel, 0.06)
		_rod(g, dir, 0.019, 0.022, 0.21, Shapes.mat(Color("2f5f9e"), 0.55), 0.205)
		_cap(g, dir, 0.022, Color("1f3f6a"), 0.31)
		var tip := Shapes.add(g, Shapes.box(Vector3(0.062, 0.026, 0.005)), steel, Vector3(0, 0.01, 0.006))
		tip.rotation.x = 0.55
	elif tier == 2:
		# broad scraper: a wide steel blade on a wooden handle with a brass ferrule
		_rod(g, dir, 0.007, 0.007, 0.07, steel, 0.055)
		_rod(g, dir, 0.008, 0.008, 0.016, Shapes.mat(Color("c8a046"), 0.3, 0.5), 0.095)
		_rod(g, dir, 0.022, 0.026, 0.2, wood, 0.2)
		var blade := Shapes.add(g, Shapes.box(Vector3(0.13, 0.05, 0.004)), steel, Vector3(0, 0.022, 0.01))
		blade.rotation.x = 0.6
		var edge := Shapes.add(g, Shapes.box(Vector3(0.13, 0.006, 0.0045)), Shapes.steel(Color("f2f4f6")), Vector3.ZERO)
		edge.rotation.x = 0.6
	else:
		# hoof plow: a big curved red blade with a wooden T handle; clears it all in one pass
		var paint := Shapes.mat(Color("b3261e"), 0.5)
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mould := Shapes.add(g, Shapes.tube_part(0.06, 0.27, 18, PI * 0.95, PI * 0.6), paint, Vector3(0, 0.045, 0.04))
		mould.rotation.z = PI / 2
		Shapes.add(g, Shapes.box(Vector3(0.27, 0.008, 0.012)), steel, Vector3(0, 0, 0.006))
		_rod(g, dir, 0.012, 0.012, 0.2, wood, 0.13)
		var bar := Shapes.add(g, Shapes.cyl(0.012, 0.012, 0.14, 8), wood, dir * 0.235)
		bar.rotation.z = PI / 2
	return g

## A handle piece running along dir, centred `at` along it
static func _rod(g: Node3D, dir: Vector3, r_top: float, r_bottom: float, length: float, m: Material, at: float) -> void:
	var mi := Shapes.add(g, Shapes.cyl(r_top, r_bottom, length, 10), m, dir * at)
	mi.quaternion = Quaternion(Vector3.UP, dir)

static func _cap(g: Node3D, dir: Vector3, r: float, col: Color, at: float) -> void:
	Shapes.add(g, Shapes.sphere(r, 8, 6), Shapes.mat(col, 0.5), dir * at)
