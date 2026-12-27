extends Node3D
## Barn phase: Rag. Scrub the last of the mud off with a bunched-up checked rag.
## It takes over from the pick once the hoof is 95% clean and you lift the pick.
## Each rub thins the mud under it a little (more under the middle of the rag than its edge),
## so it takes a few passes. The cloth trails behind your hand and flutters as you scrub.
## Ported from the demo: startWipe, handleWipe, rubDisc (in hoof.gd), drawRag, dirtyRag,
## the rag model, animRag, finishWipe (in barn.gd).
##
## Phase contract (barn.gd drives this):
## - barn: the Barn node (set before begin). barn.hoof is the hoof (hoof.gd), barn.cam the camera.
## - reset(): a new hoof arrived; clear anything this phase left on the hoof.
## - begin(): this phase starts now.
## - on_input(e): mouse events while this phase is active (InputEventMouseButton / InputEventMouseMotion).
## - When done, call barn.next_phase() (here: barn.finish_wipe(), which does that after a beat).

const ToolLayer := preload("res://scripts/barn/tool_layer.gd")
const Tex := preload("res://scripts/barn/tex.gd")

const RUB_PX := 230.0         # pixels of rubbing to wipe away one layer under the middle of the rag
const RAG_R := 50.0           # how big the rag's rubbing patch is, in sole grid points
const GRIP := Vector2(0.06, 0.05)    # where your hand bunches the cloth up
const COLS := 22              # the cloth is a 22 x 18 grid of little squares
const ROWS := 18
const SMUDGES := false        # the demo's rag stays clean (no smudges); true makes it pick up dirt

var barn: Node3D
var rag: MeshInstance3D
var painter                   # the rag's picture, so it can get dirty (see dirty_rag)
var rag_tex: ImageTexture
var base_pos := PackedVector3Array()   # the cloth's resting shape
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var index := PackedInt32Array()
var mesh := ArrayMesh.new()
var vel := Vector2.ZERO       # how fast your hand is moving (pixels per second, roughly)
var pop := 1.0                # 0 -> 1 as the rag pops into your hand
var smear := 0.0
var active := false
var down := false
var last_mouse := Vector2.ZERO
var time := 0.0


func reset() -> void:
	active = false
	down = false
	if rag: rag.visible = false

## The rag takes the pick's place right where your hand is, with a little pop (demo startWipe)
func begin() -> void:
	if rag == null: _build()
	active = true
	down = false
	smear = 0.0
	draw_rag()
	var pick: Node3D = barn.pick
	if pick.visible:
		rag.position = pick.position + Vector3(0, 0, 0.05)
		rag.visible = true
	pick.visible = false
	pop = 0.0
	Sfx.play("rag", 0.35, 1.0, false, 0.0, 0.3)
	if Game.day == 1 and Game.hooves < 1: Game.hint.emit("Scrub off the rest")

func hide_rag() -> void:
	if rag: rag.visible = false

func on_input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		down = e.pressed
		if e.pressed: _wipe(e.position, true)
	elif e is InputEventMouseMotion:
		_wipe(e.position, false)

## Moving the rag; while the button is down it rubs the mud (demo handleWipe)
func _wipe(mouse: Vector2, press: bool) -> void:
	var d := mouse - last_mouse
	last_mouse = mouse
	var cam: Camera3D = barn.cam
	var hoof: Node3D = barn.hoof
	var from := cam.project_ray_origin(mouse); var dir := cam.project_ray_normal(mouse)
	var h: Dictionary = hoof.hit(from, dir)
	if h.is_empty(): h = hoof.over(from, dir)        # off the hoof, or between its halves: it stays in your hand
	if h.is_empty(): return
	rag.visible = true
	rag.position = cam.to_local(h.point) + Vector3(0, 0, 0.025 + 0.05)
	if not press: vel += (d * 60.0 - vel) * 0.35
	if not down or barn.done or press: return
	Game.hint.emit("")
	# dirt smears off gradually: each pass thins it, and it takes a couple of passes to come clean
	var dd := minf(60.0, d.length())
	var r: Dictionary = hoof.rub_disc(h.ci, h.cj, RAG_R, dd / RUB_PX)
	if r.touched:
		Sfx.play("rag", 0.35, 1.0, false, 0.0, 0.3)
		dirty_rag(ceili(r.touched * dd / 400.0))
		if r.removed: barn.update_meter()
		if r.removed > 6 and randf() < 0.5:
			var du := maxf(1.0, d.length())
			barn.spawn_crumb(h.point, Vector3(d.x / du * randf_range(0.6, 1.1), -d.y / du * randf_range(0.6, 1.1) + 0.3, randf_range(0.3, 0.6)),
				barn.layer_mat(hoof.stack[-1]), randf_range(0.3, 0.6))     # the bottom layer
	if hoof.mud <= maxi(2, int(hoof.mud0 * 0.002)):
		active = false
		barn.finish_wipe()


# ---------- the cloth ----------

