extends Control
## The in-game HUD: the paper cards pinned to the corners of the screen, over the 3D.
## Ported from the demo's .ui markup and updateHUD, setMeter, setActions, say (the Hollis
## card), hint, toast and floatText.
##   top left      your money, and in the barn the day's goal bar under it
##   top right     the Menu button
##   bottom left   Old Hollis and what he just said
##   bottom right  the action buttons
##   bottom middle the hint bubble (day 1 tips); top middle the toasts; numbers floating up
## Everything here listens to Game's signals, so other scenes never touch the HUD directly.

const StitchBox := preload("res://scripts/ui/stitch_box.gd")
const Look := preload("res://scripts/ui/look.gd")
const Icon := preload("res://scripts/ui/icon.gd")

const PAD := Vector2(16, 14)          # gap from the screen edges (demo: .ui padding)
# The day's goal (Liam, Dec 5): a slim bar under your money with "$80 / $120", in place of a clock
# (barn only). Liam picked it over a line of text and a filling Head home button.
const FLOAT_BRIGHT := {"": Color("fff6df"), "gold": Color("ffd23f"), "cool": Color("7fe3ff"), "bad": Color("ff7a66"), "cost": Color("ff4438")}     # the painted look's
const PAID_LIFE := 2.3        # seconds a hoof's pay stays up when there's medicine to read under it
const FLOAT_COLORS := {"": Color("f5ecd9"), "gold": Color("ffd77a"), "cool": Color("d9f0ff"), "bad": Color("ffb4a6"), "cost": Color("ff6a58")}

signal menu_pressed

var stats: PanelContainer
var coins_v: Label
var menu_btn: Button
var hollis: PanelContainer
var hollis_line: Label
var hollis_face: Control
var actions_box: HBoxContainer
var hint_box: PanelContainer
var hint_label: Label
var toasts: Control
var floats: Control
var goal_row: HBoxContainer           # the day's goal: the bar and its numbers
var goal_bar: Control
var goal_bar_v: Label
var goal_shown := 0.0                 # where the bar is drawn (eases toward the real amount)

var hollis_show := 0.0                # 0 = quiet, 1 = showing (eases)
var hollis_target := 0.0
var hollis_until := 0
var hint_alpha := 0.0
var hint_target := 0.0
var pulse_buttons: Array[Control] = []   # the glows behind urgent buttons
var shed_dot: Control                 # the dot on the Tool shed button: something you can afford
# ... and the other ways of saying so (Game.shed_sign; Liam, Jan 1)
var shed_btn: Button
var shed_glow: Control
var shed_tag: PanelContainer          # "tag": stays over the button while there's something to buy
var shed_banner: PanelContainer       # "banner": drops in at the top, then goes
var shed_known := {}                  # the tools it has already told you about
var shed_news := {}                   # the one it's about to tell you about
var shed_wait := 0.0                  # seconds till it does: after the hoof's pay has gone up
var banner_t := -1.0                  # seconds the banner's been up (-1: not)
var tag_k := 0.0                      # how far the tag has slid in
const NEWS_WAIT := 1.1
const BANNER_LIFE := 5.0
# the level card, bottom left (Liam, Dec 9): the animal whose hoof is up, its level, a bar
var level_card: PanelContainer
var level_name: Label
var level_v: Label
var level_bar: Control
var lv_breed := ""                    # the animal the card is showing
var lv_shown_level := 0               # the level on the card (it ticks up mid level-up)
var lv_target := 0.0                  # where the bar is heading
var lv_shown := 0.0                   # where the bar is drawn
var lv_up_t := -1.0                   # seconds into a level-up (-1: none)
var lv_up_level := 0                  # the level being reached
var floaters := []                    # {node, t, at}
var toast_list := []                  # {node, t}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Game.changed.connect(refresh)
	Game.said.connect(_on_said)
	Game.talk_started.connect(func(_lines, _after): hollis_target = 0.0)     # his big talk takes over from his corner card
	Game.hint.connect(_on_hint)
	Game.toast.connect(_on_toast)
	Game.float_text.connect(_on_float)
	Game.paid.connect(_on_paid)
	Game.actions.connect(set_actions)
	refresh()


# ---------- building the cards ----------

