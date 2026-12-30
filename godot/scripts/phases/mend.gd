extends Node3D
## Barn phase: Mend. Hurt the animal and you patch it up before it goes (Liam, Dec 28, from the wound care in
## horse videos): spray each sore spot, powder it, then bandage the hoof. It's the hoof's last step, and only
## there if you slipped (barn.gd hurt_horse adds it). The medicine comes out of the hoof's pay (Game.med_cost).
##
## 0 spray   hold the button over each sore spot till it's green
## 1 powder  click: one shake covers a spot
## 2 wrap    hold and wrap the hoof any way you like. You cover all of it yourself: nothing fills itself in, and it's
##           done when no gap is left and you let go (Liam, Dec 29). On a split hoof only the half that's hurt gets a
##           bandage, or each half its own if both are (Liam, Dec 30)
## Nothing glows unless you've stopped with something left to do, like the wall you trim (Liam, Dec 29).
## It moves on when you let go, never while the button is down. The phase contract is in phases/rag.gd.
## The spots are painted into the sole itself (hoof.gd wounds, sore, mist, dust); the bandage is made here.

const Pix := preload("res://scripts/look/pix.gd")
const Kit := preload("res://scripts/shoes/kit.gd")

const SPRAY_R := 14.0             # how wide the spray and the powder land, in sole grid points
const POWDER_R := 19.0
const SPRAY_RATE := 2.3           # how fast a spot fills in, per second of holding
const SHAKE := 0.34               # seconds one shake of the tin takes
const NEAR := 13.0                # a shake this near a spot lands on it
const COVERED := 0.78             # this much of a spot covered counts as done
const HINT_AFTER := [3.0, 1.5]    # seconds with nothing done before what's left glows: at first, and once you've done some
const BAND := 0.30                # how wide the bandage is
const FINE := 150.0               # its pixels for each unit
const SKIRT := 0.18               # how far it goes down over the wall
const GAP := 3                    # a bare bit narrower than twice this many of its pixels doesn't count as a gap
const TOOLS := ["med_spray", "med_powder", "med_wrap"]
const SIZES := [2.7, 3.1, 4.4]    # how big each is in your hand

var barn: Node3D
var step := -1                    # 0 spray, 1 powder, 2 wrap
var active := false
var down := false
var mouse := Vector2.ZERO
var tools: Array = []             # the three in your hand, one shown at a time
var trigger: Node3D               # the can's button
var trigger_up := Vector3.ZERO
var glows := []                   # one on each spot still to do
var puffs := []                   # mist and powder in the air: {node, from, to, t, life, size}
var since := 0.0                  # since the last bit of mist, or the last shake
var idle := 0.0                   # since you last got anything done
var time := 0.0
var dinged := false

## The bandage: a cloth over the hoof (or over one half of a split hoof) that only shows where you've wrapped it. It's
## laid out as you see it: u is right, v is up (the hoof itself is held upside down)
class Wrap:
	var node: MeshInstance3D
	var cloth: Image
	var tex: ImageTexture
	var dirty := false
	var mid := Vector2.ZERO           # its middle, in (u, v)
	var corner := Vector2.ZERO        # where the cloth picture's bottom left is, in (u, v)
	var part := PackedByteArray()     # each of its pixels: 0 off the hoof, 1 on the wall, 2 on the sole
	var on := PackedByteArray()       # ... and whether there's bandage on it
	var all := 0                      # how many are on the sole
	var got := 0                      # ... and how many of those are wrapped
	var done := false                 # no gaps left

var wraps: Array[Wrap] = []       # one, or two if both halves of a split hoof are hurt
var cur: Wrap                     # the one you're wrapping
var all: int:                     # both of them together
	get: return wraps.reduce(func(sum, w): return sum + w.all, 0)
var got: int:
	get: return wraps.reduce(func(sum, w): return sum + w.got, 0)
var roll := Vector2.INF           # where the roll is
var way := Vector2.RIGHT          # which way it's going
var spun := 0.0                   # how much has come off it
static var _puff_tex: Texture2D


