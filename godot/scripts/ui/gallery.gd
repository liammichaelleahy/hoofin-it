extends Node
## Self-test:  -- --ui-gallery   Pictures of menu states the main menu test doesn't reach (user://gal_*.png):
## each act's tool shed (new, too dear, fully upgraded), one popup of every kind of find, every face
## Hollis has, the demo's cards, the day cards, and F6's flip to the paper look and back.

var main: Node

func _ready() -> void:
	await _wait(0.5)
	if is_instance_valid(main.intro): main.intro.skip()
	await _wait(0.8)
	await _shot("title")
	main.fonts.switch_kit()
	await _shot("title_paper")
	main.fonts.switch_kit()
	await _shot("title_back")
	for c in [["Moonpie Dairy", "Opening day", ""], ["Day 2 · Evening", "Quittin' time", "+$64 today"]]:
		main.cover.show_card(c[0], c[1], c[2])
		main.cover.snap(true)
		await _shot("card_" + String(c[1]).left(7).to_lower().replace(" ", "_").replace("'", ""))
	for b in ["Moonpie Dairy", "Grandma's Best Ice Cream"]:
		Game.brand = b
		main.cover.show_end()
		main.cover.snap(true)
		await _shot("end_" + b.left(4).to_lower())
	main.cover.show_olympus()
	main.cover.snap(true)
	await _shot("end_olympus")
	main.cover.snap(false)
	Game.set_mode("full")
	Game.enter_barn()
	await _wait(1.2)
	for day in [1, 3, 4]:
		Game.day = day
		for t in ["new", "poor", "done"]:
			Game.coins = 10 if t == "poor" else 99999
			for line in Game.TOOL_LINES: Game.tools[line] = Game.TOOLS[line].tiers.size() - 1 if t == "done" else (1 if t == "poor" else 0)
			Game.open_tool_shed()
			main.shed.render()
			await _wait(0.1)
			await _shot("shed_day%d_%s" % [day, t])
			if day == 1 and t == "new":
				main.fonts.switch_kit(); await _wait(0.1); await _shot("shed_paper"); main.fonts.switch_kit()
			Game.close_tool_shed()
	Game.day = 1
	for line in Game.TOOL_LINES: Game.tools[line] = 0
	for kinds in [["nail", "coin", "locket", "nugget"], ["compass", "bell", "fleece", "goldnail"]]:
		main.hud.toast_list.map(func(x): x.t = 9.0)
		await _wait(0.1)
		for k in kinds: Game.toast.emit(k)
		await _wait(0.6)
		await _shot("finds_" + kinds[0])
	for line in ["buy", "hurt", "rare", "proud"]:
		Game.say_text(Game.LINES[line], 4000)
		await _wait(1.7)
		await _shot("hollis_" + line)
	Game.actions.emit([{"label": "Tool shed", "fn": func(): pass}, {"label": "Head home", "fn": func(): pass, "primary": true, "pulse": true}])
	main.fonts.switch_kit(); await _wait(0.2); await _shot("barn_paper"); main.fonts.switch_kit(); await _wait(0.2); await _shot("barn_back")
	Game.set_mode("demo")
	Game.changed.emit()
	Game.meter.emit("", "Clean", 0.62)
	await _wait(0.6)
	await _shot("demo_barn")
	Game.coins = 9999
	Game.open_tool_shed()
	await _wait(0.1)
	await _shot("demo_shed")
	print("GALLERY DONE")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(n: String) -> void:
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://gal_%s.png" % n)
