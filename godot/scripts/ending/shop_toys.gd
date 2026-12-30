extends Node
## Things to play with in the shop (Liam, Dec 27: "more elements should be interactive"). Click the till and its
## crank turns, it rings up a price and the drawer springs out (click again to shut it); ring the bell; shake the
## jars; drop a coin in the tip jar; make the cones hop; pull a napkin; swing the pony picture; spin the lucky
## horseshoe. Since Dec 29 also: open the drawers, flap the tea towel, bounce the tubs, rustle the plant and flowers,
## flutter the flags, honk the van outside, and say hello to the family; since Dec 30
## pull the window's shade down and send it back up. Nothing here changes the story: ending.gd passes on clicks whenever you aren't holding the tub.
##
## Each toy: {id, boxes (where to click, in the room: close-fitting, so a click goes to what you see), parts (they lift a little under the mouse), act}
## The parts are their own pieces of shop_props.glb and shop_front.glb (blender/shop_set/build.py, part()).

const Geo := preload("res://scripts/kitchen/geo.gd")
const Look := preload("res://scripts/ui/look.gd")
const OPEN := 0.15                  # how far the till's drawer slides out
const SHADE_DROP := 0.86            # how far the window shade comes down
const SHADE_STRIPS := 8             # its cloth is this many strips, so it can roll up (blender/shop_set/build.py, shade())

var e: Node                         # the ending
var toys := []
var over = null                     # the toy under the mouse
var at := {}                        # where each part belongs
var price: Label3D
var drawer_out := false
var out := {}                       # the drawers that are open
var shade_down := false             # the window shade: which way it was last sent...
var shade_k := 0.0                  # ...and how far down it is (0 rolled up, 1 all the way)
var turn := {}                      # how many times each drawer's been clicked, so an older slide stops when you click again
var last_click := -99.0             # when you last played with something (the end card waits for you)
var look_here = null                # where the family looks for a moment, or null
var look_t := 0.0