func _build() -> void:
	floats = Control.new()
	floats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floats.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(floats)

	# top left: just the money (Liam, Dec 1), with the day's goal under it in the barn
	stats = Look.card()
	var kv := VBoxContainer.new()
	kv.add_theme_constant_override("separation", 0)
	stats.add_child(kv)
	coins_v = Look.label("$40", Look.display(false, true), 20, Look.INK)
	var cash := HBoxContainer.new()
	cash.add_theme_constant_override("separation", 8)
	cash.add_child(Look.pic("icon_coin"))
	cash.add_child(coins_v)
	kv.add_child(cash)
	goal_row = HBoxContainer.new()
	goal_row.add_theme_constant_override("separation", 8)
	goal_bar = Control.new()
	goal_bar.custom_minimum_size = Vector2(120, 16)
	goal_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal_bar.draw.connect(_draw_goal_bar)
	goal_row.add_child(goal_bar)
	goal_bar_v = Look.label("", Look.body(false), 12, Look.MUTED)
	goal_row.add_child(goal_bar_v)
	kv.add_child(goal_row)
	add_child(stats)

	# the Menu button, top right
	menu_btn = Look.button_pic(Look.button("Menu"), "icon_menu")
	menu_btn.custom_minimum_size.y = 40
	menu_btn.add_theme_font_size_override("font_size", 14)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(func(): Sfx.play("click"); menu_pressed.emit())
	add_child(menu_btn)

	# bottom left: Old Hollis (demo: .card.hollis), tilted a little
	hollis = Look.card()
	hollis.get_theme_stylebox("panel").pad([10, 10, 20, 12], [14, 8, 14, 8])
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 12)
	hollis.add_child(hrow)
	var face := Icon.new("hollis", 44)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hrow.add_child(face)
	hollis_face = face
	var hcol := VBoxContainer.new()
	hcol.add_theme_constant_override("separation", 4)
	hcol.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.add_child(hcol)
	hcol.add_child(Look.plate("Old Hollis", "red", Look.body(true), 13, Look.INK))
	hollis_line = Look.label("", Look.speech(), 17, Look.INK)
	hollis_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hcol.add_child(hollis_line)
	hollis.rotation_degrees = 0.0 if Look.painted() else -0.8      # (turned pixels would blur)
	hollis.modulate.a = 0.0
	add_child(hollis)

	# bottom left, under Hollis: the animal's level card (full game; Liam, Dec 9)
	level_card = Look.card()
	level_card.get_theme_stylebox("panel").pad([14, 8, 16, 12], [14, 8, 14, 8])
	level_card.custom_minimum_size.x = 240
	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 5)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 12)
	level_card.add_child(lrow)
	lrow.add_child(Look.pic("icon_shoe"))
	lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lrow.add_child(lcol)
	var ltop := HBoxContainer.new()
	lcol.add_child(ltop)
	level_name = Look.label("", Look.body(true), 14, Look.INK)
	level_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ltop.add_theme_constant_override("separation", 16)
	ltop.add_child(level_name)
	level_v = Look.label("", Look.display(false, true), 16, Look.INK)
	ltop.add_child(level_v)
	level_bar = Control.new()
	level_bar.custom_minimum_size = Vector2(0, 16)
	level_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_bar.draw.connect(_draw_level_bar)
	lcol.add_child(level_bar)
	level_card.visible = false
	add_child(level_card)
	Game.hoof_up.connect(_on_hoof_up)
	Game.leveled.connect(_on_leveled)

	# bottom right: the buttons
	actions_box = HBoxContainer.new()
	actions_box.add_theme_constant_override("separation", 8)
	actions_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(actions_box)

	# the hint bubble (demo: .hint) and the toasts (demo: #toasts)
	hint_box = PanelContainer.new()
	# (painted: a dark plate with cream words, so a tip never looks like money or a button)
	var hb := Look.card_box()
	hb.piece = "slot_dark"
	hb.soft = Color(0, 0, 0, 0)
	hb.radii = [6, 6, 6, 6]
	hint_box.add_theme_stylebox_override("panel", hb.pad([14, 8, 18, 8], [16, 8, 16, 8]))
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 10)
	hint_box.add_child(hint_row)
	hint_row.add_child(Look.pic("icon_tools"))
	hint_label = Look.label("", Look.body(true), 14, Look.INK)
	Look.two_tone(hint_label, Color("fff3da"), Look.INK)
	hint_row.add_child(hint_label)
	hint_box.modulate.a = 0.0
	add_child(hint_box)

	toasts = Control.new()
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(toasts)
	shed_tag = _sign_card()
	shed_banner = _sign_card()


