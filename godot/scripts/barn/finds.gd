extends Node
## Things buried in the mud: junk, finds and rare finds (see Game.FINDS).
## At most one is hidden in the thickest mud of each hoof (where a "finds" material is on top; barn/mud.gd). When only the last layer is left over
## one it shows and glints, and from then on ("exposed") you can pull it out with the tweezers (barn/tweezers.gd). It used to need the
## very last crumb under it gone too, so one that looked bare wouldn't budge (a play-tester's bottle cap, Dec 26).
## Finish the hoof without pulling it and it's lost, with its money (lose_all; Liam, Dec 1).
## Ported from the demo: rollFind, findMesh, the burying part of setupMud, updateFinds, popFind,
## updatePopping.

const Shapes := preload("res://scripts/barn/shapes.gd")
const Tex := preload("res://scripts/barn/tex.gd")
const BarnSet := preload("res://scripts/barn/barn_set.gd")
const Pix := preload("res://scripts/look/pix.gd")

var barn: Node3D
var buried := []      # {k (grid point), kind, mesh, glint, glint_mat, popped, exposed, base, rot}
var popping := []     # {node, t, from, glint_mat}
var time := 0.0


## Which find: a tier by the special mix-in's level (FIND_ODDS in data/full.gd), then either of its two finds
static func roll() -> String:
	var odds: Array = Game.rules.FIND_ODDS[clampi(Game.mix.special, 0, 3)]
	var tiers: Array = Game.rules.FIND_TIERS[clampi(int(Game.animal().get("act", 1)) - 1, 0, 2)]   # by type of animal
	var left := randf()
	for t in odds.size():
		left -= odds[t]
		if left <= 0.0: return tiers[t].pick_random()
	return tiers[odds.size() - 1].pick_random()

## A fresh hoof: clear the old finds and bury new ones, in deep mud away from the wall and the frog.
## At most one, 2 times in 5 (FIND_CHANCE in data/full.gd).
## force: always bury one. only: this kind, near the middle and already peeping out (the scene viewer)
func bury(force := false, only := "") -> void:
	var hoof: Node3D = barn.hoof
	for f in buried:
		if not f.popped and is_instance_valid(f.mesh): f.mesh.queue_free()
	buried.clear()
	# the golden nail: the hoof after the last day's goal is reached always holds it
	var golden := Game.golden_due()
	if randf() > Game.rules.FIND_CHANCE and not force and not golden: return
	for tries in 200:
		var k: int = randi() % (hoof.N * hoof.N)
		if only != "" and Vector2(k % hoof.N, k / hoof.N).distance_to(Vector2(hoof.N * 0.62, hoof.N * 0.62)) > 16.0 and tries < 150: continue
		if hoof.inside[k] and not hoof.frog[k] and hoof.finds_at(k) and not hoof.edge[k]:
			var kind := only if only != "" else ("goldnail" if golden else roll())
			if only != "":
				for y in range(-9, 10):
					for x in range(-9, 10):
						var n: int = k + x + y * hoof.N
						var r := Vector2(x, y).length()
						if n < 0 or n >= hoof.N * hoof.N or r > 9.0 or not hoof.inside[n]: continue
						var most := 1 if r < 4.0 else (2 if r < 7.0 else 3)
						if hoof.layers[n] > most: hoof.mud -= hoof.layers[n] - most; hoof.layers[n] = most; hoof.vertex_look(n)
				hoof.mark_dirty()
			var m := make_mesh(kind)
			m.scale = Vector3.ONE * 0.85
			var p: Vector2 = hoof.T(hoof.vpx(k % hoof.N), hoof.vpy(k / hoof.N))
			m.position = Vector3(p.x, p.y, hoof.z0 + hoof.base[k] + hoof.thick[k] * 1.25)
			m.rotation.z = randf_range(0, 6)
			m.visible = false
			hoof.add_child(m)
			var gm := BarnSet._glow_material(Tex.glow(Color8(255, 214, 110) if golden else Color8(255, 236, 170)), 0.0)
			var glint := Shapes.add(m, _quad(0.22 if golden else 0.12), gm, Vector3(0, 0, 0.02))
			buried.append({"k": k, "kind": kind, "mesh": m, "glint": glint, "glint_mat": gm, "popped": false,
				"exposed": false, "base": m.position, "rot": m.rotation.z})
			break

## The first time something's left bare: how to get it out (depends on the tweezers version)
func _tweezers_hint() -> String:
	match barn.tweezers.look:
		1: return "Press T for the tweezers, then drag it out"
		2: return "Pick up the tweezers, then drag it out"
	return "Grab it and drag it out"