func _ready() -> void:
	if Game.has_meta("sfx_mend"): return
	Game.set_meta("sfx_mend", true)
	Sfx.bake("spritz", func():
		Sfx.noise("highpass", randf_range(3600, 4400), 0.8, 0.13, 0.13, 0.02)
		Sfx.noise("bandpass", 1900, 0.9, 0.06, 0.09, 0.02))
	Sfx.bake("puff", func():
		Sfx.noise("lowpass", randf_range(700, 950), 0.9, 0.26, 0.1, 0.008)
		Sfx.noise("bandpass", 2600, 1.2, 0.05, 0.05, 0.004))


# ---------- phase contract ----------

func reset() -> void:
	active = false
	down = false
	step = -1
	hide_tools()
	for g in glows: g.queue_free()
	for w in wraps: w.node.queue_free()
	wraps.clear(); cur = null
	for p in puffs: p.node.queue_free()
	glows.clear(); puffs.clear()

func begin() -> void:
	if tools.is_empty(): _build()
	active = true
	Game._lessons.erase("hurt")          # ("finish the hoof, then...": too late for that one)
	_go(0)

func hide_tools() -> void:
	for t in tools: t.visible = false

func on_input(e: InputEvent) -> void:
	mouse = e.position
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		down = e.pressed and active
		if down:
			Game.hint.emit("")
			roll = Vector2.INF
			if step == 1: _shake()
		else: _let_go()
	if active: _hold()


# ---------- the steps ----------

func _go(n: int) -> void:
	step = n
	down = false
	dinged = false
	idle = 0.0
	since = 9.0
	hide_tools()
	match n:
		0:
			Game.hint.emit("Hold to spray the sore spot" if Game.teach("step_spray") else "")
			for w in barn.hoof.wounds: glows.append(_glow(0.17, barn.hoof.at_grid(w.k)))
		1:
			Game.hint.emit("Click to shake powder on it" if Game.teach("step_powder") else "")
		2:
			for g in glows: g.queue_free()
			glows = [_glow(0.16, Vector3.ZERO)]
			var hurt := _hurt_claws()
			for c in hurt: _plan_cloth([c] if barn.hoof.cloven else barn.hoof.claws)
			cur = wraps[0]
			roll = Vector2.INF; way = Vector2.RIGHT; spun = 0.0
			var how := "Hold and wrap the whole hoof"
			if barn.hoof.cloven: how = "Hold and wrap the sore half" if hurt.size() == 1 else "Hold and wrap each half"
			Game.hint.emit(how if Game.teach("step_wrap") else "")
	Sfx.play("rag", 0.3)
	if barn.mouse_at != Vector2.INF:
		mouse = barn.mouse_at
		_hold()

func _glow(size: float, at: Vector3) -> MeshInstance3D:
	var g := Kit.glow(size)
	barn.hoof.add_child(g)
	g.position = barn.hoof.to_local(at) + Vector3(0, 0, 0.03)
	g.visible = false
	return g

## You let go of the button: on to the next step if this one's done (the tin finishes its shake first: _process)
func _let_go() -> void:
	if active and step == 0 and _covered(): _go(1)
	elif active and step == 2 and dinged: _wrapped()

func _covered() -> bool:
	return range(barn.hoof.wounds.size()).all(func(n): return barn.hoof.covered(n, step == 1) >= COVERED)

## The tool follows the mouse, on the hoof or off it
func _hold() -> void:
	var p = Kit.plane_hit(barn, mouse)
	hide_tools()
	if p == null: return
	var t: Node3D = tools[step]
	t.visible = true
	Kit.place_tool(t, barn.cam, p)
	if step == 0: t.position += Vector3(0.10, 0.045, 0.0)
	elif step == 1: t.position += Vector3(0.09, 0.12, 0.0)
	elif down: _unroll(_uv(mouse))

func _process(dt: float) -> void:
	time += dt
	_fly(dt)
	if step < 0: return
	if barn.phase != "mend" or Game.scene != "barn":
		hide_tools()
		return
	idle += dt
	since += dt
	_hint_glow()
	var at_work := down and active and not Game.paused
	match step:
		0:
			trigger.position = trigger.position.lerp(trigger_up + Vector3(0, -0.006 if at_work else 0.0, 0), minf(1.0, dt * 24.0))
			if at_work: _spray()
			elif dinged and not down and not Game.paused: _go(1)      # (you let go while the game was stopped, so _let_go never heard)
		1:
			var k := clampf(since / SHAKE, 0.0, 1.0)              # down hard, and back up
			tools[1].rotation.z = 2.25 + sin(k * TAU) * 0.42 * (1.0 - k)
			if dinged and not down and since > SHAKE + 0.1: _go(2)
		2:
			if dinged and not down and not Game.paused: _wrapped()      # (the same, if you let go of the bandage while stopped)
			tools[2].rotation.z = lerp_angle(tools[2].rotation.z, atan(way.y / way.x) if absf(way.x) > 0.01 else PI / 2, minf(1.0, dt * 14.0))
			for w in wraps:
				if w.dirty:
					w.dirty = false
					w.tex.update(w.cloth)