func setup(ending: Node) -> void:
	e = ending
	at["drawer"] = _part("drawer").position + Vector3(0, 0, -OPEN)      # the model's drawer is painted open
	_part("drawer").position = at.drawer
	at["top_cone"] = _part("top_cone").position + Vector3(0, -0.30, 0)      # (and its top cone 30 cm up)
	_part("top_cone").position = at.top_cone
	_part("tip_coin").visible = false
	_part("napkin").visible = false
	# the till's own shape: its base, its sloping keys, its tall back, its crank (Liam, Dec 29: one big box caught clicks meant for the tip jar)
	_toy("till", ["crank"], _till, [AABB(Vector3(0.70, 0.94, -0.08), Vector3(0.40, 0.10, 0.32)), AABB(Vector3(0.73, 1.04, 0.08), Vector3(0.34, 0.12, 0.14)),
		AABB(Vector3(0.75, 1.04, -0.07), Vector3(0.30, 0.36, 0.17)), AABB(Vector3(1.07, 1.10, -0.04), Vector3(0.11, 0.14, 0.15))])
	_toy("bell", ["bell", "plunger"], _bell)
	_toy("jar_sprinkle", ["jar_sprinkle"], _shake.bind("jar_sprinkle", 1.15, [Color("e2485a"), Color("f7c23e"), Color("5fb8d8"), Color("6cc070"), Color("f28cb0")]))
	_toy("jar_cherry", ["jar_cherry"], _shake.bind("jar_cherry", 0.8, [Color("c8283a"), Color("e8485a")]))
	_toy("cones", ["cones", "top_cone"], _cones)
	_toy("tips", ["tips"], _tip)
	_toy("napkins", [], _napkin, [AABB(Vector3(0.53, 0.94, 0.08), Vector3(0.13, 0.12, 0.11))])
	_toy("pony", ["pony"], _pony)
	_toy("lucky", ["lucky"], _lucky)
	var towel := _part("towel"); towel.reparent(_part("drawer_d"))      # it hangs on that drawer's pull
	for d in ["drawer_a", "drawer_b", "drawer_c", "drawer_d"]:
		at[d] = _part(d).position + Vector3(0, 0, -OPEN)                 # (painted open, like the till's)
		_part(d).position = at[d]
	_toy("towel", ["towel"], _towel)
	for d in ["drawer_a", "drawer_b", "drawer_c", "drawer_d"]:
		var m: AABB = _part(d).global_transform * _part(d).get_aabb()
		_toy(d, [d], _pull.bind(d), [AABB(Vector3(m.position.x, m.position.y, m.end.z - 0.08), Vector3(m.size.x, m.size.y, 0.08))])
	_toy("tub_straw", ["tub_straw"], _tub.bind("tub_straw", [Color("e2485a"), Color("f7a8b4")]))
	_toy("tub_mint", ["tub_mint"], _tub.bind("tub_mint", [Color("4a2a24"), Color("a8e0c4")]))
	_toy("plant", ["plant"], _rustle.bind("plant"))
	_toy("vase", ["vase"], _rustle.bind("vase"))
	for i in 3: _toy("flags%d" % i, ["flags%d" % i], _flutter.bind("flags%d" % i))
	_toy("van", ["van"], _honk)
	for who in ["kid", "mom", "dad"]: _toy(who, [], _hello.bind(who), [])
	for n in ["shade_roll", "shade_hem"]: at[n] = _part(n).position      # (modelled pulled down)
	for i in SHADE_STRIPS: at["shade_s%d" % i] = _part("shade_s%d" % i).position
	_toy("shade", ["shade_roll", "shade_hem"], _shade, [])
	_set_shade(0.0)
	price = Label3D.new()
	price.font = Look.display()
	price.font_size = 64
	price.pixel_size = 0.0009
	price.modulate = Color("fff3d6")
	price.outline_size = 0
	price.position = Vector3(0.90, 1.248, 0.101)
	price.text = "0.00"
	e.shop.add_child(price)

func _part(n: String) -> Node3D:
	return e.shop.find_child(n, true, false)

func _toy(id: String, parts: Array, act: Callable, box = null) -> void:
	var b := AABB()
	if box == null:
		for i in parts.size():
			var m: MeshInstance3D = _part(parts[i])
			var q: AABB = m.global_transform * m.get_aabb()
			b = q if i == 0 else b.merge(q)
		box = [b.grow(0.008)]
	var nodes := parts.map(func(n): return _part(n))
	for n in parts: if not at.has(n): at[n] = _part(n).position
	toys.append({"id": id, "boxes": box, "parts": nodes, "act": act, "up": 0.0})


# ---------- the mouse ----------

## The toy at a spot on the screen, or null
func find(pos: Vector2):
	var o: Vector3 = e.cam.project_ray_origin(pos)
	var d: Vector3 = e.cam.project_ray_normal(pos)
	var best = null; var near := 1e9
	for t in toys:
		for b in _boxes(t):
			var hit = b.intersects_ray(o, d)
			if hit != null and o.distance_to(hit) < near: near = o.distance_to(hit); best = t
	return best

