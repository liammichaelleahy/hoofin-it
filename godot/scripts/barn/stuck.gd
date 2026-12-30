extends Node
## Stuck things (milestone 3, step 3; Dec 1): things wedged in the mud that must come out with the
## tweezers before the hoof can be finished. Only stones so far: Liam chose to give the act 1
## animals a stone now and then. Burrs (bison) and barnacles (hippocampus) come with their animals.
## Full game only.
##
## A stone sits on top of the mud from the start. The mud under it can't be scraped or wiped
## (hoof.blocked), so the hoof never comes clean while it's in: you have to tug it out (tweezers.gd,
## the same pull as a find, but harder). It flies off and pays nothing; it's part of the job.
##
## Pond weed (the moose's, Liam, Dec 13): every moose hoof comes in with strands of green pond weed
## lying across its bog muck (ANIMALS "weed": how many). Each strand blocks the muck along its length
## the same way, and comes out the same way: grab it anywhere along it and drag it out. Animals with
## weed get no stone (one stuck thing at a time).
##
## Day 4 (Liam, Dec 26: make them special), each named in ANIMALS "stuck" as [kind, fewest, most]:
##   arrow     the centaur's: slides out only along its own shaft (tweezers.gd _tug, "axis")
##   mushroom  the satyr's: while one's in, the moss round it creeps back over what you've picked (_grow_moss)
##   barnacle  the hippocampus's: tap it with the pick to crack it and again to knock it off (tap); the silver
##             pick does it in one

const Shapes := preload("res://scripts/barn/shapes.gd")
const Clods := preload("res://scripts/barn/clods.gd")
const Pix := preload("res://scripts/look/pix.gd")

const STONE_CHANCE := 0.33     # share of hooves that come in with a stone (a first guess)
const STONE_NEED := 170.0      # pixels of drag to pull a stone free (a find takes 120)
const BLOCK_R := 6             # grid points around it that the stone covers
const WEED_NEED := 140.0       # pixels of drag to pull a strand of weed free (slimy, it comes a bit easier)
const WEED_R := 2              # grid points either side of a strand that it covers
const WEED_LEN := Vector2(26, 40)     # how long a strand is, in grid points (the sole is 120 across)
const WEED_COLS := [Color("34501a"), Color("5f8a2c"), Color("466b22"), Color("7d9a3a")]   # dark, bright, slimy and yellowish threads

var barn: Node3D
var items := []                # {k, kind, mesh, base, rot, popped, stuck: true, need, cells (blocked grid points), grab (weed)}
var flying := []               # {node, t, vel}
var grow_in := 0.0             # seconds until the moss creeps again
const GROW_EVERY := 0.25
const GROW_R := 26             # how far from a mushroom the moss creeps back, in grid points
const GROW_N := 12             # points tried each time
const MOUND := {"arrow": 4, "mushroom": 4, "barnacle": 5}      # grid points round it that it covers
const TIPS := {"stone": "Grab the rock and drag it out", "weed": "Grab the weed and drag it out",
	"arrow": "Pull each arrow out along its shaft", "mushroom": "Pluck the mushrooms", "barnacle": "Tap the barnacles"}


## You can get at them now (the pick's in your hand): Hollis explains each kind the first time you meet it
func explain() -> void:
	for s in items:
		if s.popped or not Game.teach(s.kind): continue
		var tip: String = TIPS[s.kind]
		barn.later(1.2, func(): if any_left(): Game.hint.emit(tip))
		return

## A new hoof: clear the old ones and maybe wedge a stone in
func place(force := false) -> void:
	clear()
	var what: Array = Game.animal().get("stuck", [])
	if not what.is_empty():
		for n in randi_range(what[1], what[2]):
			if what[0] == "weed": _lay_weed(barn.hoof)
			else: _plant(barn.hoof, what[0])
		return
	if Game.animal().get("twist", false): return
	if not force and randf() > STONE_CHANCE: return
	var hoof: Node3D = barn.hoof
	for tries in 300:
		var k: int = randi() % (hoof.N * hoof.N)
		if not hoof.inside[k] or hoof.edge[k] or hoof.frog[k]: continue
		var ci: int = k % hoof.N; var cj: int = k / hoof.N
		if not _all_inside(hoof, ci, cj): continue
		_wedge(hoof, k, ci, cj)
		return

