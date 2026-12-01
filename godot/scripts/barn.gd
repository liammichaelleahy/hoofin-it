extends Node3D
## The barn: one hoof at a time, worked through in phases:
##   shoeOff -> pick -> wipe (rag) -> trim -> shoeOn -> paid, next hoof.
## This file runs the pick phase itself and hands the others to the phase nodes under
## $Phases (scripts/phases/*.gd), which call next_phase() when they're done.
##
## Pick phase: drag across the hoof to pick the mud out. Each stroke takes one layer off
## whatever the pick passes over; the mud builds up on the pick as a chunk and drops off when
## you let go. Too fast and the pick chatters over the top and takes nothing.
##
## Ported from the HTML demo (handleBarnMove, scrapeSeg, growChunk, breakChunk, spawnCrumb,
## finishHoof, nextHoof, enterBarn).

const TOO_FAST := 2.1        # mouse speed (pixels per millisecond) where the pick starts skipping
const HoofScript := preload("res://scripts/hoof.gd")

@onready var cam: Camera3D = $Camera3D
@onready var hoof: Node3D = $Hoof
@onready var phases := {"shoeOff": $Phases/ShoeOff, "wipe": $Phases/Rag, "trim": $Phases/Trim, "shoeOn": $Phases/ShoeOn}

const ORDER := ["shoeOff", "pick", "wipe", "trim", "shoeOn"]
var phase := "pick"

var pick: Node3D
var stroke_id := 0
var down := false
var last_uv = null           # the grid point the pick was last at during this stroke (or null)
var last_mouse := Vector2.ZERO
var last_ms := 0
var chattering := false
var done := false

# the chunk of mud that builds up on the pick
var chunk: MeshInstance3D = null
var chunk_amt := 0.0
var chunk_dir := Vector3(1, 0, 0)
var chunk_last = null

var debris := []             # bits of mud flying off: {node, vel, spin, life}
var layer_mats := {}


func _ready() -> void:
	_place_camera()
	get_viewport().size_changed.connect(_place_camera)
	pick = _make_pick()
	pick.visible = false
	cam.add_child(pick)
	for ph in phases.values(): ph.barn = self
	Game.scene = "barn"
	new_hoof()
	if Game.day == 1: Game.say("intro")
	if "--shot" in OS.get_cmdline_user_args(): _self_test()


# ---------- phases ----------

func new_hoof() -> void:
	hoof.setup_mud()
	done = false
	for ph in phases.values(): ph.reset()
	_start_phase("shoeOff")

func _start_phase(name: String) -> void:
	phase = name
	pick.visible = false
	if name == "pick":
		Game.hint.emit("Drag slowly to scrape" if Game.day == 1 else "")
		_update_meter()
	else:
		phases[name].begin()

## A phase calls this when it's finished
func next_phase() -> void:
	var i := ORDER.find(phase)
	if i + 1 < ORDER.size(): _start_phase(ORDER[i + 1])
	else: finish_hoof()

## The hoof is done: get paid, then the next hoof (or home, if the bell has rung)
func finish_hoof() -> void:
	done = true
	break_chunk(false)
	Game.hint.emit("")
	var h: Dictionary = Game.HORSES[Game.horse]
	var pay := roundi((12 + 8 * (h.tier - 1)) * (1.15 if Game.up.dough else 1.0))
	Game.add_coins(pay)
	Game.hooves += 1
	Game.float_text.emit("+$%d" % pay, hoof.global_position + Vector3(0, 0.1, 0.3), "")
	if Game.foot == 3:
		var bonus := roundi(20 * h.tier * (1.5 if Game.up.marsh else 1.0))
		Game.add_coins(bonus)
		Game.float_text.emit("Full horse +$%d" % bonus, hoof.global_position + Vector3(0, 0.25, 0.3), "gold")
		Game.say("clyde" if Game.horse == 1 else "horse")
	await get_tree().create_timer(1.3).timeout
	if Game.shift_over:
		Game.shift_done = true
		Game.say("quit")
		Game.changed.emit()
		return
	Game.foot += 1
	if Game.foot > 3:
		Game.foot = 0
		Game.horse = (Game.horse + 1) % Game.HORSES.size()
	new_hoof()


## Pulled back a little on narrow windows so the whole hoof fits (same as the demo)
func _place_camera() -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(1.0, size.y)
	var d := maxf(1.95, 0.56 / (0.364 * aspect))
	cam.look_at_from_position(Vector3(0.05, 0.08, d), Vector3(0, -0.05, 0.1))


# ---------- the hoof pick, held in the camera's space ----------