## Where a toy is now (the family move about, and an open drawer has come out to meet you)
func _boxes(t: Dictionary) -> Array:
	if t.id in ["kid", "mom", "dad"]:
		var p: Node3D = e.get(t.id)
		if not p.visible or p.walk > 0.0: return []         # (on their way in: often behind the wall, and too busy to say hello)
		var tall: float = p.head_top; var w := 0.24 if t.id == "kid" else 0.27
		return [AABB(p.global_position + Vector3(-w * 0.5, tall - 0.34, -0.14), Vector3(w, 0.34, 0.28)), AABB(p.global_position + Vector3(-w * 0.75, tall * 0.45, -0.12), Vector3(w * 1.5, tall * 0.55 - 0.32, 0.24))]
	if t.id == "shade":                                      # the roll and as much cloth as is out, and the cord's ring
		var r: AABB = _part("shade_roll").global_transform * _part("shade_roll").get_aabb()
		var h: AABB = _part("shade_hem").global_transform * _part("shade_hem").get_aabb()
		var slat := h.end.y - 0.032
		return [AABB(Vector3(r.position.x, slat, r.position.z), Vector3(r.size.x, r.end.y - slat, r.size.z)), AABB(Vector3(h.get_center().x - 0.04, h.position.y - 0.01, h.position.z), Vector3(0.08, slat - h.position.y + 0.01, h.size.z))]
	if t.id in out: return t.boxes.map(func(b): return AABB(b.position, b.size + Vector3(0, 0, OPEN)))
	if t.id == "towel" and "drawer_d" in out: return t.boxes.map(func(b): return AABB(b.position + Vector3(0, 0, OPEN), b.size))
	if t.id == "till" and drawer_out: return t.boxes + [_part("drawer").global_transform * _part("drawer").get_aabb()]
	return t.boxes

func _mid(t: Dictionary) -> Vector3:
	return _boxes(t)[0].get_center()

func hover(pos: Vector2) -> bool:
	over = find(pos)
	return over != null

func leave() -> void:
	over = null

func click(pos: Vector2) -> bool:
	var t = find(pos)
	if t == null: return false
	last_click = Time.get_ticks_msec() / 1000.0
	look_here = null if t.id in ["kid", "mom", "dad"] else _mid(t)
	look_t = 1.3
	t.act.call()
	return true

## Seconds since you last touched something
func quiet() -> float:
	return Time.get_ticks_msec() / 1000.0 - last_click

func step(dt: float) -> void:
	look_t -= dt
	if look_t <= 0.0: look_here = null
	for t in toys:
		t.up = move_toward(t.up, 1.0 if over == t else 0.0, dt * 7.0)
		for p in t.parts: p.scale = Vector3.ONE * (1.0 + 0.05 * t.up)


# ---------- what they do ----------

## A shiver that dies away: k goes 0 to 1
static func _wobble(k: float, turns: float) -> float:
	return sin(k * TAU * turns) * (1.0 - k) * (1.0 - k)

func _till() -> void:
	var dr := _part("drawer"); var crank := _part("crank")
	turn["till"] = turn.get("till", 0) + 1
	var mine: int = turn.till
	if drawer_out:                                       # push it shut
		drawer_out = false
		price.text = "0.00"
		var from := dr.position.z
		e.tw.tween(0.16, func(k: float): if turn.till == mine: dr.position.z = lerpf(from, at.drawer.z, k), func(): Sfx.play("k_clank", 0.8))
		return
	drawer_out = true
	Sfx.play("k_ratchet")
	e.tw.tween(0.62, func(k: float): crank.rotation.x = 1.15 * (smoothstep(0.0, 0.42, k) - smoothstep(0.55, 1.0, k)))
	e.tw.later(0.27, func():
		if turn.till != mine: return
		Sfx.play("k_chaching")
		price.text = "%d.%02d" % [randi_range(1, 9), [25, 50, 75, 95, 99].pick_random()]
		var from := dr.position.z
		e.tw.tween(0.42, func(k: float):
			if turn.till == mine: dr.position.z = lerpf(from, at.drawer.z + OPEN, 1.0 - pow(1.0 - k, 3.0) + 0.05 * sin(k * PI) * k)))

func _bell() -> void:
	var b := _part("bell"); var p := _part("plunger")
	Sfx.play("k_ding")
	e.tw.tween(0.5, func(k: float):
		p.position = at.plunger + Vector3(0, -0.008 * (1.0 - smoothstep(0.1, 0.4, k)), 0)
		b.rotation.z = _wobble(k, 4.0) * 0.07)

