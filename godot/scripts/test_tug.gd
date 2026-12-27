extends Node
## Self-test for the tweezers (milestone 3). Run with:  Godot --path godot -- --test-tug
## A find scraped bare stays put in the full game; a short tug and let go puts it back; a long
## tug pulls it out and pays. Then versions B (T key) and C (tray); a find never pulled is lost
## when the hoof is finished; and the demo's old pop.
## Also a stuck stone: it blocks the mud under it and takes a longer tug.
## Screenshots: user://tug_hover.png, tug_pull.png, tug_tray.png, tug_stone.png, tug_stone_grab.png

var main: Node
var fails := 0
var barn: Node3D

func _ready() -> void:
	await _wait(0.3)
	if is_instance_valid(main.intro): main.intro.skip()
	await _wait(0.5)
	Game.reset_run()
	Game.animals_met = {"Quarter Horse": 1}
	main.cover.fade(false)
	Game.enter_barn()
	await _wait(1.0)
	barn = main.world.get_child(0)
	var tw: Node = barn.tweezers
	barn._start_phase("pick")
	barn.stuck.clear()           # a stone may have come in at random; this test puts its own in

	# A: auto. A bare find waits; hovering it turns the pick into tweezers
	tw.set_look(0)
	var f := await _bare_find()
	await _wait(1.0)
	_check(f.exposed and not f.popped, "a find scraped bare stays put in the full game")
	var sp: Vector2 = barn.cam.unproject_position(f.mesh.global_position)
	_motion(sp + Vector2(200, 0))
	_check(not tw.model.visible, "away from it: the pick, no tweezers")
	_motion(sp)
	_check(tw.model.visible and not barn.pick.visible, "A: hovering it: tweezers in hand")
	await _wait(0.3)
	await _shot("hover")
	# a short tug, then let go: it settles back
	_press(sp, true)
	await _move(sp, sp + Vector2(60, -25), 10)
	_check(tw.pull > 0.3 and tw.pull < 0.8 and not f.popped, "a short tug: it holds (%.2f of the way)" % tw.pull)
	await _shot("pull")
	_press(sp + Vector2(60, -25), false)
	_check(not f.popped and f.mesh.position == f.base, "let go too soon: it settles back")
	# a long tug: out it comes, and you're paid
	var coins: int = Game.coins
	_press(sp, true)
	await _move(sp, sp + Vector2(130, -50), 16)
	_press(sp + Vector2(130, -50), false)
	_check(f.popped and Game.coins > coins, "a long tug pulls it free and pays ($%d)" % (Game.coins - coins))

	# B: the T key
	tw.set_look(1)
	f = await _bare_find()
	sp = barn.cam.unproject_position(f.mesh.global_position)
	_motion(sp)
	_check(not tw.model.visible, "B: hovering a find doesn't change the tool")
	tw.set_held(true)
	_motion(sp)
	_check(tw.model.visible, "B: after T, tweezers in hand")
	_press(sp, true)
	await _move(sp, sp + Vector2(0, -140), 16)
	_press(sp + Vector2(0, -140), false)
	_check(f.popped, "B: pulled out")

	# C: the tray
	tw.set_look(2)
	await _wait(0.2)
	_check(tw.tray.visible, "C: the tool tray shows")
	tw.tray_tweez.pressed.emit()
	_check(tw.held, "C: clicking Tweezers puts them in hand")
	f = await _bare_find()
	sp = barn.cam.unproject_position(f.mesh.global_position)
	_motion(sp)
	await _wait(0.3)
	await _shot("tray")
	tw.tray_pick.pressed.emit()
	_check(not tw.held, "C: clicking Pick puts the pick back")
	tw.set_look(0)

	# a stuck stone: the pick can't clean under it, it takes a longer tug, then the mud can go
	barn.stuck.place(true)
	var st: Dictionary = barn.stuck.items[0]
	var hoof: Node3D = barn.hoof
	var L0: int = hoof.layers[st.k]
	hoof.scrape_seg(st.ci - 8, st.cj, st.ci + 8, st.cj, 4.0, 9999)
	_check(hoof.layers[st.k] == L0, "the pick can't scrape under the stone")
	sp = barn.cam.unproject_position(st.mesh.global_position)
	_motion(sp + Vector2(260, 160))
	await _wait(3.0)             # let the last find and the notices clear
	await _shot("stone")
	_motion(sp)
	_check(tw.model.visible, "hovering the stone: tweezers in hand")
	await _wait(0.2)
	await _shot("stone_grab")
	_press(sp, true)
	await _move(sp, sp + Vector2(130, -10), 14)
	_check(not st.popped and tw.pull < 1.0, "a find's worth of tug isn't enough for a stone (%.2f)" % tw.pull)
	await _move(sp + Vector2(130, -10), sp + Vector2(190, -20), 8)
	_press(sp + Vector2(190, -20), false)
	_check(st.popped and not barn.stuck.any_left(), "a longer tug pulls the stone out")
	hoof.scrape_seg(st.ci - 8, st.cj, st.ci + 8, st.cj, 4.0, 10000)
	_check(hoof.layers[st.k] < L0, "then the mud under it can be scraped")
	await _wait(1.3)

	# a find left bare: still pullable while trimming and shoeing, lost once the hoof is finished
	f = await _bare_find()
	for i in 4:
		if barn.phase == "trim": break
		barn.next_phase()
		await _wait(0.1)
	sp = barn.cam.unproject_position(f.mesh.global_position)
	_motion(sp)
	_check(barn.phase == "trim" and tw.model.visible, "while trimming, hovering a bare find still gives the tweezers")
	_motion(sp + Vector2(250, 120))
	# ... and while shoeing, right up to the last nail (Liam, Dec 1)
	for i in 3:
		if barn.phase == "shoeOn": break
		barn.next_phase()
		await _wait(0.1)
	_motion(sp + Vector2(250, 120))
	_motion(sp)
	_check(barn.phase == "shoeOn" and tw.model.visible and not barn.phases.shoeOn.hammer.visible, "while shoeing, hovering a bare find gives the tweezers (hammer put away)")
	_motion(sp + Vector2(250, 120))
	for i in 4:
		if barn.done: break
		barn.next_phase()
		await _wait(0.1)
	_check(barn.done and f.get("lost", false) and not f.mesh.visible, "hoof finished without pulling it: the find is lost")


	await _showing_test()
	print("TUG TEST DONE, %d failed" % fails)
	get_tree().quit()