func _quad(s: float) -> QuadMesh:
	var q := QuadMesh.new(); q.size = Vector2(s, s)
	return q

## Every frame: show finds that are nearly uncovered, glint them
func _process(dt: float) -> void:
	time += dt
	for f in buried:
		if f.popped: continue
		var L: int = barn.hoof.layers[f.k]
		# the golden nail glows up through the dirt from two layers down, so you know it's there
		var shows: int = 2 if f.kind == "goldnail" else 1
		f.mesh.visible = L <= shows
		f.glint_mat.albedo_color.a = 0.55 + sin(time * 1000.0 / 180.0) * 0.35 if L <= shows else 0.0
		if L <= 1:
			if not f.exposed:                  # it waits for the tweezers
				f.exposed = true
				f.glint.mesh = _quad(0.2)
				Sfx.play("ding", 0.35)
				if Game.teach("find") or Game.first_pull(): Game.hint.emit(_tweezers_hint())     # Hollis explains once; the tip shows until your first pull (Liam)
	_update_popping(dt)

## The hoof is finished: whatever wasn't pulled out is lost
func lose_all() -> void:
	for f in buried:
		if f.popped: continue
		if f.kind == "goldnail":       # it can't be lost: it lifts itself out instead (Liam, Dec 13)
			pop(f)
			continue
		f.popped = true
		f.lost = true
		if is_instance_valid(f.mesh): f.mesh.visible = false

## A find comes out: it leaps toward you, you're paid, Hollis comments, ding (demo popFind)
func pop(f: Dictionary) -> void:
	f.popped = true
	var fi: Dictionary = Game.FINDS[f.kind]
	var m: Node3D = f.mesh
	m.visible = true
	if f.kind == "goldnail":       # no toast or price: the golden moment takes over (barn/golden.gd)
		f.glint.visible = false
		Game.golden_pulled()
		barn.golden.begin(m)
		return
	m.reparent(barn, true)      # keep where it is, but stop moving with the hoof
	popping.append({"node": m, "t": 0.0, "from": m.position, "glint_mat": f.glint_mat})
	f.glint_mat.albedo_color.a = 1.0
	f.glint.mesh = _quad(0.45)
	Game.add_coins(fi.v)
	Game.count_find(f.kind)
	Game.toast.emit(fi.n)
	Game.float_text.emit("+$%d" % fi.v, m.global_position, "gold")
	Game.say("rare" if fi.tier in ["Rare find", "Treasure"] else "find")
	Sfx.play("ding")

func _update_popping(dt: float) -> void:
	for i in range(popping.size() - 1, -1, -1):
		var p: Dictionary = popping[i]
		p.t += dt
		var n: Node3D = p.node
		var k := minf(1.0, p.t / 0.5)
		var e := 1.0 - pow(1.0 - k, 3)
		n.position = p.from + Vector3(0, e * 0.12, e * 0.35)
		n.rotation.y += dt * 6
		n.rotation.x = sin(p.t * 3) * 0.4
		var sc: float = 0.85 * (1 + e * 0.7) if p.t < 1.2 else maxf(0.0, 1.45 - (p.t - 1.2) * 4)
		n.scale = Vector3.ONE * maxf(sc, 0.001)
		p.glint_mat.albedo_color.a = maxf(0.0, 1 - p.t / 1.5)
		if p.t > 1.6:
			n.queue_free()
			popping.remove_at(i)


## A find's model: painted in Blender (blender/finds/build.py), one named part per kind, facing +Z.
## Finer pixels than the hoof's, since you see a find close up as the tweezers bring it to you.
const MODELS := "res://models/finds_finds.glb"
const PX := 3.2                       # pixels for each 1/100 of a unit
static var _parts := {}

static func make_mesh(kind: String) -> Node3D:
	if _parts.is_empty():
		var all: Node3D = load(MODELS).instantiate()
		for mi in all.find_children("*", "MeshInstance3D", true, false): _parts[String(mi.name)] = mi.mesh
		all.free()
	var g := Node3D.new()
	g.rotation_order = EULER_ORDER_XYZ
	var mi := MeshInstance3D.new()
	mi.mesh = _parts.get(kind, _parts.nugget)
	var glow: Color = {"goldnail": Color(0.13, 0.07, 0.01), "gemstone": Color(0.10, 0.02, 0.14), "seaglass": Color(0.0, 0.05, 0.05)}.get(kind, Color(0.03, 0.025, 0.015))
	Pix.paint_model(mi, PX, {"glow": glow, "dither": 0.45, "rough": 0.5, "spec": 0.5})
	g.add_child(mi)
	return g