func _shake(n: String, pitch: float, cols: Array) -> void:
	var j := _part(n)
	Sfx.play("k_rattle", 1.0, pitch)
	e.tw.tween(0.6, func(k: float):
		j.position = at[n] + Vector3(0, sin(k * PI) * 0.045, 0)
		j.rotation.z = _wobble(k, 4.0) * 0.38)
	_bits(at[n] + Vector3(0, 0.17, 0), cols)

## A few crumbs of colour jump out
func _bits(from: Vector3, cols: Array) -> void:
	for i in 9:
		var m := MeshInstance3D.new()
		var bx := BoxMesh.new(); bx.size = Vector3(0.012, 0.005, 0.005)
		var mat := StandardMaterial3D.new(); mat.albedo_color = cols[i % cols.size()]; mat.roughness = 0.9
		bx.material = mat
		m.mesh = bx
		e.shop.add_child(m)
		var v := Vector3(randf_range(-0.28, 0.28), randf_range(0.5, 0.9), randf_range(-0.05, 0.28))
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		m.position = from
		e.tw.tween(0.75, func(k: float):
			var s := k * 0.75
			m.position = from + v * s + Vector3(0, -2.4 * s * s, 0)
			m.position.y = maxf(m.position.y, 0.943)                    # they land on the counter
			m.rotation = spin * minf(s, 0.45)
			m.scale = Vector3.ONE * (1.0 - smoothstep(0.85, 1.0, k)),
			m.queue_free)

func _cones() -> void:
	var c := _part("cones"); var t := _part("top_cone")
	Sfx.play("k_pop", 0.7); Sfx.play("k_crunch", 0.8, 1.0, false, 0.45)
	e.tw.tween(0.75, func(k: float):
		var h := clampf(k / 0.62, 0.0, 1.0)
		t.position = at.top_cone + Vector3(0, sin(h * PI) * 0.13, 0)
		t.rotation = Vector3(0, h * TAU, _wobble(clampf((k - 0.6) / 0.4, 0.0, 1.0), 2.0) * 0.12)
		c.rotation.z = _wobble(k, 3.0) * 0.07)

func _tip() -> void:
	var j := _part("tips"); var c: MeshInstance3D = _part("tip_coin").duplicate()      # (its own coin each time, so fast clicks rain)
	e.shop.add_child(c)
	c.visible = true
	e.tw.tween(0.34, func(k: float):
		c.position = at.tips + Vector3(0, lerpf(0.30, 0.07, k * k), 0)
		c.rotation = Vector3(k * 7.0, 0.4, 0.2),
		func():
			c.queue_free()
			Sfx.play("k_clink")
			e.tw.tween(0.35, func(k: float):
				j.position = at.tips + Vector3(0, sin(minf(1.0, k * 2.0) * PI) * 0.008, 0)
				j.rotation.z = _wobble(k, 3.0) * 0.06))

func _napkin() -> void:
	var n: MeshInstance3D = _part("napkin").duplicate()
	e.shop.add_child(n)
	n.visible = true
	var p: Vector3 = _part("napkin").position
	var side := randf_range(-0.10, -0.02)               # (away from the till)
	Sfx.play("k_paper")
	# up out of the holder, then it floats down past the counter's edge
	e.tw.tween(1.9, func(k: float):
		var up := smoothstep(0.0, 0.16, k); var f := smoothstep(0.12, 1.0, k)
		n.position = p + Vector3(side * f + sin(f * 11.0) * 0.04 * f, lerpf(-0.10, 0.10, up) - f * f * 0.75, f * 0.42)
		n.rotation = Vector3(f * 1.3 + sin(f * 9.0) * 0.5 * f, side * 9.0 * f, sin(f * 11.0 + 1.2) * 0.6 * f),
		n.queue_free)

func _pony() -> void:
	var p := _part("pony")
	Sfx.play("k_thud", 0.45)
	e.tw.tween(1.5, func(k: float): p.rotation.z = _wobble(k, 3.0) * 0.24)

