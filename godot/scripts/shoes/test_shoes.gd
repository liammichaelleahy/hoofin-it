extends Node
## Self-test for the shoe and trim phases. It plays two hooves by itself, saving screenshots:
##   hoof 1: peel the old shoe, (skip the pick and rag), trim with the starter nippers,
##           nail on the new shoe with the Farrier's hammer.
##   hoof 2: peel with the Wide nippers (blue grips), then the electric trimmer and the power nailer.
## Run with:  Godot --path godot -- --scene=shoes/test_shoes
## Screenshots go to user://shoes_*.png, and it quits when done.

var barn: Node3D

func _ready() -> void:
	barn = $Barn
	await _wait(0.8)
	await _hoof("1")
	print("FOOT AFTER HOOF 1 ", "PASS" if Game.foot == 1 else "FAIL", " foot=", Game.foot)
	Game.tools.trim = 1
	Game.tools.hammer = 2
	await _wait(2.0)              # the barn pays out and brings the next hoof
	await _hoof("2")
	await _wait(1.6)
	# the bell rang during hoof 2: the shift ends, and tomorrow starts on the next foot
	print("BELL AFTER HOOF ", "PASS" if Game.foot == 2 and Game.hooves == 2 and Game.shift_done else "FAIL",
		" foot=", Game.foot, " hooves=", Game.hooves, " shift_done=", Game.shift_done)
	print("RUN hooves_total=", Game.hooves_total, " animals_met=", Game.animals_met, " finds_found=", Game.finds_found)
	print("RUN COUNTERS ", "PASS" if Game.hooves_total == 2 and Game.animals_met.get(Game.ANIMALS[0].breed, 0) == 2 else "FAIL")
	print("SHOES TEST DONE coins=", Game.coins, " hooves=", Game.hooves)
	get_tree().quit()


func _hoof(tag: String) -> void:
	var so: Node3D = barn.phases.shoeOff
	print("hoof ", tag, " phase=", barn.phase, " shoe=", so.shoe != null)
	# --- peel the old shoe, from the left heel on hoof 1 and the right heel on hoof 2 ---
	var pts: PackedVector3Array = so.shoe.pts
	var L := pts.size()
	var order := range(L) if tag == "1" else range(L - 1, -1, -1)
	_move(_scr(so.shoe, pts[order[0]]) + Vector2(30, 10))
	await _wait(0.3)
	if tag == "1": await _shot("old_shoe")
	_press(_scr(so.shoe, pts[order[0]]))
	for k in range(1, order.size()):
		if so.shoe == null: break
		_move(_scr(so.shoe, pts[order[k]]))
		await get_tree().process_frame
		if k == L / 2:
			await _wait(0.1)
			await _shot("peel" if tag == "1" else "peel_wide")
	_release(Vector2.ZERO)
	print("peeled: shoe gone=", so.shoe == null, " phase=", barn.phase)
	if tag == "1":
		# the old shoe flying into the bucket (the flight takes 0.85 s)
		await _wait(0.4)
		await _shot("shoe_fly")
		await _wait(0.38)
		await _shot("shoe_land")
	else:
		await _wait(0.6)
	# --- skip the pick and the rag ---
	for i in 10:
		if barn.phase == "trim": break
		if barn.phase in ["pick", "wipe"]: barn.next_phase()
		await _wait(0.1)
	_clear_mud()
	if tag == "2": Game.tools.trim = 2     # the electric trimmer, bought "mid-hoof"
	print("phase=", barn.phase)
	# --- trim ---
	var tr: Node3D = barn.phases.trim
	var rim: Node3D = tr.rim
	var hoof: Node3D = barn.hoof
	_move(_scr(hoof, Vector3(rim.mid[20].x, rim.mid[20].y, hoof.z0 + 0.02)))
	await _wait(0.3)
	await _shot("trim_start" if tag == "1" else "electric_start")
	if tag == "1":
		# nippers: click along the wall, stopping partway to let the leftovers glow
		var n := 0
		while barn.phase == "trim" and n < rim.M * 3:
			var q: int = n % rim.M
			if rim.needs_cut(q):
				var at := _scr(hoof, Vector3(rim.mid[q].x, rim.mid[q].y, hoof.z0 + 0.02))
				_move(at); _press(at); _release(at)
				await _wait(0.05)
				if absf(rim.even() - 0.6) < 0.03 and not rim.has_meta("glow_shot"):
					rim.set_meta("glow_shot", true)
					await _wait(3.7)
					while 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 5.0) < 0.93: await get_tree().process_frame
					await _shot("trim_glow")
			n += 3
	else:
		# electric trimmer: hold and glide round the wall
		var start := _scr(hoof, Vector3(rim.mid[0].x, rim.mid[0].y, hoof.z0 + 0.02))
		_move(start); _press(start)
		for lap in 2:
			for q in rim.M:
				if barn.phase != "trim": break
				_move(_scr(hoof, Vector3(rim.mid[q].x, rim.mid[q].y, hoof.z0 + 0.02)))
				await get_tree().process_frame
				if lap == 0 and q == 70:
					await _shot("electric")
		_release(start)
	print("trim done, phase=", barn.phase)
	if tag == "2": Game.shift_over = true      # the bell rings mid-hoof (no clock in this test scene)
	# --- nail on the new shoe ---
	await _wait(0.8)
	var on: Node3D = barn.phases.shoeOn
	if tag == "1": await _shot("new_shoe")
	var count := 0
	for s in on.spots.duplicate():
		var at := _scr(on.shoe, s.p)
		_move(at)
		for h in Game.tool_tier("hammer").hits:
			await _wait(0.12)
			_press(at); _release(at)
		count += 1
		if count == 4:
			await _wait(0.06)
			await _shot("hammer" if tag == "1" else "nailer")
	await _wait(0.5)
	print("nails done, done=", barn.done)


# ---------- helpers ----------

func _scr(node: Node3D, local: Vector3) -> Vector2:
	return barn.cam.unproject_position(node.to_global(local))

func _press(at: Vector2) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = at
	barn._unhandled_input(e)

func _release(at: Vector2) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = false; e.position = at
	barn._unhandled_input(e)

func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.position = at
	barn._unhandled_input(e)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

## Wipe the mud off so the trim pictures show a clean sole (test only)
func _clear_mud() -> void:
	var hoof: Node3D = barn.hoof
	if not ("layers" in hoof) or not hoof.has_method("_look"): return
	var L: PackedByteArray = hoof.layers
	L.fill(0)
	hoof.layers = L
	for k in L.size(): hoof._look(k)
	hoof._dirty = true

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://shoes_%s.png" % name
	img.save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))