## Take out every stone at once (a new hoof; tests)
func clear() -> void:
	for s in items:
		if is_instance_valid(s.mesh) and not s.popped: s.mesh.queue_free()
		if not s.popped:
			for q in s.cells: barn.hoof.blocked[q] = 0
	items.clear()

func _all_inside(hoof: Node3D, ci: int, cj: int) -> bool:
	for j in range(cj - BLOCK_R, cj + BLOCK_R + 1):
		for i in range(ci - BLOCK_R, ci + BLOCK_R + 1):
			if i < 0 or j < 0 or i >= hoof.N or j >= hoof.N or not hoof.inside[j * hoof.N + i]: return false
	return true

## Put a stone at grid point k: thick mud under it, and that mud can't be cleaned until it's out
func _wedge(hoof: Node3D, k: int, ci: int, cj: int) -> void:
	var full: int = hoof.stack.size()
	var cells := []
	for j in range(cj - BLOCK_R, cj + BLOCK_R + 1):
		for i in range(ci - BLOCK_R, ci + BLOCK_R + 1):
			if (i - ci) * (i - ci) + (j - cj) * (j - cj) > BLOCK_R * BLOCK_R: continue
			cells.append(j * hoof.N + i)
	_bury_under(hoof, cells)
	var m := Node3D.new()
	m.rotation_order = EULER_ORDER_XYZ
	m.add_child(Clods.stone())
	var p: Vector2 = hoof.T(hoof.vpx(ci), hoof.vpy(cj))
	m.position = Vector3(p.x, p.y, hoof.z0 + hoof.base[k] + full * hoof.LAYER_H + 0.012)
	m.rotation = Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(0, TAU))
	hoof.add_child(m)
	items.append({"k": k, "kind": "stone", "mesh": m, "base": m.position, "rot": m.rotation.z,
		"popped": false, "stuck": true, "need": STONE_NEED, "cells": cells, "ci": ci, "cj": cj})

## Full-depth mud at these grid points, which can't be cleaned until the thing on top is out
func _bury_under(hoof: Node3D, cells: Array) -> void:
	var full: int = hoof.stack.size()
	for q in cells:
		if hoof.layers[q] == 0: hoof.mud += 1
		hoof.layers[q] = full
		hoof.blocked[q] = 1
		hoof.vertex_look(q)
	hoof.mud0 = maxi(hoof.mud0, hoof.mud)
	hoof.mark_dirty()


# ---------- pond weed (the moose) ----------

## Lay one strand of pond weed across the muck: a wavy line of grid points, all on the sole and clear
## of the wall and of other strands. The muck under it is blocked like a stone's.
func _lay_weed(hoof: Node3D) -> void:
	for tries in 300:
		var ci: float = randf_range(15, hoof.N - 15); var cj: float = randf_range(15, hoof.N - 15)
		var ang := randf_range(0, TAU)
		var dir := Vector2(cos(ang), sin(ang))
		var side := Vector2(-dir.y, dir.x)
		var length := randf_range(WEED_LEN.x, WEED_LEN.y)
		var curl := randf_range(-1.0, 1.0)         # how much it bends, and which way
		var path := []                              # grid points (ci, cj) along the strand
		var ok := true
		var steps := int(length / 1.5)
		for s in steps + 1:
			var t := float(s) / steps
			var p := Vector2(ci, cj) + dir * (t - 0.5) * length + side * (sin(t * PI) * curl * 6.0 + sin(t * 9.0) * 1.2)
			if p.x < 3 or p.y < 3 or p.x > hoof.N - 4 or p.y > hoof.N - 4: ok = false; break
			var q: int = roundi(p.y) * hoof.N + roundi(p.x)
			if not hoof.inside[q] or hoof.edge[q] or hoof.blocked[q]: ok = false; break
			path.append(p)
		if not ok: continue
		var cells := {}
		for p in path:
			for j in range(roundi(p.y) - WEED_R, roundi(p.y) + WEED_R + 1):
				for i in range(roundi(p.x) - WEED_R, roundi(p.x) + WEED_R + 1):
					if Vector2(i, j).distance_squared_to(p) > (WEED_R + 0.5) * (WEED_R + 0.5): continue
					var q: int = j * hoof.N + i
					if hoof.inside[q]: cells[q] = true
		_bury_under(hoof, cells.keys())
		_weed_mesh(hoof, path, cells.keys())
		return

