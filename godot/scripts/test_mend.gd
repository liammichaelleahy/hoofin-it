extends Node
## Self-test for patching up sore spots (phases/mend.gd). barn.gd adds this one:
##   Godot --path godot -- --day=2 --hoof=quarter --mend-test         (--hoof=goat: two claws, no shoe)
## Scrapes the sole till it hurts, adds a second sore spot, finishes the hoof, then sprays, powders and
## bandages with a pretend mouse. Checks each step, the pay, the $0 floor, and that a clean hoof skips it all.
## Screenshots: user://mend_*.png

var barn: Node3D
var mend: Node3D
var fails := 0
var pays := []

func _ready() -> void:
	barn = get_parent()
	Game.paid.connect(func(t, _k, m, n, _p): pays.append([t, m, n]))
	_run()

func _run() -> void:
	await _wait(0.7)
	mend = barn.phases.mend
	var hoof: Node3D = barn.hoof
	Game.paused = false
	Game.talking = false
	# hurt it for real: over and over the same line
	barn.phases.shoeOff.reset()
	barn._start_phase("pick")
	barn.stuck.clear(); barn.finds.lose_all()
	for n in 9:
		if hoof.hurt > 0: break
		await barn._drag(barn._screen(182, 120), barn._screen(222, 126), 14)
	_check(hoof.hurt == 1 and hoof.wounds.size() == 1, "scraping the same line makes a sore spot")
	_check(barn.order[-1] == "mend" and not "mend" in barn.ORDER, "and patching up goes on the end of this hoof only")
	_check(Game.taught.has("hurt"), "Hollis says you'll patch it up")
	await _shot("0_ouch")
	barn.add_sore(34, 66)
	barn.add_sore(1, 60)                     # hard up against the wall, where a shoe goes
	hoof.clear_mud(); barn.wiped = true
	await _wait(0.6)
	await _shot("1_sore")
	_finish()
	await _wait(0.6)
	_check(barn.phase == "mend" and mend.step == 0, "after the last step, the spray (phase %s)" % barn.phase)
	_check(hoof.wounds.all(func(w): return hoof.inside[w.k]), "every spot is on the sole")
	# let go before it's done: still the spray
	var at := func(n: int) -> Vector2: return barn.cam.unproject_position(hoof.at_grid(hoof.wounds[n].k))
	_move(at.call(0)); await _wait(0.2)
	await _shot("2_spray")
	_press(at.call(0), true); await _wait(0.1); _press(at.call(0), false)
	_check(mend.step == 0, "a quick squirt isn't enough")
	for n in 3:
		if mend.step == 0: await _treat(at.call(n), "3_spraying" if n == 0 else "")
		_check(hoof.covered(n, false) >= mend.COVERED, "spot %d sprayed (%d%%)" % [n + 1, roundi(hoof.covered(n, false) * 100)])
		if range(3).any(func(q): return hoof.covered(q, false) < mend.COVERED): _check(mend.step == 0, "still spraying until every spot's done")
	_check(mend.step == 1, "let go with them all green: the powder")
	await _wait(0.2)
	for n in 3:
		if mend.step == 1: await _treat(at.call(n), "4_powder" if n == 0 else "")
		_check(hoof.covered(n, true) >= mend.COVERED, "spot %d powdered (%d%%)" % [n + 1, roundi(hoof.covered(n, true) * 100)])
	_check(mend.step == 2, "then the bandage")
	await _wait(0.3)
	await _shot("5_roll")
	var money: int = Game.coins
	var due: int = roundi(Game.animal().pay * Game.level_pay(Game.animal().breed) * Game.mix_pay())
	var each: int = Game.med_cost(Game.animal(), due)
	# back and forth, in one hold
	var l: Vector2 = barn._screen(285, 150); var r: Vector2 = barn._screen(15, 150)          # (the hoof's upside down)
	_press(l, true)
	for n in mend.PASSES:
		var a := l if n % 2 == 0 else r; var b := r if n % 2 == 0 else l
		for k in 14:
			_move(a.lerp(b, (k + 1) / 14.0) + Vector2(0, randf_range(-40, 40)))
			await get_tree().process_frame
			if n == 1 and k == 7: await _shot("6_wrapping")
		await _wait(0.35)
		_check(mend.pass_n == n + 1, "crossing %d lays strip %d" % [n + 1, mend.pass_n])
	_press(l, false)
	await _wait(0.5)
	await _shot("7_wrapped")
	for n in 60:
		if not pays.is_empty(): break
		await _wait(0.05)
	_check(pays == [["+$%d" % due, each, 3]], "it pays +$%d, with 3 lots of $%d medicine under it %s" % [due, each, pays])
	_check(Game.coins - money == maxi(0, due - each * 3), "$%d goes in your pocket" % (Game.coins - money))
	await _wait(0.75)
	await _shot("8_paid")
	await _wait(2.4)
	_check(barn.phase in ["shoeOff", "pick"] and mend.strips.is_empty() and hoof.wounds.is_empty(), "the next hoof comes in clean")
	# so many sore spots that it pays nothing, and never less
	pays.clear()
	for n in 9: barn.add_sore(40 + n * 4, 50)
	money = Game.coins
	_finish()
	_check(barn.phase == "mend", "nine sore spots: patching up again")
	mend.active = false
	barn.next_phase()
	_check(Game.coins == money and pays.size() == 1, "the pay stops at $0 (%s)" % [pays])
	await _wait(1.1)
	await _shot("9_nothing")
	await _wait(2.2)
	# and a hoof with no slips never sees any of it
	pays.clear()
	money = Game.coins
	_finish()
	_check(barn.done and pays.size() == 1 and pays[0][2] == 0 and Game.coins > money, "no slips: straight to the pay (%s)" % [pays])
	print("MEND TEST DONE, %d failed" % fails)
	get_tree().quit()

## Everything up to patching up, done
func _finish() -> void:
	barn.phases.shoeOff.reset()
	barn.stuck.clear(); barn.finds.lose_all()
	barn.hoof.clear_mud(); barn.wiped = true
	barn._start_phase("trim")
	var rim: Node = barn.phases.trim.rim
	for n in rim.M: rim.bite(n, 5)
	barn.phases.trim.reset()
	for n in rim.M: rim.bite(n, 5)
	if Game.animal().shod:
		barn._start_phase("shoeOn")
		for s in barn.phases.shoeOn.spots: barn.phases.shoeOn._drive(s, 1)
	barn.phase = "shoeOn" if Game.animal().shod else "trim"
	barn.next_phase()

func _treat(p: Vector2, shot: String) -> void:
	_move(p)
	_press(p, true)
	for n in 40:
		await get_tree().process_frame
		_move(p + Vector2(sin(n * 0.7), cos(n * 0.9)) * 8.0)
		if n == 14 and shot != "": await _shot(shot)
		if mend.dinged or n > 20 and mend.barn.hoof.wounds.size() == 0: break
		await _wait(0.03)
	_press(p, false)
	await _wait(0.1)

func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.position = p
	barn._unhandled_input(e)

func _press(p: Vector2, on: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = p
	barn._unhandled_input(e)

func _wait(s: float) -> void: await get_tree().create_timer(s).timeout

func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _shot(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await Game.drawn()
	barn.get_viewport().get_texture().get_image().save_png("user://mend_%s.png" % n)
