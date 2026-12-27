extends Node3D
## The kitchen: home in the evening. Open the freezer, buy recipes from the bins on its door,
## take out tonight's pint, turn it in your hands, pop the lid, eat it in three layers, then the
## lid goes back on and the empty pint goes in the trash. Then bed (or, once you've saved enough,
## opening day at your own shop).
##
## Ported from the demo's KITCHEN section: buildKitchen, enterKitchen, resetKitchen, openFreezer,
## buy, refreshBins, refreshPint, grabPint, popLid, endScoop, finishPint, disposePint, tossPint,
## trashLid, nightActions, spawnMist/updateMist, kitchenCam, and the kitchen parts of the pointer
## handlers and main loop.
##
## What happens when is kept in `state`, same names as the demo:
##   closed -> opening -> open -> toCenter -> lid -> popping -> scoop -> finishing -> tossing -> done

const Geo = preload("res://scripts/kitchen/geo.gd")
const Tex = preload("res://scripts/kitchen/kitchen_textures.gd")
const KitchenSfx = preload("res://scripts/kitchen/kitchen_sfx.gd")
const IceScript = preload("res://scripts/kitchen/ice.gd")
const PainterScript = preload("res://scripts/kitchen/painter.gd")
const TweensScript = preload("res://scripts/kitchen/tweens.gd")
const ScooperScript = preload("res://scripts/kitchen/scooper.gd")
const PickerScript = preload("res://scripts/kitchen/mix_picker.gd")
const Pix = preload("res://scripts/look/pix.gd")

const MIX_BIN_Y := [0.55, 0.08, -0.39]          # heights of the three mix-in bins on the freezer door
const W := 1.0                                  # freezer width, height, depth, wall thickness
const H := 1.9
const DP := 0.76
const TH := 0.05
const TRASH_TOP := Vector3(0.95, 0.62, 0.12)    # where the pint flies to, then drops in
const TRASH_INSIDE := Vector3(0.95, 0.22, 0.12)

@onready var cam: Camera3D = $Camera3D

var painter: PainterScript
var tw: TweensScript                     # tweens (little animations and timers)
var scooper: ScooperScript
var state := "closed"
var time := 0.0

var freezer: Node3D
var door: Node3D                 # the door's hinge
var bins := []                   # {group, tex, line, items}
var picker: PickerScript          # spending the pint's points (the points tag)
var pint: Node3D
var lid: Node3D
var ice: IceScript
var lab_tex: ImageTexture        # the label around the pint
var lid_tex: ImageTexture        # the top of the lid
var ajar := 0.0                  # 0..1: the shut door, open a crack under the mouse
var over_freezer := false
var fz_light: OmniLight3D        # the light inside the freezer
var cam_light: OmniLight3D       # a soft light near your face when you hold the pint
var ceil_light: OmniLight3D      # the ceiling light
var lamp: Node3D
var lamp_light: OmniLight3D
var home_pos: Vector3
var home_quat: Quaternion
var trash_lid: Node3D

var mist := []                   # {sprite, life, v}

# the camera eases toward (pos, look); cur_* is where it is right now
var cam_mode := "closed"
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var cur_pos := Vector3.ZERO
var cur_look := Vector3.ZERO

# turning the pint in your hands
var base_q := Quaternion.IDENTITY
var spin_a := 0.0
var spin_v := 0.0

# the mouse
var down := false
var start_pos := Vector2.ZERO
var last_x := 0.0
var drag_mode := ""              # "", "spin" or "lid" while holding the pint
var last_actions: Array = []     # the buttons we last asked for (the self-test presses them)


func _ready() -> void:
	visible = false              # hidden until the textures are drawn
	painter = PainterScript.new(); add_child(painter)
	tw = TweensScript.new(); add_child(tw)
	KitchenSfx.bake_all()
	Game.actions.connect(_remember_actions)
	for a in OS.get_cmdline_user_args():
		if a in ["--test-kitchen", "--test-mix", "--pint-labels", "--pint-looks", "--test-spoon"]: Game.day = 2      # a night with mix-ins
	_build_room()
	_build_freezer()
	_build_pint()
	_build_trash()
	_build_lights()
	_free_kits()
	scooper = ScooperScript.new(); add_child(scooper)
	scooper.setup(cam, ice)
	scooper.scooped.connect(_on_scooped)
	_build_mist()
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	picker = PickerScript.new()
	layer.add_child(picker)
	Game.changed.connect(_refresh_bins)
	get_viewport().size_changed.connect(_on_resize)
	_enter()
	if painter.busy(): await painter.flushed
	visible = true
	if "--test-kitchen" in OS.get_cmdline_user_args(): _self_test()
	if "--test-spoon" in OS.get_cmdline_user_args(): _test_spoon()
	if "--test-plain" in OS.get_cmdline_user_args(): _test_plain()
	if "--test-mix" in OS.get_cmdline_user_args(): _test_mix()
	if "--pint-labels" in OS.get_cmdline_user_args(): _pint_labels()
	if "--pint-looks" in OS.get_cmdline_user_args(): _pint_looks()

func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _remember_actions(list: Array) -> void:
	last_actions = list

## Evening at home starts (demo: enterKitchen + resetKitchen)
func _enter() -> void:
	Game.scene = "kitchen"
	state = "closed"
	kitchen_cam("closed")
	cur_pos = cam_pos; cur_look = cam_look
	_place_cam()
	Game.hint.emit("")
	Game.give_pint_points()
	# (the demo also set the progress card to the pint, but kept it hidden at home: no pint meter)
	Game.actions.emit(_bed())                    # no button for the freezer: you click the freezer itself (Liam, Dec 26)
	if Game.plain_night(): Game.hint.emit("Click the freezer to open it")
	Game.changed.emit()


# =====================================================================
#   building the room (demo: buildKitchen)
# =====================================================================

func _add(node: Node3D, pos: Vector3, parent: Node = null) -> Node3D:
	node.position = pos
	(parent if parent else self).add_child(node)
	return node

func _box(w: float, h: float, d: float, pos: Vector3, mats, parent: Node = null) -> MeshInstance3D:
	return _add(Geo.mesh(Geo.box(w, h, d), mats), pos, parent)