## Whatever you can see you can pull (a play-tester's bottle cap wouldn't come out, Dec 26): on 60 fresh
## hooves, clean round a find until it shows and yank it, fast; and lose the mouse button to a pause
func _showing_test() -> void:
	await _wait(3.0)          # the next hoof comes up by itself first
	Game.horse = 0
	var early := 0; var stuck_fast := 0; var showed := 0
	for n in 60:
		barn.new_hoof()
		barn.stuck.clear()
		barn.finds.bury(true)
		if barn.finds.buried.is_empty(): continue
		var f: Dictionary = barn.finds.buried[0]
		var hoof: Node3D = barn.hoof
		await get_tree().process_frame
		if f.mesh.visible: early += 1              # showing while the old shoe's still on, when nothing can be pulled
		barn._start_phase("pick")
		var ci: int = f.k % hoof.N; var cj: int = f.k / hoof.N
		for j in range(cj - 6, cj + 7):
			for i in range(ci - 6, ci + 7):
				var k: int = j * hoof.N + i
				if not hoof.inside[k] or hoof.layers[k] == 0: continue
				hoof.layers[k] = mini(hoof.layers[k], 1 if k == f.k else 0)       # bare, but for a crumb right under it
				if hoof.layers[k] == 0: hoof.mud -= 1
		await get_tree().process_frame
		if not f.mesh.visible: continue
		showed += 1
		var sp: Vector2 = barn.cam.unproject_position(f.mesh.global_position)
		_motion(sp); _press(sp, true)
		for q in 4: _motion(sp + Vector2(45, -10) * (q + 1))       # a quick yank, all in one go
		_press(sp + Vector2(180, -40), false)
		if not f.popped: stuck_fast += 1
	_check(showed > 40, "a find shows once it's nearly bare (%d of 60)" % showed)
	_check(stuck_fast == 0, "every find that shows comes out with a quick yank (%d didn't)" % stuck_fast)
	_check(early == 0, "none shows while the old shoe is still on (%d did)" % early)
	# the button let go while the game was paused
	barn.new_hoof(); barn.stuck.clear(); barn._start_phase("pick")
	var g := await _bare_find()
	var at: Vector2 = barn.cam.unproject_position(g.mesh.global_position)
	_press(at + Vector2(200, 0), true)
	Game.paused = true
	_press(at + Vector2(200, 0), false)
	Game.paused = false
	_motion(at)
	_check(barn.tweezers.model.visible, "the button let go during a pause: the tweezers still work")
	_press(at, true)
	_motion(at + Vector2(40, 0))
	Game.paused = true
	_press(at + Vector2(40, 0), false)
	Game.paused = false
	_check(barn.tweezers.grip == null, "... and a find let go during a pause isn't still held")

## Bury a find and scrape the mud off it (a shortcut): returns it
func _bare_find() -> Dictionary:
	barn.finds.bury(true)
	var f: Dictionary = barn.finds.buried[0]
	var hoof: Node3D = barn.hoof
	var ci: int = f.k % hoof.N; var cj: int = f.k / hoof.N
	for j in range(cj - 6, cj + 7):
		for i in range(ci - 6, ci + 7):
			var k: int = j * hoof.N + i
			if hoof.layers[k] > 0:
				hoof.layers[k] = 0; hoof.mud -= 1; hoof.vertex_look(k)
	hoof.mark_dirty()
	await _wait(0.2)
	return f

func _motion(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new(); mv.position = at
	barn._unhandled_input(mv)

func _press(at: Vector2, down: bool) -> void:
	var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = at
	barn._unhandled_input(b)

func _move(a: Vector2, b: Vector2, steps: int) -> void:
	for s in steps + 1:
		_motion(a.lerp(b, float(s) / steps))
		await get_tree().process_frame

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := "user://tug_%s.png" % name
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))
