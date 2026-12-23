extends Node
## Trying out fonts (Liam, Dec 13: "the text needs to reflect the PS1/PS2 low-polygon style
## better"). The font sets themselves are in look.gd (FONT_SETS); A, today's, is the default.
##   F2 / Shift+F2   next / previous font set (on a Mac laptop: fn+F2)
##   F6              the other look: painted pixels or paper, with its own fonts (G or A)
##   F3              next text effect: plain, hard shadow, outline, no smoothing
##   the pause menu  the same two as buttons (Fonts, Text)
##   -- --font=3     start with set C (or --font=C); -- --text-fx=2 starts with the outline
##   -- --font-sheet shoots every set on the title, barn, day card, tool shed... (font_sheet.gd)
## main.gd makes one of these. It changes the text already on screen at once: the fonts change
## inside (Look.use_font_set), and this goes over every label and button to even out the sizes
## for fonts that run big or small and to add or take off the text effect. New labels get the
## same treatment as they appear.

const Look := preload("res://scripts/ui/look.gd")
const SheetScript := preload("res://scripts/ui/font_sheet.gd")

const EFFECTS := ["Plain", "Hard shadow", "Outline", "No smoothing"]
# the text-size settings a control can have, and which font each one goes with
const SIZES := {"font_size": "font", "normal_font_size": "normal_font", "bold_font_size": "bold_font"}

static var effect := 0              # which of EFFECTS is on
static var touched := false         # has anything been switched yet? (until then, leave everything alone)

var main: Node
var pending: Array = []             # controls that just appeared, seen to at the end of the frame
var note: Label                     # "Fonts: B · ..." for a moment after a switch
var note_t := 0.0