## One part of the kitchen's Blender models (blender/kitchen/build.py; kitchen_<file>.glb), in painted pixels
var _kits := {}
func _part(file: String, part: String, parent: Node = null, pos := Vector3.ZERO, per_cm := 1.5, opts := {}) -> Node3D:
	if not _kits.has(file): _kits[file] = load("res://models/kitchen_%s.glb" % file).instantiate()
	var src: Node3D = _kits[file].find_child(part, true, false)
	if src == null and _kits[file].name == part: src = _kits[file]
	var n: Node3D = src.duplicate()
	n.transform = Transform3D.IDENTITY
	n.rotation_order = EULER_ORDER_XYZ
	Pix.paint_model(n, per_cm, {"rough": 0.8, "spec": 0.25, "dither": 0.35, "levels": 13.0}.merged(opts, true))
	return _add(n, pos, parent)

func _free_kits() -> void:
	for k in _kits.values(): k.free()
	_kits.clear()

## A painted picture in big pixels: px is how many pixels across and down one whole picture
func _pic(w: int, h: int, fn: Callable, px: Vector2, opts := {}) -> ShaderMaterial:
	return Pix.mat(painter.paint(w, h, fn), px, {"rough": 0.95, "spec": 0.1, "dither": 0.35, "levels": 13.0}.merged(opts, true))

func _build_room() -> void:
	# the floor and wall keep their sizes; one tile is 31 cm, one strip of wallpaper 1.67 m
	var fl := _add(Geo.mesh(Geo.plane(10, 8), _pic(256, 256, Tex.tile, Vector2(176, 176), {"uv": Vector2(8, 6.4), "rough": 0.5, "spec": 0.4})), Vector3.ZERO)
	fl.rotation.x = -PI / 2
	_add(Geo.mesh(Geo.plane(10, 4), _pic(256, 256, Tex.paper_wall, Vector2(256, 256), {"uv": Vector2(6, 2.4)})), Vector3(0, 2, -0.84))
	for x in [1.15, 1.8, 2.45]:
		_part("cabinets", "cab_low", null, Vector3(x, 0.45, -0.5))
		_part("cabinets", "cab_wall", null, Vector3(x, 2.05, -0.65))
	_part("cabinets", "pantry", null, Vector3(-1.2, 1.15, -0.52))
	for i in 10: _part("cabinets", "skirt", null, Vector3(i - 4.5, 0.055, -0.825))
	_part("counter", "counter")          # the worktop, the window's frame and curtains, and everything standing about
	# the window: the night sky with the moon, drawn small so its pixels show, without lighting
	var sky := Geo.basic(Color.WHITE, painter.paint(128, 104, Tex.night))
	sky.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_add(Geo.mesh(Geo.plane(1.0, 0.8), sky), Vector3(1.8, 1.38, -0.835))

func _build_freezer() -> void:
	freezer = Geo.group(self)
	_part("freezer", "freezer_shell", freezer)
	# frosty lining inside
	var frost := _pic(256, 256, Tex.frost, Vector2(140, 140), {"uv": Vector2(1, 1.4), "glow": Color("10202c")})
	_frost_plane(frost, W - 2 * TH, H - 0.19, Vector3(0, (H + 0.14) / 2, -DP + TH + 0.002), 0.0, 0.0)
	_frost_plane(frost, DP - TH, H - 0.19, Vector3(-W / 2 + TH + 0.002, (H + 0.14) / 2, -DP / 2 + TH / 2), 0.0, PI / 2)
	_frost_plane(frost, DP - TH, H - 0.19, Vector3(W / 2 - TH - 0.002, (H + 0.14) / 2, -DP / 2 + TH / 2), 0.0, -PI / 2)
	_frost_plane(frost, W - 2 * TH, DP - TH, Vector3(0, H - TH - 0.002, -DP / 2 + TH / 2), PI / 2, 0.0)
	_frost_plane(frost, W - 2 * TH, DP - TH, Vector3(0, 0.142, -DP / 2 + TH / 2), -PI / 2, 0.0)
	# glass shelves
	var glass := Geo.glass(Color("bfe0ee"), 0.42)
	for y in [0.62, 1.04, 1.46]:
		_box(W - 2 * TH - 0.01, 0.015, DP - 0.16, Vector3(0, y, -DP / 2 - 0.02), glass, freezer)
		_box(W - 2 * TH - 0.01, 0.022, 0.012, Vector3(0, y, -0.105), Geo.basic(Color("6fa9cc")), freezer)      # its front edge
	# a few frozen things for company
	_part("goods", "food_box", freezer, Vector3(-0.2, 1.468, -0.42), 1.8).rotation.y = 0.2
	_part("goods", "food_ice", freezer, Vector3(0.2, 0.628, -0.36), 1.8).rotation.y = -0.12
	_part("goods", "food_peas", freezer, Vector3(-0.23, 0.628, -0.4), 1.8).rotation.y = 0.25

	# the door, hinged on its left edge
	door = Geo.group(freezer)
	door.position = Vector3(-W / 2, H / 2, 0)
	_part("door", "door_leaf", door, Vector3.ZERO, 1.7, {"rough": 0.45, "spec": 0.4})
	# a drawing on the door, held by a magnet: the ice cream shop you're saving for
	var note := _add(Geo.mesh(Geo.plane(0.17, 0.21), _pic(68, 84, Tex.drawing, Vector2(68, 84))), Vector3(0.3, 0.28, 0.0855), door)
	note.rotation.z = 0.06
	_add(Geo.mesh(Geo.sphere(0.014, 8, 5), Geo.phong(Color("d8432f"), 60)), Vector3(0.305, 0.375, 0.088), door)

	_build_mix_bins()

## The three mix-in bins on the inside of the door: a card each, and a few of the goods
func _build_mix_bins() -> void:
	for i in Game.MIX_LINES.size():
		var line: Dictionary = Game.MIX_LINES[i]
		var bg := Geo.group(door)
		bg.position = Vector3(W / 2, MIX_BIN_Y[i], -0.075)
		_part("goods", "bin", bg, Vector3.ZERO, 1.7, {"rough": 0.6})
		var lt := painter.paint(256, 96, func(c): Tex.mix_label(c, line))
		var lmat := Geo.lam(Color.WHITE, lt)
		lmat.emission_enabled = true
		lmat.emission = Color("222222")
		var label := _add(Geo.mesh(Geo.plane(0.58, 0.2175), lmat), Vector3(0, 0, -0.062), bg)
		label.rotation.y = PI
		var items := _goods(bg, {"swirl": "good_choc", "crunch": "good_brittle"}.get(line.id, "good_dough"))
		bins.append({"group": bg, "tex": lt, "line": line, "items": items})
	_refresh_bins()

