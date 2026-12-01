extends Node
## Self-test for an animal without shoes (the goat). Run with:  Godot --path godot -- --test-unshod
## Its hoof skips shoe off and shoe on: pick, rag, trim, paid. Screenshot: user://unshod_goat.png

var main: Node
var fails := 0

func _ready() -> void:
	await _wait(0.3)
	if is_instance_valid(main.intro): main.intro.skip()
	await _wait(0.5)
	Game.reset_run()
	Game.set_mode("full")
	var goat: int = Game.animal_index("goat")
	Game.horse = goat
	Game.hooves_total = 22
	Game.animals_met = {"Quarter Horse": 22}
	main.cover.fade(false)
	Game.enter_barn()
	await _wait(1.0)
	var barn: Node = main.world.get_child(0)
	_check(barn.phase == "pick", "the goat's hoof starts on the pick (phase %s)" % barn.phase)
	_check(barn.phases.shoeOff.shoe == null, "no old shoe on it")
	await _wait(3.0)          # let the arrival badge fade
	await _shot("goat")
	# skip the scraping and the trimming: what matters here is which steps come after
	var coins_before: int = Game.coins
	for i in 6:
		if barn.done: break
		barn.next_phase()
		await _wait(0.1)
	_check(barn.done and Game.hooves == 1, "after the trim it's paid, with no shoe-on step")
	_check(Game.coins > coins_before, "paid for the goat hoof ($%d)" % (Game.coins - coins_before))
	print("UNSHOD TEST DONE, %d failed" % fails)
	get_tree().quit()

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "user://unshod_%s.png" % name
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))