## The strand itself: a few thin green threads twisting round each other along the path, lying on
## top of the muck and splaying apart at the ends, with a few slender leaves along it. The node sits at the middle of the strand (where the
## tweezers lift it from); "grab" lists points along it so you can grab it anywhere.
func _weed_mesh(hoof: Node3D, path: Array, cells: Array) -> void:
	var full: int = hoof.stack.size()
	var pts := []                                   # the path in the hoof's 3D space, on top of the muck
	for p in path:
		var q: int = roundi(p.y) * hoof.N + roundi(p.x)
		var v: Vector2 = hoof.T(lerpf(30.0, 270.0, p.x / (hoof.N - 1)), lerpf(28.0, 274.0, p.y / (hoof.N - 1)))
		pts.append(Vector3(v.x, v.y, hoof.z0 + hoof.base[q] + full * hoof.LAYER_H * 1.3 + 0.004))
	var mid: Vector3 = pts[pts.size() / 2]
	var m := Node3D.new()
	m.rotation_order = EULER_ORDER_XYZ
	m.position = mid
	hoof.add_child(m)
	var grab := []
	for n in pts.size():
		pts[n] -= mid
		if n % 3 == 0: grab.append(pts[n])
	for t in WEED_COLS.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var phase := t * TAU / WEED_COLS.size()
		var freq := randf_range(0.5, 0.8)
		var ring := []
		for n in pts.size():
			var a: Vector3 = pts[maxi(0, n - 1)]; var b: Vector3 = pts[mini(pts.size() - 1, n + 1)]
			var fwd := (b - a).normalized()
			var side := Vector3(-fwd.y, fwd.x, 0)
			var u := float(n) / (pts.size() - 1)
			var splay := 0.003 + 0.009 * pow(absf(u * 2.0 - 1.0), 2.0)     # bunched in the middle, loose ends
			var c: Vector3 = pts[n] + side * (sin(n * freq + phase) * splay + (t - 1.5) * splay * 0.6) + Vector3(0, 0, cos(n * freq + phase) * 0.002)
			var w := 0.0046 * (0.5 + 0.5 * sin(u * PI))     # thinner at the ends
			ring.append([c - side * w, c + side * w])
		for n in ring.size() - 1:
			for v in [[n, 0], [n, 1], [n + 1, 1], [n, 0], [n + 1, 1], [n + 1, 0]]:
				st.set_normal(Vector3(0, 0, 1))
				st.set_uv(Vector2(v[1], v[0] * 0.13 + t * 0.27))
				st.add_vertex(ring[v[0]][v[1]])
		# wet: a little shiny, mottled in the hoof's own pixels
		var mat := Pix.mat(_slime(), Vector2(2, 24), {"tint": WEED_COLS[t].darkened(0.28), "two_sided": true, "rough": 0.4, "spec": 0.5})
		Shapes.add(m, st.commit(), mat)
	# a few slender, flat leaves trailing along it, angled off to either side
	var leaf := Pix.mat(_slime(), Vector2(4, 6), {"tint": Color("5f8a30"), "two_sided": true, "rough": 0.4, "spec": 0.5})
	for n in range(3, pts.size() - 3, 5):
		var fwd: Vector3 = (pts[n + 1] - pts[n - 1]).normalized()
		var flip := 1.0 if n % 2 == 0 else -1.0
		var lm := Shapes.add(m, Shapes.sphere(0.005, 6, 4), leaf, pts[n] + Vector3(-fwd.y, fwd.x, 0) * flip * 0.006 + Vector3(0, 0, 0.001))
		lm.scale = Vector3(0.6, 3.0, 0.25)
		lm.rotation.z = atan2(fwd.y, fwd.x) - PI / 2 + flip * 0.5
	items.append({"k": cells[0], "kind": "weed", "mesh": m, "base": m.position, "rot": m.rotation.z,
		"popped": false, "stuck": true, "need": WEED_NEED, "cells": cells, "grab": grab, "ci": cells[0] % hoof.N, "cj": cells[0] / hoof.N})


