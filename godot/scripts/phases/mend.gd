extends Node3D
## Barn phase: Mend. Hurt the animal and you patch it up before it goes (Liam, Dec 28, from the wound care in
## horse videos): spray each sore spot, powder it, then bandage the hoof. It's the hoof's last step, and only
## there if you slipped (barn.gd hurt_horse adds it). The medicine comes out of the hoof's pay (Game.med_cost).
##
## 0 spray   hold the button over each glowing spot till it's green
## 1 powder  the same with the powder tin: it comes out in puffs
## 2 wrap    drag back and forth across the hoof: each crossing lays one strip of bandage
## It moves on when you let go, never while the button is down. The phase contract is in phases/rag.gd.
## The spots are painted into the sole itself (hoof.gd wounds, sore, mist, dust); the bandage is made here.

const Pix := preload("res://scripts/look/pix.gd")
const Kit := preload("res://scripts/shoes/kit.gd")

const SPRAY_R := 14.0             # how wide the spray and the powder land, in sole grid points
const POWDER_R := 13.0
const SPRAY_RATE := 2.3           # how fast a spot fills in, per second of holding
const PUFF_EVERY := 0.2           # seconds between puffs of powder...
const PUFF := 0.42                # ...and how much each one covers
const COVERED := 0.78             # this much of a spot covered counts as done
const PASSES := 4                 # strips of bandage
const ACROSS := 6                 # points across each one
const TILT := 0.15                # how much they slant, one way and then the other
const TOOLS := ["med_spray", "med_powder", "med_wrap"]
const SIZES := [2.7, 3.1, 4.4]    # how big each is in your hand

var barn: Node3D
var step := -1                    # 0 spray, 1 powder, 2 wrap
var active := false
var down := false
var mouse := Vector2.ZERO
var tools: Array = []             # the three in your hand, one shown at a time
var trigger: Node3D
var glows := []                   # one on each spot still to do
var puffs := []                   # mist and powder in the air: {node, from, to, t, life, size}
var since := 0.0                  # since the last puff
var time := 0.0
var dinged := false

# the bandage. It's laid out as you see it: u is right, v is up (the hoof itself is held upside down)
var rim := PackedVector2Array()   # the hoof's outline
var bands := []                   # each strip: {lines: from its top edge to its bottom one, [v at the middle, left end, right end]; tilt, z}
var strips := []                  # the strips' meshes, one a band
var pass_n := 0
var going := 1                    # this strip runs to the right (1) or the left (-1)
var laid := 0.0                   # how far across it is, 0..1
var reach := 0.0                  # ...and how far your hand is
static var _puff_tex: Texture2D
static var _cloth: Texture2D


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
	for s in strips: s.queue_free()
	for p in puffs: p.node.queue_free()
	glows.clear(); strips.clear(); puffs.clear(); bands.clear()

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
			since = PUFF_EVERY
			if step == 2 and pass_n == 0 and laid == 0.0: going = 1 if _uv(mouse).x < 0.0 else -1      # start from the side you're on
		else: _let_go()
	if active: _hold()


# ---------- the steps ----------

func _go(n: int) -> void:
	step = n
	down = false
	dinged = false
	hide_tools()
	match n:
		0:
			Game.hint.emit("Spray the sore spot" if Game.teach("step_spray") else "")
			for w in barn.hoof.wounds: glows.append(_glow(0.17, barn.hoof.at_grid(w.k)))
		1:
			Game.hint.emit("Powder it" if Game.teach("step_powder") else "")
			for g in glows: g.visible = true
		2:
			Game.hint.emit("Drag back and forth to wrap it" if Game.teach("step_wrap") else "")
			for g in glows: g.queue_free()
			glows = [_glow(0.16, Vector3.ZERO)]
			_plan_bands()
	Sfx.play("rag", 0.3)
	if barn.mouse_at != Vector2.INF:
		mouse = barn.mouse_at
		_hold()

