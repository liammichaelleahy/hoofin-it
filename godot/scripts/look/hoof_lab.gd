extends Node
## A quick look at hooves in the barn, for working on their art.
##   Godot --path godot -- --full --hoof-lab=quarter,cow     (or --hoof-lab=every)
## Saves user://lab_<animal>_<muddy|dug|clean|shod>.png. Add --lab=muddy,clean for only some of them.

var barn: Node3D

static func start(b: Node3D) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hoof-lab="):
			var n := new()
			n.barn = b
			b.add_child(n)
			n.run.call_deferred(a.trim_prefix("--hoof-lab="))

func run(which: String) -> void:
	var want := ["muddy", "dug", "clean", "shod"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lab="): want = Array(a.trim_prefix("--lab=").split(","))
	var ids: Array = Game.ANIMALS.map(func(h): return h.id) if which == "every" else Array(which.split(","))
	for h in Game.ANIMALS: Game.meet(h.breed)          # no arrival cards
	await wait(0.5)
	for id in ids:
		seed(5)
		Game.horse = Game.animal_index(id)
		barn.hoof.set_horse()
		barn.new_hoof()
		barn.pick.visible = false
		await wait(0.15)
		if "muddy" in want: await shot(id, "muddy")
		if "dug" in want:
			barn._start_phase("pick")
			var hoof: Node3D = barn.hoof
			for s in 9:           # a few strokes across the middle, some deeper than others
				for deep in (1 + s % 3):
					hoof.scrape_seg(20 + s * 9, 30 + s % 2 * 8, 28 + s * 9, 84 - s % 3 * 9, 4.0, 900 + s * 5 + deep)
			await shot(id, "dug")
		if "clean" in want:
			barn.phase = "wipe"
			barn.phases.shoeOff.reset(); barn.stuck.clear()
			barn.hoof.setup_mud(); barn.hoof.clear_mud()
			await shot(id, "clean")
		if "shod" in want and Game.animal().shod:
			barn.phases.shoeOff.reset(); barn.stuck.clear()
			barn.hoof.clear_mud()
			var rim: Node3D = preload("res://scripts/shoes/rim.gd").of(barn)
			for n in rim.M: rim.bite(n, 2)
			barn._start_phase("shoeOn")
			await wait(0.6)
			for sp in barn.phases.shoeOn.spots.slice(0, 4): barn.phases.shoeOn._drive(sp, 1)
			await shot(id, "shod")
	get_tree().quit()

func wait(t: float) -> void: await get_tree().create_timer(t).timeout

func shot(id: String, what: String) -> void:
	await wait(0.12)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://lab_%s_%s.png" % [id, what])
