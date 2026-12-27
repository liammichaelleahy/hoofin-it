extends Node
## Main: the frame the whole game runs in.
## - $World holds whichever scene is on (barn, kitchen, ending...). Switch with Game.goto("kitchen").
## - $UI holds everything drawn on top at full sharpness: the PS2 screen effect, the HUD, the
##   tool shed, the pause menu, the cover (title screen and day cards) and the intro.
## - The 3D is drawn at up to 1080 lines, so the painted pixels on the models (look/pix.gd) have clean
##   edges. (Until Dec 23 it was 520 lines, scaled up softly.) F4 flips the painted-pixel looks.
## - The barn clock ticks here (demo: the clock part of loop()), and Esc opens the pause menu.
##
## The game starts with the Lagan Studios intro and the title screen. For testing:
##   -- --scene=kitchen   jump straight into a scene (any other flag also skips the intro and title)
##   -- --test-ui         run the front-end self-test (scripts/ui/ui_test.gd)
##   -- --viewer          open the scene viewer straight away (--test-viewer=... runs its self-test)
##   -- --light / --dark  force the title screen's light or dark look

const LOW_RES_HEIGHT := 1080.0
const Pix := preload("res://scripts/look/pix.gd")
const Look := preload("res://scripts/ui/look.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const IntroScript := preload("res://scripts/ui/intro.gd")
const CoverScript := preload("res://scripts/ui/cover.gd")
const ShedScript := preload("res://scripts/ui/tool_shed.gd")
const UnlockScript := preload("res://scripts/ui/unlock.gd")
const DayTalkScript := preload("res://scripts/ui/day_talk.gd")
const PauseScript := preload("res://scripts/ui/pause_menu.gd")
const TestScript := preload("res://scripts/ui/ui_test.gd")
const ViewerScript := preload("res://scripts/ui/scene_viewer.gd")
const FontSwitchScript := preload("res://scripts/ui/font_switch.gd")
const OWN_FLAGS := ["--test-ui", "--light", "--dark", "--full", "--test-save", "--test-arrivals", "--test-unlock", "--test-unshod", "--test-tug", "--test-messes", "--balance", "--price-sweep", "--pay-table", "--mix-sweep", "--font-sheet", "--paper", "--ui-gallery", "--viewer"]

@onready var world: Node = $World
@onready var ui: CanvasLayer = $UI

var fx: ColorRect
var hud: Control
var fonts: Node                # fonts, and F6's flip between the menus' looks
var day_talk: Control
var shed: Control
var unlock: Control           # the new-animal sunburst moment
var pause: Control
var cover: Control
var fader: ColorRect             # the full game's plain fade between scenes (Liam, Dec 5: no day cards)
var fade_target := 0.0
var intro: Control = null
var viewer: CanvasLayer = null   # the scene viewer, while it's open
var offered_home := false       # the glowing Head home has been offered for this shift


func _ready() -> void:
	# testing: -- --full runs on the full game's rules (until the title's Start button does this)
	if "--full" in OS.get_cmdline_user_args(): Game.set_mode("full")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pixels="): Pix.set_look(int(a.trim_prefix("--pixels=")))     # 0 painted, 1 chunkier, 2 smooth
	if "--paper" in OS.get_cmdline_user_args(): Look.set_kit(1)     # the menus' look before the painted pixels (F6)
	_bake_sounds()
	RenderingServer.set_default_clear_color(Look.NIGHT)
	Game.goto_requested.connect(_goto)
	_size_window()
	get_viewport().size_changed.connect(_rescale)
	_rescale()
	_build_ui()
	Game.card_shown.connect(_on_card)
	Game.card_hidden.connect(func(): cover.fade(false); _fade(false))
	Game.end_card_shown.connect(func(): cover.show_end())
	Game.choice_shown.connect(func(k, t, b, opts): cover.show_choice(k, t, b, opts))
	Game.olympus_card_shown.connect(func(): cover.show_olympus())

	var direct := _direct_scene()
	if direct != "":
		# testing: straight into a scene, no intro or title
		match direct:
			"barn": Game.enter_barn()
			"kitchen": Game.enter_kitchen()
			"ending":
				Game.ending = true
				Game.enter_ending()
			_: _goto(direct)
	else:
		var straight := false
		for a in OS.get_cmdline_user_args(): straight = straight or a == "--viewer" or a.begins_with("--test-viewer=")
		show_title(not straight)
		if straight: open_viewer()
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--test-messes=")):
		var tm := Node.new()
		tm.set_script(load("res://scripts/test_messes.gd"))
		tm.main = self
		add_child(tm)
	if "--test-tug" in OS.get_cmdline_user_args():
		var tt := Node.new()
		tt.set_script(load("res://scripts/test_tug.gd"))
		tt.set("main", self)
		add_child(tt)
	if "--test-unshod" in OS.get_cmdline_user_args():
		var tn := Node.new()
		tn.set_script(load("res://scripts/test_unshod.gd"))
		tn.set("main", self)
		add_child(tn)
	if "--test-unlock" in OS.get_cmdline_user_args():
		var tu := Node.new()
		tu.set_script(load("res://scripts/test_unlock.gd"))
		tu.set("main", self)
		add_child(tu)
	if "--test-arrivals" in OS.get_cmdline_user_args():
		var ta := Node.new()
		ta.set_script(load("res://scripts/test_arrivals.gd"))
		add_child(ta)
	if "--balance" in OS.get_cmdline_user_args():
		var tb := Node.new()
		tb.set_script(load("res://scripts/balance.gd"))
		add_child(tb)
	if "--test-save" in OS.get_cmdline_user_args():
		var ts := Node.new()
		ts.set_script(load("res://scripts/test_save.gd"))
		ts.set("main", self)
		add_child(ts)
	if "--ui-gallery" in OS.get_cmdline_user_args():
		var tg := Node.new()
		tg.set_script(load("res://scripts/ui/gallery.gd"))
		tg.set("main", self)
		add_child(tg)
	if "--test-ui" in OS.get_cmdline_user_args():
		var t := Node.new()
		t.set_script(TestScript)
		t.set("main", self)
		add_child(t)

## Which scene to jump straight into, or "" for the normal intro and title.
## Testing: run with  -- --scene=kitchen  (any other flag, like the barn's --shot, means the barn)
func _direct_scene() -> String:
	var direct := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="): return a.trim_prefix("--scene=")
		if not (a in OWN_FLAGS or a.begins_with("--font=") or a.begins_with("--text-fx=") or a.begins_with("--pixels=") or a.begins_with("--test-viewer=") or a.begins_with("--test-messes=")): direct = "barn"
	return direct

## The front end's own sounds, made in code like the demo's (demo: sfx.coin, sfx.click)
func _bake_sounds() -> void:
	# coin: two quick square-wave notes, C then G (the developer hasn't picked a recording yet)
	Sfx.bake("coin", func():
		_square(1046.0, 0.12, 0.05, 0.0)
		_square(1568.0, 0.25, 0.05, 0.08))
	# click: a tiny tick of high noise
	Sfx.bake("click", func():
		Sfx.noise("highpass", 4500, 1.0, 0.06, 0.02))

## A square-wave note mixed into the take Sfx is baking (the demo's tone(f, dur, 'square', vol, null, delay)).
## Built from its odd harmonics, which is what a browser's square wave sounds like.
func _square(freq: float, dur: float, vol: float, delay: float) -> void:
	var need := int(Sfx.RATE * (delay + dur + 0.06))
	if Sfx._buf.size() < need: Sfx._buf.resize(need)
	var start := int(Sfx.RATE * delay)
	for s in int(Sfx.RATE * (dur + 0.05)):
		var t := float(s) / Sfx.RATE
		var ph := TAU * freq * t
		var w := 0.0
		var k := 1
		while k * freq < Sfx.RATE * 0.5:
			w += sin(ph * k) / k
			k += 2
		Sfx._buf[start + s] += w * 4.0 / PI * Sfx._env(t, vol, 0.01, dur)

## Open the window at its proper size. On a Mac's Retina screen every point you see is 2x2
## pixels, so a 1280x720-pixel window showed up a quarter of the size it should (the "little
## rectangle"). Double it there (never bigger than 90% of the screen) and center it; _rescale
## then grows the text and cards to match. The window can also be dragged to any size, and
## fullscreen is in the pause menu (or F11, Cmd+Ctrl+F, Alt+Enter).
func _size_window() -> void:
	if DisplayServer.get_name() == "headless" or Game.is_fullscreen(): return
	var sc := DisplayServer.screen_get_scale()
	if sc <= 1.0: return
	var room := Vector2(DisplayServer.screen_get_usable_rect().size) * 0.9
	var want := Vector2(DisplayServer.window_get_size()) * sc
	want *= minf(1.0, minf(room.x / want.x, room.y / want.y))     # keep the 16:9 shape
	var win := get_window()
	win.size = Vector2i(want)
	win.move_to_center()

func _rescale() -> void:
	var h := float(DisplayServer.window_get_size().y)
	get_viewport().scaling_3d_scale = minf(1.0, LOW_RES_HEIGHT / maxf(1.0, h))
	# In a big window (fullscreen, or a high-res screen) the cards and text grow with it, so they
	# stay the size they are in a 720-tall window. Smaller windows keep them at their normal size.
	var win := get_window()
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_size = Vector2i.ZERO          # scale by the factor below only
	win.content_scale_factor = ui_scale(h, DisplayServer.window_get_size().x)

## How much to grow the cards and text for a window this tall. The painted look goes up in half steps,
## so each of its pixels (2 points) is always a whole number of screen pixels and stays crisp.
## A narrow window keeps them smaller: the painted Tool shed is the widest thing, at about 920 points.
static func ui_scale(h: float, w := INF) -> float:
	var k := maxf(1.0, h / 720.0)
	return maxf(1.0, floorf(minf(k, w / 940.0) * 2.0 + 0.02) / 2.0) if Look.painted() else k

## The menus' look was switched (F6): the screens that are laid out differently draw themselves again
func kit_changed() -> void:
	_rescale()
	shed.render()
	_tooltips()
	(fader.material as ShaderMaterial).set_shader_parameter("dots", 1.0 if Look.painted() else 0.0)


# ---------- the screens on top ----------

func _build_ui() -> void:
	# softly darker corners over the 3D (demo: .fx; its scanlines went on Dec 23: they blurred the painted pixels)
	fx = ColorRect.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type canvas_item;
void fragment() {
	// vignette: clear in the middle, darkening from 60% of the way out to 32% black in the corners
	float r = length((UV - 0.5) * 2.0) / sqrt(2.0);
	float vig = clamp((r - 0.6) / 0.4, 0.0, 1.0) * 0.32;
	COLOR = vec4(0.05, 0.02, 0.08, vig);
}
"""
	fx.material = mat
	ui.add_child(fx)

	hud = HudScript.new()
	hud.menu_pressed.connect(open_pause)
	ui.add_child(hud)
	unlock = UnlockScript.new()
	ui.add_child(unlock)
	day_talk = DayTalkScript.new()          # Hollis's start-of-day talk
	ui.add_child(day_talk)
	shed = ShedScript.new()
	ui.add_child(shed)
	pause = PauseScript.new()
	pause.main_menu.connect(func(): to_main_menu(false))
	ui.add_child(pause)
	cover = CoverScript.new()
	cover.continue_pressed.connect(func(): Game.continue_game())
	cover.start_pressed.connect(_on_start)
	cover.demo_pressed.connect(_on_demo)
	cover.kitchen_pressed.connect(_on_kitchen)
	cover.ending_pressed.connect(_on_ending)
	cover.viewer_pressed.connect(open_viewer)
	cover.again_pressed.connect(func(): to_main_menu(true))
	ui.add_child(cover)
	fader = ColorRect.new()
	fader.color = Color(0, 0, 0, 0)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# painted look: the fade fills in as a pattern of square dots, like an old game's
	var fm := ShaderMaterial.new()
	fm.shader = Shader.new()
	fm.shader.code = """
shader_type canvas_item;
uniform float dots = 1.0;
const float B[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	if (dots > 0.0) {
		ivec2 p = ivec2(floor(UV / SCREEN_PIXEL_SIZE * SCREEN_PIXEL_SIZE.y * 90.0)) % 4;
		COLOR.a = step((B[p.y * 4 + p.x] + 0.5) / 16.0, COLOR.a);
	}
}
"""
	fader.material = fm
	ui.add_child(fader)
	# trying out fonts (Dec 13): F2 / F3, --font=N and the pause menu's Fonts and Text buttons
	fonts = FontSwitchScript.new()
	fonts.main = self
	add_child(fonts)
	fonts.add_menu_buttons(pause.main_btns)
	_tooltips()

## The little boxes that name a button when you rest the mouse on it: a dark plate, like the hints
func _tooltips() -> void:
	if not Look.painted():
		get_window().theme = null
		return
	var th := Theme.new()
	th.set_stylebox("panel", "TooltipPanel", Look.piece_box("slot_dark", [12, 6, 14, 6]))
	th.set_font("font", "TooltipLabel", Look.fit("body", 15)[0])
	th.set_font_size("font_size", "TooltipLabel", 20)
	th.set_color("font_color", "TooltipLabel", Color("fff3da"))
	get_window().theme = th

## The title screen, with the Lagan Studios intro in front of it first (demo: boot)
func show_title(with_intro: bool) -> void:
	for c in world.get_children(): c.queue_free()
	Game.scene = "cover"
	hud.set_actions([])
	hud.modulate.a = 1.0            # the golden nail's moment hides it, and Olympus never brought it back
	cover.show_title()
	cover.snap(true)
	if with_intro:
		intro = IntroScript.new()
		ui.add_child(intro)

## Start: the full game, into the barn (demo: startBtn)
func _on_start() -> void:
	Game.set_mode("full")
	cover.fade(false)
	Game.enter_barn()

## Play demo: today's version on the demo's numbers, into the barn
func _on_demo() -> void:
	Game.set_mode("demo")
	cover.fade(false)
	Game.enter_barn()

## Kitchen: skip to the first evening with $260 (demo: skipBtn)
func _on_kitchen() -> void:
	Game.set_mode("demo")
	Game.coins = 260
	cover.fade(false)
	Game.enter_kitchen()

## Ending: jump to opening day with the money saved (demo: endBtn)
func _on_ending() -> void:
	Game.set_mode("demo")
	Game.coins = Game.SHOP_GOAL
	Game.changed.emit()
	Game.start_ending()

## Back to the title with a fresh run (demo: toMainMenu reloads the page; Play again shows the intro too)
func to_main_menu(with_intro: bool) -> void:
	Game.close_tool_shed()
	if is_instance_valid(viewer): viewer.leave()
	Game.reset_run()
	show_title(with_intro)

## The scene viewer: look at any scene, day, animal or tool without playing to it
func open_viewer() -> void:
	if is_instance_valid(viewer): return
	viewer = ViewerScript.new()
	viewer.main = self
	add_child(viewer)

## Pause (demo: openPause): not over the intro or the title
func open_pause() -> void:
	if Game.scene == "cover" or cover.showing or is_instance_valid(intro): return
	pause.open()


# ---------- switching scenes ----------

func _goto(name: String) -> void:
	if name == "title":
		to_main_menu(false)
		return
	for c in world.get_children(): c.queue_free()
	if name in ["barn", "kitchen", "ending", "olympus"]: Game.scene = name
	offered_home = false
	hud.set_actions([])
	hud.on_scene(name)
	var path := "res://scenes/%s.tscn" % name
	if ResourceLoader.exists(path):
		var packed: PackedScene = load(path)
		world.add_child(packed.instantiate())
	else:
		world.add_child(_placeholder(name))
	# the barn's buttons are the front end's (demo: enterBarn -> barnActions)
	if name == "barn": Game.actions.emit(Game.barn_actions())
	Game.changed.emit()

## A stand-in for a scene that isn't built yet in this copy of the game, so nothing crashes
func _placeholder(name: String) -> Node:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Look.label("The %s isn't built yet in this copy of the game." % name, Look.display(), 26, Look.PAPER)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.add_child(l)
	if name == "kitchen":
		# the evening's buttons, so the day can go on (demo: nightActions)
		(func(): Game.actions.emit(Game.night_actions())).call_deferred()
	elif name == "ending":
		(func():
			Game.say("ending")
			await get_tree().create_timer(3.0).timeout
			if Game.scene == "ending": Game.show_end_card()).call_deferred()
	return c


# ---------- every frame ----------

## A day card; one with no title is the plain fade to black and back (the full game's day changes)
func _on_card(kicker: String, title: String, body: String) -> void:
	if title == "": _fade(true)
	else: cover.show_card(kicker, title, body)

## The plain fade: to black (blocking clicks) and back
func _fade(show: bool) -> void:
	fade_target = 1.0 if show else 0.0
	fader.mouse_filter = Control.MOUSE_FILTER_STOP if show else Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	fader.color.a = move_toward(fader.color.a, fade_target, dt / 0.5)
	hud.visible = not (Game.scene in ["cover", "olympus"]) and not (is_instance_valid(viewer) and not viewer.show_hud)      # Olympus has no money or cards on screen
	fx.visible = Game.scene != "cover"
	Game.tick_clock(minf(dt, 0.05), _hoof_done())
	# the barn finished its last hoof after the bell: offer the way home (demo: endShift)
	if Game.scene == "barn" and Game.shift_done and not offered_home:
		offered_home = true
		Game.hint.emit("")
		Game.offer_home(true)

## Is the barn between hooves right now? (the bell sends you home at once if so)
func _hoof_done() -> bool:
	for c in world.get_children():
		if "done" in c: return bool(c.get("done"))
	return false

## Fullscreen keys (see Game.toggle_fullscreen). Esc: skip the intro, close the pause menu or the tool shed, or open the pause menu
func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	# fullscreen on and off: F11, Cmd+Ctrl+F (the Mac's usual keys) or Alt+Enter (Windows')
	if e.keycode == KEY_F11 or (e.keycode == KEY_F and e.meta_pressed and e.ctrl_pressed) \
			or (e.keycode in [KEY_ENTER, KEY_KP_ENTER] and e.alt_pressed):
		Game.toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if e.keycode == KEY_F4:                      # the painted-pixel looks: painted, chunkier, smooth
		Pix.set_look(Pix.look + 1)
		Game.toast.emit("Pixels: " + Pix.LOOKS[Pix.look])
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(intro):
		if e.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			intro.skip()
			get_viewport().set_input_as_handled()
		return
	if e.keycode != KEY_ESCAPE: return
	get_viewport().set_input_as_handled()
	if pause.visible: pause.close()
	elif Game.shed_open: Game.close_tool_shed()
	else: open_pause()