func _lucky() -> void:
	var p := _part("lucky")
	Sfx.play("k_clink", 0.8, 0.75)
	e.tw.tween(1.3, func(k: float): p.rotation.z = -TAU * (1.0 - pow(1.0 - k, 3.0)) + _wobble(clampf((k - 0.6) / 0.4, 0.0, 1.0), 2.0) * 0.12)
	for i in 5: e.sparkle(p.global_position + Vector3(0, 0.02, 0.06), 0.5)


## Pull a drawer out to see what's in it, or push it shut
func _pull(d: String) -> void:
	var p := _part(d); var opening := not out.has(d)
	if opening: out[d] = true
	else: out.erase(d)
	turn[d] = turn.get(d, 0) + 1
	var mine: int = turn[d]
	Sfx.play("k_door", 0.5, 1.7)
	var from := p.position.z; var to: float = at[d].z + (OPEN if opening else 0.0)
	e.tw.tween(0.30, func(k: float): if turn[d] == mine: p.position.z = lerpf(from, to, 1.0 - pow(1.0 - k, 3.0)), func(): Sfx.play("k_thud", 0.35, 1.3))
	if opening: e.tw.later(0.12, func(): Sfx.play("k_rattle", 0.35, 0.8))
	if d == "drawer_d": e.tw.tween(0.7, func(k: float): _part("towel").rotation.x = -_wobble(k, 2.5) * 0.35)

func _towel() -> void:
	Sfx.play("k_paper", 0.8, 0.6)
	e.tw.tween(1.0, func(k: float):
		_part("towel").rotation.x = -absf(_wobble(k, 1.5)) * 0.9
		_part("towel").rotation.z = _wobble(k, 2.0) * 0.12)

## A tub hops in its hole and a few bits jump out
func _tub(n: String, cols: Array) -> void:
	var p := _part(n)
	Sfx.play("k_squish", 1.0, 0.9)
	e.tw.tween(0.5, func(k: float):
		p.position = at[n] + Vector3(0, sin(minf(1.0, k * 1.7) * PI) * 0.035, 0)
		p.rotation.z = _wobble(k, 2.5) * 0.06)
	_bits(at[n] + Vector3(0, 0.04, 0), cols)

func _rustle(n: String) -> void:
	var p := _part(n)
	Sfx.play("k_paper", 0.8, 1.4)
	e.tw.tween(1.1, func(k: float):
		p.rotation.z = _wobble(k, 4.0) * 0.16
		p.rotation.x = _wobble(k, 3.0) * 0.08)

func _flutter(n: String) -> void:
	var p := _part(n)
	Sfx.play("k_paper", 0.7, 1.15)
	e.tw.tween(1.4, func(k: float):
		p.rotation.x = -absf(_wobble(k, 3.0)) * 0.7
		p.rotation.z = _wobble(k, 4.0) * 0.03)

## The window shade: pull it down, or let it go and it whizzes up. Clicked on its way, it turns round from where it is
func _shade() -> void:
	shade_down = not shade_down
	turn["shade"] = turn.get("shade", 0) + 1
	var mine: int = turn.shade
	var from := shade_k; var to := 1.0 if shade_down else 0.0
	if shade_down: Sfx.play("k_ratchet", 0.7, 0.8)
	else: Sfx.play("k_paper", 0.9, 0.7)
	var far := maxf(0.25, absf(to - from))
	e.tw.tween((0.75 if shade_down else 0.42) * far, func(k: float):
		if turn.shade == mine: _set_shade(lerpf(from, to, 1.0 - pow(1.0 - k, 2.0) if shade_down else k * k)),
		func():
			if turn.shade != mine: return
			Sfx.play("k_thud", 0.35, 1.0 if shade_down else 1.5)
			# a little bounce at the end
			var way := -0.03 if shade_down else 0.05
			e.tw.tween(0.3, func(k: float): if turn.shade == mine: _set_shade(to + sin(k * PI) * (1.0 - k) * way)))