func _ready() -> void:
	# each look has its own fonts: G for painted pixels, A for paper
	Look.use_font_set(Look.PAINTED_FONTS if Look.painted() else 0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--font="): Look.use_font_set(_set_number(a.trim_prefix("--font=")))
		if a.begins_with("--text-fx="): effect = clampi(int(a.trim_prefix("--text-fx=")), 0, EFFECTS.size() - 1)
	get_tree().node_added.connect(_on_added)
	if Look.font_set != 0 or effect != 0: apply(Look.font_set, effect)
	# the little note at the top of the screen that names the set after a switch
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	note = Look.label("", Look.body(true), 15, Look.PAPER)
	note.add_theme_color_override("font_outline_color", Look.NIGHT)
	note.add_theme_constant_override("outline_size", 6)
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.offset_top = 12
	note.modulate.a = 0.0
	layer.add_child(note)
	if "--font-sheet" in OS.get_cmdline_user_args():
		var t := Node.new()
		t.set_script(SheetScript)
		t.set("main", main)
		add_child(t)

## "3" or "C" -> set 2 (sets are counted from 1 = A on the command line)
static func _set_number(v: String) -> int:
	if v.is_valid_int(): return int(v) - 1
	return v.to_upper().unicode_at(0) - "A".unicode_at(0)

## Switch to font set n and text effect fx, and change everything on screen to match
func apply(n: int, fx: int) -> void:
	touched = true
	effect = posmod(fx, EFFECTS.size())
	Look.use_font_set(n, effect == 3)
	_walk(get_tree().root)

func _walk(n: Node) -> void:
	if n is Control: touch(n)
	for c in n.get_children(): _walk(c)

## A name for the set and effect that are on, for the note and the pause menu's buttons
static func font_set_name() -> String:
	return Look.FONT_SETS[Look.font_set].name

static func effect_name() -> String:
	return EFFECTS[effect]

static func effect_index() -> int:
	return effect


# ---------- keys and the note ----------

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	if e.keycode == KEY_F2:
		apply(Look.font_set + (-1 if e.shift_pressed else 1), effect)
		show_note()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_F6:
		switch_kit()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_F3:
		apply(Look.font_set, effect + 1)
		show_note()
		get_viewport().set_input_as_handled()

## Painted pixels to paper and back (Dec 23), with each look's own fonts
func switch_kit() -> void:
	Look.set_kit(Look.kit() + 1, get_tree().root)
	apply(Look.PAINTED_FONTS if Look.painted() else 0, effect)
	main.kit_changed()
	show_note()
	note.text = "Menus: %s" % Look.KITS[Look.kit()]

func show_note() -> void:
	note.text = "Fonts %s  ·  Text: %s" % [font_set_name(), effect_name()]
	note_t = 2.5

func _process(dt: float) -> void:
	note_t = maxf(0.0, note_t - dt)
	note.modulate.a = clampf(note_t / 0.4, 0.0, 1.0)


# ---------- going over the labels ----------

## A control just appeared: see to it at the end of the frame, once the code that made it has
## set its size and colours
func _on_added(n: Node) -> void:
	if not touched or not (n is Control): return
	if pending.is_empty(): _flush.call_deferred()
	pending.append(n)

func _flush() -> void:
	var list := pending
	pending = []
	for n in list:
		if is_instance_valid(n): touch(n)

## Bring one control in line with the current set and effect: its text sizes scaled for the set,
## and the effect added (or taken off). Controls that don't use the game's fonts are left alone.
func touch(c: Control) -> void:
	var role := ""
	for sz in SIZES:
		var fname: String = SIZES[sz]
		if not c.has_theme_font_override(fname): continue
		# the font the code asked for (a set with "steps", like G, puts another in its place)
		var font := c.get_theme_font(fname)
		if Look.is_step_font(font): font = c.get_meta("fs_font_" + fname, font)
		var r := Look.role_of(font)
		if r == "": continue
		if role == "": role = r
		if not c.has_theme_font_size_override(sz): continue
		# remember the size the code asked for; if the code has changed it since, that's the new one
		var now := c.get_theme_font_size(sz)
		var base: int = c.get_meta("fs_base_" + sz, now)
		if now != c.get_meta("fs_size_" + sz, now): base = now
		var ft := Look.fit(r, base)
		c.set_meta("fs_font_" + fname, font)
		c.set_meta("fs_base_" + sz, base)
		c.set_meta("fs_size_" + sz, ft[1])
		var use: Font = ft[0] if ft[0] else font
		if use != c.get_theme_font(fname): c.add_theme_font_override(fname, use)
		if ft[1] != now: c.add_theme_font_size_override(sz, ft[1])
	if role != "": _effect(c, role)

## The text effect on one control. Labels that already have their own outline or shadow (the
## numbers floating up, the voice from the heavens) keep theirs.
func _effect(c: Control, role: String) -> void:
	if not (c is Label or c is Button or c is RichTextLabel): return
	var ours: bool = c.get_meta("fs_fx", false)
	if not ours and (c.has_theme_constant_override("outline_size") or c.has_theme_constant_override("shadow_offset_y")): return
	for k in ["outline_size", "shadow_offset_x", "shadow_offset_y", "shadow_outline_size"]: c.remove_theme_constant_override(k)
	for k in ["font_outline_color", "font_shadow_color"]: c.remove_theme_color_override(k)
	c.remove_meta("fs_fx")
	if effect != 1 and effect != 2: return
	# dark letters (on paper) get a light edge; light letters (on leather or the dark title) a dark one
	var ink := c.get_theme_color("font_color")
	var light := ink.get_luminance() > 0.5
	var big := role != "body"
	if effect == 1:
		# hard shadow: a solid copy just below and to the right, no blur, like old console menus.
		# Dark letters on paper get a see-through ink shadow, light ones a near-black one.
		if c is Button: return              # (buttons have no shadow setting)
		var d := 2 if big else 1
		c.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6) if light else Color(0.23, 0.18, 0.16, 0.28))
		c.add_theme_constant_override("shadow_offset_x", d)
		c.add_theme_constant_override("shadow_offset_y", d)
		c.add_theme_constant_override("shadow_outline_size", 0)
	else:
		# outline: a thick edge round the letters (thicker on the big words), like a game logo.
		# Light letters: a dark edge, and a dark copy under it, so the letters look cut out and
		# raised. Dark letters on paper: a cream edge that parts them from an ink shadow under
		# them, like a sticker.
		var w := 6 if big else 3
		c.add_theme_color_override("font_outline_color", Color("1a120c") if light else Color("fffaf0"))
		c.add_theme_constant_override("outline_size", w)
		if not (c is Button):
			c.add_theme_color_override("font_shadow_color", Color(0.1, 0.06, 0.03, 0.55) if light else Color(0.23, 0.18, 0.16, 0.4))
			c.add_theme_constant_override("shadow_offset_x", 0 if light else 1)
			c.add_theme_constant_override("shadow_offset_y", 3 if big else 2)
			c.add_theme_constant_override("shadow_outline_size", w if light else 0)
	c.set_meta("fs_fx", true)


# ---------- the pause menu's buttons ----------

## Add the Fonts and Text buttons to the pause menu's column (main.gd calls this), after its
## first four buttons (Resume, Sound, Fullscreen, Hollis talks)
func add_menu_buttons(box: Container) -> void:
	var fonts := Look.button_pic(Look.button(""), "icon_letter")
	var fx := Look.button_pic(Look.button(""), "icon_letter")
	var kit := Look.button_pic(Look.button(""), "icon_menu")
	var show := func():
		kit.text = "Menus: " + Look.KITS[Look.kit()].to_lower()
		fonts.text = "Fonts: " + font_set_name().get_slice(" (", 0)
		fx.text = "Text: " + effect_name()
	fonts.pressed.connect(func(): apply(Look.font_set + 1, effect); show.call(); Sfx.play("click"))
	fx.pressed.connect(func(): apply(Look.font_set, effect + 1); show.call(); Sfx.play("click"))
	kit.pressed.connect(func(): switch_kit(); show.call(); Sfx.play("click"))
	fonts.visibility_changed.connect(show)
	show.call()
	var at := mini(4, box.get_child_count())
	box.add_child(kit)
	box.move_child(kit, at)
	box.add_child(fonts)
	box.add_child(fx)
	box.move_child(fonts, at + 1)
	box.move_child(fx, at + 2)
