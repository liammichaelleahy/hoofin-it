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


## A new hoof: clear the old ones and maybe wedge a stone in
func place(force := false) -> void:
	clear()
	if Game.mode != "full": return
	var weeds: int = Game.animal().get("weed", 0)
	if weeds > 0:
		for n in weeds: _lay_weed(barn.hoof)
		return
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
	if Game.first_pull() and not Game.get_meta("seen_stone", false):
		Game.set_meta("seen_stone", true)
		barn.later(1.2, func(): Game.hint.emit("A stone's wedged in. Grab it and drag it out"))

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
		"popped": false, "stuck": true, "need": WEED_NEED, "cells": cells, "grab": grab})
	if Game.first_pull() and not Game.get_meta("seen_weed", false):
		Game.set_meta("seen_weed", true)
		barn.later(1.2, func(): Game.hint.emit("Pond weed's tangled in the muck. Grab it and drag it out"))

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
	else: Sfx.play("crunch", 0.6)
	Game.hint.emit("")

## Whether a stone is still in (the hoof can't be finished)
func any_left() -> bool:
	for s in items:
		if not s.popped: return true
	return false

func _process(dt: float) -> void:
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