func _glow(size: float, at: Vector3) -> MeshInstance3D:
	var g := Kit.glow(size)
	barn.hoof.add_child(g)
	g.position = barn.hoof.to_local(at) + Vector3(0, 0, 0.03)
	return g

## You let go of the button: on to the next step if this one's done
func _let_go() -> void:
	if not active or step > 1 or not _covered(): return
	_go(step + 1)

func _covered() -> bool:
	return range(barn.hoof.wounds.size()).all(func(n): return barn.hoof.covered(n, step == 1) >= COVERED)

## The tool follows the mouse, on the hoof or off it
func _hold() -> void:
	var p = Kit.plane_hit(barn, mouse)
	hide_tools()
	if p == null: return
	var t: Node3D = tools[step]
	t.visible = true
	if step == 2 and down and pass_n < PASSES:       # the roll runs along its strip
		_pull()
		return
	Kit.place_tool(t, barn.cam, p)
	if step == 0: t.position += Vector3(0.10, 0.045, 0.0)
	elif step == 1: t.position += Vector3(0.09, 0.12, 0.0)

func _process(dt: float) -> void:
	time += dt
	_fly(dt)
	if step < 0: return
	if barn.phase != "mend" or Game.scene != "barn":
		hide_tools()
		return
	var pulse := 0.8 + 0.25 * sin(time * 5.0)
	if step < 2:
		for n in glows.size():
			glows[n].visible = active and barn.hoof.covered(n, step == 1) < COVERED
			glows[n].scale = Vector3.ONE * pulse
	elif not glows.is_empty():
		glows[0].visible = active and pass_n < PASSES
		glows[0].scale = Vector3.ONE * pulse
		if pass_n < PASSES: glows[0].position = _on_band(pass_n, going, 1.0 if down else 0.0) + Vector3(0, 0, 0.03)
	var on := down and active and not Game.paused
	if step == 0:
		trigger.rotation.z = lerpf(trigger.rotation.z, -0.32 if on else 0.0, minf(1.0, dt * 20.0))
		if on: _spray(dt)
	elif step == 1:
		if on: _powder(dt)
		tools[1].rotation.z = lerpf(tools[1].rotation.z, 2.25 + (sin(time * 32.0) * 0.16 if on else 0.0), minf(1.0, dt * 24.0))
	elif step == 2: _lay(dt)

## Where on the sole the mouse is, or {} off the hoof
func _aim() -> Dictionary:
	var from: Vector3 = barn.cam.project_ray_origin(mouse); var dir: Vector3 = barn.cam.project_ray_normal(mouse)
	var h: Dictionary = barn.hoof.hit(from, dir)
	return h if not h.is_empty() else barn.hoof.over(from, dir)

func _spray(dt: float) -> void:
	var h := _aim()
	if h.is_empty(): return
	barn.hoof.dust_disc(h.ci, h.cj, SPRAY_R, SPRAY_RATE * dt, false)
	Sfx.play("spritz", 0.8, 1.0, false, 0.0, 0.11)
	since += dt
	if since > 0.03:
		since = 0.0
		_puff(tools[0].to_global(Vector3(-0.01, 0, 0)), h.point, barn.hoof.MINT, randf_range(0.05, 0.10), 0.2, 0.05)
	_ding()

func _powder(dt: float) -> void:
	var h := _aim()
	if h.is_empty(): return
	since += dt
	if since < PUFF_EVERY: return
	since = 0.0
	barn.hoof.dust_disc(h.ci, h.cj, POWDER_R, PUFF, true)
	Sfx.play("puff", 0.9)
	for i in 7: _puff(tools[1].to_global(Vector3(randf_range(-0.012, 0.012), 0.004, 0)), h.point, barn.hoof.POWDER, randf_range(0.05, 0.13), randf_range(0.25, 0.5), 0.09)
	_ding()

## Every spot's covered: a little ding, once, so you know to let go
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