# ---------- arrows, mushrooms and barnacles (day 5) ----------

func _plant(hoof: Node3D, kind: String) -> void:
	var R: int = MOUND[kind]
	for tries in 300:
		var ci: int = randi_range(R + 2, hoof.N - R - 3); var cj: int = randi_range(R + 2, hoof.N - R - 3)
		var k: int = cj * hoof.N + ci
		var cells := []
		var ok := true
		for j in range(cj - R, cj + R + 1):
			for i in range(ci - R, ci + R + 1):
				if (i - ci) * (i - ci) + (j - cj) * (j - cj) > R * R: continue
				var q: int = j * hoof.N + i
				if not hoof.inside[q] or hoof.edge[q] or hoof.blocked[q]: ok = false
				cells.append(q)
		for s in items:                       # not on top of each other
			if Vector2(s.ci - ci, s.cj - cj).length() < R * 2 + 8: ok = false
		if not ok: continue
		_bury_under(hoof, cells)
		var m := Node3D.new()
		m.rotation_order = EULER_ORDER_XYZ
		var p: Vector2 = hoof.T(hoof.vpx(ci), hoof.vpy(cj))
		m.position = Vector3(p.x, p.y, hoof.z0 + hoof.base[k] + hoof.stack.size() * hoof.LAYER_H)
		hoof.add_child(m)
		var it := {"k": k, "kind": kind, "mesh": m, "base": m.position, "rot": 0.0, "popped": false, "stuck": true,
			"cells": cells, "ci": ci, "cj": cj, "need": 130.0}
		match kind:
			"arrow":
				var a := randf_range(0, TAU)
				it["axis"] = Vector3(cos(a) * 0.75, sin(a) * 0.75, 0.66)
				it["grab"] = [Vector3(it.axis * 0.05), Vector3(it.axis * 0.1), Vector3(it.axis * 0.15), Vector3(it.axis * 0.2)]
				_arrow_mesh(m, it.axis)
			"mushroom":
				it.need = 70.0
				it["reach"] = 26.0
				it.rot = randf_range(0, TAU)
				_mushroom_mesh(m)
			"barnacle":
				it["tap"] = true
				it["hits"] = 0
				it.rot = randf_range(0, TAU)
				_barnacle_mesh(m)
		m.rotation.z = it.rot
		items.append(it)
		return

static func _paint(c: Color, rough := 0.8) -> Material:
	return Pix.mat(_slime(), Vector2(3, 3), {"tint": c, "two_sided": true, "rough": rough, "spec": 0.4})

## A snapped arrow standing in the sole: a wooden shaft, a gold band, two blue feathers and a white one
func _arrow_mesh(m: Node3D, axis: Vector3) -> void:
	var stand := Node3D.new()                       # Y runs up the shaft
	stand.basis = Basis(Quaternion(Vector3.UP, axis))
	m.add_child(stand)
	Shapes.add(stand, Shapes.cyl(0.0105, 0.012, 0.2, 6), _paint(Color("f0c284")), Vector3(0, 0.1, 0))
	Shapes.add(stand, Shapes.cyl(0.015, 0.015, 0.02, 6), _paint(Color("ffd23e"), 0.5), Vector3(0, 0.115, 0))
	for n in 3:
		var turn := Node3D.new(); turn.rotation.y = n * TAU / 3.0
		stand.add_child(turn)
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var q := [Vector3(0.006, 0.125, 0), Vector3(0.046, 0.145, 0), Vector3(0.046, 0.215, 0), Vector3(0.006, 0.195, 0)]
		for v in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(q[v].x * 20.0, q[v].y * 10.0)); st.add_vertex(q[v])
		Shapes.add(turn, st.commit(), _paint(Color("2f8fe0") if n else Color("ffffff")))

