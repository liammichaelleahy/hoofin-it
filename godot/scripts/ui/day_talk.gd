extends Control
## Everything Hollis says in the barn: his talk at the start of each day (Liam's story sketch, Dec 13), his lessons and
## remarks (Game.teach, Game.say), and when day 1 or 2 is over. The barn dims and stops; his lines type out big near the
## bottom of the screen, with his portrait. A click finishes the line, or goes on to the next one.
## (His corner card at the bottom left was the other way; Liam dropped it Jan 1, as it wasn't read.)
## The words are in data/full.gd (DAY_TALKS, LESSONS, LINES, DAY_OVER). main.gd makes one of these.

const Look := preload("res://scripts/ui/look.gd")
const Icon := preload("res://scripts/ui/icon.gd")

const START_DELAY := 0.8          # seconds after the barn comes up before he starts
const TYPE_SPEED := 45.0          # letters a second as a line types out

var lines: Array = []
var i := -1                       # the line showing
var t := 0.0                      # seconds since the talk was asked for
var line_t := 0.0                 # seconds into this line
var paused_before := false
var closing := 0.0                # fading out (1 -> 0)
var after := Callable()           # runs once the last line is read (the end of day 1 or 2: go home)

var shade: ColorRect
var box: PanelContainer
var line_label: Label
var face: Control
var more: HBoxContainer                   # the little arrow: click to go on


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	Game.talk_started.connect(start)
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0.1, 0.06, 0.03, 0.5)
	add_child(shade)
	# the box: his portrait, his name, and the line, low in the middle of the screen
	box = Look.card()
	var sb := Look.menu_box()
	box.add_theme_stylebox_override("panel", sb.pad([28, 28, 36, 26], [22, 18, 26, 20]))
	box.anchor_left = 0.5; box.anchor_right = 0.5
	box.anchor_top = 1.0; box.anchor_bottom = 1.0
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -60
	box.rotation_degrees = 0.0 if Look.painted() else -0.6
	add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	face = Icon.new("hollis", 92)
	var tray := PanelContainer.new()              # his portrait hangs in its own dark little frame
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_theme_stylebox_override("panel", Look.piece_box("slot_dark", [6, 8, 6, 2]))
	tray.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tray.add_child(face)
	row.add_child(tray)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	col.add_child(Look.plate("Old Hollis", "red", Look.body(true), 15, Look.INK))
	line_label = Look.label("", Look.speech(), 26, Look.INK)
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_label.custom_minimum_size = Vector2(600, 96)
	col.add_child(line_label)
	more = HBoxContainer.new()
	more.alignment = BoxContainer.ALIGNMENT_END
	more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more.custom_minimum_size.y = 16
	more.add_child(Look.only(Look.label("▸", Look.body(true), 24, Look.INK), 1))
	more.add_child(Look.pic("icon_more"))
	col.add_child(more)

func kit_changed() -> void:
	box.rotation_degrees = 0.0 if Look.painted() else -0.6

## These lines, then do `then` (if there is one)
func start(ls: Array, then := Callable()) -> void:
	_finish()
	lines = ls
	after = then
	i = -1
	t = 0.0
	closing = 0.0
	Game.talking = true
	visible = true
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	paused_before = Game.paused
	Game.paused = true            # the barn stops while he talks
	line_label.text = ""
	set_process(true)

func _finish() -> void:
	if visible:
		Game.paused = paused_before
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.talking = false
	lines = []
	after = Callable()
	set_process(false)

func _next_line() -> void:
	i += 1
	line_t = 0.0
	# something new came up as he talked (the first hoof's old shoe, in the morning): he goes straight on to it
	if i >= lines.size() and not after.is_valid(): lines = lines + Game.take_lessons()
	if i >= lines.size():
		closing = 1.0
		return
	line_label.text = lines[i]
	face.speak(lines[i], String(lines[i]).length() / TYPE_SPEED)
	line_label.visible_ratio = 0.0

func _process(dt: float) -> void:
	if lines.is_empty(): return
	t += dt
	line_t += dt
	if closing > 0.0:
		closing = maxf(0.0, closing - dt / 0.35)
		modulate.a = closing
		if closing == 0.0:
			var then := after
			_finish()
			if then.is_valid(): then.call()
		return
	modulate.a = minf(1.0, t / 0.4)
	if i < 0:
		if t >= START_DELAY * 0.6: _next_line()
		return
	var n: int = String(lines[i]).length()
	line_label.visible_ratio = minf(1.0, line_t * TYPE_SPEED / maxf(1.0, n))
	var typed := line_label.visible_ratio >= 1.0
	more.modulate.a = (0.75 + 0.25 * sin(t * 5.0)) if typed else 0.0

## A click (or Space / Enter) finishes the line, or goes on to the next
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		accept_event()

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or closing > 0.0: return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_advance()
		get_viewport().set_input_as_handled()

func _advance() -> void:
	if closing > 0.0 or i < 0: return
	if line_label.visible_ratio < 1.0:
		line_label.visible_ratio = 1.0
		line_t = 999.0
		face.talk_left = 0.0
	else:
		Sfx.play("click")
		_next_line()