## Work out the strips: heel to toe, slanting one way and then the other, each running from edge to edge
func _plan_bands() -> void:
	var hoof: Node3D = barn.hoof
	rim.clear()
	var claws := []
	var lo := INF; var hi := -INF
	for c in hoof.claws:
		var pts := PackedVector2Array()
		for q in hoof.outline(c.outer, 8):
			var t: Vector2 = hoof.T(q.x, q.y)
			pts.append(-t)
			lo = minf(lo, -t.y); hi = maxf(hi, -t.y)
		claws.append(pts)
	bands.clear()
	pass_n = 0; laid = 0.0; reach = 0.0
	var tall := (hi - lo) / PASSES
	# clear of the shoe and its nails, or of a two-part hoof's proud heels
	var top: float = hoof.z0 + (0.10 if hoof.cloven else (0.075 if Game.animal().shod else 0.03))
	for n in PASSES:
		var mid := hi - tall * (n + 0.5)
		var tilt := TILT if n % 2 else -TILT
		var half := tall * 0.86
		var lines := []                      # several across it, so its ends follow the curve of the hoof
		for a in ACROSS + 1: lines.append(_line(claws, mid + half * (1.0 - 2.0 * a / ACROSS), tilt, -1 if a < ACROSS / 2.0 else 1))
		bands.append({"lines": lines, "tilt": tilt, "z": top + n * 0.005})
		var mi := MeshInstance3D.new()
		mi.name = "Bandage%d" % n
		mi.mesh = ArrayMesh.new()
		mi.material_override = Pix.mat(_cloth_tex(), Vector2(96, 24), {"two_sided": true, "rough": 1.0, "spec": 0.05, "levels": 12.0, "dither": 0.4})
		hoof.add_child(mi)
		strips.append(mi)

## Where the line v = at + tilt * u crosses the hoof's edge: [at, left u, right u]. A line past the hoof's
## end is brought in till it touches.
func _line(claws: Array, at: float, tilt: float, inward: int) -> Array:
	for tries in 60:
		var a := INF; var b := -INF
		for pts in claws:
			for i in pts.size():
				var p: Vector2 = pts[i]; var q: Vector2 = pts[(i + 1) % pts.size()]
				var fp := p.y - at - tilt * p.x; var fq := q.y - at - tilt * q.x
				if fp * fq > 0.0 or fp == fq: continue
				var u := lerpf(p.x, q.x, fp / (fp - fq))
				a = minf(a, u); b = maxf(b, u)
		if b - a > 0.12: return [at, a, b]
		at += inward * 0.01
	return [at, -0.1, 0.1]

## A spot on strip n, k of the way along (running to `way`), across: 0 its top edge, 1 its bottom one. In the hoof's space.
func _on_band(n: int, way: int, k: float, across := 0.5) -> Vector3:
	var b: Dictionary = bands[n]
	var f := k if way > 0 else 1.0 - k
	var l: Array = b.lines[roundi(across * ACROSS)]
	var u := lerpf(l[1], l[2], f)
	var p := Vector2(u, l[0] + b.tilt * u)
	var sag := (0.0 if barn.hoof.cloven else 0.022) * (1.0 - pow(absf(2.0 * k - 1.0), 3.0))          # pulled down a little into the hollow of the sole
	return Vector3(-p.x, -p.y, b.z - sag - 0.006 * pow(absf(2.0 * across - 1.0), 4.0))

## Your hand pulls the roll along this strip
func _pull() -> void:
	var b: Dictionary = bands[pass_n]
	var l: Array = b.lines[ACROSS / 2]
	var f := clampf((_uv(mouse).x - l[1]) / (l[2] - l[1]), 0.0, 1.0)
	reach = maxf(reach, f if going > 0 else 1.0 - f)

