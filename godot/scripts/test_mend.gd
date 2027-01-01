extends Node
## Self-test for patching up sore spots (phases/mend.gd). barn.gd adds this one:
##   Godot --path godot -- --day=2 --hoof=quarter --mend-test         (--hoof=goat: two claws, no shoe)
## On a split hoof, add --halves=1 (one half hurt) or --halves=2 (both) to test just the bandage.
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
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--halves="):
			await _halves(arg.ends_with("2"))
			print("MEND TEST DONE, %d failed" % fails)
			get_tree().quit()
			return
	# hurt it for real: over and over the same line
	barn.phases.shoeOff.reset()
	barn._start_phase("pick")
	barn.stuck.clear(); barn.finds.lose_all()
	if "rainbow" in hoof.stack:              # (the unicorn's bands only come off in order: start on a bare patch)
		for k in hoof.N * hoof.N:
			if absf(hoof.vpy(k / hoof.N) - 123.0) < 26.0: hoof.layers[k] = 0; hoof.vertex_look(k)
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
	_check(mend.glows.all(func(g): return not g.visible), "nothing glows while you're getting on with it")
	mend.idle = 8.0; await _wait(0.1)
	_check(mend.glows.all(func(g): return g.visible), "stop with spots left, and they glow")
	await _shot("2_glow")
	for n in 3:
		if mend.step == 0: await _treat(at.call(n), "3_spraying" if n == 0 else "")
		_check(hoof.covered(n, false) >= mend.COVERED, "spot %d sprayed (%d%%)" % [n + 1, roundi(hoof.covered(n, false) * 100)])
		if range(3).any(func(q): return hoof.covered(q, false) < mend.COVERED): _check(mend.step == 0, "still spraying until every spot's done")
	_check(mend.step == 1, "let go with them all green: the powder")
	await _wait(0.2)
	for n in 3:
		if mend.dinged or mend.step == 2: break              # (two spots close together: one shake did both)
		_check(mend.step == 1 and mend.glows.all(func(g): return not g.visible), "no glow on the powder step either")
		_press(at.call(n), true); await _wait(0.05); _press(at.call(n), false)
		if n == 0: await _wait(0.05); await _shot("4_powder")
		_check(hoof.covered(n, true) >= mend.COVERED, "one shake does spot %d (%d%%)" % [n + 1, roundi(hoof.covered(n, true) * 100)])
		await _wait(0.4)
	await _wait(0.3)
	_check(mend.step == 2, "then the bandage")
	await _wait(0.3)
	await _shot("5_roll")
	_check(mend.wraps.size() == (2 if hoof.cloven else 1), "sore on every part of the hoof: %d to wrap" % mend.wraps.size())
	var money: int = Game.coins
	var due: int = roundi(Game.animal().pay * Game.level_pay(Game.animal().breed) * Game.mix_pay())
	var cost: int = Game.med_cost(due, 3, Game.animal().pay)
	_check(range(1, 6).map(func(n): return Game.med_cost(12, n, 12)) == [3, 5, 6, 7, 8], "on a $12 hoof: $3, $2 more, then $1 each")
	_check(Game.med_cost(120, 1, 12) == 30 and Game.med_cost(100, 1, 10) == 30, "the same share at any level: $30 of $120, as $3 of $12")
	_check(Game.med_cost(315, 1, 315) == 47, "the minotaur's medicine is 15% like the rest: $47 of $315")
	# any way you like: up and down here, letting go part way
	_check(mend.got == 0, "no bandage on yet")
	var c: Vector2 = barn.cam.unproject_position(hoof.to_global(Vector3(0, 0, hoof.z0)))
	var r: float = (barn._screen(285, 150) as Vector2).distance_to(barn._screen(15, 150)) * 0.5
	for n in 9:
		if barn.done: break
		var x := c.x - r * 1.1 + r * 0.32 * n
		for k in 11:
			var q := Vector2(x + 14.0 * sin(k * 0.9), c.y + r * 1.25 * (k / 5.0 - 1.0) * (1 if n % 2 else -1))
			if k == 0: _move(q); _press(q, true)
			_move(q)
			await get_tree().process_frame
		if n == 2:
			await _shot("6_wrapping")
			_check(mend.got > 0 and not mend.dinged, "part wrapped (%d%%)" % (100 * mend.got / mend.all))
			_press(Vector2(x, c.y), false)
			_check(mend.active, "let go, and it waits for you")
			mend.idle = 8.0; await _wait(0.1)
			_check(mend.glows[0].visible, "the bare part glows if you stop")
			await _shot("6_glow")
	_check(mend.dinged and mend.active, "covered (%d%%), and it waits for you to let go" % (100 * mend.got / mend.all))
	var mine: int = mend.got
	await _wait(0.4)
	_check(mend.active and mend.got == mine, "it doesn't finish itself")
	await _shot("6_covered")
	_press(c, false)
	await _wait(0.3)
	_check(not mend.active and mend.got == mine, "let go and it's done, just as you left it")
	await _wait(0.5)
	await _shot("7_wrapped")
	for n in 60:
		if not pays.is_empty(): break
		await _wait(0.05)
	_check(pays == [["+$%d" % due, cost, 3]], "it pays +$%d, with $%d of medicine to come out of it %s" % [due, cost, pays])
	_check(Game.coins - money == maxi(0, due - cost), "$%d goes in your pocket" % (Game.coins - money))
	var said: Array = barn.get_tree().root.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("-$") and l.text.contains("medicine")).map(func(l): return l.text)
	_check(said == ["-$%d medicine" % cost], "shown once, as the total %s" % [said])
	await _wait(0.75)
	await _shot("8_paid")
	await _wait(2.4)
	_check(barn.phase in ["shoeOff", "pick"] and mend.wraps.is_empty() and hoof.wounds.is_empty(), "the next hoof comes in clean")
	# so many sore spots that it pays nothing, and never less
	pays.clear()
	for n in 9: barn.add_sore(40 + n * 4, 50)
	money = Game.coins
	_finish()
	_check(barn.phase == "mend", "nine sore spots: patching up again")
	mend.active = false
	barn.next_phase()
	var paid: int = pays[0][0].to_int()
	_check(pays.size() == 1 and Game.coins - money == maxi(0, paid - pays[0][1]), "nine: $%d of medicine out of $%d, and never below $0" % [pays[0][1], paid])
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