## A fat red toadstool with cream spots
func _mushroom_mesh(m: Node3D) -> void:
	var size := randf_range(0.85, 1.2)
	m.scale = Vector3.ONE * size
	var stem := Shapes.add(m, Shapes.cyl(0.011, 0.015, 0.04, 7), _paint(Color("f3e6c8")), Vector3(0, 0, 0.018))
	stem.rotation.x = PI / 2
	var cap := Shapes.add(m, Shapes.sphere(0.034, 10, 6), _paint(Color("dc3b34"), 0.5), Vector3(0, 0, 0.04))
	cap.scale = Vector3(1, 1, 0.62)
	for n in 6:
		var a := n * TAU / 5.0
		var out := 0.0 if n == 5 else 0.02
		var dot := Shapes.add(m, Shapes.sphere(0.0065, 6, 4), _paint(Color("fff4dc")), Vector3(cos(a) * out, sin(a) * out, 0.0605 if n == 5 else 0.056))
		dot.scale = Vector3(1, 1, 0.5)

## An acorn barnacle: a ridged cone of pale plates with a dark mouth at the top
func _barnacle_mesh(m: Node3D) -> void:
	var r := randf_range(0.03, 0.042)
	for n in 7:                                 # the plates, leaning in
		var a := n * TAU / 7.0
		var turn := Node3D.new(); turn.rotation.z = a
		m.add_child(turn)
		var plate := Shapes.add(turn, Shapes.box(Vector3(r * 0.42, r * 0.92, r * 1.25)), _paint([Color("efe6d6"), Color("d9c9c4"), Color("c4b0b6")][n % 3], 0.6), Vector3(r * 0.66, 0, r * 0.42))
		plate.rotation.y = -0.5
	var mouth := Shapes.add(m, Shapes.cyl(r * 0.42, r * 0.5, r * 0.3, 7), _paint(Color("3b2a44")), Vector3(0, 0, r * 0.72))
	mouth.rotation.x = PI / 2
	m.set_meta("r", r); m.set_meta("mouth", mouth)

## A tapped barnacle breaks open (Liam, Dec 30: make the cracks clearer): one plate gone, the rest pushed
## apart over a dark inside, with dark cracks running down some of them
func _crack_barnacle(m: Node3D) -> void:
	var r: float = m.get_meta("r")
	var dark := _paint(Color("2a1c30"))
	var plates := m.get_children().slice(0, 7)
	var gone := randi() % 7
	for n in 7:
		var turn: Node3D = plates[n]
		if n == gone: turn.visible = false; continue
		turn.position = Vector3(cos(turn.rotation.z), sin(turn.rotation.z), 0) * r * randf_range(0.14, 0.3)
		turn.rotation.z += randf_range(-0.12, 0.12)
		var plate: Node3D = turn.get_child(0)
		if (n - gone + 7) % 7 in [1, 4, 5]: continue      # these plates stay whole
		var y := randf_range(-0.12, 0.12) * r; var z := 0.62 * r      # from the mouth down to the foot
		var way := 1.0 if randf() < 0.5 else -1.0
		for bit in 3:                           # an uneven zigzag, thinner toward the foot
			var y2 := y + way * randf_range(0.1, 0.24) * r; var z2 := z - randf_range(0.3, 0.45) * r
			var line := Shapes.add(plate, Shapes.box(Vector3(r * 0.06, r * (0.13 - bit * 0.03), Vector2(y2 - y, z2 - z).length() + r * 0.05)), dark, Vector3(r * 0.21, (y + y2) / 2.0, (z + z2) / 2.0))
			line.rotation.x = atan2(y - y2, z - z2) * -1.0
			y = y2; z = z2; way = -way
	var inside := Shapes.add(m, Shapes.cyl(r * 0.62, r * 0.95, r * 0.7, 7), dark, Vector3(0, 0, r * 0.3))
	inside.rotation.x = PI / 2
	m.get_meta("mouth").visible = false

## The barnacle under this grid point, or null
func barnacle_at(ci: float, cj: float):
	for s in items:
		if not s.popped and s.kind == "barnacle" and Vector2(s.ci - ci, s.cj - cj).length() < MOUND.barnacle + 4: return s
	return null