## Three of the goods standing in a bin, either side of its card
func _goods(bg: Node3D, part: String) -> Array:
	var items := []
	for j in 3:
		var it := _part("goods", part, bg, Vector3([-0.375, -0.315, 0.355][j], 0.075, [-0.012, 0.018, 0.0][j]), 2.2)
		it.rotation = Vector3(0, PI + [0.35, -0.5, 0.3][j], [0.08, -0.1, 0.05][j])
		items.append(it)
	return items

func _frost_plane(mat: Material, w: float, h: float, pos: Vector3, rx: float, ry: float) -> void:
	_add(Geo.mesh(Geo.plane(w, h), mat), pos, freezer).rotation = Vector3(rx, ry, 0)

## The pint: a waxed carton with a printed label and a lid (demo: buildKitchen's "the pint")
func _build_pint() -> void:
	pint = Geo.group(freezer)
	lab_tex = painter.paint(1024, 512, Tex.pint_label)
	var lab_mat := Pix.mat(lab_tex, Vector2(512, 256), {"rough": 0.55, "spec": 0.35, "levels": 14.0})
	lab_mat.set_shader_parameter("uv_offset", Vector2(0.5, 0))       # the middle of the label faces front
	var cardboard := _pic(128, 64, Tex.card, Vector2(128, 32), {"uv": Vector2(2, 1)})
	_add(Geo.mesh(Geo.cyl(0.15, 0.13, 0.3, 32, true), lab_mat), Vector3.ZERO, pint)
	_add(Geo.mesh(Geo.cyl(0.147, 0.128, 0.286, 32, true), _pic(256, 128, Tex.card, Vector2(320, 100), {"two_sided": true})), Vector3(0, (0.147 - 0.139) / 2, 0), pint)
	_add(Geo.mesh(Geo.circle(0.128, 28), cardboard), Vector3(0, -0.138, 0), pint).rotation.x = -PI / 2
	_add(Geo.mesh(Geo.circle(0.13, 24), cardboard), Vector3(0, -0.15, 0), pint).rotation.x = PI / 2
	_add(Geo.mesh(Geo.torus(0.1495, 0.0062, 8, 32), cardboard), Vector3(0, 0.15, 0), pint).rotation.x = PI / 2
	lid = Geo.group(pint)
	lid.position.y = 0.15
	lid_tex = painter.paint(512, 512, Tex.lid_top)
	var stripe := _pic(64, 32, Tex.stripe, Vector2(40, 14), {"uv": Vector2(16, 1), "rough": 0.6})
	var top := Pix.mat(lid_tex, 224, {"rough": 0.6, "spec": 0.3, "levels": 14.0})
	_add(Geo.mesh(Geo.cyl(0.1575, 0.1595, 0.036, 32), [stripe, top, cardboard]), Vector3(0, 0.012, 0), lid).rotation.y = PI / 2      # (its lettering reads upright in your hand)
	_add(Geo.mesh(Geo.torus(0.1555, 0.0045, 8, 32), cardboard), Vector3(0, 0.0305, 0), lid).rotation.x = PI / 2     # the lid's rolled rim
	ice = IceScript.new()
	pint.add_child(ice)
	pint.position = Vector3(0.14, 1.04 + 0.0075 + 0.15, -0.36)
	pint.rotation.y = -0.35
	home_pos = pint.position
	home_quat = pint.quaternion

## The kitchen bin with a step pedal and a hinged lid (demo: buildTrash)
func _build_trash() -> void:
	var g := Geo.group(self)
	g.position = Vector3(0.95, 0, 0.12)
	_part("things", "trash_can", g, Vector3.ZERO, 1.7, {"rough": 0.45, "spec": 0.5})
	trash_lid = Geo.group(g)
	trash_lid.position = Vector3(0, 0.485, -0.16)
	_part("things", "trash_lid", trash_lid, Vector3.ZERO, 1.7, {"rough": 0.45, "spec": 0.5})

func _build_lights() -> void:
	# warm ceiling light, cool moonlight through the window. Brightened to match the barn (Liam, Dec 13):
	# a stronger, warmer ceiling light and a lighter room (kitchen.tscn: ambient, fog, saturation 1.08).
	# The window keeps its night sky: it's your evening at home.
	ceil_light = OmniLight3D.new()
	ceil_light.omni_range = 10.0; ceil_light.omni_attenuation = 1.2
	_add(ceil_light, Vector3(0.6, 2.7, 1.8))
	_build_lamp()
	apply_light()
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("9fb6e0"); moon.light_energy = 0.25
	add_child(moon)
	moon.look_at_from_position(Vector3(2, 2, 1), Vector3.ZERO)
	# the freezer's own light, off until the door opens
	fz_light = OmniLight3D.new()
	fz_light.light_color = Color("e6f6ff"); fz_light.light_energy = 0.0; fz_light.omni_range = 2.6; fz_light.omni_attenuation = 1.2
	_add(fz_light, Vector3(0, 1.3, 0.12), freezer)          # (in front of the shelves: against the back wall it burned the top half white)
	cam_light = OmniLight3D.new()
	cam_light.light_color = Color("fff0dd"); cam_light.light_energy = 0.0; cam_light.omni_range = 3.0; cam_light.omni_attenuation = 1.5
	_add(cam_light, Vector3(0.3, 0.4, 0.2), cam)

## A standing lamp in the corner left of the pantry (Liam: between it and the freezer felt cramped): a round base, a thin brass pole
## and a cream drum shade that glows, with a warm yellow light inside it
func _build_lamp() -> void:
	lamp = Geo.group(self)
	lamp.position = Vector3(-1.95, 0, -0.6)
	_part("things", "lamp", lamp, Vector3.ZERO, 1.5, {"rough": 0.45, "spec": 0.5})
	_part("things", "lamp_shade", lamp, Vector3.ZERO, 1.5, {"glow": Color("c98a34"), "two_sided": true})
	_add(Geo.mesh(Geo.sphere(0.035, 10, 8), Geo.basic(Color("fff2c4"))), Vector3(0, 1.45, 0), lamp)      # the bulb
	lamp_light = OmniLight3D.new()
	lamp_light.light_color = Color("ffc65c"); lamp_light.light_energy = 1.6
	lamp_light.omni_range = 3.2; lamp_light.omni_attenuation = 1.3
	lamp_light.shadow_enabled = true      # so the freezer's side wall keeps the lamp out of its frosty inside
	_add(lamp_light, Vector3(0, 1.45, 0.05), lamp)

