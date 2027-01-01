extends Control
## Hollis's talk at the start of each day (Liam's story sketch, Dec 13), and when day 1 is over. Two ways to compare:
##   "card"    his usual bottom-left card, one line after another while you start working
##   "moment"  the barn dims and stops; his lines type out big near the bottom of the screen,
##             with his portrait. A click finishes the line, or goes on to the next one.
## Switch between them in the pause menu, which plays today's talk again in the other way.
## The end of day 1 is always the "moment", as it waits for you before going home.
## The words are in data/full.gd (DAY_TALKS, DAY_OVER). main.gd makes one of these.

const Look := preload("res://scripts/ui/look.gd")
const Icon := preload("res://scripts/ui/icon.gd")

const START_DELAY := 0.8          # seconds after the barn comes up before he starts
const TYPE_SPEED := 45.0          # letters a second as a line types out (moment)

var lines: Array = []
var i := -1                       # the line showing
var t := 0.0                      # seconds since the talk was asked for
var line_t := 0.0                 # seconds into this line
var next_at := 0.0                # card: when the next line comes
var style := ""
var paused_before := false
var closing := 0.0                # moment: fading out (1 -> 0)
var after := Callable()           # runs once the last line is read (the end of day 1: go home)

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

## These lines, in Game.talk_style's way, then do `then` (if there is one)
func start(ls: Array, then := Callable()) -> void:
	_finish()
	lines = ls
	after = then
	style = "moment" if then.is_valid() else Game.talk_style
	i = -1
	t = 0.0
	closing = 0.0
	Game.talking = true
	if style == "moment":
		visible = true
		modulate.a = 0.0
		mouse_filter = Control.MOUSE_FILTER_STOP
		paused_before = Game.paused
		Game.paused = true            # the barn stops while he talks
		line_label.text = ""
	else:
		visible = false
	set_process(true)

func _finish() -> void:
	if style == "moment" and visible:
		Game.paused = paused_before
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.talking = false
	lines = []
	after = Callable()
	set_process(false)

## How long a line stays up in his corner card: long enough to read
func _hold(text: String) -> float:
	return 1.8 + text.length() * 0.055

func _next_line() -> void:
	i += 1
	line_t = 0.0
	if i >= lines.size():
		if style == "moment": closing = 1.0
		else: _finish()
		return
	if style == "moment":
		line_label.text = lines[i]
		face.speak(lines[i], String(lines[i]).length() / TYPE_SPEED)
		line_label.visible_ratio = 0.0
	else:
		var hold := _hold(lines[i])
		var last := i == lines.size() - 1
		# the card stays up from one line to the next; after the last it fades as usual
		Game.say_text(lines[i], int((hold + (0.0 if last else 0.5)) * 1000))
		next_at = t + hold

func _process(dt: float) -> void:
	if lines.is_empty(): return
	t += dt
	line_t += dt
	if style == "card":
		if i < 0 and t >= START_DELAY: _next_line()
		elif i >= 0 and t >= next_at: _next_line()
		return
	# moment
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

## Moment: a click (or Space / Enter) finishes the line, or goes on to the next
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		accept_event()

func _unhandled_key_input(e: InputEvent) -> void:
	if style != "moment" or not visible or closing > 0.0: return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_advance()
		get_viewport().set_input_as_handled()

func _advance() -> void:
	if style != "moment" or closing > 0.0 or i < 0: return
	if line_label.visible_ratio < 1.0:
		line_label.visible_ratio = 1.0
		line_t = 999.0
		face.talk_left = 0.0
	else:
		Sfx.play("click")
		_next_line()
