extends Node
## Self-test for saving and loading. Run with:  Godot --path godot -- --test-save
## It writes to user://save_test.json (never your real save), prints PASS/FAIL lines,
## saves screenshots of the title's Continue looks to user://save_*.png, then quits.

var main: Node
var fails := 0

func _ready() -> void:
	await _wait(0.3)
	if is_instance_valid(main.intro): main.intro.skip()
	await _wait(0.7)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	_check(not Game.has_save(), "no save to start with")

	# --- a full-game run partway through, then bed: the next morning saves ---
	Game.reset_run()
	Game.brand = "Test Barn"; Game.coins = 777; Game.day = 3; Game.flavor = 2
	Game.horse = 1
	Game.tools.pick = 2; Game.tools.hammer = 1
	Game.hooves_total = 9
	Game.animals_met = {"Quarter Horse": 8, "Pony": 1}
	Game.finds_found = {"ring": 1, "nail": 3}
	Game.scene = "kitchen"
	Game.go_to_bed()
	await _wait(2.0)
	_check(Game.scene == "barn" and Game.day == 4, "slept: day 4 in the barn")
	_check(Game.has_save(), "the morning saved")
	# partway through the day: a hoof done saves today's earnings too (the barn calls autosave)
	Game.today = 55; Game.hooves = 3
	Game.autosave()
	var want := _snapshot()

	# --- wipe the run, then load it back ---
	main.to_main_menu(false)
	await _wait(0.3)
	_check(Game.coins == Game.rules.START_COINS and Game.hooves_total == 0, "main menu wiped the run")
	_check(Game.load_game(), "loaded")
	var got := _snapshot()
	for k in want:
		_check(got[k] == want[k], "%s comes back (%s)" % [k, str(got[k])])

	# --- the title shows Continue, in both looks ---
	main.to_main_menu(false)
	await _wait(0.3)
	for look in main.cover.CONTINUE_LOOKS.size():
		main.cover.continue_look = look
		main.cover.show_title()
		await _wait(0.15)
		_check(main.cover.column.find_child("Continue", true, false) != null, "Continue on the title (look %d)" % (look + 4))
		await _shot("title_continue_%d" % (look + 4))
	main.cover.continue_look = 0
	main.cover.show_title()
	await _wait(0.1)

	# --- Continue: a plain fade to black (Liam, Dec 5: no Morning card), then the saved day in the barn ---
	var cont: Button = main.cover.column.find_child("Continue", true, false)
	cont.pressed.emit()
	await _wait(0.6)
	_check(main.fader.color.a > 0.9, "Continue fades to black (%.2f)" % main.fader.color.a)
	await _wait(1.6)
	await _shot("continue_barn")
	_check(main.fader.color.a == 0.0 and not main.cover.visible, "then fades back in, no card left over")
	_check(Game.scene == "barn" and Game.day == 4 and Game.coins == 777 and Game.brand == "Test Barn", "Continue: back in the barn on day 4")
	main.open_pause()
	main.pause._ask_leave()
	await _wait(0.2)
	_check(main.pause.leave_line.text == "Leave? You'll go back to this morning's save.", "leave line mentions this morning's save")
	await _shot("pause_leave_full")
	main.pause.close()

	# --- New game with a save asks first; Keep my save brings the title back ---
	main.hud.modulate.a = 0.0          # as the golden nail's moment leaves it on the way to Olympus
	main.to_main_menu(false)
	_check(main.hud.modulate.a == 1.0, "a new run gets its money and level cards back")
	await _wait(0.3)
	var ng: Button = main.cover.column.find_child("Start", true, false)
	_check(ng != null and ng.text == "New game", "with a save, Start reads New game")
	_check(main.cover.name_field == null, "with a save: no name box on the title")
	ng.pressed.emit()
	await _wait(0.2)
	_check(main.cover.column.find_child("NewGameAsk", true, false) != null and Game.scene == "cover", "New game asks first")
	_check(main.cover.name_field != null, "New game asks for the shop's name")
	await _shot("new_game_ask")
	main.cover.column.find_child("KeepSave", true, false).pressed.emit()
	await _wait(0.2)
	_check(main.cover.column.find_child("Continue", true, false) != null and Game.read_save().get("brand") == "Test Barn", "Keep my save: title back, save kept")
	# ... and Start over really starts over (day 1 replaces the save)
	main.cover.column.find_child("Start", true, false).pressed.emit()
	await _wait(0.2)
	main.cover.name_field.text = " Moonpie  Dairy "
	main.cover.column.find_child("StartOver", true, false).pressed.emit()
	await _wait(1.0)
	_check(Game.brand == "Moonpie Dairy", "Start over takes the new name: '%s'" % Game.brand)
	_check(Game.scene == "barn" and Game.day == 1 and int(Game.read_save().get("day", 0)) == 1, "Start over: a fresh run on day 1, saved")

	# --- the title's Kitchen test button never touches the save, even after a night's sleep ---
	main.to_main_menu(false)
	await _wait(0.3)
	main.cover.column.find_child("Kitchen", true, false).pressed.emit()
	await _wait(0.8)
	Game.go_to_bed()
	await _wait(2.0)
	_check(Game.scene == "barn" and Game.day == 2 and int(Game.read_save().get("day", 0)) == 1, "a run from the Kitchen test button doesn't touch the save")
	main.open_pause()
	main.pause._ask_leave()
	_check(main.pause.leave_line.text == "Leave? This run isn't saved.", "and its leave line says so")
	main.pause.close()

	# --- day 1's goal already earned: Continue goes home to the pint, not back to work (Dec 26) ---
	main.to_main_menu(false)
	Game.today = Game.rules.DAY_GOALS[0]; Game.coins = Game.today
	Game.autosave()
	main.to_main_menu(false)
	Game.continue_game()
	await _wait(2.0)
	_check(Game.scene == "kitchen" and Game.day == 1 and Game.plain_night(), "day 1 done: Continue goes home to the first pint")

	# --- a save from before the short day 1 (version 1): its day moves back by one ---
	var old := FileAccess.open(Game.save_path, FileAccess.WRITE)
	old.store_string(JSON.stringify({"version": 1, "day": 3, "coins": 900, "today": 120, "hooves": 4, "brand": "Old Barn", "animal": "bison",
		"tools": {"pick": 1, "trim": 0, "hammer": 2}, "mix": {"swirl": 2, "crunch": 3, "special": 1}, "mix_points": 0, "pint_day": 2,
		"hooves_total": 60, "animals_met": {"Bison": 2}, "finds_found": {}}))
	old.close()
	main.to_main_menu(false)
	_check(Game.load_game() and Game.day == 4 and Game.pint_day == 3 and Game.animal().id == "bison" and Game.tools.hammer == 2 and Game.act() == 2,
		"an older save on day 3 comes back as day 4, with its animals and tools")
	Game.autosave()
	_check(int(Game.read_save().version) == 2 and int(Game.read_save().day) == 4, "... and saves in the new form, without moving again")

	# --- no save: no Continue ---
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	main.to_main_menu(false)
	await _wait(0.3)
	_check(main.cover.column.find_child("Continue", true, false) == null, "no save: no Continue")
	_check(main.cover.name_field != null, "no save: the name box is on the title")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	print("SAVE TEST DONE, %d failed" % fails)
	get_tree().quit()


func _snapshot() -> Dictionary:
	return {"day": Game.day, "coins": Game.coins, "today": Game.today, "hooves": Game.hooves, "brand": Game.brand, "flavor": Game.flavor,
		"horse": Game.horse, "tools": Game.tools.duplicate(),
		"hooves_total": Game.hooves_total, "animals_met": Game.animals_met.duplicate(),
		"finds_found": Game.finds_found.duplicate()}

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "user://save_%s.png" % name
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))