## The kitchen's light: warm, with the lamp (Liam, Dec 13: "I like the warmer light")
func apply_light() -> void:
	var env: Environment = $WorldEnvironment.environment
	ceil_light.light_color = Color("ffdca0"); ceil_light.light_energy = 2.1
	env.ambient_light_color = Color(0.52, 0.43, 0.32)
	env.background_color = Color(0.24, 0.18, 0.12)
	env.fog_light_color = env.background_color

## Cold mist that rolls out of the open freezer (demo: K.mist, spawnMist)
func _build_mist() -> void:
	var dot := Tex.soft_dot()
	var mat := Geo.additive(dot)
	for i in 70:
		var s := Sprite3D.new()
		s.texture = dot
		s.material_override = mat
		s.pixel_size = 0.35 / 64.0
		s.modulate = Color.BLACK
		add_child(s)
		mist.append({"sprite": s, "life": 9.0, "v": Vector3.ZERO})

func _spawn_mist(i: int, burst := false) -> void:
	var d: Dictionary = mist[i]
	d.life = randf_range(0, 0.4) if burst else 0.0
	d.sprite.position = Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 1.6), randf_range(-0.1, 0.1))
	d.v = Vector3(randf_range(-0.12, 0.12), randf_range(-0.22, -0.05), randf_range(0.15, 0.45))

func _update_mist(dt: float) -> void:
	var open := state != "closed"
	for i in mist.size():
		var d: Dictionary = mist[i]
		d.life += dt
		if d.life > 3:
			if open and randf() < 0.02: _spawn_mist(i)
			else:
				d.sprite.modulate = Color.BLACK
				continue
		d.sprite.position += d.v * dt
		var f := maxf(0.0, sin(minf(1.0, d.life / 3.0) * PI)) * 0.16
		d.sprite.modulate = Color(f * 0.9, f, f * 1.05)


# =====================================================================
#   labels on the bins and the pint
# =====================================================================

## Redraw the bin cards and the pint for the mix-ins you have now
func _refresh_bins() -> void:
	for b in bins:
		var line: Dictionary = b.line
		b.group.visible = not Game.plain_night()                     # the bins arrive with the second night's pint
		painter.paint(256, 96, func(c): Tex.mix_label(c, line), b.tex)
		for j in 3: b.items[j].visible = j >= Game.mix[line.id]      # used ones went into the pint
	_refresh_pint()
	if ice and (state == "open" or state == "lid"): ice.make_ice()

## Redraw the pint's label and lid with the new flavour (demo: refreshPint)
func _refresh_pint() -> void:
	painter.paint(1024, 512, Tex.pint_label, lab_tex)
	painter.paint(512, 512, Tex.lid_top, lid_tex)


func set_label(n: int) -> void:
	Tex.label_look = n
	_refresh_pint()


# =====================================================================
#   what you do
# =====================================================================

## Swing the freezer door open; the camera moves in to look at the bins and the pint (demo: openFreezer)
func open_freezer() -> void:
	if state != "closed": return
	state = "opening"
	Sfx.play("k_door")
	Game.hint.emit("")
	var from := cur_pos; var from_l := cur_look
	var from_a := door.rotation.y
	kitchen_cam("open")
	var to_p := cam_pos; var to_l := cam_look
	tw.tween(1.15, func(k: float):
		var e := Geo.ease_out(k)
		door.rotation.y = lerpf(from_a, -2.5, e)
		fz_light.light_energy = 0.7 * e
		cur_pos = from.lerp(to_p, Geo.ease_in_out(k))
		cur_look = from_l.lerp(to_l, Geo.ease_in_out(k)),
		_shelves)
	for i in mist.size(): _spawn_mist(i, true)
	Game.actions.emit(_bed())

## The freezer is yours: pick mix-ins, or take the pint. The first night there's just the plain pint
## (Liam, Dec 26), so no bins on the door and no points.
func _shelves() -> void:
	state = "open"
	if picker: picker.set_open(not Game.plain_night())
	Game.actions.emit(_bed())

## The way to skip the pint, on every night but the first: nobody should miss that one
func _bed() -> Array:
	return [] if Game.plain_night() else [{"label": "Go to bed", "fn": Game.go_to_bed}]

## Spend a point on bin i's line (demo: buy)
func buy(i: int) -> void:
	var b: Dictionary = bins[i]
	var line: Dictionary = b.line
	if Game.spend_mix(line.id):
		Sfx.play("k_coin")
		Game.float_text.emit(line.levels[Game.mix[line.id] - 1].name + "!", b.group.global_position, "gold")
	elif Game.mix_points <= 0:
		Game.float_text.emit("No points left", b.group.global_position, "")
	elif Game.mix[line.id] < 3:
		Game.float_text.emit("Next pint", b.group.global_position, "")

## Take the pint out and hold it in front of you (demo: grabPint)
func grab_pint() -> void:
	if state != "open": return
	state = "toCenter"
	if picker: picker.set_open(false)
	Game.hint.emit("")
	Sfx.play("k_pop")
	pint.reparent(cam, true)
	var from_p := pint.position; var from_q := pint.quaternion
	var to_p := Vector3(0, -0.03, -0.95 / minf(1.0, _aspect() * 1.1) * 0.95)
	var to_q := Geo.quat(0.22, 0, 0)
	tw.tween(0.9, func(k: float):
		var e := Geo.ease_in_out(k)
		pint.position = from_p.lerp(to_p, e)
		pint.quaternion = from_q.slerp(to_q, e)
		cam_light.light_energy = 0.9 * e,
		func():
			state = "lid"
			base_q = to_q; spin_a = 0.0; spin_v = 0.0
			if Game.day == 1: Game.hint.emit("Drag up on the lid")
			Game.actions.emit(_bed()))

## The lid pops off and flies away; the pint tips toward you, ready to eat (demo: popLid)
func pop_lid() -> void:
	state = "popping"
	Sfx.play("k_pop")
	Game.hint.emit("")
	var p0 := lid.position
	tw.tween(0.6, func(k: float):
		lid.position = Vector3(p0.x + k * 0.22, p0.y + sin(k * PI * 0.8) * 0.22 + k * 0.05, p0.z + k * 0.12)
		lid.rotation = Vector3(k * 1.2, 0, -k * 1.8),
		func(): lid.visible = false)
	var from_p := pint.position; var from_q := pint.quaternion
	var d := 0.147 / (0.364 * minf(1.0, _aspect())) / 0.7
	var to_p := Vector3(0, -0.055, -(d + 0.12))
	var to_q := Geo.quat(PI / 2 - 0.24, 0, 0)
	tw.tween(1.0, func(k: float):
		var e := Geo.ease_in_out(k)
		pint.position = from_p.lerp(to_p, e)
		pint.quaternion = from_q.slerp(to_q, e),
		func():
			state = "scoop"
			scooper.enabled = true
			if Game.day == 1: Game.hint.emit("Drag to scoop"))

