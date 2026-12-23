extends Node
## The golden nail's moment (Liam, Dec 13). Once it's out of the hoof it stays in the barn, no
## card: the nail floats up to the middle of the screen, turning and shining, the barn behind it
## goes a little soft (depth of field), the screen shakes, and a voice from the heavens speaks,
## one line at a time (click to hurry it along). Then two buttons: join the gods on Olympus, or
## stay and open your shop.
##
## barn.gd makes one of these; finds.gd calls begin(nail_mesh) when the nail is pulled.

const Look := preload("res://scripts/ui/look.gd")
const Tex := preload("res://scripts/barn/tex.gd")
const BarnSet := preload("res://scripts/barn/barn_set.gd")

const FLY := 1.3                  # seconds for the nail to float up to the middle
const SPOT := Vector3(0, 0.035, -0.5)    # where it hangs, in front of the camera
const SIZE := 1.1                 # how much bigger it gets
# what the voice says (stand-in wording; Liam, Dec 13)
const LINES := [
	"Hello there. You found the nail.",
	"This nail was forged in the fires of Hephaestus himself. You have proven yourself the most worthy farrier.",
	"As your reward, we invite you to join us on Olympus.",
]
const LINE_AT := [1.8, 4.6, 9.0]  # seconds after the pull that each line starts
const CHOICE_AT := 12.0           # ... and when the buttons come up

var barn: Node3D
var nail: Node3D
var t := -1.0                     # seconds since the pull; -1 = not started
var line := -1                    # the line showing
var from_pos: Vector3
var from_quat: Quaternion
var glow: MeshInstance3D
var glow_mat: StandardMaterial3D
var light: OmniLight3D
var dof: CameraAttributesPractical
var layer: CanvasLayer
var shade: ColorRect              # a warm dimming behind the words
var voice: Label
var choice: VBoxContainer
var leaving := false              # Join pressed: flashing to white

## The nail is out: start the moment
func begin(m: Node3D) -> void:
	nail = m
	t = 0.0
	barn.done = true
	barn.pick.visible = false
	barn.tweezers.reset.call_deferred()       # the tweezers go away (they'd show again after the pull)
	_show_hud(false)                          # nothing else on screen
	# into the camera's space, so it can hang in front of it
	nail.reparent(barn.cam, true)
	from_pos = nail.position
	from_quat = nail.quaternion
	# a soft golden glow behind it, and a light so it gleams
	glow_mat = BarnSet._glow_material(Tex.glow(Color8(255, 214, 120)), 0.0)
	glow = MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(0.55, 0.55)
	glow.mesh = q
	glow.material_override = glow_mat
	barn.cam.add_child(glow)
	glow.position = SPOT + Vector3(0, 0, -0.06)
	light = OmniLight3D.new()
	light.light_color = Color("ffd77a")
	light.omni_range = 1.2
	light.light_energy = 0.0
	barn.cam.add_child(light)
	light.position = SPOT + Vector3(0.12, 0.1, 0.2)
	# the barn behind goes soft
	dof = CameraAttributesPractical.new()
	dof.dof_blur_far_enabled = true
	dof.dof_blur_far_distance = 0.9
	dof.dof_blur_far_transition = 0.8
	dof.dof_blur_amount = 0.0
	barn.cam.attributes = dof
	_build_ui()
	Sfx.play("ding")

## Hide or show the money and level cards (main.gd's HUD)
func _show_hud(on: bool) -> void:
	var main := get_tree().current_scene
	var hud = main.get("hud") if main else null
	if hud is CanvasItem: hud.modulate.a = 1.0 if on else 0.0      # (main.gd sets its visible every frame)
	else: push_warning("golden: no HUD found on " + str(main))

