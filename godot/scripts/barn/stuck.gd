extends Node
## Stuck things (milestone 3, step 3; Dec 1): things wedged in the mud that must come out with the
## tweezers before the hoof can be finished. Only stones so far: Liam chose to give the act 1
## animals a stone now and then. Burrs (bison) and barnacles (hippocampus) come with their animals.
## Full game only.
##
## A stone sits on top of the mud from the start. The mud under it can't be scraped or wiped
## (hoof.blocked), so the hoof never comes clean while it's in: you have to tug it out (tweezers.gd,
## the same pull as a find, but harder). It flies off and pays nothing; it's part of the job.

const Shapes := preload("res://scripts/barn/shapes.gd")

const STONE_CHANCE := 0.33     # share of hooves that come in with a stone (a first guess)
const STONE_NEED := 170.0      # pixels of drag to pull a stone free (a find takes 120)
const BLOCK_R := 6             # grid points around it that the stone covers

var barn: Node3D
var items := []                # {k, kind, mesh, base, rot, popped, stuck: true, need}
var flying := []               # {node, t, vel}


## A new hoof: clear the old ones and maybe wedge a stone in
func place(force := false) -> void:
	clear()
	if Game.mode != "full": return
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
			for j in range(s.cj - BLOCK_R, s.cj + BLOCK_R + 1):
				for i in range(s.ci - BLOCK_R, s.ci + BLOCK_R + 1):
					barn.hoof.blocked[j * barn.hoof.N + i] = 0
	items.clear()

func _all_inside(hoof: Node3D, ci: int, cj: int) -> bool:
	for j in range(cj - BLOCK_R, cj + BLOCK_R + 1):
		for i in range(ci - BLOCK_R, ci + BLOCK_R + 1):
			if i < 0 or j < 0 or i >= hoof.N or j >= hoof.N or not hoof.inside[j * hoof.N + i]: return false
	return true

## Put a stone at grid point k: thick mud under it, and that mud can't be cleaned until it's out
func _wedge(hoof: Node3D, k: int, ci: int, cj: int) -> void:
	var full: int = hoof.stack.size()
	for j in range(cj - BLOCK_R, cj + BLOCK_R + 1):
		for i in range(ci - BLOCK_R, ci + BLOCK_R + 1):
			if (i - ci) * (i - ci) + (j - cj) * (j - cj) > BLOCK_R * BLOCK_R: continue
			var q: int = j * hoof.N + i
			if hoof.layers[q] == 0: hoof.mud += 1
			hoof.layers[q] = full
			hoof.blocked[q] = 1
			hoof.vertex_look(q)
	hoof.mud0 = maxi(hoof.mud0, hoof.mud)
	hoof.mark_dirty()
	var m := Node3D.new()
	m.rotation_order = EULER_ORDER_XYZ
	var grey := Shapes.mat(Color("8a8378"), 0.9)
	Shapes.add(m, Shapes.rock(0.05, Vector2(0.8, 1.3), Vector2(0.7, 1.1), Vector2(0.5, 0.8)), grey)
	var p: Vector2 = hoof.T(hoof.vpx(ci), hoof.vpy(cj))
	m.position = Vector3(p.x, p.y, hoof.z0 + hoof.base[k] + full * hoof.LAYER_H + 0.012)
	m.rotation = Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(0, TAU))
	hoof.add_child(m)
	items.append({"k": k, "kind": "stone", "mesh": m, "base": m.position, "rot": m.rotation.z,
		"popped": false, "stuck": true, "need": STONE_NEED, "ci": ci, "cj": cj})
	if not Game.get_meta("seen_stone", false):
		Game.set_meta("seen_stone", true)
		barn.later(1.2, func(): Game.hint.emit("A stone's wedged in. Grab it and drag it out"))

## Pulled free: it flies off over your shoulder, and the mud under it can be cleaned
func pull_out(s: Dictionary) -> void:
	s.popped = true
	var hoof: Node3D = barn.hoof
	for j in range(s.cj - BLOCK_R, s.cj + BLOCK_R + 1):
		for i in range(s.ci - BLOCK_R, s.ci + BLOCK_R + 1):
			hoof.blocked[j * hoof.N + i] = 0
	var m: Node3D = s.mesh
	m.reparent(barn, true)
	flying.append({"node": m, "t": 0.0, "vel": Vector3(randf_range(0.4, 0.8), 1.4, 1.2)})
	Sfx.play("crunch", 0.6)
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