## A spoonful came out: eat it (demo: endScoop)
func _on_scooped() -> void:
	Sfx.play("k_munch")
	scooper.eat(tw)
	if not ice.done and ice.vol / ice.vol0 < 0.025: _finish_pint()

## The last 2.5% melts away; the pint is done (demo: finishPint)
func _finish_pint() -> void:
	ice.done = true
	state = "finishing"
	scooper.enabled = false
	var start := ice.h.duplicate()
	tw.tween(0.6, func(t: float): ice.melt(start, t))
	ice.vol = 0.0
	Game.hint.emit("")
	Sfx.play("k_coin")
	Game.actions.emit([])
	tw.later(0.65, _dispose_pint)

## The lid comes back and settles on upright so you can read it, holds a beat, then the pint
## turns to go (demo: disposePint)
func _dispose_pint() -> void:
	state = "tossing"
	Game.hint.emit("")
	scooper.hide_all()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	lid.visible = true
	var lp0 := Vector3(0.32, 0.55, 0.18); var lp1 := Vector3(0, 0.15, 0)
	# turn the lid so its lettering reads upright to you, whichever way you spun the pint
	var cam_up := cam.global_transform.basis.y.normalized()
	var pq := pint.global_transform.basis.get_rotation_quaternion()
	var spin := 0.0; var bd := -2.0
	var a := 0.0
	while a < TAU:
		var v := pq * Vector3(0, 0, -1).rotated(Vector3.UP, a)
		var dd := v.dot(cam_up)
		if dd > bd: bd = dd; spin = a
		a += PI / 48
	tw.tween(0.45, func(k: float):
		var e := Geo.ease_out(k)
		lid.position = lp0.lerp(lp1, e)
		lid.rotation = Vector3(1.2 * (1 - e), spin, -1.8 * (1 - e)),
		func():
			Sfx.play("k_pop")
			# hold a moment so you can read the lid before it goes in the bin
			tw.later(0.55, func():
				var q0 := pint.quaternion; var q1 := Geo.quat(0.25, 0.3, 0)
				var p0 := pint.position; var p1 := Vector3(0.05, -0.04, p0.z * 0.92)
				tw.tween(0.45, func(k2: float):
					var e2 := Geo.ease_in_out(k2)
					pint.quaternion = q0.slerp(q1, e2)
					pint.position = p0.lerp(p1, e2),
					_toss_pint)))

## The pint arcs across into the trash: the bin lid opens, it drops in, the lid shuts (demo: tossPint)
func _toss_pint() -> void:
	pint.reparent(self, true)
	cam_light.light_energy = 0.0
	kitchen_cam("trash")
	var from := pint.position; var to := TRASH_TOP
	var ctrl := from.lerp(to, 0.5)
	ctrl.y = maxf(from.y, to.y) + 0.45
	var q0 := pint.quaternion; var q1 := Geo.quat(-2.2, 0.8, 0.6)
	tw.later(0.65, func():
		_trash_lid(true)
		Sfx.play("k_clank", 0.5))
	tw.tween(1.05, func(k: float):
		var a := (1 - k) * (1 - k); var b := 2 * (1 - k) * k; var c := k * k
		pint.position = from * a + ctrl * b + to * c
		pint.quaternion = q0.slerp(q1, k)
		pint.scale = Vector3.ONE * (1 - 0.5 * Geo.ease_in_out(k)),
		func():
			var p0 := pint.position
			tw.tween(0.22, func(k2: float): pint.position = p0.lerp(TRASH_INSIDE, k2 * k2), func():
				pint.visible = false
				Sfx.play("k_thud")
				_trash_lid(false, 0.16)
				tw.later(0.7, func():
					kitchen_cam("open")
					state = "done"
					Game.actions.emit(night_actions()))))

func _trash_lid(open: bool, dur := 0.18) -> void:
	var r0 := trash_lid.rotation.x; var r1 := -1.25 if open else 0.0
	tw.tween(dur, func(k: float): trash_lid.rotation.x = r0 + (r1 - r0) * (Geo.ease_out(k) if open else k * k),
		Callable() if open else func(): Sfx.play("k_clank"))

## The buttons once the pint is done: sleep, or open the shop when you've saved enough (demo: nightActions)
func night_actions() -> Array:
	# the front end owns these buttons (Sleep, and "Open <shop>" once you've saved enough, which
	# shows the Opening day card and starts the ending)
	return Game.night_actions()


# =====================================================================
#   camera (demo: kitchenCam)
# =====================================================================

func _aspect() -> float:
	var s := get_viewport().get_visible_rect().size
	return s.x / maxf(1.0, s.y)

## Where the camera should be for each moment; it eases there in _process
func kitchen_cam(mode := "") -> void:
	if mode != "": cam_mode = mode
	var a := _aspect()
	if cam_mode == "closed":
		var d := maxf(maxf(3.1, 0.7 / (0.364 * a)), 1.15 / 0.364)
		cam_pos = Vector3(0.15, 1.2, d); cam_look = Vector3(0, 1.0, 0)
	elif cam_mode == "trash":
		var d3 := maxf(1.75, 0.7 / (0.364 * a))
		cam_pos = Vector3(0.55, 1.0, d3); cam_look = Vector3(0.85, 0.32, 0)
	else:
		var d2 := maxf(maxf(2.8, 1.05 / (0.364 * a)), 1.05 / 0.364)
		cam_pos = Vector3(-0.25, 1.15, d2); cam_look = Vector3(-0.42, 1.0, 0.05)

func _on_resize() -> void:
	kitchen_cam()
	if state != "opening":
		cur_pos = cam_pos; cur_look = cam_look

func _place_cam() -> void:
	if cur_pos.distance_to(cur_look) < 1e-4: return     # not placed yet
	cam.position = cur_pos
	cam.look_at(cur_look)


# =====================================================================
#   every frame (demo: the kitchen half of loop())
# =====================================================================

