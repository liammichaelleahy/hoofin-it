extends Node
## Things buried in the mud: junk, finds and rare finds (see Game.FINDS).
## Up to two are hidden in the thickest mud of each hoof (where a "finds" material is on top; barn/mud.gd). When only the last layer is left over
## one it shows through and glints; scrape it bare and it pops out toward you, spinning, and its
## value goes straight into your savings. In the full game it doesn't pop by itself: once bare it
## sits there glinting ("exposed") until you pull it out with the tweezers (barn/tweezers.gd).
## Finish the hoof without pulling it and it's lost, with its money (lose_all; Liam, Dec 1).
## Ported from the demo: rollFind, findMesh, the burying part of setupMud, updateFinds, popFind,
## updatePopping.

const Shapes := preload("res://scripts/barn/shapes.gd")
const Tex := preload("res://scripts/barn/tex.gd")
const BarnSet := preload("res://scripts/barn/barn_set.gd")

var barn: Node3D
var buried := []      # {k (grid point), kind, mesh, glint, glint_mat, popped, exposed, base, rot}
var popping := []     # {node, t, from, glint_mat}
var time := 0.0


## Which find. The full game: a tier by the special mix-in's level (FIND_ODDS in data/full.gd), then
## either of its two finds.
## The demo: 10% rare (18% with Honeycomb), then 42% a real find, otherwise junk (demo rollFind)
static func roll() -> String:
	if Game.mode == "full":
		var odds: Array = Game.rules.FIND_ODDS[clampi(Game.mix.special, 0, 3)]
		var tiers: Array = Game.rules.FIND_TIERS[clampi(int(Game.animal().get("act", 1)) - 1, 0, 2)]   # by type of animal
		var left := randf()
		for t in odds.size():
			left -= odds[t]
			if left <= 0.0: return tiers[t].pick_random()
		return tiers[odds.size() - 1].pick_random()
	var r := randf()
	var rare := 0.18 if Game.up.honey else 0.1
	if r < rare: return "ring" if randf() < 0.55 else "nugget"
	if r < rare + 0.42: return ["coin", "coin", "arrow", "earring"].pick_random()
	return "nail" if randf() < 0.55 else "cap"

## A fresh hoof: clear the old finds and bury new ones, in deep mud away from the wall and the frog.
## The full game: at most one, 2 times in 5 (FIND_CHANCE in data/full.gd).
## The demo: two tries, each a 50% chance (70% with Honeycomb).
func bury(force := false) -> void:
	var hoof: Node3D = barn.hoof
	for f in buried:
		if not f.popped and is_instance_valid(f.mesh): f.mesh.queue_free()
	buried.clear()
	var luck := 0.7 if Game.up.honey else 0.5
	var most := 2
	if Game.mode == "full":
		luck = Game.rules.FIND_CHANCE
		most = 1
	# the golden nail: the hoof after the last day's goal is reached always holds it
	var golden := Game.golden_due()
	for n in most:
		if randf() > luck and not force and not golden: continue
		for tries in 200:
			var k: int = randi() % (hoof.N * hoof.N)
			if hoof.inside[k] and not hoof.frog[k] and hoof.finds_at(k) and not hoof.edge[k]:
				var kind := "goldnail" if golden else roll()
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

## Every frame: show finds that are nearly uncovered, glint them, pop the bare ones
func _process(dt: float) -> void:
	time += dt
	for f in buried:
		if f.popped: continue
		var L: int = barn.hoof.layers[f.k]
		# the golden nail glows up through the dirt from two layers down, so you know it's there
		var shows: int = 2 if f.kind == "goldnail" else 1
		f.mesh.visible = L <= shows
		f.glint_mat.albedo_color.a = 0.55 + sin(time * 1000.0 / 180.0) * 0.35 if L <= shows else 0.0
		if L == 0:
			if Game.mode == "demo": pop(f)       # the demo: it pops out by itself
			elif not f.exposed:                  # the full game: it waits for the tweezers
				f.exposed = true
				f.glint.mesh = _quad(0.2)
				Sfx.play("ding", 0.35)
				if Game.first_pull(): Game.hint.emit(_tweezers_hint())     # only until your first pull (Liam)
	_update_popping(dt)