# ---------- keeping the numbers up to date (demo: updateHUD) ----------

func refresh() -> void:
	coins_v.text = Game.money(Game.coins)
	_update_shed_dot()
	stats.visible = not (Look.painted() and Game.scene == "ending")     # the shop is open: no more counting, and it sat under the speech bubbles

## A new scene came up: show the cards that belong there (demo: enterBarn, enterKitchen, enterShop)
func on_scene(name: String) -> void:
	_on_hint("")
	shed_known = {}                  # each morning it tells you again
	shed_news = {}
	if name != "barn":
		hollis_target = 0.0          # Hollis goes quiet when you leave the barn
	refresh()


# ---------- Hollis (demo: say) ----------

func _on_said(key: String) -> void:
	hollis_line.text = Game.LINES.get(key, key)
	# wrap long lines: the card is at most 380 wide (demo: .hollis max-width)
	var w := Look.width(hollis_line.text, Look.speech(), 17)
	hollis_line.custom_minimum_size.x = minf(w + 2, 296 if Look.painted() else 320)
	hollis_face.speak(hollis_line.text)
	hollis.size = Vector2.ZERO
	hollis_target = 1.0
	hollis_until = Time.get_ticks_msec() + Game.say_hold_ms


# ---------- hint (demo: hint) ----------

func _on_hint(text: String) -> void:
	if text == "":
		hint_target = 0.0
		return
	hint_label.text = text
	hint_box.size = Vector2.ZERO
	hint_target = 1.0


# ---------- action buttons (demo: setActions) ----------

func set_actions(list: Array) -> void:
	for c in actions_box.get_children(): c.queue_free()
	pulse_buttons.clear()
	shed_btn = null; shed_glow = null
	for a in list:
		var kind := "primary" if a.get("primary", false) else ""
		var b := Look.button(a.label, kind)
		var picture: String = {"Tool shed": "icon_tools", "Head home": "icon_home"}.get(a.label, "")
		if picture != "": Look.button_pic(b, picture)
		b.focus_mode = Control.FOCUS_NONE
		var fn: Callable = a.fn
		b.pressed.connect(func(): Sfx.play("click"); fn.call())
		if a.get("pulse", false):
			# the glow is drawn by a child that sits behind the button
			var glow := Control.new()
			glow.show_behind_parent = true
			glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			glow.draw.connect(_draw_pulse.bind(glow))
			b.add_child(glow)
			pulse_buttons.append(glow)
		if a.label == "Tool shed":
			# the dot on its top-right corner: something in the shed you can afford (Liam, Dec 9)
			var dot := Control.new()          # its own name here, so an old one being cleared away never paints the new one
			shed_dot = dot
			dot.name = "ShedDot"
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.anchor_left = 1.0; dot.anchor_right = 1.0     # pinned to the button's top-right corner
			dot.offset_left = -10; dot.offset_right = 6
			dot.offset_top = -6; dot.offset_bottom = 10
			dot.draw.connect(func():
				if Look.painted():
					dot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					dot.draw_texture(Look.art("icon_dot"), Vector2(-2, 2.0 * roundf(sin(Time.get_ticks_msec() / 260.0)) * 0.5 - 2))     # it bobs
					return
				dot.draw_circle(Vector2(8, 8), 8.0, Look.PAPER)     # a paper rim so it reads on the button's edge
				dot.draw_circle(Vector2(8, 8), 6.0, Look.RUST))
			b.add_child(shed_dot)
			shed_btn = b
			shed_glow = Control.new()
			shed_glow.show_behind_parent = true
			shed_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shed_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			shed_glow.draw.connect(_draw_pulse.bind(shed_glow))
			b.add_child(shed_glow)
		actions_box.add_child(b)
	_update_shed_dot()
	actions_box.size = Vector2.ZERO