## Put the shade k of the way down: the hem hangs there, and the cloth above it goes as far as the roll
func _set_shade(k: float) -> void:
	shade_k = k
	var up := (1.0 - k) * SHADE_DROP
	_part("shade_hem").position = at.shade_hem + Vector3(0, up, 0)
	_part("shade_roll").rotation.x = -k * 9.0
	var roll: float = at.shade_roll.y
	var tall: float = (roll - at.shade_hem.y) / SHADE_STRIPS
	for i in SHADE_STRIPS:
		var s := _part("shade_s%d" % i)
		s.position = at["shade_s%d" % i] + Vector3(0, up, 0)
		var shows := clampf((roll - s.position.y) / tall, 0.0, 1.0)
		s.visible = shows > 0.01
		s.scale.y = maxf(shows, 0.01)

func _honk() -> void:
	var p := _part("van")
	Sfx.play("k_horn", 0.8)
	e.tw.tween(0.7, func(k: float):
		p.position = at.van + Vector3(0, absf(sin(k * TAU)) * 0.22 * (1.0 - k), 0)
		p.rotation.z = _wobble(k, 3.0) * 0.03)

## A little hop and a smile
func _hello(who: String) -> void:
	var p = e.get(who)
	if p.walk > 0.0 or p.base > 0.001: return                    # (busy)
	Sfx.play("k_pop", 0.6, {"kid": 1.35, "mom": 1.0, "dad": 0.75}[who])
	var was: String = p.mood
	p.set_mood("grin")
	e.tw.tween(0.36, func(k: float): p.base = sin(k * PI) * (0.07 if who == "kid" else 0.03), func(): p.base = 0.0)
	e.tw.later(1.4, func(): if was != "grin" and e.state != "served": p.set_mood("open"))


# ---------- self-test: ending.gd's --test-ending calls this ----------

## Click every toy where it shows on the screen; returns how many went wrong
func check(shot: Callable) -> int:
	var bad := 0
	for t in toys:
		# somewhere on it that shows: its middle, or another spot if something stands in front
		var pos := Vector2(-1, -1)
		for b in _boxes(t):
			for q in [Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.85, 1.0), Vector3(0.5, 0.15, 1.0), Vector3(0.15, 0.5, 1.0), Vector3(0.85, 0.5, 1.0), Vector3(0.2, 0.8, 1.0), Vector3(0.8, 0.8, 1.0), Vector3(0.97, 0.9, 1.0), Vector3(0.03, 0.9, 1.0)]:
				var at_: Vector2 = e.cam.unproject_position(b.position + b.size * q)
				if pos.x < 0 and find(at_) == t and e.get_viewport().get_visible_rect().grow(-4).has_point(at_) and not e._hit_tub(at_): pos = at_
		var ok := pos.x >= 0
		if not ok: print("(%s: %s, on the screen at %s)" % [t.id, _boxes(t), e.cam.unproject_position(_mid(t))]); pos = e.cam.unproject_position(_mid(t))
		e._mouse(pos)
		e._mouse(pos, true); e._mouse(pos, false)
		await e._wait(0.42)
		if shot.is_valid(): await shot.call("toy_" + t.id)
		print(("PASS " if ok else "FAIL ") + "clicking " + t.id)
		if not ok: bad += 1
	await e._wait(1.6)
	for t in toys:
		for p in t.parts:
			var n := String(p.name)
			if out.has(n) or t.id == "shade": continue
			if p.position.distance_to(at[n]) > 0.002 or absf(wrapf(p.rotation.z, -PI, PI)) > 0.01: print("FAIL %s isn't back in place" % n); bad += 1
	if not drawer_out: print("FAIL the till's drawer is out"); bad += 1
	if out.size() != 4: print("FAIL all four drawers are out"); bad += 1
	if shot.is_valid(): await shot.call("toy_all_open")
	bad += await _check_shade(shot)
	_till()
	for d in out.keys(): _pull(d)
	await e._wait(0.6)
	for d in ["drawer_a", "drawer_b", "drawer_c", "drawer_d"]:
		if _part(d).position.distance_to(at[d]) > 0.002: print("FAIL %s shuts" % d); bad += 1
	# the tip jar is the tip jar, all over (its top edge used to be the till)
	var jar: AABB = toys.filter(func(t): return t.id == "tips")[0].boxes[0]
	for q in [Vector3(0.5, 0.9, 1.0), Vector3(0.75, 0.6, 1.0), Vector3(0.25, 0.3, 1.0)]:
		var hit = find(e.cam.unproject_position(jar.position + jar.size * q))
		if hit == null or hit.id == "till": print("FAIL the tip jar at %s" % q); bad += 1
	if _part("drawer").position.distance_to(at.drawer) > 0.002: print("FAIL the drawer shuts"); bad += 1
	return bad

