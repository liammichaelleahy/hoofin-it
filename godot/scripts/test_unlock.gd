extends Node
## Self-test for the arrival moment. Run with:  Godot --path godot -- --test-unlock
## Screenshots each look to user://unlock_*.png, prints PASS/FAIL lines, then quits.

var main: Node
var fails := 0
var arrivals := []

func _ready() -> void:
	Game.animal_arrived.connect(func(i, _at): arrivals.append(i))
	await _wait(0.3)
	if is_instance_valid(main.intro): main.intro.skip()
	await _wait(0.5)

	# the very first horse of a run: no sunburst
	Game.reset_run(); Game.set_mode("full")
	main.cover.fade(false)
	Game.enter_barn()
	await _wait(1.2)
	_check(arrivals.is_empty(), "the first horse gets no sunburst")

	# 6 hooves in, the pony comes in for the first time: the real trigger
	main.to_main_menu(false)
	await _wait(0.3)
	Game.set_mode("full")
	var pony: int = Game.animal_index("pony")
	Game.hooves_total = 6
	Game.animals_met = {"Quarter Horse": 6}
	Game.horse = pony
	main.cover.fade(false)
	main.unlock.look = 0
	Game.enter_barn()
	await _wait(0.2)
	_check(arrivals == [pony], "the pony's first hoof triggers it (%s)" % str(arrivals))
	await _wait(0.6)
	_check(Game.paused, "look A stops the clock")
	await _shot("A")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT; click.pressed = true
	main.unlock._gui_input(click)
	await _wait(0.8)
	_check(not Game.paused and not main.unlock.visible, "a click closes A and the clock runs again")

	# looks B and C on the same animal
	var barn: Node = main.world.get_child(0)
	var at: Vector3 = barn.hoof.get_parent().to_global(Vector3.ZERO)
	for k in [1, 2]:
		main.unlock.look = k
		main.unlock.show_arrival(pony, at)
		await _wait(0.8)
		_check(not Game.paused, "look %s doesn't stop the clock" % "ABC"[k])
		await _shot("ABC"[k])
		await _wait(4.0)
		_check(not main.unlock.visible, "look %s fades by itself" % "ABC"[k])
	main.unlock.look = 2      # back to C, the chosen look

	# the demo never shows it
	arrivals.clear()
	main.to_main_menu(false)
	await _wait(0.3)
	Game.set_mode("demo")
	Game.horse = 1
	main.cover.fade(false)
	Game.enter_barn()
	await _wait(0.8)
	_check(arrivals.is_empty(), "the demo gets no sunburst")

	print("UNLOCK TEST DONE, %d failed" % fails)
	get_tree().quit()

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "user://unlock_%s.png" % name
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))