func _lay(dt: float) -> void:
	if pass_n >= PASSES or bands.is_empty(): return
	if down and not Game.paused:
		_pull()
		var was := laid
		laid = move_toward(laid, reach, dt * 4.5)
		if laid > was:
			Sfx.play("rag", 0.35, 1.15, false, 0.0, 0.32)
			_strip(pass_n, going, laid)
	# the roll sits at the loose end, turning as it goes
	var t: Node3D = tools[2]
	if t.visible and down:
		var at: Vector3 = barn.hoof.to_global(_on_band(pass_n, going, laid) + Vector3(0, 0, 0.03))
		Kit.place_tool(t, barn.cam, at)
		t.rotation.z = atan(bands[pass_n].tilt)
		t.get_child(0).rotation.y = laid * going * 7.0
	if laid < 0.97: return
	_strip(pass_n, going, 1.0)
	Sfx.play("settle", 0.18, 0.8)
	pass_n += 1
	going = -going
	laid = 0.0; reach = 0.0
	if pass_n == PASSES: _wrapped()

## Strip n, laid k of the way: a ribbon across the hoof with its ends tucked down over the wall
func _strip(n: int, way: int, k: float) -> void:
	var rows := []                 # [points across the ribbon, how far along the cloth]
	var steps := maxi(1, ceili(16 * k))
	var out := Vector3(-1, 0, 0) * way                # off the far end, in the hoof's space
	for tuck in [[0.03, 0.17], [0.022, 0.02]]: rows.append([0.0, -out * tuck[0] + Vector3(0, 0, -tuck[1]), -tuck[1]])
	for i in steps + 1: rows.append([k * i / steps, Vector3.ZERO, k * i / steps])
	if k >= 1.0:
		for tuck in [[0.022, 0.02], [0.03, 0.17]]: rows.append([1.0, out * tuck[0] + Vector3(0, 0, -tuck[1]), 1.0 + tuck[1]])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows:
		for a in ACROSS + 1:
			var p := _on_band(n, way, r[0], float(a) / ACROSS)
			st.set_uv(Vector2((p.x + (r[2] - clampf(r[2], 0.0, 1.0)) * -way) * 1.7 + n * 0.37, float(a) / ACROSS))
			st.add_vertex(p + r[1])
	for r in rows.size() - 1:
		for a in ACROSS:
			var i: int = r * (ACROSS + 1) + a
			var quad := [i, i + 1, i + ACROSS + 1, i + 1, i + ACROSS + 2, i + ACROSS + 1]
			if way > 0: quad.reverse()
			for q in quad: st.add_index(q)
	st.generate_normals()
	strips[n].mesh = st.commit()

## The cloth: cream crepe with a woven rib, and a mint thread along each edge
func _cloth_tex() -> Texture2D:
	if _cloth: return _cloth
	var img := Image.create(96, 24, false, Image.FORMAT_RGB8)
	for y in 24:
		for x in 96:
			var c := Color("f6ead0")
			if (x + (y / 2) % 2) % 4 == 0: c = Color("dfcba6")
			if (x * 7 + y * 13) % 23 == 0: c = Color("fffaf0")
			if y in [0, 23]: c = Color("a88672")
			elif y in [3, 20]: c = Color("6fdcc0") if x % 4 < 3 else Color("46b8a0")       # the spray's mint, woven in
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_cloth = ImageTexture.create_from_image(img)
	return _cloth

## All wrapped, and it's done (no heart sticker on the end: Liam, Dec 28)
func _wrapped() -> void:
	active = false
	down = false
	hide_tools()
	var n: int = barn.hoof_no
	barn.later(0.55, func():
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
	tools[0].rotation = Vector3(0.12, 0.35, 0.22)         # nozzle down and to the left, a little into the hoof
	tools[1].rotation = Vector3(-0.35, 0, 2.25)           # tipped over
	tools[2].rotation.x = 0.5                             # so you can see it's a roll

## Straight to the end, for the scene viewer: treated and bandaged, and it stays there
func finish_now() -> void:
	for w in barn.hoof.wounds:
		for powder in [false, true]: barn.hoof.dust_disc(w.at.x, w.at.y, SPRAY_R, 1.0, powder)
	_go(2)
	for n in PASSES: _strip(n, 1 if n % 2 == 0 else -1, 1.0)
	pass_n = PASSES
	barn.done = true
	_wrapped()