## Paint the rag: cream cotton with a rust-red check (demo drawRag)
func draw_rag() -> void:
	painter = Tex.Painter.new(128, 128, Color("e9e1cf"))
	for i in range(0, 128, 16):
		painter.fill_rect(i, 0, 8, 128, Color8(169, 71, 42), 0.55)
		painter.fill_rect(0, i, 128, 8, Color8(169, 71, 42), 0.55)
	painter.speckle(400, ["5a4030"], 1, 2, 0.15, 0.35)
	if rag_tex == null: rag_tex = ImageTexture.create_from_image(painter.image())
	else: rag_tex.update(painter.image())

## The rag picks up a smudge of dirt every so often while you scrub (demo dirtyRag).
## Switched off, like the demo (SMUDGES = false): the rag stays clean.
func dirty_rag(n: int) -> void:
	if not SMUDGES: return
	smear += n
	if smear < 120: return
	smear = 0
	for i in 3:
		var a := randf_range(0.3, 0.55)
		var cx := randf_range(25, 105); var cy := randf_range(40, 110)
		var rx := randf_range(4, 14); var ry := randf_range(2, 7)
		for y in range(int(cy - ry), int(cy + ry) + 1):
			for x in range(int(cx - rx), int(cx + rx) + 1):
				if pow((x - cx) / rx, 2) + pow((y - cy) / ry, 2) <= 1.0:
					painter.blend(x, y, Color8(58, 38, 24), a)
	rag_tex.update(painter.image())

## Build the rag: a cloth grid bunched up where your hand grips it, with a few folds
## shaded in so it reads at low resolution (demo: the rag model)
func _build() -> void:
	draw_rag()
	for iy in ROWS + 1:
		for ix in COLS + 1:
			var x := -0.31 + ix * 0.62 / COLS
			var y := 0.25 - iy * 0.5 / ROWS
			var d := Vector2(x, y).distance_to(GRIP)
			var pull := maxf(0.0, 1.0 - d / 0.4) * 0.15
			x += (GRIP.x - x) * pull; y += (GRIP.y - y) * pull
			var z := maxf(0.0, 1.0 - d / 0.11) * 0.035 + sin(x * 70 + y * 30) * 0.006 * minf(1.0, d / 0.1) + randf_range(-0.002, 0.002)
			base_pos.append(Vector3(x, y, z))
			var fold := sin(x * 70 + y * 30)
			var sh := 0.9 + 0.08 * fold * minf(1.0, d / 0.1) + maxf(0.0, 1.0 - d / 0.11) * 0.1
			colors.append(Color(sh, sh, sh))
			uvs.append(Vector2(float(ix) / COLS, float(iy) / ROWS))
	for iy in ROWS:
		for ix in COLS:
			var a := iy * (COLS + 1) + ix
			var b := a + 1; var c := a + COLS + 1; var dd := c + 1
			index.append_array([a, b, c, b, dd, c])
	var m := StandardMaterial3D.new()
	m.albedo_texture = rag_tex
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	rag = MeshInstance3D.new()
	rag.name = "Rag"
	rag.mesh = mesh
	rag.material_override = m
	rag.rotation_order = EULER_ORDER_XYZ
	rag.rotation = Vector3(-0.25, 0.15, 0.3)
	rag.visible = false
	_shape(base_pos)
	barn.cam.add_child(rag)
	ToolLayer.apply(rag)     # the rag draws over the hoof, like the other tools

## Rebuild the cloth's mesh from point positions, working out how each point faces
func _shape(p: PackedVector3Array) -> void:
	var nrm := PackedVector3Array()
	nrm.resize(p.size())
	for iy in ROWS + 1:
		for ix in COLS + 1:
			var k := iy * (COLS + 1) + ix
			var right := p[iy * (COLS + 1) + mini(ix + 1, COLS)] - p[iy * (COLS + 1) + maxi(ix - 1, 0)]
			var up := p[maxi(iy - 1, 0) * (COLS + 1) + ix] - p[mini(iy + 1, ROWS) * (COLS + 1) + ix]
			nrm[k] = right.cross(up).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

## Every frame: the rag pops in, the loose cloth trails behind your hand and flutters while you
## scrub, and it leans the way you're moving (demo animRag)
func _process(dt: float) -> void:
	time += dt
	if rag == null or not rag.visible: return
	if pop < 1.0:
		pop = minf(1.0, pop + dt * 5)
		rag.scale = Vector3.ONE * (0.55 + 0.45 * (1.0 - pow(1.0 - pop, 3)))
	vel *= maxf(0.0, 1.0 - dt * 6)
	var sp := minf(1.0, vel.length() / 900.0)
	var p := PackedVector3Array()
	p.resize(base_pos.size())
	for v in base_pos.size():
		var b := base_pos[v]
		var d := minf(1.0, Vector2(b.x, b.y).distance_to(GRIP) / 0.3)
		var lag := d * d * 0.00004
		var ox := clampf(-vel.x * lag, -0.05, 0.05)
		var oy := clampf(vel.y * lag, -0.05, 0.05)
		p[v] = Vector3(b.x + ox, b.y + oy, b.z + sin(time * 14 + b.x * 45 + b.y * 20) * 0.004 * sp * d)
	_shape(p)
	rag.rotation.z += ((0.3 + clampf(vel.x * 0.0004, -0.35, 0.35)) - rag.rotation.z) * minf(1.0, dt * 8)
