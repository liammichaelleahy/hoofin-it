extends Node
## Things to play with in the shop (Liam, Dec 27: "more elements should be interactive"). Click the till and its
## crank turns, it rings up a price and the drawer springs out (click again to shut it); ring the bell; shake the
## jars; drop a coin in the tip jar; make the cones hop; pull a napkin; swing the pony picture; spin the lucky
## horseshoe. Nothing here changes the story: ending.gd passes on clicks whenever you aren't holding the tub.
##
## Each toy: {id, box (where to click, in the room), parts (they lift a little under the mouse), act}
## The parts are their own pieces of shop_props.glb and shop_front.glb (blender/shop_set/build.py, part()).

const Geo := preload("res://scripts/kitchen/geo.gd")
const Look := preload("res://scripts/ui/look.gd")
const OPEN := 0.15                  # how far the till's drawer slides out

var e: Node                         # the ending
var toys := []
var over = null                     # the toy under the mouse
var at := {}                        # where each part belongs
var price: Label3D
var drawer_out := false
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
	_toy("till", ["crank"], _till, AABB(Vector3(0.70, 0.94, -0.10), Vector3(0.48, 0.42, 0.36)))
	_toy("bell", ["bell", "plunger"], _bell)
	_toy("jar_sprinkle", ["jar_sprinkle"], _shake.bind("jar_sprinkle", 1.15, [Color("e2485a"), Color("f7c23e"), Color("5fb8d8"), Color("6cc070"), Color("f28cb0")]))
	_toy("jar_cherry", ["jar_cherry"], _shake.bind("jar_cherry", 0.8, [Color("c8283a"), Color("e8485a")]))
	_toy("cones", ["cones", "top_cone"], _cones)
	_toy("tips", ["tips"], _tip)
	_toy("napkins", [], _napkin, AABB(Vector3(0.59, 0.94, 0.08), Vector3(0.14, 0.12, 0.11)))
	_toy("pony", ["pony"], _pony)
	_toy("lucky", ["lucky"], _lucky)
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
	if box != null: b = box
	else:
		for i in parts.size():
			var m: MeshInstance3D = _part(parts[i])
			var q: AABB = m.global_transform * m.get_aabb()
			b = q if i == 0 else b.merge(q)
		b = b.grow(0.015)
	var nodes := parts.map(func(n): return _part(n))
	for n in parts: if not at.has(n): at[n] = _part(n).position
	toys.append({"id": id, "box": b, "parts": nodes, "act": act, "up": 0.0})


# ---------- the mouse ----------

## The toy at a spot on the screen, or null
func find(pos: Vector2):
	var o: Vector3 = e.cam.project_ray_origin(pos)
	var d: Vector3 = e.cam.project_ray_normal(pos)
	var best = null; var near := 1e9
	for t in toys:
		var hit = t.box.intersects_ray(o, d)
		if hit != null and o.distance_to(hit) < near: near = o.distance_to(hit); best = t
	return best

func hover(pos: Vector2) -> bool:
	over = find(pos)
	return over != null

func leave() -> void:
	over = null

func click(pos: Vector2) -> bool:
	var t = find(pos)
	if t == null: return false
	last_click = Time.get_ticks_msec() / 1000.0
	look_here = t.box.get_center()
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
	if drawer_out:                                       # push it shut
		drawer_out = false
		price.text = "0.00"
		e.tw.tween(0.16, func(k: float): dr.position = at.drawer + Vector3(0, 0, OPEN * (1.0 - k)), func(): Sfx.play("k_clank", 0.8))
		return
	drawer_out = true
	Sfx.play("k_ratchet")
	e.tw.tween(0.62, func(k: float): crank.rotation.x = 1.15 * (smoothstep(0.0, 0.42, k) - smoothstep(0.55, 1.0, k)))
	e.tw.later(0.27, func():
		if not drawer_out: return
		Sfx.play("k_chaching")
		price.text = "%d.%02d" % [randi_range(1, 9), [25, 50, 75, 95, 99].pick_random()]
		e.tw.tween(0.42, func(k: float):
			if drawer_out: dr.position = at.drawer + Vector3(0, 0, OPEN * (1.0 - pow(1.0 - k, 3.0) + 0.05 * sin(k * PI) * k))))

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
	var side := randf_range(-0.12, -0.04)               # (away from the till)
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


# ---------- self-test: ending.gd's --test-ending calls this ----------

## Click every toy where it shows on the screen; returns how many went wrong
func check(shot: Callable) -> int:
	var bad := 0
	for t in toys:
		var pos: Vector2 = e.cam.unproject_position(t.box.get_center())
		var got = find(pos)
		var ok: bool = got == t and e.get_viewport().get_visible_rect().has_point(pos) and not e._hit_tub(pos)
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
			if p.position.distance_to(at[n]) > 0.002 or absf(wrapf(p.rotation.z, -PI, PI)) > 0.01: print("FAIL %s isn't back in place" % n); bad += 1
	if not drawer_out: print("FAIL the drawer is out"); bad += 1
	e._mouse(e.cam.unproject_position(toys[0].box.get_center()), true); e._mouse(Vector2.ZERO, false)
	await e._wait(0.4)
	if _part("drawer").position.distance_to(at.drawer) > 0.002: print("FAIL the drawer shuts"); bad += 1
	return bad