## The starter pick: a thin steel hook on a red rubber grip. Its working tip sits at its origin.
func _make_pick() -> Node3D:
	var g := Node3D.new()
	var dir := Vector3(0.5, -0.55, 0.67).normalized()     # the handle points down, right and toward you
	var steel := _mat(Color("b8bec6"), 0.3, 0.8)
	var grip := _mat(Color("a3241c"), 0.6)
	var capm := _mat(Color("6f1c16"), 0.5)
	_rod(g, dir, 0.0055, 0.0055, 0.09, steel, 0.06)
	_rod(g, dir, 0.017, 0.02, 0.21, grip, 0.205)
	var cap := MeshInstance3D.new()
	var s := SphereMesh.new(); s.radius = 0.02; s.height = 0.04
	cap.mesh = s; cap.material_override = capm; cap.position = dir * 0.31
	g.add_child(cap)
	# the hook at the tip
	var hook := MeshInstance3D.new()
	var c := CapsuleMesh.new(); c.radius = 0.005; c.height = 0.035
	hook.mesh = c; hook.material_override = steel
	hook.position = Vector3(0.004, 0.01, 0.01); hook.rotation = Vector3(0.6, 0.5, -0.9)
	g.add_child(hook)
	return g

func _rod(parent: Node3D, dir: Vector3, r_top: float, r_bottom: float, length: float, mat: Material, at: float) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new(); c.top_radius = r_top; c.bottom_radius = r_bottom; c.height = length
	m.mesh = c; m.material_override = mat
	m.quaternion = Quaternion(Vector3.UP, dir)
	m.position = dir * at
	parent.add_child(m)

func _mat(col: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	return m

func pick_r() -> float:
	return Game.tool_tier("pick").r

func layer_mat(layer: String) -> StandardMaterial3D:
	if not layer_mats.has(layer):
		layer_mats[layer] = _mat(HoofScript.COL.get(layer, HoofScript.COL.packed), 0.85)
	return layer_mats[layer]


# ---------- mouse ----------

func _unhandled_input(e: InputEvent) -> void:
	if Game.paused: return
	if phase != "pick":
		if e is InputEventMouseButton or e is InputEventMouseMotion: phases[phase].on_input(e)
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			down = true
			stroke_id += 1
			chattering = false
			last_uv = null
			chunk_last = null
			last_mouse = e.position; last_ms = Time.get_ticks_msec()
			_move(e.position)
		else:
			down = false
			last_uv = null
			break_chunk(false)
			_check_done()
	elif e is InputEventMouseMotion:
		_move(e.position)

func _move(mouse: Vector2) -> void:
	var h: Dictionary = hoof.hit(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
	if h.is_empty():
		pick.visible = false
		last_uv = null
		return
	pick.visible = not done
	var lp := cam.to_local(h.point) + Vector3(0, 0, 0.025)
	pick.position = lp
	# the chunk trails behind the pick, in the direction it's moving
	if chunk_last != null:
		var dv: Vector3 = lp - chunk_last; dv.z = 0
		if dv.length_squared() > 1e-7: chunk_dir = chunk_dir.lerp(dv.normalized(), 0.35).normalized()
	chunk_last = lp
	_place_chunk()
	if not down or done: return

	var now := Time.get_ticks_msec()
	var speed := mouse.distance_to(last_mouse) / maxf(8.0, now - last_ms)
	last_mouse = mouse; last_ms = now
	if speed > TOO_FAST and last_uv != null:
		# too fast: the pick chatters over the top and takes nothing
		pick.position += Vector3(randf_range(-0.006, 0.006), randf_range(-0.006, 0.006), 0)
		if not chattering:
			chattering = true
			Sfx.play("crunch")
			Game.say("fast")
		last_uv = Vector2(h.ci, h.cj)
		return

	var from: Vector2 = last_uv if (last_uv != null and last_uv.distance_to(Vector2(h.ci, h.cj)) < 30) else Vector2(h.ci, h.cj)
	var out: Dictionary = hoof.scrape_seg(from.x, from.y, h.ci, h.cj, pick_r(), stroke_id)
	last_uv = Vector2(h.ci, h.cj)
	pick.position += Vector3(randf_range(-0.0015, 0.0015), randf_range(-0.0015, 0.0015), 0)
	if out.mud > 0:
		grow_chunk(out.mud, out.layer)
		for c in mini(3, out.mud / 8):
			spawn_crumb(h.point + Vector3(randf_range(-0.02, 0.02), randf_range(-0.02, 0.02), 0.01),
				Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 0.9), randf_range(0.4, 0.9)), layer_mat(out.layer), randf_range(0.6, 1.2))
		Sfx.scrape(out.layer)
		_update_meter()
		if phase == "pick" and hoof.mud <= maxi(2, int(hoof.mud0 * 0.002)):
			# scraped it all clean in one go: no rag needed
			break_chunk(false)
			pick.visible = false
			phase = "wipe"
			next_phase()