## Show the Tool shed dot only when you can afford something there
func _update_shed_dot() -> void:
	var tools: Array = Game.buyable_tools() if is_instance_valid(shed_btn) else []
	var on: bool = not tools.is_empty() and not Game.shed_lesson()      # (on the first visit Hollis's own glow is on it)
	if is_instance_valid(shed_dot): shed_dot.visible = not tools.is_empty() and Game.shed_sign == "dot"
	# something you couldn't buy a moment ago?
	var known := {}
	for x in tools:
		known[x.key] = true
		if on and not shed_known.has(x.key): shed_news = x; shed_wait = NEWS_WAIT
	shed_known = known if on else {}
	if not shed_news.is_empty() and not known.has(shed_news.key): shed_news = {}
	if is_instance_valid(shed_btn):
		var lit: bool = on and (Game.shed_sign == "glow" or (Game.shed_sign == "banner" and shed_news.is_empty()))
		shed_glow.visible = lit
		if shed_btn.get_meta("lit", false) != lit:
			shed_btn.set_meta("lit", lit)
			Look.style_button(shed_btn, "primary" if lit else "")
	shed_tag.visible = on and Game.shed_sign == "tag" and shed_news.is_empty()
	if not shed_tag.visible: tag_k = 0.0
	elif shed_tag.get_meta("key", "") != tools[-1].key: _fill_sign(shed_tag, tools[-1])

## Say it again (the pause menu's switch, so you can see each way)
func retell() -> void:
	shed_known = {}; banner_t = -1.0
	_update_shed_dot()

## What the tag and the banner say: the tool's name and price
func _fill_sign(card: PanelContainer, tool: Dictionary) -> void:
	card.set_meta("key", tool.key)
	for c in card.get_children(): card.remove_child(c); c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var tray := PanelContainer.new()
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_theme_stylebox_override("panel", Look.piece_box("slot", [8, 8, 8, 8]))
	tray.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tray.add_child(Look.pic("icon_tools"))
	row.add_child(tray)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.add_child(Look.plate("You can buy", "gold", Look.body(true), 13, Look.MUTED))
	col.add_child(Look.label(tool.name, Look.display(false, true), 18, Look.INK))
	row.add_child(col)
	var v := Look.label(Game.money(tool.price), Look.display(false, true), 18, Look.RUST)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(v)

## An empty card for them
func _sign_card() -> PanelContainer:
	var card := PanelContainer.new()
	var box := Look.card_box()
	box.pad([10, 8, 18, 12], [8, 8, 14, 8])
	card.add_theme_stylebox_override("panel", box)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false
	add_child(card)
	return card

## Every frame: tell you about a new one once the barn's going, and move the tag and the banner
func _animate_signs(dt: float) -> void:
	if not shed_news.is_empty() and Game.scene == "barn" and not Game.paused and not Game.talking:
		shed_wait -= dt
		if shed_wait <= 0.0:
			if Game.shed_sign != "dot": Sfx.play("dayBell", 0.35)
			if Game.shed_sign == "banner":
				_fill_sign(shed_banner, shed_news)
				banner_t = 0.0
			shed_news = {}
			_update_shed_dot()
	if shed_tag.visible:
		tag_k = minf(1.0, tag_k + dt / 0.35)
		shed_tag.size = Vector2.ZERO
		var slide := pow(1.0 - tag_k, 3) * (shed_tag.size.x + PAD.x)
		shed_tag.position = Vector2(size.x - PAD.x - shed_tag.size.x + slide, actions_box.position.y - shed_tag.size.y - 12.0).round()
	if banner_t >= 0.0: banner_t += dt
	if banner_t > BANNER_LIFE or Game.scene != "barn" or Game.talking: banner_t = -1.0
	shed_banner.visible = banner_t >= 0.0
	if shed_banner.visible:
		shed_banner.size = Vector2.ZERO
		var come := pow(1.0 - minf(1.0, banner_t / 0.35), 3)
		var go := clampf((banner_t - BANNER_LIFE + 0.4) / 0.4, 0.0, 1.0)
		var y := 24.0
		for t in toast_list: y = maxf(y, t.node.position.y + t.node.size.y + 8.0)       # under a find's card, not over it
		shed_banner.position = Vector2((size.x - shed_banner.size.x) * 0.5, y - come * (shed_banner.size.y + 40.0)).round()
		shed_banner.modulate.a = 1.0 - go

