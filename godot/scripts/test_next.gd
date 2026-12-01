extends Node
## Self-test for the next-animal card (bottom left, full game). Run with:  Godot --path godot -- --test-next
## Screenshots: user://next_sheet.png (every silhouette, dark and filled), next_A.png, next_B.png,
## next_fill.png (the unlock moment), next_after.png (the next animal after it), next_demo.png.

const Silhouette := preload("res://scripts/ui/silhouette.gd")
const Look := preload("res://scripts/ui/look.gd")

var main: Node
var fails := 0

func _ready() -> void:
	await _wait(0.3)
	if is_instance_valid(main.intro): main.intro.skip()
	await _wait(0.5)

	# every silhouette on one sheet: dark on top, filled underneath
	var sheet := ColorRect.new()
	sheet.color = Look.PAPER
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 100          # above the title screen
	main.add_child(layer)
	layer.add_child(sheet)
	var ids := ["quarter", "pony", "donkey", "goat", "draft", "cow", "clyde"]
	for i in ids.size():
		for row in 2:
			var s := Silhouette.new()
			s.id = ids[i]
			s.position = Vector2(20 + i * 180, 60 + row * 200)
			s.size = Vector2(160, 110)
			s.fill = float(row)
			sheet.add_child(s)
	await _wait(0.2)
	await _shot("sheet")
	layer.queue_free()

	# the full game, 2 hooves in: 4 to go to the pony
	Game.reset_run()
	Game.set_mode("full")
	Game.hooves_total = 2
	Game.animals_met = {"Quarter Horse": 2}
	main.cover.fade(false)
	Game.enter_barn()
	await _wait(1.2)
	var hud: Node = main.hud
	var card: Control = hud.next_animal
	_check(card.visible, "the card shows in the full game")
	_check(card.sil.id == "pony", "it's the pony's silhouette (%s)" % card.sil.id)
	_check(card.bar_v.text == "2 / 6 hooves", "B (the default) says 2 / 6 hooves (%s)" % card.bar_v.text)
	_check(not hud.demo_only[2].visible, "no 'Saved of' line in the full game")
	await _wait(1.5)
	_check(not hud.meter_card.visible, "no cleaning bar in the full game")
	Game.said.emit("horse")
	await _wait(0.6)
	await _shot("B")
	card.look = 0
	await _wait(0.4)
	_check(card.big.text == "4 hooves to go", "A says 4 hooves to go (%s)" % card.big.text)
	await _shot("A")

	# reaching 6 hooves: the pony fills in, then the donkey's silhouette takes over
	Game.hooves_total = 5
	Game.count_hoof("Quarter Horse")
	await _wait(1.0)
	_check(card.kicker.text == "Unlocked!" and card.big.text == "Pony", "at 6 hooves: Unlocked! Pony (%s %s)" % [card.kicker.text, card.big.text])
	_check(card.sil.fill > 0.95, "the silhouette has filled in (%.2f)" % card.sil.fill)
	await _shot("fill")
	await _wait(3.4)
	_check(card.sil.id == "donkey" and card.sil.fill == 0.0, "then the donkey's silhouette (%s)" % card.sil.id)
	_check(card.big.text == "8 hooves to go", "8 hooves to go (%s)" % card.big.text)
	await _shot("after")
	card.look = 1             # back to B, the chosen one

	# all unlocked: the card goes
	Game.hooves_total = 60
	await _wait(0.3)
	_check(not card.visible, "hidden once every animal has come")

	# the demo: no card, the old top-left and bar
	main.to_main_menu(false)
	await _wait(0.3)
	Game.set_mode("demo")
	Game.horse = 0
	main.cover.fade(false)
	Game.enter_barn()
	await _wait(1.0)
	_check(not card.visible, "no card in the demo")
	_check(hud.demo_only[2].visible, "the demo keeps 'Saved of $1,500'")
	await _shot("demo")

	print("NEXT TEST DONE, %d failed" % fails)
	get_tree().quit()

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + what)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "user://next_%s.png" % name
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))