# ---------- the chunk on the pick ----------

func grow_chunk(amount: float, layer: String) -> void:
	if chunk == null:
		chunk = MeshInstance3D.new()
		var s := SphereMesh.new(); s.radius = 1; s.height = 2; s.radial_segments = 6; s.rings = 3
		chunk.mesh = s
		chunk.rotation = Vector3(randf(), randf(), randf_range(0, 6))
		chunk.set_meta("squash", Vector3(randf_range(0.75, 1.25), randf_range(0.75, 1.2), randf_range(0.35, 0.55)))
		chunk_amt = 0
		cam.add_child(chunk)
	chunk_amt += amount
	chunk.material_override = layer_mat(layer)
	var r := 0.008 + sqrt(chunk_amt) * 0.0038
	chunk.scale = chunk.get_meta("squash") * r
	if chunk_amt > 90: break_chunk(true)

func _place_chunk() -> void:
	if chunk == null: return
	var r := chunk.scale.x
	chunk.position = pick.position + chunk_dir * (r * 1.1 + 0.008) + Vector3(0, 0, 0.006)
	chunk.rotation.z += 0.02

## The chunk drops off the pick (mid = it got too big partway through a stroke)
func break_chunk(mid: bool) -> void:
	if chunk == null: return
	var c := chunk; chunk = null
	var xf := c.global_transform
	cam.remove_child(c)
	add_child(c)
	c.global_transform = xf
	var dir_w := cam.global_transform.basis * chunk_dir
	debris.append({"node": c, "vel": Vector3(dir_w.x * randf_range(0.6, 1.1), randf_range(0.5, 1.0), randf_range(0.5, 0.9)), "spin": _spin(), "life": 0.0})
	if chunk_amt > 25: Sfx.play("clump", 0.5)
	if mid:
		for i in 3:
			spawn_crumb(c.global_position, Vector3(randf_range(-0.6, 0.6), randf_range(0.3, 1), randf_range(0.3, 0.8)), c.material_override, randf_range(0.8, 1.4))
	chunk_amt = 0


# ---------- crumbs and falling mud ----------

func spawn_crumb(at: Vector3, vel: Vector3, mat: Material, size: float) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = Vector3.ONE * 0.014 * size
	m.mesh = b; m.material_override = mat
	add_child(m)
	m.global_position = at
	m.rotation = Vector3(randf_range(0, 6), randf_range(0, 6), randf_range(0, 6))
	debris.append({"node": m, "vel": vel, "spin": _spin(), "life": 0.0})

func _spin() -> Vector3:
	return Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))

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


# ---------- progress ----------

func barn_label() -> String:
	var h: Dictionary = Game.HORSES[Game.horse]
	return "%s · %s · %s" % [h.name, h.breed, Game.FEET[Game.foot]]

func _update_meter() -> void:
	Game.meter.emit(barn_label(), "Clean", minf(1.0, hoof.clean_fraction() / 0.95))

## Past 95% clean, the rag takes over once you lift the pick (never mid-stroke)
func _check_done() -> void:
	if phase != "pick" or hoof.clean_fraction() < 0.95: return
	break_chunk(false)
	pick.visible = false
	next_phase()


# ---------- self-test, for checking the build from the command line ----------
## Run with:  Godot --path godot -- --shot
## It drags the pick across the hoof a few times, saves a screenshot to user://shot.png and quits.
func _self_test() -> void:
	await get_tree().create_timer(0.5).timeout
	var r := get_viewport().get_visible_rect().size
	for pass_n in 3:
		var y := r.y * (0.35 + 0.12 * pass_n)
		var press := InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true; press.position = Vector2(r.x * 0.4, y)
		_unhandled_input(press)
		for s in 30:
			var mv := InputEventMouseMotion.new(); mv.position = Vector2(r.x * (0.4 + 0.2 * s / 30.0), y)
			last_ms -= 20      # pretend the mouse moved slowly
			_unhandled_input(mv)
			await get_tree().process_frame
		var rel := InputEventMouseButton.new(); rel.button_index = MOUSE_BUTTON_LEFT; rel.pressed = false; rel.position = Vector2(r.x * 0.6, y)
		_unhandled_input(rel)
	# put the pick back over the hoof so it shows in the picture
	_move(Vector2(r.x * 0.55, r.y * 0.5))
	await get_tree().create_timer(0.4).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("SHOT ", ProjectSettings.globalize_path("user://shot.png"), " clean=", hoof.clean_fraction(), " mud0=", hoof.mud0)
	get_tree().quit()