## The glow ring that breathes round an urgent button (demo: .btn.pulse)
func _draw_pulse(b: Control) -> void:
	var k := 0.5 - 0.5 * cos(Time.get_ticks_msec() / 1400.0 * TAU)    # 0 -> 1 -> 0 every 1.4 s
	if Look.painted():
		# the same notched gold ring as the keyboard focus, stepping out a pixel and back
		var out := 2.0 + 2.0 * roundf(k)
		b.self_modulate.a = 0.55 + 0.45 * roundf(k * 3.0) / 3.0
		StitchBox.draw_piece(b.get_canvas_item(), "focus", Vector2(-out, -out), ((b.size + Vector2(out * 2, out * 2 + 2)) / 2.0).ceil())
		return
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color(Look.RUST, 0.6 * (1.0 - k))
	ring.set_corner_radius_all(6 + int(8 * k))
	ring.set_expand_margin_all(8 * k)
	ring.draw(b.get_canvas_item(), Rect2(Vector2(0, 0), b.size + Vector2(0, 3)))

## Find a button by its label (used by the self-test)
func action_button(label: String) -> Button:
	for c in actions_box.get_children():
		if c is Button and c.text == label and not c.is_queued_for_deletion(): return c
	return null


# ---------- toasts (demo: toast) ----------

const TIER_PLATE := {"Junk": "wood", "Small find": "teal", "Keepsake": "red", "Treasure": "gold", "From the gods": "gold"}

func _on_toast(text: String) -> void:
	var card := PanelContainer.new()
	var box := Look.card_box()
	box.soft = Color(0, 0, 0, 0)
	box.radii = [10, 10, 10, 10]
	card.add_theme_stylebox_override("panel", box)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var f: Dictionary = Game.FINDS.get(text, {})
	if f.is_empty():
		box.pad([14, 8, 18, 10], [8, 8, 14, 8])
		var picture := "icon_home" if text.begins_with("Goal reached") else ("icon_pint" if Game.scene == "kitchen" else "")
		if picture != "": row.add_child(Look.pic(picture))
		row.add_child(Look.label(text, Look.display(false, true), 18, Look.INK))
	else:
		# a find: its picture in a little tray, what kind of find it is, its name and what it's worth
		box.pad([10, 8, 18, 12], [8, 8, 14, 8])
		var tray := PanelContainer.new()
		tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tray.add_theme_stylebox_override("panel", Look.piece_box("slot", [8, 8, 8, 8]))
		tray.add_child(Icon.new(text, 34))
		tray.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tray)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(Look.plate(f.tier, TIER_PLATE.get(f.tier, "wood"), Look.body(true), 13, Look.MUTED))
		col.add_child(Look.label(f.n, Look.display(false, true), 18, Look.INK))
		row.add_child(col)
		if f.v > 0:            # the golden nail has no price
			var v := Look.label("+" + Game.money(f.v), Look.display(false, true), 18, Look.RUST)
			v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(v)
	card.modulate.a = 0.0
	toasts.add_child(card)
	toast_list.append({"node": card, "t": 0.0})


# ---------- floating numbers (demo: floatText) ----------

func _on_paid(text: String, kind: String, medicine: int, spots: int, world_pos: Vector3) -> void:
	_on_float(text, world_pos, kind)
	if spots == 0: return
	floaters[-1].life = PAID_LIFE
	# the medicine under it: one line, for all the sore spots together (Liam, Dec 29)
	_on_float("-$%d medicine" % medicine, world_pos, "cost")
	var f: Dictionary = floaters[-1]
	f.at.y += 34.0
	f.life = PAID_LIFE
	f.wait = 0.22