## A split hoof with one half hurt, or both: each half is wrapped on its own (Liam, Dec 30)
func _halves(both: bool) -> void:
	var hoof: Node3D = barn.hoof
	_check(hoof.cloven, "a split hoof")
	barn.add_sore(28, 60)
	if both: barn.add_sore(90, 60)
	_finish()
	await _wait(0.3)
	for w in hoof.wounds:
		for powder in [false, true]: hoof.dust_disc(w.at.x, w.at.y, 14.0, 1.0, powder)
	mend._go(2)
	await _wait(0.2)
	_check(mend.wraps.size() == (2 if both else 1), "%s hurt: %d to wrap" % ["both halves" if both else "one half", mend.wraps.size()])
	var mine = mend._nearest(mend._uv(barn.cam.unproject_position(hoof.at_grid(hoof.wounds[0].k))))
	_check(signf(mine.mid.x) == signf(mend._uv(barn.cam.unproject_position(hoof.at_grid(hoof.wounds[0].k))).x), "the bandage is for the half that's hurt")
	if not both:                              # over the other half: nothing sticks
		await _lap(-mine.mid.x, 0.03)
		_check(mend.got == 0, "wrap the good half and nothing goes on it")
		await _lap(mine.mid.x, 0.24)
		_check(mend.dinged, "wrap the sore half and that's all of it (%d%%)" % (100 * mend.got / mend.all))
		await _shot("a_one_half")
	else:                                     # wide sweeps across both, never letting go
		var other = mend.wraps[0] if mend.wraps[1] == mine else mend.wraps[1]
		var p := func(u: float, v: float) -> Vector2: return barn.cam.unproject_position(hoof.to_global(Vector3(-u, -v, hoof.z0)))
		_move(p.call(mine.mid.x, 0.5)); _press(p.call(mine.mid.x, 0.5), true)
		for n in 3:
			for u in [-0.8, 0.8]: _move(p.call(u, 0.5 - n * 0.1)); await get_tree().process_frame
		_check(mine.got > 0 and other.got == 0, "the bandage stays on the half you started on")
		_press(p.call(0, 0), false)
		_check(mend.active, "let go part way, and it waits")
		await _shot("b_part")
		await _lap(mine.mid.x, 0.24)
		_check(mine.done and not mend.dinged and mend.active and mend.step == 2, "one half covered: the other's still to do")
		mend.idle = 8.0; await _wait(0.1)
		_check(mend.glows[0].visible and signf(-mend.glows[0].position.x) == signf(other.mid.x), "and if you stop, that one glows")
		await _shot("b_one_done")
		await _lap(other.mid.x, 0.24)
		_check(mend.dinged, "then the other, and that's both")
		await _shot("b_both")
	_press(Vector2.ZERO, false)
	await _wait(0.4)
	_check(barn.done, "let go and the hoof's finished")

## Up and down strokes over a bit of the hoof this far either side of u
func _lap(u: float, wide: float) -> void:
	var p := func(x: float, v: float) -> Vector2: return barn.cam.unproject_position(barn.hoof.to_global(Vector3(-x, -v, barn.hoof.z0)))
	for n in 5:
		var x := u - wide + wide * 0.5 * n
		for k in 11:
			var q: Vector2 = p.call(x, (k / 5.0 - 1.0) * (1.0 if n % 2 else -1.0))
			if k == 0: _move(q); _press(q, true)
			_move(q)
			await get_tree().process_frame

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
