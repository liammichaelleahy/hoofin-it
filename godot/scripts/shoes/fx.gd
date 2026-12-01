extends Node3D
## Little effects for the shoe and trim phases: bits flying off (popped nails, wall trimmings)
## and the camera shake when something gives.
## One of these lives under the barn; get it with  Fx.of(barn).
##
## Ports the demo's spawnCrumb / updateDebris (with the same falling and bouncing) and its
## `shake` (the camera jiggles by shake * 0.06, and shake runs down by one per second).

var barn: Node3D
var debris := []       # {node, vel, spin, life}
var shake := 0.0

## The barn's effects node, made the first time it's asked for
static func of(b: Node3D) -> Node3D:
	var fx = b.get_node_or_null("ShoesFx")
	if fx == null:
		fx = load("res://scripts/shoes/fx.gd").new()
		fx.name = "ShoesFx"
		fx.barn = b
		b.add_child(fx)
	return fx

## Something flies off from `at` (world space) and falls to the straw. mesh = null for a small chip.
func crumb(at: Vector3, vel: Vector3, mat: Material, mesh: Mesh = null, size := 1.0) -> void:
	var m := MeshInstance3D.new()
	if mesh == null:
		var p := PrismMesh.new(); p.size = Vector3.ONE * 0.016     # a little chip (the demo used a tetrahedron)
		mesh = p
	m.mesh = mesh
	m.material_override = mat
	m.scale = Vector3.ONE * size
	add_child(m)
	m.global_position = at
	m.rotation = Vector3(randf_range(0, 6), randf_range(0, 6), randf_range(0, 6))
	debris.append({"node": m, "vel": vel, "spin": Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)), "life": 0.0})

## Give the camera a jolt (bigger = stronger; the demo used 0.05 for a nail, 0.2 for the shoe)
func jolt(amount: float) -> void:
	if "shake" in barn:          # if the barn ever gets its own shake, use that one
		barn.shake = maxf(barn.shake, amount)
		return
	shake = maxf(shake, amount)

func _process(dt: float) -> void:
	for i in range(debris.size() - 1, -1, -1):
		var d: Dictionary = debris[i]
		var n: Node3D = d.node
		d.life += dt
		d.vel.y -= 3.4 * dt
		n.position += d.vel * dt
		n.rotation += d.spin * dt
		if n.position.y < -1.0:     # bounce on the straw
			n.position.y = -1.0
			d.vel *= 0.3; d.vel.y = absf(d.vel.y) * 0.3; d.spin *= 0.5
		if d.life > 2.6:
			n.queue_free()
			debris.remove_at(i)
	# camera shake: nudge the picture sideways and up/down without moving the camera itself
	var cam: Camera3D = barn.cam
	if shake > 0.0:
		shake = maxf(0.0, shake - dt)
		var sk := shake * 0.06
		cam.h_offset = randf_range(-sk, sk)
		cam.v_offset = randf_range(-sk, sk)
		if shake == 0.0:
			cam.h_offset = 0.0; cam.v_offset = 0.0