func _on_float(text: String, world_pos: Vector3, kind: String) -> void:
	var at := size * 0.5
	var cam := get_viewport().get_camera_3d()
	if cam and not cam.is_position_behind(world_pos):
		at = cam.unproject_position(world_pos)
	var hues: Dictionary = FLOAT_BRIGHT if Look.painted() else FLOAT_COLORS
	var l := Look.label(text, Look.display(false, true), 24, hues.get(kind, hues[""]))
	l.add_theme_color_override("font_outline_color", Color("2a1626") if Look.painted() else Look.INK)
	l.add_theme_constant_override("outline_size", 8 if Look.painted() else 4)
	l.add_theme_color_override("font_shadow_color", Color(Look.INK, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.modulate.a = 0.0
	floats.add_child(l)
	floaters.append({"node": l, "t": 0.0, "at": at})


# ---------- every frame: easing, animations, layout ----------

func _process(dt: float) -> void:
	# Hollis goes quiet 4.5 s after his last line (demo: .hollis.quiet)
	if hollis_target > 0 and Time.get_ticks_msec() > hollis_until: hollis_target = 0.0
	hollis_show = move_toward(hollis_show, hollis_target, dt / 0.4)
	hollis.modulate.a = hollis_show
	hint_alpha = move_toward(hint_alpha, hint_target, dt / 0.4)
	hint_box.modulate.a = hint_alpha
	for b in pulse_buttons:
		if is_instance_valid(b): b.queue_redraw()
	if is_instance_valid(shed_glow) and shed_glow.visible: shed_glow.queue_redraw()
	if is_instance_valid(shed_dot) and shed_dot.visible: shed_dot.queue_redraw()
	if Game.scene == "barn": refresh()

	_update_goal(dt)
	_update_level(dt)
	_animate_floats(dt)
	_animate_toasts(dt)
	_layout()
	_animate_signs(dt)

## Numbers rise 70 px and fade over 1.4 s (demo: .float, @keyframes rise)
func _animate_floats(dt: float) -> void:
	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f.t += dt
		var life: float = f.get("life", 1.4)
		var k := minf(1.0, f.t / life)
		var l: Label = f.node
		var rise := 8.0 - 78.0 * (1.0 - pow(1.0 - k, 3))
		l.size = Vector2.ZERO
		l.position = (f.at - l.size * 0.5 + Vector2(0, rise)).round()
		l.modulate.a = k / 0.12 if k < 0.12 else 1.0 - (k - 0.12) / 0.88
		if Look.painted(): l.modulate.a = minf(1.0, minf(k / 0.06, (1.0 - k) / 0.3))     # it holds, then goes
		if f.t < f.get("wait", 0.0): l.modulate.a = 0.0       # its turn hasn't come
		if f.t > life + 0.1:
			l.queue_free()
			floaters.remove_at(i)

## Toasts slide in, stay, and drift up as they fade (demo: .toast, @keyframes toast, 2.8 s).
## They stack down from the top middle, 8 px apart.
func _animate_toasts(dt: float) -> void:
	var y := 84.0
	for i in range(toast_list.size() - 1, -1, -1):
		var t: Dictionary = toast_list[i]
		t.t += dt
		if t.t > 2.9:
			t.node.queue_free()
			toast_list.remove_at(i)
	for t in toast_list:
		var k: float = t.t / 2.8
		var c: Control = t.node
		c.size = Vector2.ZERO
		c.pivot_offset = c.size * 0.5
		var dy := 0.0
		if k < 0.1:
			var e := k / 0.1
			c.modulate.a = e
			dy = 10.0 * (1.0 - e)
			c.rotation_degrees = 0.0 if Look.painted() else -1.0 * (1.0 - e)
		elif k < 0.85:
			c.modulate.a = 1.0
			c.rotation_degrees = 0.0
		else:
			var e := minf(1.0, (k - 0.85) / 0.15)
			c.modulate.a = 1.0 - e
			dy = -12.0 * e
		c.position = Vector2((size.x - c.size.x) * 0.5, y + dy).round()
		y += c.size.y + 8.0

# ---------- the animal's level (full game; Liam, Dec 9) ----------
# The card shows "Lv 1" for an animal with no levels yet, so the first level-up reads Lv 2.

## A new hoof is up: the card switches to that animal, no easing
func _on_hoof_up(breed: String) -> void:
	lv_breed = breed
	lv_up_t = -1.0
	var info := Game.level_info(breed)
	lv_shown_level = info.level
	lv_target = info.frac
	lv_shown = info.frac
	level_v.scale = Vector2.ONE
	level_v.add_theme_color_override("font_color", Look.INK)

## The animal on the card just levelled up: the bar fills, flashes gold, a chime, the number ticks up
func _on_leveled(breed: String, lv: int) -> void:
	if breed != lv_breed: return
	lv_up_t = 0.0
	lv_up_level = lv
	lv_target = 1.0

func _update_level(dt: float) -> void:
	level_card.visible = Game.scene == "barn" and lv_breed != ""
	if not level_card.visible: return
	if lv_up_t >= 0.0:
		var before := lv_up_t
		lv_up_t += dt
		if before < 0.3 and lv_up_t >= 0.3:          # the bar is full: chime, and the number ticks up
			Sfx.play("ding", 0.55, 1.3)
			Sfx.play("ding", 0.5, 1.75, false, 0.13)
			lv_shown_level = lv_up_level
			level_v.add_theme_color_override("font_color", Color("8a5a00") if Look.painted() else Look.GOLD)
		if lv_up_t >= 0.3:                            # the number pops, then settles
			var k := minf(1.0, (lv_up_t - 0.3) / 0.45)
			level_v.pivot_offset = level_v.size * 0.5
			if not Look.painted(): level_v.scale = Vector2.ONE * (1.0 + 0.45 * sin(k * PI))     # pixels don't stretch
		if lv_up_t >= 1.0:                            # the bar empties and starts on the next level
			lv_shown = 0.0
			lv_target = Game.level_info(lv_breed).frac
			level_v.add_theme_color_override("font_color", Look.INK)
			level_v.scale = Vector2.ONE
			lv_up_t = -1.0
	else:
		lv_target = Game.level_info(lv_breed).frac
	lv_shown = lerpf(lv_shown, lv_target, minf(1.0, dt * (14.0 if lv_up_t >= 0.0 else 8.0)))
	level_name.text = lv_breed
	level_v.text = "Lv %d" % (lv_shown_level + 1)
	level_bar.queue_redraw()

## The fill flashes gold while levelling up
func _draw_level_bar() -> void:
	var flash := 0.0
	if lv_up_t >= 0.2: flash = clampf(1.0 - (lv_up_t - 0.2) / 0.8, 0.0, 1.0)
	Look.draw_bar(level_bar, lv_shown, "green", flash)


# ---------- the day's goal ----------

func goal_frac() -> float:
	return clampf(float(Game.today) / maxi(1, Game.day_goal), 0.0, 1.0)

## The goal bar shows in the barn
func _update_goal(dt: float) -> void:
	goal_row.visible = Game.scene == "barn"
	goal_bar_v.text = "%s / %s today" % [Game.money(mini(Game.today, Game.day_goal)), Game.money(Game.day_goal)]
	goal_shown = lerpf(goal_shown, goal_frac(), minf(1.0, dt * 8.0))
	if goal_row.visible: goal_bar.queue_redraw()

func _draw_goal_bar() -> void:
	Look.draw_bar(goal_bar, goal_shown, "gold")

## Pin each card to its corner (demo: the .ui flex rows)
## The look was switched (F6)
func kit_changed() -> void:
	hollis.rotation_degrees = 0.0 if Look.painted() else -0.8

func _layout() -> void:
	var w := size.x
	var h := size.y
	for c in [stats, menu_btn, hollis, actions_box, hint_box, level_card]:
		c.size = Vector2.ZERO          # shrink to fit what's inside
	menu_btn.position = Vector2(w - PAD.x - menu_btn.size.x, PAD.y)
	stats.position = PAD
	actions_box.position = Vector2(w, h) - PAD - actions_box.size
	# the level card in the bottom-left corner; Hollis sits just above it (Liam, Dec 9)
	level_card.position = Vector2(PAD.x, h - PAD.y - level_card.size.y)
	# Hollis: bottom left, dropping 8 px as he goes quiet
	hollis.pivot_offset = hollis.size * 0.5
	var floor_y := h - PAD.y - (level_card.size.y + 10.0 if level_card.visible else 0.0)
	hollis.position = Vector2(PAD.x, floor_y - hollis.size.y + 8.0 * (1.0 - hollis_show))
	hint_box.position = Vector2((w - hint_box.size.x) * 0.5, h - 86.0 - hint_box.size.y)
	if hollis_show > 0.0:                    # step aside for Hollis, if his line is a long one
		hint_box.position.x = maxf(hint_box.position.x, hollis.position.x + hollis.size.x + 24.0)
	# whole points only, so no pixel straddles two of the screen's
	for c in [stats, menu_btn, hollis, actions_box, hint_box, level_card]:
		c.position = c.position.round()