func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	time += dt
	tw.step(dt)
	_update_mist(dt)
	if state != "opening":
		cur_pos = cur_pos.lerp(cam_pos, minf(1.0, dt * 3))
		cur_look = cur_look.lerp(cam_look, minf(1.0, dt * 3))
	_place_cam()
	if state == "closed":                        # the door comes open a crack under your mouse, so you can tell it opens
		ajar = move_toward(ajar, 1.0 if over_freezer else 0.0, dt * 6.0)
		door.rotation.y = -0.09 * Geo.ease_out(ajar)
	if state == "lid":
		if not down:
			spin_a += spin_v
			spin_v *= pow(0.04, dt)
		pint.quaternion = base_q * Quaternion(Vector3.UP, spin_a)


# =====================================================================
#   the mouse (demo: the kitchen parts of pointerdown / pointermove / endPtr)
# =====================================================================

func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	# keys 1 to 4 flip between the pint's looks (Liam, Dec 26: to pick from)
	if e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_1 and e.keycode < KEY_1 + Tex.LABELS.size():
		set_label(e.keycode - KEY_1)
		Game.toast.emit("Pint %d: %s" % [Tex.label_look + 1, Tex.LABELS[Tex.label_look]])
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _press(e.position)
		else: _release()
	elif e is InputEventMouseMotion:
		_move(e.position)

## How big a screen pixel is compared with the demo's (so drags feel the same on sharp screens)
func _px() -> float:
	return DisplayServer.screen_get_scale()

func _press(pos: Vector2) -> void:
	down = true; start_pos = pos; last_x = pos.x; drag_mode = ""
	if state == "closed":
		if _hit_freezer(pos) >= 0: open_freezer()
	elif state == "open":
		var what := _hit_open(pos)
		if what == "pint": grab_pint()
		elif what.begins_with("bin"): buy(int(what.substr(3)))
	elif state == "scoop":
		scooper.move(pos, true, true)

func _move(pos: Vector2) -> void:
	if state == "lid" and down:
		# sideways turns the pint in your hand; upward pulls the lid
		if drag_mode == "":
			var t := pos - start_pos
			if t.length() > 8 * _px(): drag_mode = "spin" if absf(t.x) > absf(t.y) else "lid"
		if drag_mode == "spin":
			var dxs := (pos.x - last_x) / _px() * 0.012
			spin_a += dxs; spin_v = dxs; last_x = pos.x
			Game.hint.emit("")
		elif drag_mode == "lid":
			var lift := clampf((start_pos.y - pos.y) / _px() / 110.0, 0, 1)
			lid.position.y = 0.15 + lift * 0.04
			lid.rotation.z = -lift * 0.15
			if lift >= 1: pop_lid()
	elif state == "scoop":
		scooper.move(pos, false, down)
		_cursor(scooper.spoon.visible, true)
	elif state == "open":
		_cursor(_hit_open(pos) != "")
	elif state == "closed":
		over_freezer = _hit_freezer(pos) >= 0
		_cursor(over_freezer)
	else:
		_cursor(false)

func _release() -> void:
	down = false
	if state == "lid":
		var y0 := lid.position.y; var r0 := lid.rotation.z
		tw.tween(0.25, func(k: float):
			lid.position.y = y0 + (0.15 - y0) * Geo.ease_out(k)
			lid.rotation.z = r0 * (1 - k))
	scooper.finish()

func _cursor(on: bool, tool := false) -> void:
	if tool: Input.set_default_cursor_shape(Input.CURSOR_CROSS if on else Input.CURSOR_ARROW)
	else: Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)

## Distance along the mouse ray to a box (given in node's own space), or -1 if it misses
func _ray_box(node: Node3D, center: Vector3, size: Vector3, pos: Vector2) -> float:
	var inv := node.global_transform.affine_inverse()
	var o: Vector3 = inv * cam.project_ray_origin(pos)
	var d: Vector3 = inv.basis * cam.project_ray_normal(pos)
	var lo := center - size / 2; var hi := center + size / 2
	var t0 := 0.0; var t1 := 1e9
	for a in 3:
		if absf(d[a]) < 1e-9:
			if o[a] < lo[a] or o[a] > hi[a]: return -1.0
			continue
		var ta := (lo[a] - o[a]) / d[a]; var tb := (hi[a] - o[a]) / d[a]
		t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
	return t0 if t0 <= t1 else -1.0

func _hit_freezer(pos: Vector2) -> float:
	return _ray_box(freezer, Vector3(0, H / 2, -DP / 2 + 0.035), Vector3(W, H, DP + 0.07), pos)

## What's under the mouse with the freezer open: "pint", "bin0".."bin3" or ""
func _hit_open(pos: Vector2) -> String:
	var best := ""; var best_t := 1e9
	var t := _ray_box(pint, Vector3(0, 0.01, 0), Vector3(0.32, 0.34, 0.32), pos)
	if t >= 0 and t < best_t: best = "pint"; best_t = t
	for i in bins.size():
		if not bins[i].group.visible: continue
		t = _ray_box(bins[i].group, Vector3(0, 0.03, -0.02), Vector3(W - 0.16, 0.22, 0.16), pos)
		if t >= 0 and t < best_t: best = "bin%d" % i; best_t = t
	return best


