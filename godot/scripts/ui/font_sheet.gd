extends Node
## The font sets' contact sheets (Dec 13): for every set in look.gd's FONT_SETS, shoots the title,
## a day card, the barn with Hollis's card, the tool shed, Hollis's big start-of-day talk and the
## pause menu, then puts them together into sheets, and quits.
## Run with (not headless, so there's something to shoot):
##   Godot --path godot -- --full --font-sheet               (add --text-fx=1, 2 or 3 for an effect)
## Saves to user:// (on the Mac: ~/Library/Application Support/Godot/app_userdata/Hoofin' It/):
##   fonts_<effect>_<set>_<screen>.png    each shot (set A to F)
##   fonts_<effect>_set_<set>.png         one set's six screens (title, card, barn / shed, talk, pause)
##   fonts_<effect>_cmp_<screen>.png      one screen in every set (A B C on top, D E F under)
## (font_switch.gd adds this node when it sees --font-sheet.)

const Look := preload("res://scripts/ui/look.gd")
const SCREENS := ["title", "card", "barn", "shed", "talk", "pause"]
const TILE_W := 960               # each shot is shrunk to this width on the sheets

var main: Node
var shots := {}                   # "<set>_<screen>" -> Image


func _ready() -> void:
	_run.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _fx() -> String:
	return String(get_parent().effect_name()).to_lower().replace(" ", "_")

func _shot(set_letter: String, screen: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://fonts_%s_%s_%s.png" % [_fx(), set_letter, screen]
	img.save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))
	shots[set_letter + "_" + screen] = img

func _run() -> void:
	var fs: Node = get_parent()
	await _wait(0.5)
	if is_instance_valid(main.intro): main.intro.skip()
	await _wait(0.7)
	# start the full game (self-tests use their own save file), into the barn
	main.cover.name_field.text = "Moonpie Dairy"
	main.cover._new_game()
	await _wait(1.5)
	Game.coins = 400                # money to spend in the tool shed, the same in every shot
	Game.changed.emit()
	var talk: Array = Game.rules.DAY_TALKS[0] if "DAY_TALKS" in Game.rules else ["Morning! Hooves first, then the shoes."]
	for n in Look.FONT_SETS.size():
		var letter := "ABCDEF"[n]
		fs.apply(n, fs.effect_index())
		print("SET ", Look.FONT_SETS[n].name, " · ", fs.effect_name())
		# the title screen and a day card
		main.cover.show_title()
		main.cover.snap(true)
		await _wait(0.25)
		await _shot(letter, "title")
		main.cover.show_card("Day 2 · Morning", "Farm animals", "Goats and cows today, and a donkey if you're lucky.")
		main.cover.snap(true)
		await _wait(0.25)
		await _shot(letter, "card")
		main.cover.snap(false)
		# the barn, with Hollis's corner card up
		Game.say_text(String(talk[0]), 60000)
		await _wait(0.9)
		await _shot(letter, "barn")
		# the tool shed
		Game.open_tool_shed()
		await _wait(0.6)
		await _shot(letter, "shed")
		Game.close_tool_shed()
		# Hollis's start-of-day talk, the big version, with its line typed out
		main.day_talk.start([talk[min(1, talk.size() - 1)]])
		await _wait(0.9)
		main.day_talk._advance()
		await _wait(0.3)
		await _shot(letter, "talk")
		main.day_talk._finish()
		# the pause menu, with the Fonts and Text buttons
		main.open_pause()
		await _wait(0.25)
		await _shot(letter, "pause")
		main.pause.close()
		await _wait(0.2)
	await _check_switches(fs)
	_sheets()
	print("FONT SHEET DONE")
	get_tree().quit()

## Put the shots together: one sheet per set, and one per screen comparing the sets
func _sheets() -> void:
	var letters := "ABCDEF".left(Look.FONT_SETS.size())
	for l in letters:
		var list := []
		for s in SCREENS: list.append(shots.get(l + "_" + s))
		_save_grid(list, 3, "user://fonts_%s_set_%s.png" % [_fx(), l])
	for s in SCREENS:
		var list := []
		for l in letters: list.append(shots.get(l + "_" + s))
		_save_grid(list, 3, "user://fonts_%s_cmp_%s.png" % [_fx(), s])

func _save_grid(list: Array, cols: int, path: String) -> void:
	var first: Image = null
	for img in list:
		if img: first = img; break
	if first == null: return
	var tw := TILE_W
	var th := int(round(float(first.get_height()) * tw / first.get_width()))
	var rows := int(ceil(float(list.size()) / cols))
	var gap := 8
	var sheet := Image.create(cols * tw + (cols - 1) * gap, rows * th + (rows - 1) * gap, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i in list.size():
		var img: Image = list[i]
		if img == null: continue
		var t := img.duplicate() as Image
		t.convert(Image.FORMAT_RGB8)
		t.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(t, Rect2i(0, 0, tw, th), Vector2i((i % cols) * (tw + gap), (i / cols) * (th + gap)))
	sheet.save_png(path)
	print("SHEET ", ProjectSettings.globalize_path(path))

func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)

## The switches themselves: F2 and Shift+F2, F3, and the pause menu's Fonts and Text buttons
func _check_switches(fs: Node) -> void:
	var count := Look.FONT_SETS.size()
	fs.apply(0, 0)
	var f := Look.display()
	var key := func(code: Key, shift: bool):
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = true
		e.shift_pressed = shift
		Input.parse_input_event(e)
	key.call(KEY_F2, false)
	await _wait(0.15)
	_check(Look.font_set == 1 and (f as FontVariation).base_font.resource_path.ends_with("LilitaOne.ttf"), "F2: set B, and the display font already handed out changed inside")
	key.call(KEY_F2, true)
	await _wait(0.15)
	_check(Look.font_set == 0, "Shift+F2: back to set A")
	key.call(KEY_F3, false)
	await _wait(0.15)
	_check(fs.effect_index() == 1, "F3: hard shadow")
	var title := Look.label("Test", Look.display(), 40, Look.INK)
	main.hud.add_child(title)
	await _wait(0.1)
	_check(title.has_theme_constant_override("shadow_offset_y"), "a new label gets the effect too")
	fs.apply(5, 0)
	await _wait(0.1)
	_check(title.get_theme_font_size("font_size") == roundi(40 * Look.size_scale("display")), "a new label's size follows the set (40 -> %d)" % title.get_theme_font_size("font_size"))
	_check(not title.has_theme_constant_override("shadow_offset_y"), "Plain takes the effect off")
	fs.apply(0, 0)
	await _wait(0.1)
	_check(title.get_theme_font_size("font_size") == 40, "back on A: the size the code asked for")
	title.queue_free()
	# the pause menu's buttons
	main.open_pause()
	await _wait(0.1)
	var fonts_btn: Button = null
	for b in main.pause.main_btns.get_children():
		if b is Button and b.text.begins_with("Fonts:"): fonts_btn = b
	_check(fonts_btn != null and fonts_btn.text == "Fonts: A · Fraunces + Nunito", "pause menu: " + (fonts_btn.text if fonts_btn else "no Fonts button"))
	if fonts_btn: fonts_btn.pressed.emit()
	_check(Look.font_set == 1 and fonts_btn != null and fonts_btn.text.begins_with("Fonts: B"), "pause menu's Fonts button: next set")
	main.pause.close()
	fs.apply(0, 0)