## The hoof is finished (full game): whatever wasn't pulled out is lost
func lose_all() -> void:
	for f in buried:
		if f.popped: continue
		if f.kind == "goldnail":       # it can't be lost: it lifts itself out instead (Liam, Dec 13)
			pop(f)
			continue
		f.popped = true
		f.lost = true
		if is_instance_valid(f.mesh): f.mesh.visible = false

## Pop out every find still in the mud (the rag or the pick just finished the hoof; the demo)
func pop_all() -> void:
	for f in buried:
		if not f.popped: pop(f)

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


## The 3D model for each kind of find (demo findMesh)
static func make_mesh(kind: String) -> Node3D:
	var g := Node3D.new()
	g.rotation_order = EULER_ORDER_XYZ
	var steel := Shapes.steel()
	var gold := Shapes.gold()
	match kind:
		"coin":
			var c := Shapes.add(g, Shapes.cyl(0.045, 0.045, 0.008, 16), _shiny(Color("b98c3a")))
			c.rotation.x = PI / 2
		"goldnail":     # a horseshoe nail like the first find, but gold and glowing, and bigger
			var gm := Shapes.gold()
			gm.emission_enabled = true
			gm.emission = Color("ffcc55")
			gm.emission_energy_multiplier = 0.25     # a warm glow, but dim enough that the gold still gleams
			gm.metallic = 0.85
			gm.roughness = 0.22
			Shapes.add(g, Shapes.box(Vector3(0.013, 0.1, 0.013)), gm)
			Shapes.add(g, Shapes.box(Vector3(0.045, 0.017, 0.017)), gm, Vector3(0, 0.05, 0))
			var tip := Shapes.add(g, Shapes.cyl(0.0092, 0.0, 0.025, 4), gm, Vector3(0, -0.062, 0))
			tip.rotation.y = PI / 4
		"nail":
			Shapes.add(g, Shapes.box(Vector3(0.008, 0.07, 0.008)), steel)
			Shapes.add(g, Shapes.box(Vector3(0.03, 0.012, 0.012)), steel, Vector3(0, 0.035, 0))
		"cap":
			var cp := Shapes.add(g, Shapes.cyl(0.03, 0.032, 0.01, 10), Shapes.mat(Color("b8402e"), 0.35))
			cp.rotation.x = PI / 2
		"arrow":
			var a := Shapes.add(g, Shapes.cyl(0.0, 0.03, 0.08, 3), Shapes.mat(Color("8f877a"), 0.75))
			a.scale.z = 0.35
		"earring":
			Shapes.add(g, Shapes.ring(0.02, 0.004, 6, 12), gold)
			Shapes.add(g, Shapes.gem(0.014), _shiny(Color("7fb3c4")), Vector3(0, -0.03, 0))
		"locket":
			# a small gold oval on a loop of fine chain
			var lk := Shapes.add(g, Shapes.cyl(0.028, 0.028, 0.012, 16), gold)
			lk.rotation.x = PI / 2
			lk.scale.x = 0.8
			Shapes.add(g, Shapes.ring(0.007, 0.002, 4, 8), gold, Vector3(0, 0.03, 0))
			Shapes.add(g, Shapes.ring(0.026, 0.0015, 4, 16, PI * 1.3), gold, Vector3(0, 0.05, 0))
		"ring":
			Shapes.add(g, Shapes.ring(0.03, 0.007, 6, 16), gold)
			Shapes.add(g, Shapes.gem(0.016), _shiny(Color("9fd3e6")), Vector3(0, 0.035, 0))
		# the wild animals' finds (day 3)
		"pinecone":
			var pc := Shapes.add(g, Shapes.rock(0.03, Vector2(0.7, 0.9), Vector2(1.3, 1.6), Vector2(0.7, 0.9)), Shapes.mat(Color("7a5230")))
			pc.rotation.z = 0.4
		"pebble":
			var pb := Shapes.add(g, Shapes.sphere(0.03, 12, 8), Shapes.mat(Color("8a8f94"), 0.6))
			pb.scale = Vector3(1.0, 0.6, 0.8)
		"tooth":
			var tt := Shapes.add(g, Shapes.cyl(0.0, 0.012, 0.055, 8), Shapes.mat(Color("ece4d0"), 0.5))
			tt.rotation.z = 0.3
		"compass":
			var cb := Shapes.add(g, Shapes.cyl(0.035, 0.035, 0.012, 18), _shiny(Color("b5893a")))
			cb.rotation.x = PI / 2
			var cf := Shapes.add(g, Shapes.cyl(0.027, 0.027, 0.004, 18), Shapes.mat(Color("f2ead8"), 0.5), Vector3(0, 0, 0.007))
			cf.rotation.x = PI / 2
			Shapes.add(g, Shapes.box(Vector3(0.004, 0.04, 0.002)), Shapes.mat(Color("b8402e")), Vector3(0, 0, 0.01))
		"bell":
			Shapes.add(g, Shapes.sphere(0.028, 14, 10), gold)
			Shapes.add(g, Shapes.ring(0.01, 0.003, 4, 10), gold, Vector3(0, 0.032, 0))
			Shapes.add(g, Shapes.box(Vector3(0.04, 0.003, 0.03)), Shapes.mat(Color("2b2118")), Vector3(0, -0.004, 0.012))
		"knife":
			Shapes.add(g, Shapes.box(Vector3(0.014, 0.06, 0.003)), steel, Vector3(0, 0.025, 0))
			Shapes.add(g, Shapes.box(Vector3(0.016, 0.04, 0.01)), Shapes.mat(Color("6b4325")), Vector3(0, -0.025, 0))
		"spur":
			Shapes.add(g, Shapes.ring(0.03, 0.004, 6, 16, PI * 1.2), steel)
			var rw := Shapes.add(g, Shapes.cyl(0.014, 0.014, 0.003, 6), steel, Vector3(0, -0.04, 0))
			rw.rotation.x = PI / 2
		"pannugget":
			Shapes.add(g, Shapes.rock(0.045, Vector2(0.7, 1.3), Vector2(0.7, 1.2), Vector2(0.6, 1.0)), gold)
		# the mythical animals' finds (day 4)
		"seaglass":
			var sg := Shapes.mat(Color(0.5, 0.78, 0.66, 0.8), 0.3)
			sg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			Shapes.add(g, Shapes.rock(0.03, Vector2(0.8, 1.2), Vector2(0.7, 1.1), Vector2(0.4, 0.6)), sg)
		"olivepit":
			var op := Shapes.add(g, Shapes.sphere(0.022, 10, 8), Shapes.mat(Color("6b4a32"), 0.7))
			op.scale = Vector3(0.65, 1.0, 0.65)
		"drachma":
			var dr := Shapes.add(g, Shapes.cyl(0.04, 0.04, 0.007, 14), _shiny(Color("9a6a3a")))
			dr.rotation.x = PI / 2
		"feather":
			var fv := Shapes.add(g, Shapes.sphere(0.03, 10, 6), gold)
			fv.scale = Vector3(0.35, 1.6, 0.08)
			fv.rotation.z = 0.5
		"pearl":
			Shapes.add(g, Shapes.sphere(0.024, 16, 12), _shiny(Color("f4efe6")))
		"laurel":
			Shapes.add(g, Shapes.ring(0.032, 0.006, 6, 18, PI * 1.6), Shapes.mat(Color("6f8f3a"), 0.6))
		"gemstone":
			Shapes.add(g, Shapes.gem(0.032), _shiny(Color("b04ad0")))
		"fleece":
			for p in [Vector3(0, 0, 0), Vector3(0.02, 0.012, 0), Vector3(-0.018, 0.01, 0.004), Vector3(0.004, -0.016, 0.006)]:
				Shapes.add(g, Shapes.sphere(0.02, 10, 8), Shapes.mat(Color("e9c25a"), 0.85), p)
		_:
			Shapes.add(g, Shapes.rock(0.035, Vector2(0.7, 1.3), Vector2(0.7, 1.2), Vector2(0.6, 1.0)), gold)
	return g

static func _shiny(col: Color) -> StandardMaterial3D:
	var m := Shapes.mat(col, 0.25, 0.2)
	m.metallic_specular = 0.9
	return m