## You've stopped, and something's left: it glows
func _hint_glow() -> void:
	var some := got > all * 0.3 if step == 2 else range(glows.size()).any(func(n): return barn.hoof.covered(n, step == 1) >= COVERED)
	var fade := clampf((idle - HINT_AFTER[1 if some else 0]) / 0.6, 0.0, 1.0) if active and not dinged else 0.0
	var was: bool = step == 2 and not glows.is_empty() and glows[0].visible
	for n in glows.size():
		var g: MeshInstance3D = glows[n]
		g.visible = fade > 0.0 and (step == 2 or barn.hoof.covered(n, step == 1) < COVERED)
		g.scale = Vector3.ONE * (0.8 + 0.25 * sin(time * 5.0))
		g.material_override.albedo_color.a = fade
	if step == 2 and fade > 0.0 and not was: glows[0].position = _bare_spot()

## Where on the sole the mouse is, or {} off the hoof
func _aim() -> Dictionary:
	var from: Vector3 = barn.cam.project_ray_origin(mouse); var dir: Vector3 = barn.cam.project_ray_normal(mouse)
	var h: Dictionary = barn.hoof.hit(from, dir)
	return h if not h.is_empty() else barn.hoof.over(from, dir)

func _spray() -> void:
	var h := _aim()
	if h.is_empty(): return
	var dt := minf(0.05, get_process_delta_time())
	var before := _done_so_far(false)
	barn.hoof.dust_disc(h.ci, h.cj, SPRAY_R, SPRAY_RATE * dt, false)
	if _done_so_far(false) > before: idle = 0.0
	Sfx.play("spritz", 0.8, 1.0, false, 0.0, 0.11)
	if since > 0.03:
		since = 0.0
		_puff(tools[0].to_global(Vector3(-0.01, 0, 0)), h.point, barn.hoof.MINT, randf_range(0.05, 0.10), 0.2, 0.05)
	_ding()

func _done_so_far(powder: bool) -> float:
	var sum := 0.0
	for n in barn.hoof.wounds.size(): sum += barn.hoof.covered(n, powder)
	return sum

## One shake of the tin: a good puff of powder, enough for the spot under it (Liam, Dec 29: not holding it for ages)
func _shake() -> void:
	if dinged or since < SHAKE * 0.6: return
	since = 0.0
	Sfx.play("puff", 0.9)
	var h := _aim()
	if h.is_empty(): return
	var to := Vector2(h.ci, h.cj)
	for n in barn.hoof.wounds.size():
		var w: Dictionary = barn.hoof.wounds[n]
		if barn.hoof.covered(n, true) < COVERED and w.at.distance_to(Vector2(h.ci, h.cj)) < NEAR: to = w.at; break
	var before := _done_so_far(true)
	barn.hoof.dust_disc(to.x, to.y, POWDER_R, 1.6, true)
	if _done_so_far(true) > before: idle = 0.0
	for i in 12: _puff(tools[1].to_global(Vector3(randf_range(-0.012, 0.012), 0.004, 0)), h.point, barn.hoof.POWDER, randf_range(0.05, 0.14), randf_range(0.25, 0.5), 0.11)
	_ding()

## Every spot's covered: a little ding, once, so you know that's all of them
func _ding() -> void:
	if dinged or not _covered(): return
	dinged = true
	Sfx.play("ding", 0.5, 1.2)


# ---------- mist and powder in the air ----------

func _puff(from: Vector3, to: Vector3, col: Color, size: float, life: float, spread: float) -> void:
	if _puff_tex == null:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		for y in 8:
			for x in 8:
				var d := Vector2(x - 3.5, y - 3.5).length()
				img.set_pixel(x, y, Color(1, 1, 1, 0.75 if d < 2.6 else (0.45 if d < 4.0 and (x + y) % 2 == 0 else 0.0)))
		_puff_tex = ImageTexture.create_from_image(img)
	var s := Sprite3D.new()
	s.texture = _puff_tex
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.modulate = col
	s.pixel_size = 0.001
	barn.add_child(s)
	s.global_position = from
	puffs.append({"node": s, "from": from, "to": to + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), 0.03), "t": 0.0, "life": life, "size": size})