## The shade's own test: it's down when this starts (the clicks above pulled it)
func _check_shade(shot: Callable) -> int:
	var bad := [0]
	var is_so := func(ok: bool, what: String):
		print(("PASS " if ok else "FAIL ") + what)
		if not ok: bad[0] += 1
	var hem := func() -> float: return _part("shade_hem").position.y
	var low: float = at.shade_hem.y; var high: float = low + SHADE_DROP
	# a bit of the van that you'd see through the window (with no shade there, and beside the family)
	var shade: Dictionary = toys.filter(func(t): return t.id == "shade")[0]
	var van: AABB = toys.filter(func(t): return t.id == "van")[0].boxes[0]
	var cab := Vector2(-1, -1)
	toys.erase(shade)
	for i in 40:
		for j in 8:
			var p: Vector2 = e.cam.unproject_position(van.position + van.size * Vector3(i / 39.0, 0.3 + j * 0.08, 1.0))
			var q: Vector3 = e.cam.project_position(p, 1.0) - e.cam.global_position
			var x: float = e.cam.global_position.x + q.x * (e.FZ - e.cam.global_position.z) / q.z      # (where it crosses the front wall)
			var t = find(p)
			if cab.x < 0 and x > -1.6 and x < -0.2 and t and t.id == "van": cab = p
	toys.append(shade)
	if cab.x < 0: print("FAIL some of the van shows in the window"); return 1
	var ring := func() -> Vector2: return e.cam.unproject_position(_boxes(shade)[1].get_center())
	var at_spot := func(p: Vector2) -> String: var t = find(p); return t.id if t else "nothing"
	is_so.call(shade_down and absf(hem.call() - low) < 0.002, "the shade is all the way down")
	is_so.call(at_spot.call(cab) == "shade", "you can't honk the van through it (%s)" % at_spot.call(cab))
	if shot.is_valid(): await shot.call("shade_down")
	e._mouse(ring.call(), true); await e._wait(0.2)              # let it go, and catch it on its way up
	var y1: float = hem.call()
	e._mouse(ring.call(), true); await e.get_tree().process_frame
	is_so.call(y1 > low + 0.02 and y1 < high - 0.02 and absf(hem.call() - y1) < 0.2, "a click on its way turns it round from there (%.2f, %.2f)" % [y1 - low, hem.call() - low])
	await e._wait(1.3)
	is_so.call(absf(hem.call() - low) < 0.002, "and it comes down again")
	if shot.is_valid(): _set_shade(0.55); await shot.call("shade_half"); _set_shade(1.0)
	e._mouse(ring.call(), true); await e._wait(1.0)
	is_so.call(not shade_down and absf(hem.call() - high) < 0.002, "it rolls up")
	is_so.call(at_spot.call(cab) == "van", "and the van is there to honk (%s)" % at_spot.call(cab))
	if shot.is_valid(): await shot.call("shade_up")
	return bad[0]