func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP          # the hoof can't be worked any more
	root.gui_input.connect(_on_click)
	layer.add_child(root)
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0.12, 0.07, 0.02, 0.0)
	root.add_child(shade)
	# the voice: big italic words, low on the screen
	voice = Look.label("", Look.display(), 30, Color("fff3d6"))
	Look.outline(voice)
	voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	voice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	voice.add_theme_color_override("font_shadow_color", Color(0.2, 0.1, 0.0, 0.8))
	voice.add_theme_constant_override("shadow_offset_x", 0)
	voice.add_theme_constant_override("shadow_offset_y", 2)
	voice.add_theme_constant_override("shadow_outline_size", 10)
	voice.anchor_left = 0.18; voice.anchor_right = 0.82
	voice.anchor_top = 0.72; voice.anchor_bottom = 0.72
	voice.grow_vertical = Control.GROW_DIRECTION_BOTH
	voice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voice.modulate.a = 0.0
	root.add_child(voice)
	# the choice, under the words once they're done
	choice = VBoxContainer.new()
	choice.add_theme_constant_override("separation", 12)
	choice.anchor_left = 0.5; choice.anchor_right = 0.5
	choice.anchor_top = 0.8; choice.anchor_bottom = 0.8
	choice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	choice.modulate.a = 0.0
	choice.visible = false
	for o in [["Join them on Olympus", "primary", _ascend], ["Stay, and open " + Game.brand, "", _stay]]:
		var b := Look.big_letters(Look.button(o[0], o[1], true))
		b.name = String(o[0]).split(",")[0].replace(" ", "")
		b.custom_minimum_size = Vector2(440 if Look.painted() else 360, 54 if Look.painted() else 50)
		var fn: Callable = o[2]
		b.pressed.connect(func():
			Sfx.play("click")
			for c in choice.get_children(): c.disabled = true
			fn.call())
		choice.add_child(b)
	root.add_child(choice)

## Stay: the money cards come back, and opening day begins
func _stay() -> void:
	_show_hud(true)
	Game.return_nail()

## Join them: the screen flashes white and the Olympus scene (which starts white) takes over
func _ascend() -> void:
	Sfx.play("dayBell", 0.6, 1.2, true)
	var c0 := shade.color
	var a0 := voice.modulate.a
	var t0 := t
	leaving = true
	var flash := func():
		var k := clampf((t - t0) / 0.9, 0.0, 1.0)
		shade.color = c0.lerp(Color(1, 0.98, 0.93, 1), k)
		voice.modulate.a = a0 * (1 - k)
		choice.modulate.a = 1 - k
		return k >= 1.0
	while not flash.call(): await get_tree().process_frame
	Game.ascend()

## A click hurries the voice to its next line (or the buttons)
func _on_click(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	var next: float = CHOICE_AT if line >= LINES.size() - 1 else LINE_AT[line + 1]
	if t > FLY and t < next: t = next

func _process(dt: float) -> void:
	if t < 0.0: return
	t += dt
	# the nail floats up to the middle, turning and growing
	var k := minf(1.0, t / FLY)
	var e := 1.0 - pow(1.0 - k, 3)
	nail.position = from_pos.lerp(SPOT + Vector3(0, sin(t * 1.7) * 0.006, 0), e)
	var upright := Quaternion(Vector3.UP, t * 1.4)                    # standing, spinning slowly
	nail.quaternion = from_quat.slerp(upright, e)
	nail.scale = Vector3.ONE * lerpf(0.85, SIZE, e)
	# shining: the glow swells and pulses, the light flickers warm
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	glow_mat.albedo_color.a = e * (0.55 + 0.25 * pulse)
	glow.scale = Vector3.ONE * (0.9 + 0.15 * pulse)
	light.light_energy = e * (1.6 + 0.6 * pulse)
	dof.dof_blur_amount = 0.08 * e
	if leaving: return
	shade.color.a = 0.28 * e
	# the screen shakes as it arrives
	if t - dt < FLY * 0.8 and t >= FLY * 0.8:
		barn.shake = 0.9
		Sfx.play("dayBell", 0.7, 0.7, true)
	# the voice
	var want := -1
	for i in LINES.size():
		if t >= LINE_AT[i]: want = i
	if want != line:
		line = want
		voice.text = LINES[line]
		voice.modulate.a = 0.0
	var since: float = t - LINE_AT[maxi(line, 0)]
	voice.modulate.a = minf(1.0, since / 0.6) if line >= 0 else 0.0
	# the buttons
	if t >= CHOICE_AT and not choice.visible:
		choice.visible = true
		voice.anchor_top = 0.66; voice.anchor_bottom = 0.66
		choice.get_child(0).grab_focus.call_deferred()
	if choice.visible: choice.modulate.a = minf(1.0, (t - CHOICE_AT) / 0.5)
