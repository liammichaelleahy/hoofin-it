extends Node
## The front end's self-test: plays through intro -> title -> barn HUD -> tool shed -> pause menu
## -> the bell -> Evening card -> kitchen -> Morning card -> day 2 -> the ending, saving a
## screenshot of each screen to user://ui_*.png, then quits.
## Run with:  Godot --path godot -- --test-ui
## (Main adds this node when it sees --test-ui.)

var main: Node


func _ready() -> void:
	_run.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var mode := "light_" if "--light" in OS.get_cmdline_user_args() else ""
	var path := "user://ui_%s%s.png" % [mode, name]
	img.save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))

func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)

func _press(b: Button, what: String) -> void:
	_check(b != null, "button: " + what)
	if b: b.pressed.emit()

func _run() -> void:
	var hud = main.hud
	# the intro: the buoy coming up, then the name
	await _wait(1.25)
	await _shot("intro_rise")
	await _wait(2.6)
	await _shot("intro_name")
	main.intro.skip()
	await _wait(0.7)
	await _shot("title")
	# the title's button looks being tried (keys 1, 2, 3)
	for k in main.cover.TITLE_LOOKS.size():
		main.cover.title_look = k
		main.cover.show_title()
		await _wait(0.1)
		await _shot("title_look_" + "ABC"[k])
	main.cover.title_look = 2      # C, the chosen look
	main.cover.show_title()
	if "--light" in OS.get_cmdline_user_args():
		# light mode: just the intro and the title
		print("UI TEST DONE")
		get_tree().quit()
		return

	# name the shop and start
	main.cover.name_field.text = "  Moonpie   Dairy "
	_press(_title_btn("Start"), "Start")
	await _wait(1.0)
	_check(Game.mode == "full" and Game.shift_len == 540.0, "Start runs the full game")
	# run-wide counters: two rings pulled out count on today's list and the run's tally
	Game.count_find("ring"); Game.count_find("ring")
	_check(Game.finds_found.get("ring", 0) == 2 and Game.finds_today.count("ring") == 2, "finds counted for the run")
	_check(Game.animals_met.has(Game.ANIMALS[0].breed), "first horse met")
	_check(Game.brand == "Moonpie Dairy", "shop name tidied: '%s'" % Game.brand)
	_check(Game.scene == "barn", "in the barn")
	# pretend the barn is busy: a find, money floating up, a meter
	Game.toast.emit("ring")
	var cam := get_viewport().get_camera_3d()
	var at: Vector3 = cam.global_position + cam.global_transform.basis.z * -1.9 if cam else Vector3.ZERO
	Game.float_text.emit("+$12 · neat trim", at, "gold")
	Game.float_text.emit("Easy!", at + Vector3(0.3, -0.2, 0), "bad")
	Game.meter.emit("Buttercup · Quarter Horse · front left", "Clean", 0.42)
	await _wait(0.45)
	await _shot("barn")
	var t0 := Game.clock
	await _wait(0.5)
	_check(Game.clock > t0, "clock ticks in the barn (%.2f -> %.2f)" % [t0, Game.clock])

	# the tool shed: the clock stops; buy the wide pick
	Game.coins = 400
	Game.changed.emit()
	_press(hud.action_button("Tool shed"), "Tool shed")
	await _wait(0.2)
	var t1 := Game.clock
	await _wait(0.4)
	_check(Game.clock == t1, "clock stopped in the tool shed")
	await _shot("shed")
	_press(main.shed.buy_button("pick"), "buy pick")
	await _wait(0.2)
	_check(Game.tools.pick == 1 and Game.coins == 400 - Game.TOOLS.pick.tiers[1].price, "bought the wide pick ($%d left)" % Game.coins)
	await _shot("shed_bought")
	Game.close_tool_shed()

	# the pause menu, and its are-you-sure step
	main.open_pause()
	await _wait(0.2)
	_check(Game.paused, "paused")
	await _shot("pause")
	# fullscreen and back (the Mac slides the window, so give it time)
	var small := DisplayServer.window_get_size()
	_press(main.pause.full_btn, "Fullscreen")
	await _wait(1.5)
	var big := DisplayServer.window_get_size()
	_check(Game.is_fullscreen() and big.y > small.y, "fullscreen: %s -> %s" % [small, big])
	_check(main.pause.full_btn.text == "Fullscreen on", "button says " + main.pause.full_btn.text)
	_check(is_equal_approx(get_window().content_scale_factor, maxf(1.0, big.y / 720.0)), "text and cards grew (x%.2f)" % get_window().content_scale_factor)
	await _shot("pause_fullscreen")
	_press(main.pause.full_btn, "Fullscreen again")
	await _wait(1.5)
	_check(not Game.is_fullscreen() and main.pause.full_btn.text == "Fullscreen off", "back to a window: %s" % DisplayServer.window_get_size())
	main.pause._ask_leave()
	await _wait(0.1)
	await _shot("pause_confirm")
	main.pause.close()
	_check(not Game.paused, "unpaused")

	# the bell: mid-hoof, so "Last hoof"
	Game.clock = Game.shift_len - 0.3
	await _wait(0.8)
	for i in 42:                   # a slow frame rate (a hidden window) can take longer
		if Game.shift_over: break
		await _wait(0.1)
	_check(Game.shift_over, "the bell rang (clock %.1f of %.0f, paused %s, scene %s, shed %s)" % [Game.clock, Game.shift_len, Game.paused, Game.scene, Game.shed_open])
	await _shot("bell")
	# ... then the barn finishes the hoof: Head home glows
	Game.end_shift()
	await _wait(0.5)
	await _shot("shift_over")

	# head home: the Evening card, then the kitchen
	_press(hud.action_button("Head home"), "Head home")
	await _wait(0.75)
	await _shot("evening")
	await _wait(1.6)
	_check(Game.scene == "kitchen", "in the kitchen")
	await _shot("kitchen")

	# to bed: the Morning card, then day 2 in the barn
	Game.go_to_bed()
	await _wait(0.65)
	await _shot("morning")
	await _wait(1.4)
	_check(Game.day == 2 and Game.scene == "barn" and Game.clock < 2.0, "day 2 in the barn")
	await _shot("day2")

	# enough saved: home offers the shop, which starts the ending
	Game.coins = Game.SHOP_GOAL
	Game.changed.emit()
	Game.go_home()
	await _wait(2.4)
	var acts: Array = Game.night_actions()
	_check(acts[0].label == "Open Moonpie Dairy", "the shop is offered: " + acts[0].label)
	await _shot("kitchen_rich")
	Game.start_ending()
	await _wait(0.7)
	await _shot("opening_day")
	await _wait(5.5)
	# the real ending waits for you to serve the cone; skip straight to its last card
	var end_scene: Node = main.world.get_child(0) if main.world.get_child_count() > 0 else null
	if end_scene and end_scene.has_method("_end_card"): end_scene._end_card()
	else: Game.show_end_card()
	await _wait(0.8)
	await _shot("end_card")

	# Play again: a fresh run, with the intro first (demo: reload)
	var again: Button = main.cover.column.get_child(3)
	_press(again, "Play again")
	await _wait(0.3)
	_check(is_instance_valid(main.intro) and Game.scene == "cover" and Game.coins == 40 and Game.day == 1, "fresh run with the intro")
	_check(Game.hooves_total == 0 and Game.animals_met.is_empty() and Game.finds_found.is_empty(), "fresh run: run counters cleared")
	main.intro.skip()
	await _wait(0.7)
	# the title's Kitchen button: straight to the evening with $260
	_press(_title_btn("Kitchen"), "Kitchen")
	await _wait(0.8)
	_check(Game.scene == "kitchen" and Game.coins == 260, "Kitchen button: in the kitchen with $260")
	# Main menu from the pause menu: back to the title, no intro, fresh run
	main.open_pause()
	main.pause._ask_leave()
	_press(main.pause.leave_btn, "Go to main menu")
	await _wait(0.3)
	_check(not is_instance_valid(main.intro) and Game.scene == "cover" and Game.coins == 40 and not Game.paused, "main menu: fresh run, no intro")
	# the title's Play demo button: today's version on the demo's numbers
	_press(_title_btn("PlayDemo"), "Play demo")
	await _wait(1.0)
	_check(Game.scene == "barn" and Game.mode == "demo" and Game.shift_len == 240.0, "Play demo runs the demo")
	main.open_pause()
	main.pause._ask_leave()
	_check(main.pause.leave_line.text == "Leave? This run isn't saved.", "demo: leave line says it isn't saved")
	_press(main.pause.leave_btn, "Go to main menu")
	await _wait(0.3)
	# the title's Ending button: opening day with the money saved
	_press(_title_btn("Ending"), "Ending")
	await _wait(2.6)
	_check(Game.scene == "ending" and Game.coins == Game.SHOP_GOAL and Game.ending, "Ending button: opening day")
	print("UI TEST DONE")
	get_tree().quit()

## A title button by its name ("Start", "PlayDemo", "Kitchen", "Ending")
func _title_btn(n: String) -> Button:
	return main.cover.column.find_child(n, true, false)