# =====================================================================
#   self-test:  -- --scene=kitchen --test-kitchen
#   Opens the freezer, spends three points, takes the pint, turns it, pops the lid, eats it all,
#   and watches it go in the trash, saving pictures along the way to user://kitchen_*.png
# =====================================================================

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://kitchen_%s.png" % name
	img.save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path), "  state=", state)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _click(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = pressed; ev.position = pos
	_unhandled_input(ev)

func _drag(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	_unhandled_input(ev)

## Click the middle of the freezer door
func _click_freezer() -> void:
	var at := cam.unproject_position(freezer.global_transform * Vector3(0, H / 2, 0.03))
	_drag(at)
	if not over_freezer: print("FAIL the freezer isn't under the mouse")
	_click(at, true); _click(at, false)

func _press_button(label_start: String) -> void:
	for a in last_actions:
		if String(a.label).begins_with(label_start):
			print("BUTTON ", a.label)
			a.fn.call()
			return
	print("TEST: no button starting with ", label_start, " in ", last_actions.map(func(x): return x.label))

func _self_test() -> void:
	print("ACTIONS ", last_actions.map(func(x): return x.label))
	await _wait(0.5)
	await _shot("1_closed")
	_click_freezer()
	await _wait(1.6)
	await _shot("2_open")
	# a point on each of the three bins
	Game.mix_points = 3
	for i in 3:
		var p := cam.unproject_position(bins[i].group.global_position)
		_click(p, true); _click(p, false)
		await _wait(0.4)
	print("MIX ", Game.mix, " POINTS ", Game.mix_points)
	await _wait(0.3)
	await _shot("3_bought")
	var pp := cam.unproject_position(pint.global_position)
	_click(pp, true); _click(pp, false)
	await _wait(1.2)
	await _shot("4_holding")
	# turn it sideways a bit, then pull the lid up
	var c := get_viewport().get_visible_rect().size / 2
	_click(c, true)
	for s in 20:
		_drag(c + Vector2(s * 6 * _px(), 0)); await get_tree().process_frame
	_click(c + Vector2(120 * _px(), 0), false)
	await _wait(0.8)
	await _shot("5_turned")
	_click(c, true)
	for s in 20:
		_drag(c - Vector2(0, s * 7 * _px())); await get_tree().process_frame
	_click(c - Vector2(0, 140 * _px()), false)
	await _wait(1.3)
	await _shot("6_lid_off")
	# eat it: each time press where the ice is highest and drag a little
	var n := 0
	var shots := 0
	while state == "scoop" and n < 400:
		n += 1
		var best := -1; var best_h := -1.0
		for k in ice.IM * ice.IM:
			if ice.used[k] and ice.h[k] > best_h and Vector2(ice.gx[k], ice.gz[k]).length() < 0.11:
				best_h = ice.h[k]; best = k
		var lp := Vector3(ice.gx[best], ice.h[best], ice.gz[best])
		var sp := cam.unproject_position(ice.global_transform * lp)
		_click(sp, true)
		for s in 6:
			_drag(sp + Vector2(s * 4, s * 2) * _px()); await get_tree().process_frame
		_click(sp + Vector2(24, 12) * _px(), false)
		await _wait(0.05)
		var eaten: float = 1.0 - ice.vol / ice.vol0
		if shots == 0 and eaten > 0.15: shots += 1; await _shot("7_layer1")
		elif shots == 1 and eaten > 0.5: shots += 1; await _shot("8_layer2")
		elif shots == 2 and eaten > 0.85: shots += 1; await _shot("9_layer3")
	print("SCOOPS ", n, " state=", state, " left=", ice.vol / ice.vol0)
	await _wait(1.2)
	await _shot("10_lid_back")
	await _wait(1.3)
	await _shot("11_tossing")
	await _wait(2.0)
	await _shot("12_done")
	print("ACTIONS ", last_actions.map(func(x): return x.label))
	get_tree().quit()


## Self-test: -- --full --scene=kitchen --test-mix
## Opens the freezer and spends points on the bins, with a picture before and after,
## to user://kitchen_mix_<n>.png
func _test_mix() -> void:
	await _wait(0.5)
	_click_freezer()
	await _wait(1.6)
	print("POINTS ", Game.mix_points, " MIX ", Game.mix)
	Game.mix = {"swirl": 0, "crunch": 0, "special": 0}; Game.mix_points = 3
	_refresh_bins()
	await _wait(0.4)
	await _shot("mix_0")
	for i in [0, 0, 2]:
		var p := cam.unproject_position(bins[i].group.global_position)
		_click(p, true); _click(p, false)
		await _wait(0.3)
	await _wait(0.6)
	await _shot("mix_1")
	print("POINTS ", Game.mix_points, " MIX ", Game.mix, " FLAVOR ", Tex.flavor_name())
	print("MIX " + ("ok" if Game.mix_points == 0 and Game.mix.swirl == 2 and Game.mix.special == 1 else "FAILED"))
	get_tree().quit()


## Self-test: -- --scene=kitchen --test-plain
## The first night: no mix-ins to buy, no way to skip it, and the plain pint eaten to the bottom by mouse.
## Pictures: user://kitchen_plain_*.png
func _test_plain() -> void:
	var fails := [0]              # (a list, so the little function below can change it)
	var check := func(ok: bool, what: String) -> void:
		if not ok: fails[0] += 1
		print(("PASS " if ok else "FAIL ") + what)
	var labels := func() -> Array: return last_actions.map(func(x): return x.label)
	await _wait(0.5)
	check.call(Game.day == 1 and Game.plain_night() and Game.mix_points == 0, "the first night: a plain pint, no points")
	check.call(labels.call() == [], "no buttons, just the freezer to click (%s)" % str(labels.call()))
	_click_freezer()
	await _wait(1.8)
	await _shot("plain_1_open")
	check.call(state == "open" and labels.call() == [], "freezer open, no Go to bed")
	check.call(bins.all(func(b): return not b.group.visible) and picker.box == null, "no bins on the door, no points tag")
	var at := cam.unproject_position(bins[0].group.global_position)
	_click(at, true); _click(at, false)
	check.call(state == "open" and Game.mix.values().max() == 0, "clicking where a bin would be does nothing")
	at = cam.unproject_position(pint.global_position)
	_click(at, true); _click(at, false)
	await _wait(1.3)
	await _shot("plain_2_hold")
	var c := get_viewport().get_visible_rect().size / 2
	_click(c, true)
	for i in 12: _drag(c - Vector2(0, i * 14 * _px()))
	_click(c, false)
	await _wait(1.4)
	await _shot("plain_3_lid_off")
	check.call(state == "scoop", "the lid's off (%s)" % state)
	var n := 0
	while state == "scoop" and n < 400:
		var best := 0; var top := -1.0
		for k in ice.IM * ice.IM:
			if ice.used[k] and ice.h[k] > top and Vector2(ice.gx[k], ice.gz[k]).length() < 0.11: top = ice.h[k]; best = k
		var p := cam.unproject_position(ice.global_transform * Vector3(ice.gx[best], top, ice.gz[best]))
		_drag(p); _click(p, true)
		for i in range(1, 24): _drag(p + Vector2(i * 4, i) * _px())
		_click(p, false)
		n += 1
		if n == 8: await _shot("plain_4_eating")
		await get_tree().process_frame
	check.call(state != "scoop", "eaten to the bottom (%d scoops)" % n)
	for i in 80:
		if state == "done": break
		await _wait(0.1)
	await _shot("plain_5_done")
	check.call(state == "done" and labels.call() == ["Sleep · Start day 2"], "then bed: %s" % str(labels.call()))
	print("PLAIN TEST DONE, %d failed" % fails[0])
	get_tree().quit()


## Self-test: -- --full --scene=kitchen --pint-labels
## Every pint label, plain and with everything in it, in your hand and from above, to user://kitchen_label_<n>_<mix>.png
func _pint_labels() -> void:
	await _wait(0.4)
	open_freezer()
	await _wait(1.5)
	await _shot("shelf")
	grab_pint()
	await _wait(1.1)
	for lv in [0, 3]:
		Game.mix = {"swirl": lv, "crunch": lv, "special": lv}
		for n in Tex.LABELS.size():
			set_label(n)
			base_q = Geo.quat(0.22, 0, 0)
			await _wait(0.15)
			await _shot("label_%d_%d" % [n + 1, lv])
	for n in Tex.LABELS.size():
		set_label(n)
		base_q = Geo.quat(1.2, 0, 0)
		await _wait(0.15)
		await _shot("lid_%d" % (n + 1))
	set_label(0)
	get_tree().quit()


## Self-test: -- --scene=kitchen --test-spoon
## Eats the pint in strokes this way and that, and checks every point of the spoon against the ice and the
## carton as it goes: none may be more than a sliver inside. Pictures go to user://kitchen_spoon_<n>.png
func _test_spoon() -> void:
	var pick := 4
	for a in OS.get_cmdline_user_args(): if a.begins_with("--seed="): pick = int(a.get_slice("=", 1))
	if "--all-in" in OS.get_cmdline_user_args(): Game.mix = {"swirl": 3, "crunch": 1 + pick % 3, "special": 1 + pick / 3 % 3}      # with chunks to keep out of
	seed(pick)                                     # --seed=5 and so on: other scoops
	await _wait(0.3)
	open_freezer(); await _wait(1.5)
	grab_pint(); await _wait(1.1)
	pop_lid(); await _wait(1.2)
	var mesh: Node3D = scooper.spoon.get_child(0)
	var verts: PackedVector3Array = mesh.mesh.get_faces()
	var worst := 0.0; var frames := 0; var bad := 0; var yaws := []; var shots := 0
	for n in 34:
		if state != "scoop": break
		# from the highest ice, a stroke in some direction
		var best := 0; var top := -1.0
		for k in ice.IM * ice.IM:
			if ice.used[k] and ice.h[k] > top and Vector2(ice.gx[k], ice.gz[k]).length() < 0.12: top = ice.h[k]; best = k
		var way := Vector2.from_angle(n * 2.4 + pick)
		var p0 := Vector2(ice.gx[best], ice.gz[best])
		for q in 16:
			var p := (p0 + way * q * 0.009).limit_length(0.125)
			var spot: Vector2 = cam.unproject_position(ice.global_transform * Vector3(p.x, ice.height_at(p.x, p.y), p.y))
			if q == 0: _click(spot, true)
			else: _drag(spot)
			await get_tree().process_frame
			if not scooper.spoon.visible or state != "scoop": break
			var t: Transform3D = ice.global_transform.affine_inverse() * mesh.global_transform
			var deep := 0.0; var was := 0.0; var where := Vector3.ZERO
			for v in verts:
				var w := t * v
				var r := Vector2(w.x, w.z).length()
				if r < ice.r_edge(w.y): deep = maxf(deep, ice.top_at(w.x, w.z) - w.y)
				elif w.y < 0.15: deep = maxf(deep, minf(r - ice.r_edge(w.y), 0.15 - w.y))
				if deep > was: was = deep; where = v
			if deep > 0.010: print("  clip %.1f mm: stroke %d step %d, bowl %s, steep %.2f, under it %.3f, at the spoon's %s" % [deep * 1000, n, q, scooper._at, scooper._pitch, ice.height_at(scooper._at.x, scooper._at.z), where])
			frames += 1; worst = maxf(worst, deep)
			if deep > 0.010: bad += 1
			yaws.append(rad_to_deg(scooper._yaw))
			if q in [1, 4, 8] and n % 9 == 0:
				shots += 1
				if DisplayServer.get_name() != "headless": await _shot("spoon_%d" % shots)
		_release()
		await _wait(0.1)
	yaws.sort()
	print("SPOON %d frames, deepest %.1f mm in, %d frames over 10 mm; handle turned from %.0f to %.0f degrees; %.0f%% left" % [frames, worst * 1000, bad, yaws[0], yaws[-1], 100 * ice.vol / ice.vol0])
	print("SPOON slowest pose %.1f ms, %d points" % [scooper.slowest / 1000.0, scooper._bowl.size()])
	print("SPOON TEST DONE, %d failed" % (1 if bad > 0 or frames < 100 else 0))
	get_tree().quit()

## Self-test: -- --full --scene=kitchen --pint-looks
## Opens the pint and shows it with every line at level 1, then 2, then 3, digging a few spoonfuls
## to show the mix-ins inside, to user://kitchen_pint_<level>.png
func _pint_looks() -> void:
	await _wait(0.5)
	Game.mix = {"swirl": 1, "crunch": 1, "special": 1}
	_click_freezer()
	await _wait(1.6)
	grab_pint()
	await _wait(1.2)
	pop_lid()
	await _wait(1.3)
	scooper.scooped.disconnect(_on_scooped)        # (keep each spoonful on the spoon, to look at)
	for lv in [1, 2, 3]:
		Game.mix = {"swirl": lv, "crunch": lv, "special": lv}
		ice.make_ice()
		_refresh_pint()
		await _wait(0.2)
		await _shot("pint_%d_top" % lv)
		for n in 4:
			var a := TAU * n / 4.0
			var lp := Vector3(cos(a) * 0.06, ice.height_at(cos(a) * 0.06, sin(a) * 0.06), sin(a) * 0.06)
			ice.start_scoop(lp)
			ice.scoop_to(lp.x, lp.z); ice.scoop_to(lp.x * 0.3, lp.z * 0.3)
			ice.active = false
		ice.flush()
		await _wait(0.3)
		await _shot("pint_%d" % lv)
		print("PINT ", lv, " ", Tex.flavor_name())
		var at := cam.unproject_position(ice.global_transform * Vector3(0.02, ice.height_at(0.02, 0.0), 0.0))
		scooper.move(at, true, true)
		for q in 12: scooper.move(at + Vector2(-q * 2, q) * _px(), false, ice.active)
		ice.active = false
		ice.flush()
		await _shot("pint_%d_spoon" % lv)
	get_tree().quit()
