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
	await Game.drawn()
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
	_check(Game.scene == "barn", "Start goes to the barn")
	# run-wide counters: two rings pulled out count on today's list and the run's tally
	Game.count_find("ring"); Game.count_find("ring")
	_check(Game.finds_found.get("ring", 0) == 2 and Game.finds_today.count("ring") == 2, "finds counted for the run")
	_check(Game.animals_met.has(Game.ANIMALS[0].breed), "first horse met")
	_check(Game.brand == "Moonpie Dairy", "shop name tidied: '%s'" % Game.brand)
	_check(Game.scene == "barn", "in the barn")
	# pretend the barn is busy: a find, money floating up
	Game.toast.emit("ring")
	var cam := get_viewport().get_camera_3d()
	var at: Vector3 = cam.global_position + cam.global_transform.basis.z * -1.9 if cam else Vector3.ZERO
	Game.float_text.emit("+$12 · neat trim", at, "gold")
	Game.float_text.emit("Easy!", at + Vector3(0.3, -0.2, 0), "bad")
	await _wait(0.45)
	await _shot("barn")
	# Head home waits for the day's goal (Liam, Dec 5)
	_check(Game.day_goal == Game.rules.DAY_GOALS[0], "today's goal is $%d" % Game.day_goal)
	_check(hud.action_button("Head home") == null, "no Head home before the goal")

	# the level card, bottom left (Liam, Dec 9): three hooves on an animal take it to Lv 2, +10% pay
	var breed: String = Game.animal().breed
	_check(hud.level_card.visible and hud.level_name.text == breed and hud.level_v.text == "Lv 1",
		"level card: %s %s" % [hud.level_name.text, hud.level_v.text])
	var met_before: int = Game.animals_met.get(breed, 0)
	Game.animals_met[breed] = 0
	var ups := []
	var on_up := func(b, lv): ups.append([b, lv])
	Game.leveled.connect(on_up)
	Game.count_hoof(breed); Game.count_hoof(breed)
	await _wait(0.4)
	await _shot("level_bar")
	Game.count_hoof(breed)
	await _wait(0.45)
	await _shot("level_up")
	await _wait(0.8)
	_check(ups == [[breed, 1]] and hud.level_v.text == "Lv 2", "3 hooves: levelled up (%s, card %s)" % [str(ups), hud.level_v.text])
	var more: float = Game.rules.HORSE_LEVEL_PAY if Game.is_horse(breed) else Game.rules.LEVEL_PAY
	_check(is_equal_approx(Game.level_pay(breed), 1.0 + more), "level 2 pays more (x%.2f)" % Game.level_pay(breed))
	Game.count_hoof(breed); Game.count_hoof(breed); Game.count_hoof(breed)
	_check(Game.level(breed) == 1, "4 more needed for the next: still Lv 2 after 6 hooves")
	Game.count_hoof(breed)
	_check(Game.level(breed) == 2, "7 hooves: Lv 3")
	Game.leveled.disconnect(on_up)
	Game.animals_met[breed] = met_before

	# day 1 has no tool shed (nothing you could buy yet); from day 2 it's there, glowing until the first visit (Dec 26)
	_check(hud.action_button("Tool shed") == null, "day 1: no Tool shed button")
	Game.day = 2
	Game.offer_home(false)
	await _wait(0.1)
	_check(hud.action_button("Tool shed") != null and hud.pulse_buttons.size() == 1, "day 2: the Tool shed button glows")
	Game.shed_sign = "dot"            # (the other signs are tried further on)
	# the dot on the Tool shed button: only when you can afford something there (Liam, Dec 9)
	var dot: Control = hud.action_button("Tool shed").find_child("ShedDot", true, false)
	Game.coins = 0
	Game.changed.emit()
	_check(dot != null and not dot.visible, "no dot on Tool shed with $0")
	Game.coins = 400
	Game.changed.emit()
	await _wait(0.2)
	_check(dot != null and dot.visible, "a dot on Tool shed when a tool is affordable")
	Game.shed_sign = "banner"
	await _shot("shed_dot")

	# the tool shed: buy the wide pick
	_press(hud.action_button("Tool shed"), "Tool shed")
	await _wait(0.6)
	_check(main.shed.lesson == 1 and main.shed.guide.visible and "loop knife" in main.shed.guide_line.text, "the first visit: Hollis shows you round (%s)" % main.shed.guide_line.text)
	await _shot("shed")
	_press(main.shed.buy_button("pick"), "buy pick")
	await _wait(0.2)
	_check(Game.tools.pick == 1 and Game.coins == 400 - Game.TOOLS.pick.tiers[1].price, "bought the wide pick ($%d left)" % Game.coins)
	_check(main.shed.lesson == 2 and "goal" in main.shed.guide_line.text and Game.taught.has("shed"), "then that spending doesn't touch the goal (%s)" % main.shed.guide_line.text)
	await _shot("shed_bought")
	Game.close_tool_shed()
	await _wait(0.2)
	_check(hud.pulse_buttons.is_empty(), "and the button stops glowing")
	Game.open_tool_shed()
	_check(main.shed.lesson == 0 and not main.shed.guide.visible, "the second visit: just the shed")
	Game.close_tool_shed()
	Game.day = 1
	Game.offer_home(false)
	await _wait(0.1)

	# the pause menu, and its are-you-sure step
	main.open_pause()
	await _wait(0.2)
	_check(Game.paused, "paused")
	await _shot("pause")
	# fullscreen and back (the Mac slides the window, so give it time)
	var small := DisplayServer.window_get_size()
	_press(main.pause.full_btn, "Fullscreen")
	for i in 12:
		await _wait(0.5)
		if DisplayServer.window_get_size().y > small.y: break
	var big := DisplayServer.window_get_size()
	_check(Game.is_fullscreen() and big.y > small.y, "fullscreen: %s -> %s" % [small, big])
	_check(main.pause.full_btn.text == "Fullscreen on", "button says " + main.pause.full_btn.text)
	_check(is_equal_approx(get_window().content_scale_factor, main.ui_scale(big.y)), "text and cards grew (x%.2f)" % get_window().content_scale_factor)
	await _shot("pause_fullscreen")
	await _wait(1.5)           # a Mac ignores a second switch while the window's still sliding
	_press(main.pause.full_btn, "Fullscreen again")
	await _wait(1.5)
	_check(not Game.is_fullscreen() and main.pause.full_btn.text == "Fullscreen off", "back to a window: %s" % DisplayServer.window_get_size())
	main.pause._ask_leave()
	await _wait(0.1)
	await _shot("pause_confirm")
	main.pause.close()
	_check(not Game.paused, "unpaused")

	# day 1's goal (Liam, Dec 26): no Head home; the hoof you're on is the last, then the game takes you home
	Game.add_coins(Game.day_goal - Game.today)
	await _wait(0.5)
	_check(Game.goal_reached() and hud.action_button("Head home") == null and Game.scene == "barn", "day 1's goal: no Head home, and you finish the hoof")
	await _shot("goal_day1")
	main.world.get_child(0).finish_hoof()
	Game.open_tool_shed()
	await _wait(2.2)
	_check(Game.scene == "barn", "it waits while the tool shed is open")
	Game.close_tool_shed()
	# Hollis says the day's over, and waits for you (Liam, Dec 31)
	await _wait(1.6)
	_check(Game.talking and main.day_talk.visible and Game.scene == "barn", "Hollis says the day's over")
	main.day_talk._advance()
	await _wait(0.2)
	await _shot("day_over")
	var line_up: int = main.day_talk.i          # (his first, or the second if he'd just finished typing)
	await _wait(2.5)
	_check(Game.talking and main.day_talk.i == line_up and Game.scene == "barn", "he waits till you go on")
	var enter := InputEventKey.new(); enter.keycode = KEY_ENTER; enter.pressed = true
	for n in Game.rules.DAY_OVER[0].size() * 2 - 1 - line_up * 2:      # (each line: once to finish it, once to go on)
		Input.parse_input_event(enter.duplicate())
		await _wait(0.1)
	var darkest := 0.0
	for i in 60:
		await _wait(0.02)
		darkest = maxf(darkest, main.fader.color.a)
	_check(darkest > 0.9 and not main.cover.visible, "a fade to black, no card (%.2f)" % darkest)
	await _wait(1.4)
	_check(Game.scene == "kitchen" and Game.day == 1 and Game.mix_points == 0, "home to the first pint by itself, no mix-in points")
	_check(not Game.talking and not Game.paused and hud.hint_target == 0.0, "no tip over the freezer, and nothing's still stopped")
	await _shot("kitchen")

	# to bed: a plain fade, then day 2 in the barn
	Game.go_to_bed()
	await _wait(2.0)
	_check(Game.day == 2 and Game.scene == "barn" and Game.today == 0 and Game.day_goal == Game.rules.DAY_GOALS[1], "day 2 in the barn, a new goal ($%d)" % Game.day_goal)
	await _shot("day2")
	# the ways the barn says there's a tool to buy (Liam, Jan 1)
	Game.add_coins(150)
	for look in Game.SHED_SIGNS:
		Game.shed_sign = look
		hud.retell()
		await _wait(1.9)
		_check(hud.shed_banner.visible == (look == "banner") and hud.shed_tag.visible == (look == "tag")
			and hud.shed_dot.visible == (look == "dot") and hud.shed_glow.visible == (look in ["glow", "banner"]), "a tool to buy, as a %s" % look)
		await _shot("sign_" + look)
	Game.shed_sign = "banner"
	# day 2 ends by itself too (Liam, Jan 1)
	Game.add_coins(Game.day_goal - Game.today)
	await _wait(0.5)
	_check(hud.action_button("Head home") == null, "day 2's goal: no Head home")
	main.world.get_child(0).finish_hoof()
	await _wait(2.6)
	_check(Game.talking and main.day_talk.lines == Game.rules.DAY_OVER[1], "Hollis ends day 2")
	for n in Game.rules.DAY_OVER[1].size() * 2:
		main.day_talk._advance()
		await _wait(0.1)
	await _wait(2.4)
	_check(Game.scene == "kitchen" and Game.mix_points == 3, "in the kitchen on day 2, with 3 points for mix-ins")

	# however much you've saved, home only offers bed: the gods' reward pays for the shop
	Game.coins = 9000
	Game.changed.emit()
	var acts: Array = Game.night_actions()
	_check(acts.size() == 1 and acts[0].label == "Sleep · Start day 3", "home offers bed: " + acts[0].label)
	await _shot("kitchen_rich")
	# every later day: Head home appears, glowing, and you go when you like
	Game.go_to_bed()
	await _wait(2.0)
	Game.add_coins(Game.day_goal - Game.today)
	await _wait(0.5)
	_check(Game.day == 3 and hud.action_button("Head home") != null, "day 3's goal: Head home appears")
	await _shot("goal_reached")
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
	var again: Button = main.cover.column.find_child("Playagain", true, false)
	_press(again, "Play again")
	await _wait(0.3)
	_check(is_instance_valid(main.intro) and Game.scene == "cover" and Game.coins == Game.rules.START_COINS and Game.day == 1, "fresh run with the intro")
	_check(Game.hooves_total == 0 and Game.animals_met.is_empty() and Game.finds_found.is_empty(), "fresh run: run counters cleared")
	main.intro.skip()
	await _wait(0.7)
	# the title's Kitchen button: straight to the evening
	_press(_title_btn("Kitchen"), "Kitchen")
	await _wait(0.8)
	_check(Game.scene == "kitchen" and Game.practice, "Kitchen button: in the kitchen, on a run that never saves")
	# Main menu from the pause menu: back to the title, no intro, fresh run
	main.open_pause()
	main.pause._ask_leave()
	_press(main.pause.leave_btn, "Go to main menu")
	await _wait(0.3)
	_check(not is_instance_valid(main.intro) and Game.scene == "cover" and Game.coins == Game.rules.START_COINS and not Game.practice and not Game.paused, "main menu: fresh run, no intro")
	_check(_title_btn("PlayDemo") == null, "no Play demo button")
	# the title's Ending button: opening day
	_press(_title_btn("Ending"), "Ending")
	await _wait(2.6)
	_check(Game.scene == "ending" and Game.practice and Game.ending, "Ending button: opening day")
	print("UI TEST DONE")
	get_tree().quit()

## A title button by its name ("Start", "Kitchen", "Ending")
func _title_btn(n: String) -> Button:
	return main.cover.column.find_child(n, true, false)
