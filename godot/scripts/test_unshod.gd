extends Node
## Self-test for an animal without shoes (the goat). Run with:  Godot --path godot -- --test-unshod
## Its hoof skips shoe off and shoe on: pick, rag, trim, paid. Its hoof is cloven (two claws), and
## both walls have to be trimmed. Screenshots: user://unshod_goat.png, unshod_goat_trim.png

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
	# cloven: two claws, each with its own loop of rim
	var hoof: Node3D = barn.hoof
	var rim: Node3D = barn.phases.trim.rim
	_check(hoof.cloven and hoof.claws.size() == 2, "the goat's hoof has two claws")
	_check(rim.counts.size() == 2 and rim.counts[0] + rim.counts[1] == rim.M, "the rim is two loops (%s)" % str(rim.counts))
	# skip the scraping and the rag, then trim the walls for real
	var coins_before: int = Game.coins
	for i in 4:
		if barn.phase == "trim": break
		barn.next_phase()
		await _wait(0.1)
	_check(barn.phase == "trim", "after the rag comes the trim (phase %s)" % barn.phase)
	var trim: Node = barn.phases.trim
	var half: int = rim.starts[1] + rim.counts[1] / 2
	for n in range(0, half, 4): trim._bite(n)        # all of the left claw, half the right
	await _wait(0.4)
	if barn.phases.wipe.rag: barn.phases.wipe.rag.visible = false     # the cloth is left hanging when the test skips the rag
	_check(rim.even() > 0.6 and rim.even() < 0.9, "one and a half claws trimmed (%.2f)" % rim.even())
	_check(not barn.done, "not done while the second claw's wall is still ragged")
	await _shot("goat_trim")
	for n in rim.M:
		if rim.needs_cut(n): trim._bite(n)
	await _wait(0.3)
	_check(barn.done and Game.hooves == 1, "both walls even: paid, with no shoe-on step")
	_check(Game.coins > coins_before, "paid for the goat hoof ($%d)" % (Game.coins - coins_before))
	# back to a horse: one hoof, one loop
	Game.horse = Game.animal_index("quarter")
	hoof.set_horse()
	_check(not hoof.cloven and hoof.claws.size() == 1 and rim.counts.size() == 1, "a horse again: one hoof, one rim loop")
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