## A tap of the pick on a barnacle: it cracks and clamps down, then the next knocks it off. Returns
## true if it came off
func tap(s: Dictionary, one := false) -> bool:
	s.hits += 1
	if s.hits >= 2 or one:
		pull_out(s)
		return true
	Sfx.play("crunch", 0.6, 1.3)
	var m: Node3D = s.mesh
	_crack_barnacle(m)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(1.12, 1.12, 0.6), 0.06)
	tw.tween_property(m, "scale", Vector3(1.0, 1.0, 0.85), 0.14)
	m.rotation.x = randf_range(-0.3, 0.3); m.rotation.y = randf_range(-0.3, 0.3)
	return false

## Any of this kind still in?
func has(kind: String) -> bool:
	return items.any(func(s): return s.kind == kind and not s.popped)

## The satyr's moss creeps back round its mushrooms while you're picking
func _grow_moss() -> void:
	var hoof: Node3D = barn.hoof
	var grew := false
	for s in items:
		if s.popped or s.kind != "mushroom": continue
		for n in GROW_N:
			var a := randf() * TAU; var r := sqrt(randf()) * GROW_R
			var i := roundi(s.ci + cos(a) * r); var j := roundi(s.cj + sin(a) * r)
			if i < 1 or j < 1 or i >= hoof.N - 1 or j >= hoof.N - 1: continue
			var k: int = j * hoof.N + i
			if not hoof.inside[k] or hoof.blocked[k] or hoof.layers[k] >= 2: continue
			# it spreads from moss that's already there, a tuft at a time
			if maxi(maxi(hoof.layers[k - 1], hoof.layers[k + 1]), maxi(hoof.layers[k - hoof.N], hoof.layers[k + hoof.N])) == 0: continue
			for q in [k, k - 1, k + 1, k - hoof.N, k + hoof.N]:
				if not hoof.inside[q] or hoof.blocked[q] or hoof.layers[q] >= 2: continue
				if hoof.layers[q] == 0: hoof.mud += 1
				hoof.layers[q] += 1
				hoof.vertex_look(q)
				grew = true
	if grew:
		hoof.mark_dirty()

## Light and dark blotches along a strand (tinted with each thread's green)
static var _slime_tex: Texture2D
static func _slime() -> Texture2D:
	if _slime_tex == null:
		var im := Image.create(4, 32, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new(); rng.seed = 5
		for y in 32:
			var v := rng.randf_range(0.8, 1.45) * (1.35 if y % 9 == 0 else 1.0)
			for x in 4: im.set_pixel(x, y, Color(v, v, v * 0.9) * (0.62 if x == 0 else 0.7))
		im.generate_mipmaps()
		_slime_tex = ImageTexture.create_from_image(im)
	return _slime_tex

## Pulled free: it flies off over your shoulder, and the mud under it can be cleaned
func pull_out(s: Dictionary) -> void:
	s.popped = true
	Game.set_meta("pulled_any", true)
	for q in s.cells: barn.hoof.blocked[q] = 0
	var m: Node3D = s.mesh
	m.reparent(barn, true)
	flying.append({"node": m, "t": 0.0, "vel": Vector3(randf_range(0.4, 0.8), 1.4, 1.2)})
	if s.kind == "weed": Sfx.play("muck", 0.7, 0.8)     # a wet slurp as it tears out of the muck (wet muck's, a stand-in)
	elif s.kind == "mushroom": Sfx.play("nailOut", 0.6, 1.4)
	else: Sfx.play("crunch", 0.6)
	Game.hint.emit("")

## Whether a stone is still in (the hoof can't be finished)
func any_left() -> bool:
	for s in items:
		if not s.popped: return true
	return false

func _process(dt: float) -> void:
	if barn.phase == "pick" and not barn.done and not Game.paused and has("mushroom"):
		grow_in -= dt
		if grow_in <= 0.0:
			grow_in = GROW_EVERY
			_grow_moss()
	for i in range(flying.size() - 1, -1, -1):
		var f: Dictionary = flying[i]
		f.t += dt
		f.vel.y -= 4.5 * dt
		var n: Node3D = f.node
		n.position += f.vel * dt
		n.rotation.x += dt * 9.0
		if f.t > 0.9:
			n.scale = Vector3.ONE * maxf(0.001, 1.0 - (f.t - 0.9) * 4.0)
		if f.t > 1.2:
			n.queue_free()
			flying.remove_at(i)