func _fly(dt: float) -> void:
	for i in range(puffs.size() - 1, -1, -1):
		var p: Dictionary = puffs[i]
		p.t += dt
		var k: float = p.t / p.life
		if k >= 1.0:
			p.node.queue_free()
			puffs.remove_at(i)
			continue
		p.node.global_position = p.from.lerp(p.to, 1.0 - pow(1.0 - k, 2))
		p.node.pixel_size = p.size / 8.0 * (0.35 + 0.65 * k)
		p.node.modulate.a = 0.85 * (1.0 - smoothstep(0.55, 1.0, k))


# ---------- the bandage ----------

## The mouse as (u, v) on the hoof
func _uv(at: Vector2) -> Vector2:
	var p = Kit.plane_hit(barn, at)
	if p == null: return Vector2.ZERO
	var l: Vector3 = barn.hoof.to_local(p)
	return Vector2(-l.x, -l.y)

## The halves of the hoof with a sore spot on them (a horse's hoof is all one)
func _hurt_claws() -> Array:
	var hoof: Node3D = barn.hoof
	return hoof.claws.filter(func(c): return hoof.wounds.any(func(w): return hoof.claw_at(w.at) == c))

## Make a cloth: it fits over these claws, dips into the hollow of the sole and tucks down over the wall, and none of
## it shows yet
func _plan_cloth(claws: Array) -> void:
	var hoof: Node3D = barn.hoof
	var wr := Wrap.new()
	var pts := PackedVector2Array()
	for c in claws:
		for q in hoof.outline(c.outer, 8): pts.append(-hoof.T(q.x, q.y))
	pts = Geometry2D.convex_hull(pts)
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts: box = box.expand(p)
	box = box.grow(SKIRT + 0.02)
	wr.corner = box.position
	var w := ceili(box.size.x * FINE); var h := ceili(box.size.y * FINE)
	wr.cloth = Image.create(w, h, false, Image.FORMAT_RGBA8)
	wr.cloth.fill(Color("dfcba6", 0.0))
	wr.tex = ImageTexture.create_from_image(wr.cloth)
	# how far out the hoof's edge is, each way from the middle
	var mid := box.get_center()
	wr.mid = mid
	var edge := PackedFloat32Array()
	for i in 72:
		var ray := Vector2.from_angle(i * TAU / 72) * 4.0
		var far := 0.1
		for k in pts.size() - 1:
			var x = Geometry2D.segment_intersects_segment(mid, mid + ray, pts[k], pts[k + 1])
			if x != null: far = maxf(far, mid.distance_to(x))
		edge.append(far)
	wr.part.resize(w * h); wr.on.resize(w * h)      # (all 0)
	for y in h:
		for x in w:
			var v := wr.corner + Vector2(x + 0.5, y + 0.5) / FINE - mid
			var past := v.length() - edge[posmod(roundi(v.angle() / TAU * 72), 72)]
			if past < 0.0: wr.part[y * w + x] = 2; wr.all += 1
			elif past < SKIRT: wr.part[y * w + x] = 1
	# clear of the shoe and its nails, or of a two-part hoof's proud heels
	var top: float = hoof.z0 + (0.10 if hoof.cloven else (0.075 if Game.animal().shod else 0.03))
	var sag := 0.0 if hoof.cloven else 0.022
	# rings, middle to edge, then down the wall: [how far out (of the edge), further out by, down by, along the cloth by]
	var rings := [[0.0005, 0.0, 0.0, 0.0], [0.4, 0.0, 0.0, 0.0], [0.7, 0.0, 0.0, 0.0], [0.88, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0], [1.0, 0.022, 0.02, 0.03], [1.0, 0.03, 0.17, SKIRT]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings:
		for i in 72:
			var d := Vector2.from_angle(i * TAU / 72)
			var p: Vector2 = mid + d * (edge[i] * r[0] + r[1])
			var flat: Vector2 = mid + d * (edge[i] * r[0] + r[3])
			st.set_uv((flat - wr.corner) * FINE / Vector2(w, h))
			st.add_vertex(Vector3(-p.x, -p.y, top - sag * (1.0 - pow(r[0], 3.0)) - r[2]))
	for k in rings.size() - 1:
		for i in 72:
			var a := k * 72 + i; var b := k * 72 + (i + 1) % 72
			for q in [a, a + 72, b, b, a + 72, b + 72]: st.add_index(q)
	st.generate_normals()
	wr.node = MeshInstance3D.new()
	wr.node.name = "Bandage"
	wr.node.mesh = st.commit()
	wr.node.material_override = Pix.mat(wr.tex, Vector2(w, h), {"cutout": true, "two_sided": true, "rough": 1.0, "spec": 0.05, "levels": 12.0, "dither": 0.4})
	hoof.add_child(wr.node)
	wraps.append(wr)

## Plain cream crepe with a woven rib (no mint stripes: Liam, Dec 28). along, across: pixels
static func _crepe(along: int, across: int) -> Color:
	if posmod(along + posmod(across / 2, 2), 4) == 0: return Color("dfcba6")
	return Color("fffaf0") if posmod(along * 7 + across * 13, 23) == 0 else Color("f6ead0")

## The bandage nearest to here
func _nearest(at: Vector2) -> Wrap:
	var best := wraps[0]
	for w in wraps:
		if w.mid.distance_to(at) < best.mid.distance_to(at): best = w
	return best

## The roll goes to here, leaving bandage behind it. It stays on the half you started on: it only moves across to the
## other once that one's covered, or when you let go and start again there.
func _unroll(to: Vector2) -> void:
	if roll == Vector2.INF: cur = _nearest(to); roll = to; return
	if cur.done: cur = _nearest(to)
	var far := roll.distance_to(to)
	if far < 0.012: return
	var was := got
	var n := ceili(far / 0.02)
	var from := roll
	for i in n:
		var next := from.lerp(to, (i + 1.0) / n)
		var turned := way
		way = (way.lerp((to - from).normalized(), 0.34) if spun > 0.0 else (to - from)).normalized()
		if way == Vector2.ZERO: way = (to - from).normalized()       # (straight back the way it came)
		_lay(next, way, next.distance_to(roll) + 0.012 + absf(turned.angle_to(way)) * BAND * 0.5)
		roll = next
	spun += far
	tools[2].get_child(0).rotation.y = spun * 9.0
	if got > was:
		idle = 0.0
		Sfx.play("rag", 0.35, 1.15, false, 0.0, 0.32)
		if not cur.done and _no_gaps(cur):
			cur.done = true
			dinged = wraps.all(func(w): return w.done)      # that's all of it: let go when you like
			Sfx.play("ding", 0.5 if dinged else 0.35, 1.2 if dinged else 1.0)

## Is the whole sole wrapped? (Slivers too thin to notice don't count.)
func _no_gaps(wr: Wrap) -> bool:
	if wr.got < wr.all * 0.9: return false
	var w := wr.cloth.get_width(); var h := wr.cloth.get_height()
	for y in range(GAP, h - GAP, GAP):
		for x in range(GAP, w - GAP, GAP):
			var k := y * w + x
			if [k, k - GAP, k + GAP, k - GAP * w, k + GAP * w].all(func(q): return wr.part[q] == 2 and wr.on[q] == 0): return false
	return true

## A short piece of bandage ending here, `back` long
func _lay(at: Vector2, dir: Vector2, back: float) -> void:
	var w := cur.cloth.get_width(); var h := cur.cloth.get_height()
	var c := (at - cur.corner) * FINE
	var half := BAND * 0.5 * FINE; var long := back * FINE
	var side := dir.orthogonal()
	var reach := half + long + 2.0
	var run := int(spun * FINE + (at - roll).length() * FINE)
	for y in range(maxi(0, int(c.y - reach)), mini(h, int(c.y + reach) + 1)):
		for x in range(maxi(0, int(c.x - reach)), mini(w, int(c.x + reach) + 1)):
			var k := y * w + x
			if cur.part[k] == 0: continue
			var q := Vector2(x + 0.5, y + 0.5) - c
			var a := q.dot(dir)
			if a > 0.0 or a < -long: continue
			var b := absf(q.dot(side))
			if b > half + 1.6: continue
			var col := _crepe(run + int(a), int(q.dot(side) + 200.0))
			if b > half:                                     # the shade it throws on the bandage under it
				if cur.on[k] == 0: continue
				col = Color("b79a7c")
			elif b > half - 1.0: col = Color("b8967c")
			elif b > half - 2.0: col = Color("d9c29c")
			if cur.on[k] == 0:
				cur.on[k] = 1
				if cur.part[k] == 2: cur.got += 1
			cur.cloth.set_pixel(x, y, col)
	cur.dirty = true

## For the scene viewer only: close the last gaps
func _fill_in(wr: Wrap) -> void:
	var w := wr.cloth.get_width(); var h := wr.cloth.get_height()
	var on := wr.on
	var fill := PackedInt32Array()
	for k in on.size():
		if wr.part[k] == 0 or on[k] == 1: continue
		var x := k % w; var y := k / w
		if x >= 4 and on[k - 4] == 1 or x < w - 4 and on[k + 4] == 1 or y >= 4 and on[k - 4 * w] == 1 or y < h - 4 and on[k + 4 * w] == 1: fill.append(k)
	for k in fill:
		wr.on[k] = 1
		if wr.part[k] == 2: wr.got += 1
		wr.cloth.set_pixel(k % w, k / w, _crepe(k % w, k / w))
	wr.dirty = true

## The middle of the biggest gap, to glow, in the hoof's space
func _bare_spot() -> Vector3:
	var best := Vector2.ZERO; var most := -1
	for wr in wraps:
		var w := wr.cloth.get_width(); var h := wr.cloth.get_height()
		for cy in range(8, h, 14):
			for cx in range(8, w, 14):
				var bare := 0
				for y in range(maxi(0, cy - 18), mini(h, cy + 19), 4):
					for x in range(maxi(0, cx - 18), mini(w, cx + 19), 4):
						if wr.part[y * w + x] == 2 and wr.on[y * w + x] == 0: bare += 1
				if bare > most: most = bare; best = wr.corner + Vector2(cx, cy) / FINE
	return Vector3(-best.x, -best.y, barn.hoof.z0 + 0.14)

## All wrapped, and it's done (no heart sticker on the end: Liam, Dec 28)
func _wrapped() -> void:
	active = false
	down = false
	hide_tools()
	var n: int = barn.hoof_no
	barn.later(0.2, func():                          # (a short look at it; Liam, Dec 30: 0.55 felt long)
		if n == barn.hoof_no and barn.phase == "mend" and not barn.done: barn.next_phase())


# ---------- the tools ----------

func _build() -> void:
	for n in 3:
		var root := Node3D.new()
		root.name = TOOLS[n]
		var m: Node3D = load("res://models/%s.glb" % TOOLS[n]).instantiate()
		m.scale = Vector3.ONE * SIZES[n]
		root.add_child(m)
		Kit.as_hand_tool(root)
		root.visible = false
		barn.cam.add_child(root)
		tools.append(root)
	trigger = tools[0].find_child("trigger", true, false)
	trigger_up = trigger.position
	tools[0].rotation = Vector3(-0.2, -0.65, 0.2)         # nozzle to the left and in, at the hoof, not out at you (Liam)
	tools[1].rotation = Vector3(0.6, 0, 2.25)             # tipped over, lid in toward the hoof
	tools[2].rotation.x = 0.5                             # so you can see it's a roll

## Straight to the end, for the scene viewer: treated and bandaged, and it stays there
func finish_now() -> void:
	for w in barn.hoof.wounds:
		for powder in [false, true]: barn.hoof.dust_disc(w.at.x, w.at.y, SPRAY_R, 1.0, powder)
	_go(2)
	for wr in wraps:
		var mid := wr.mid.x if barn.hoof.cloven else 0.0
		var wide := 0.6 if barn.hoof.cloven else 1.0       # (half a hoof: shorter turns)
		for n in 5:
			var v := 0.44 - n * 0.22
			roll = Vector2.INF; spun = n * 0.3
			for k in 9:
				var to := Vector2(mid + (0.75 - k * 0.1875) * wide * (1 if n % 2 else -1), v + (0.10 if n % 2 else -0.10) * wide * (k / 4.0 - 1.0))
				if k == 0: roll = to; cur = wr
				else: cur.done = false; _unroll(to)
		for n in 40: _fill_in(wr)
		wr.tex.update(wr.cloth)
	barn.done = true
	_wrapped()
