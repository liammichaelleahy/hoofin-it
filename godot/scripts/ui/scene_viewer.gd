extends CanvasLayer
## The scene viewer (Liam, Dec 26): look at any scene, day, animal, tool or moment without playing to it.
## Open it from the title ("Scene viewer"), or start with  -- --viewer.
##
## It runs the game's own scenes, so what you see is what the game shows. A panel on the right picks
## what's on. It never touches your save: while Game.viewing is on, nothing is saved.
## The mud is the same every time, so two looks can be compared fairly.
##   Tab            hide or show the panel (or its Hide button; the way back fades out, and returns when the
##                  mouse goes near the right edge)
##   left / right   the next animal (in the barn), or the next moment (everywhere else)
## To add something: a new moment goes in MOMENTS and in that place's _go_... function; a new row of
## choices goes in _rows_... . Self-test: -- --test-viewer=1 to =5, =scenes and =rest.

const Look := preload("res://scripts/ui/look.gd")
const Icon := preload("res://scripts/ui/icon.gd")
const Holder := preload("res://scripts/barn/holder.gd")
const FindsScript := preload("res://scripts/barn/finds.gd")

const WIDE := 328.0                # the panel's width
const SEED := 1234                 # the same mud every time
const PLACES := [["barn", "Barn"], ["kitchen", "Kitchen"], ["ending", "Shop"], ["olympus", "Olympus"], ["cards", "Title and cards"], ["finds", "Finds"]]
const STEPS := [["shoe", "Old shoe"], ["muddy", "Muddy"], ["half", "Half clean"], ["rag", "Rag"], ["trim", "Trimming"], ["nail", "New shoe"], ["sore", "Sore spots"], ["wrapped", "Bandaged"], ["done", "Finished"], ["find", "A find in the mud"], ["wall", "Things on the wall"], ["golden", "Golden nail"]]
const WALLS := [["all", "All of it"], ["left", "Left, close up"], ["right", "Right, close up"]]
const LAST_DAY := 5
const MOMENTS := {
	"kitchen": [["room", "The room"], ["plain", "First night's freezer"], ["vanilla", "First night's plain pint"], ["open", "Freezer open"], ["hold", "Pint in hand"], ["lid", "Lid off"], ["half", "Half eaten"], ["bin", "Into the bin"]],
	"ending": [["street", "From the street"], ["family", "Family walks in"], ["order", "Kid's order"], ["scoop", "Scooping"], ["happy", "Happy kid"], ["end", "The end"]],
	"olympus": [["rise", "Rising up"], ["table", "Table of tools"], ["oldstars", "Old stars"], ["dust", "Stardust"], ["belt", "Asteroid belt"], ["nails", "Hammering stars"], ["stars", "The stars"], ["end", "The end"]],
	"cards": [["title", "Title"], ["opening", "Opening day"], ["end", "Shop ending"], ["olympus", "Olympus ending"]],
	"finds": [["0", "Farm"], ["1", "Wild"], ["2", "Myth"]],
}

var main: Node
var show_hud := false              # the money card, the level card, the buttons
var place := "barn"
var day := 1
var animal := "quarter"
var step := "muddy"
var find := ""                      # which find is in the mud ("" = the first of this day's)
var wall := "all"
var moment := {"kitchen": "room", "ending": "order", "olympus": "table", "cards": "title", "finds": "0"}
var tools := {"pick": 0, "trim": 0, "hammer": 0}
var mix := {"swirl": 1, "crunch": 0, "special": 1}
var earlier := false               # list the earlier days' animals too
var busy := false                  # a jump is still getting there

var job := 0                       # counts jumps, so a slow one stops when another starts
var panel: PanelContainer
var scroll: ScrollContainer
var col: VBoxContainer
var tab: Button                    # brings the panel back
var tab_left := 0.0                # how much longer that button shows before it fades, so the whole scene is clear
var blocker: Control               # over the title and cards, so their buttons don't start anything
var finds_box: Control             # the finds' names and pictures
var spinning: Array[Node3D] = []


func _ready() -> void:
	layer = 40
	Game.viewing = true
	Game.reset_run()
	Game.brand = "Prairie Creamery"
	blocker = Control.new()
	blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(blocker)
	finds_box = Control.new()
	finds_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finds_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(finds_box)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.card_box())
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -WIDE
	add_child(panel)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 8)
	panel.add_child(all)
	var top := HBoxContainer.new()
	var name_l := Look.label("Scenes", Look.display(), 20, Look.INK)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	var hide_b := Look.button("Hide", "mini")
	hide_b.name = "HidePanel"
	hide_b.focus_mode = Control.FOCUS_NONE
	hide_b.pressed.connect(func(): Sfx.play("click"); show_panel(false))
	top.add_child(hide_b)
	var close := Look.button("Exit", "mini")           # (back to the title; "Close" sounded like it shut the panel)
	close.name = "CloseViewer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): Sfx.play("click"); main.to_main_menu(false))
	top.add_child(close)
	all.add_child(top)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	all.add_child(scroll)
	col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	scroll.add_child(col)
	tab = Look.button("Show panel (Tab)", "mini")
	tab.focus_mode = Control.FOCUS_NONE
	tab.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	tab.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tab.pressed.connect(func(): Sfx.play("click"); show_panel(true))
	tab.visible = false
	add_child(tab)
	get_viewport().size_changed.connect(func(): if place == "finds": go())
	_inset()
	go()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test-viewer="): _self_test.call_deferred(a.trim_prefix("--test-viewer="))

## Closed (main.gd calls this on the way back to the title): leave everything as it was
func leave() -> void:
	job += 1
	Game.viewing = false
	_clear_over()
	for c in _screens(): c.offset_right = 0.0
	main.cover.dark = Look.is_dark()
	randomize()
	queue_free()


# ---------- the panel ----------

func show_panel(on: bool) -> void:
	panel.visible = on
	tab.visible = not on
	tab_left = 2.5
	_inset()
	if place == "finds": go()

## The game's own cards and menus keep clear of the panel
func _screens() -> Array:
	return [main.hud, main.shed, main.pause, main.day_talk, main.unlock]

func _inset() -> void:
	var by := -WIDE if panel.visible else 0.0
	for c in _screens(): c.offset_right = by
	# the words from above, in the golden nail's moment and on Olympus
	var s := scene()
	for v in [s.get("voice"), s.golden.voice if s and "golden" in s else null, s.golden.choice if s and "golden" in s else null] if s else []:
		if v is Control:
			if not v.has_meta("right"): v.set_meta("right", [v.anchor_left, v.anchor_right])
			var room := 1.0 + by / get_viewport().get_visible_rect().size.x
			v.anchor_left = v.get_meta("right")[0] * room
			v.anchor_right = v.get_meta("right")[1] * room

## Draw the choices again, with what's on now picked out
func render() -> void:
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	_row("Scene", PLACES, place, func(v): place = v; go())
	match place:
		"barn": _rows_barn()
		"kitchen": _rows_kitchen()
		"ending":
			_row("Moment", MOMENTS.ending, moment.ending, _set_moment)
			_rows_flavour()
		"cards":
			_row("Screen", MOMENTS.cards, moment.cards, _set_moment)
			_row("Time of day", [[false, "Day"], [true, "Night"]], main.cover.dark, func(v): main.cover.dark = v; go())
			_note("Night only changes the title. The buttons here are just for looking at.")
		"finds": _row("Finds from", MOMENTS.finds, moment.finds, _set_moment)
		"olympus":
			_row("Moment", MOMENTS.olympus, moment.olympus, _set_moment)
			_note("You can play it from any of these.")
		_: _row("Moment", MOMENTS[place], moment[place], _set_moment)
	_rule()
	if place in ["barn", "kitchen", "ending"]:
		_row("Game's cards and buttons", [[false, "Hidden"], [true, "Showing"]], show_hud, func(v): show_hud = v; render())
	_note("Hide (or the Tab key) clears the panel away. Left and right arrows go to the %s." % ("next animal" if place == "barn" else "next one"))
	_note("Nothing here touches your saved game.")

func _rows_barn() -> void:
	_row("Day", [[1, "1"], [2, "2"], [3, "3"], [4, "4"], [5, "5"]], day, func(v): set_day(v); go())
	_row("New on day %d" % day, _names(Game.rules.DAY_ANIMALS[day - 1]), animal, _set_animal)
	if day > 1:
		if earlier:
			var old := []
			for d in day - 1: old.append_array(Game.rules.DAY_ANIMALS[d])
			_row("From earlier days", _names(old), animal, _set_animal)
		_row("", [[true, "Hide earlier animals" if earlier else "Show earlier animals"]], null, func(_v): earlier = not earlier; render())
	_row("Step", _steps(), step, func(v): step = v; go())
	if step == "find":
		_row("Which find", _kinds().map(func(k): return [k, Game.FINDS[k].n]), find, func(v): find = v; go())
		_note("It's peeping out already: grab it and pull. Click its name to bury it again.")
	if step == "wall":
		_row("Look at", WALLS, wall, func(v): wall = v; go())
		_note("Every animal up to day %d has left its keepsake, and your old tools are up. Pick a later day to see more." % day)
	for line in Game.TOOL_LINES:
		if line == "hammer" and not _shod():
			_note("No hammers: this animal doesn't wear shoes.")
			continue
		var list := []
		for i in Game.TOOLS[line].tiers.size(): list.append([i, Game.TOOLS[line].tiers[i].name])
		_row(Game.TOOLS[line].title, list, tools[line], func(v): set_tool(line, v))
	var popups := [["shed", "Tool shed"], ["lesson", "First shed visit"], ["arrive", "New animal"], ["talk", "Hollis's talk"], ["says", "Hollis's lessons"], ["find", "Find card"], ["carrot", "Feed a carrot"], ["pause", "Pause menu"]]
	_row("Menus and popups", popups, null, popup)

func _rows_kitchen() -> void:
	_row("Moment", MOMENTS.kitchen, moment.kitchen, _set_moment)
	_rows_flavour()

func _rows_flavour() -> void:
	for line in Game.MIX_LINES:
		var list := [[0, "None"]]
		for i in line.levels.size(): list.append([i + 1, line.levels[i].name])
		_row(line.title, list, mix[line.id], func(v): mix[line.id] = v; go())

## A titled row of choices: [[value, words]...]; `now` is the one that's on
func _row(title: String, list: Array, now, pick: Callable) -> void:
	if title != "":
		var l := Look.label(title, Look.body(true), 13, Look.RUST)
		l.custom_minimum_size.y = 20
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		col.add_child(l)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	flow.name = "Row"
	flow.set_meta("title", title)
	for it in list:
		var b := _chip(it[1], now != null and it[0] == now)
		b.pressed.connect(func(): Sfx.play("click"); pick.call(it[0]))
		flow.add_child(b)
	col.add_child(flow)

func _chip(text: String, on: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE          # so the arrow keys are free
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Look.body(true))
	b.add_theme_font_size_override("font_size", 13)
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color("2c7f78") if on else (Color("fff8e6") if st == "hover" else Look.PAPER_2)
		s.border_color = Look.INK
		s.set_border_width_all(2)
		s.anti_aliasing = false
		s.content_margin_left = 9; s.content_margin_right = 9
		s.content_margin_top = 4; s.content_margin_bottom = 5
		b.add_theme_stylebox_override(st, s)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("fff3da") if on else Look.INK)
	return b

func _note(text: String) -> void:
	var l := Look.label(text, Look.body(false), 13, Look.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	col.add_child(l)

func _rule() -> void:
	var r := ColorRect.new()
	r.color = Color(Look.INK, 0.2)
	r.custom_minimum_size.y = 2
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(r)


# ---------- choosing ----------

func _names(ids: Array) -> Array:
	return ids.map(func(id): return [id, Game.ANIMALS[Game.animal_index(id)].breed])

func _shod() -> bool:
	return Game.ANIMALS[Game.animal_index(animal)].shod

## The steps this animal has (no shoes, no shoe steps; the golden nail is the last day's)
func _steps() -> Array:
	return STEPS.filter(func(s): return (_shod() or not s[0] in ["shoe", "nail"]) and (s[0] != "golden" or day == LAST_DAY))

func set_day(d: int) -> void:
	day = d
	animal = Game.rules.DAY_ANIMALS[d - 1][0]
	for k in tools: tools[k] = mini(tools[k], 3 if k == "pick" else 2)

func _set_animal(id: String) -> void:
	animal = id
	if step == "wall": step = "muddy"
	go()

func _set_moment(v: String) -> void:
	moment[place] = v
	go()

## A tool: put it in your hand at the step that uses it
func set_tool(line: String, n: int) -> void:
	tools[line] = n
	match line:
		"pick": if not step in ["muddy", "half"]: step = "muddy"
		"trim": step = "trim"
		"hammer": step = "nail"
	go()

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed): return
	if place == "cards" and e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()       # the title's buttons are only for looking at
		return
	match e.keycode:
		KEY_TAB: show_panel(not panel.visible)
		KEY_LEFT: next(-1)
		KEY_RIGHT: next(1)
		_: return
	get_viewport().set_input_as_handled()

## The next animal (days in order, so each day's last goes on to the next day's first), or the next moment
func next(by: int) -> void:
	if place == "barn":
		var all := []
		for d in LAST_DAY:
			for id in Game.rules.DAY_ANIMALS[d]: all.append([d + 1, id])
		var at := all.map(func(x): return x[1]).find(animal)
		var to: Array = all[posmod(at + by, all.size())]
		if to[0] != day: set_day(to[0])
		animal = to[1]
		go()
	else:
		var ids: Array = MOMENTS[place].map(func(m): return m[0])
		_set_moment(ids[posmod(ids.find(moment[place]) + by, ids.size())])


# ---------- going there ----------

func scene() -> Node:
	for c in main.world.get_children():
		if not c.is_queued_for_deletion(): return c
	return null

## Shut anything that's open over the scene
func _clear_over() -> void:
	Game.drop_card()
	main.pause.visible = false
	Game.close_tool_shed()
	main.unlock._finish()
	main.day_talk._finish()
	main.cover.snap(false)
	main._fade(false)
	main.fader.color.a = 0.0
	main.hud.modulate.a = 1.0
	Game.paused = false
	spinning.clear()
	for c in finds_box.get_children(): c.queue_free()

## Set up the run for what's picked, and show it
func go() -> void:
	job += 1
	var me := job
	busy = true
	_clear_over()
	blocker.visible = place == "cards"
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	Game.day = day
	Game.horse = Game.animal_index(animal)
	Game.ending = false; Game.golden_found = false
	Game.hooves = 5; Game.today = roundi(Game.day_goal * 0.4)
	Game.coins = [40, 260, 900, 1500, 9000][day - 1]
	for a in Game.ANIMALS: Game.animals_met[a.breed] = 4       # met them all: no arrival badges
	if not _steps().any(func(s): return s[0] == step): step = "muddy"
	for k in tools: Game.tools[k] = tools[k]
	Game.best_tools = {}
	if place == "barn" and step == "wall":                     # every tool from this shed, to see them all hung up
		for k in tools: Game.best_tools[k] = Game.TOOLS[k].tiers.size() - 1
	for k in mix: Game.mix[k] = mix[k]
	Game.mix_points = 0; Game.pint_day = 0
	seed(SEED)
	match place:
		"barn": _go_barn()
		"kitchen": await _go_kitchen(me)
		"ending": await _go_ending(me)
		"olympus": await _go_olympus(me)
		"cards": _go_cards()
		"finds": _go_finds()
	if me != job: return
	randomize()
	busy = false
	_inset()
	var at := scroll.scroll_vertical
	render()
	await get_tree().process_frame
	if me == job: scroll.scroll_vertical = at

## Run a scene's own clock forward until done() says so (or for at most `cap` seconds), with the sound off
func _ahead(s: Node, cap: float, done := Callable()) -> void:
	var was := Game.muted
	Game.muted = true
	var t := 0.0
	while t < cap and not (done.is_valid() and done.call()):
		s._process(0.05)
		t += 0.05
	Game.muted = was

func _go_barn() -> void:
	if step == "golden": Game.today = Game.day_goal
	Game.goto("barn")
	var b := scene()
	var hoof: Node3D = b.hoof
	seed(SEED)                  # again: the first time in, making the sounds uses up some of the random numbers
	b.new_hoof()
	if step == "shoe":
		_hold(b, 238, 90)
		return
	b.phases.shoeOff.reset()
	b._start_phase("pick")
	match step:
		"muddy": _hold_clear(b)
		"half":
			for j in range(6, 116, 6): hoof.scrape_seg(64, j, 116, j, 8, 1000 + j, true)
			_hold_clear(b)
		"rag":
			_leave_specks(hoof)
			b.pick.visible = false
			b._start_phase("wipe")
			_hold_clear(b)
		"find":
			if not find in _kinds(): find = _kinds()[0]
			b.stuck.clear()                         # (or it can end up under a stone)
			b.finds.bury(true, find)
			_hold(b, 90, 100)                       # (the pick well out of its way)
		"wall": _show_wall(b)
		"golden":
			b.finds.bury()
			if not b.finds.buried.is_empty(): b.finds.pop(b.finds.buried[0])
		_:
			_clean(b)
			if step == "trim":
				b._start_phase("trim")
				_hold(b, 246, 150)
				return
			var rim: Node = b.phases.trim.rim
			for n in rim.M: rim.bite(n, 5)
			var mend := step in ["sore", "wrapped"]
			if not _shod() and not mend:
				b.done = true
				return
			if _shod(): b._start_phase("shoeOn")
			if step == "nail":
				_hold(b, 90, 180)
				return
			# finished: every nail in
			if _shod():
				b.phases.shoeOn.land()
				for s in b.phases.shoeOn.spots: b.phases.shoeOn._drive(s, 1)
				b.phases.shoeOn.active = false
				b.phases.shoeOn.hammer.visible = false
			if mend:
				b.add_sore(36, 64); b.add_sore(80, 36)
				b._start_phase("mend")
				if step == "sore": _hold(b, 105, 160)
				else: b.phases.mend.finish_now()
				return
			b.done = true

## The finds that turn up on this day
func _kinds() -> Array:
	var out := []
	for tier in Game.rules.FIND_TIERS[Game.act() - 1]: out.append_array(FindsScript.here(tier))
	return out

## The hoof out of the way, to see what's on the barn's wall; close up on either side
func _show_wall(b: Node) -> void:
	b.done = true
	b.hoof.visible = false
	b.pick.visible = false
	for h in b.get_node("Set").get_children():
		if h.get_script() == Holder: h.visible = false
	b.keepsakes.refresh()
	if wall != "all":
		b.cam.fov = 23.0
		b.cam_look = Vector3(-1.95 if wall == "left" else 2.0, 0.5 if wall == "left" else 0.42, -3.4)      # (the barn points its camera here every frame)

## All the mud, stones and finds off
func _clean(b: Node) -> void:
	b.stuck.clear()
	b.finds.lose_all()
	b.hoof.clear_mud()
	b.wiped = true

## Nearly clean: thin smears here and there, for the rag
func _leave_specks(hoof: Node) -> void:
	hoof.mud = 0
	for k in hoof.N * hoof.N:
		if hoof.layers[k] > 0:
			hoof.layers[k] = 1 if hoof.cloud[k] > 0.72 else 0
			hoof.mud += hoof.layers[k]
			hoof.vertex_look(k)
	hoof.mark_dirty()

## Rest the tool in hand on the hoof (x, y in the hoof's own 300 x 300 drawing)
func _hold(b: Node, x: float, y: float) -> void:
	var e := InputEventMouseMotion.new()
	e.position = b._screen(x, y)
	b._unhandled_input(e)

## The same for the pick and the rag, somewhere they show: not in the gap of a two-part hoof, and not on
## a wedged stone (the tweezers come out for those)
func _hold_clear(b: Node) -> void:
	for at in [Vector2(165, 165), Vector2(90, 165), Vector2(90, 200), Vector2(100, 130), Vector2(210, 200), Vector2(200, 130)]:
		if b.hoof.cloven and at.x == 165: continue
		_hold(b, at.x, at.y)
		if tool_showing(b): return

func tool_showing(b: Node) -> bool:
	return b.phases.wipe.rag.visible if b.phase == "wipe" else b.pick.visible

## Wait for a scene that draws its pictures first (the kitchen and the shop). False if another jump started.
func _drawn(s: Node, me: int) -> bool:
	while me == job and is_instance_valid(s) and not s.visible: await get_tree().process_frame
	return me == job and is_instance_valid(s)

func _go_kitchen(me: int) -> void:
	var m: String = moment.kitchen
	Game.day = 1 if m in ["vanilla", "plain"] else maxi(2, day)       # the first night has no mix-ins
	if Game.day == 1: Game.mix = {"swirl": 0, "crunch": 0, "special": 0}
	Game.goto("kitchen")
	var k := scene()
	if not await _drawn(k, me): return
	if m == "room": return
	k.open_freezer(); _ahead(k, 3.0)
	if m in ["open", "plain"]: return
	k.grab_pint(); _ahead(k, 2.0)
	if m == "hold": return
	k.pop_lid(); _ahead(k, 2.0)
	if m in ["lid", "vanilla"]: return
	for n in 60:
		if k.state != "scoop" or k.ice.vol / k.ice.vol0 < 0.5: break
		_scoop(k)
		_ahead(k, 0.6)
	k.scooper.spoon.visible = true
	if m == "bin": k._finish_pint()            # this one plays

## One spoonful, from the highest spot
func _scoop(s: Node) -> void:
	var ice: Node3D = s.ice
	var best := 0; var top := -1.0
	for k in ice.IM * ice.IM:
		if ice.used[k] and ice.h[k] > top and Vector2(ice.gx[k], ice.gz[k]).length() < 0.11:
			top = ice.h[k]; best = k
	var at: Vector2 = s.cam.unproject_position(ice.global_transform * Vector3(ice.gx[best], top, ice.gz[best]))
	var was := Game.muted
	Game.muted = true
	s.scooper.move(at, true, true)
	var px: float = get_viewport().get_visible_rect().size.y / 720.0
	for i in range(1, 30):
		if not s.scooper.ice.active: break
		s.scooper.move(at + Vector2(i * 3, i) * px, false, true)
	s.scooper.finish()
	Game.muted = was

func _go_ending(me: int) -> void:
	Game.ending = true
	Game.goto("ending")
	var s := scene()
	if not await _drawn(s, me): return
	var m: String = moment.ending
	if m == "street": return                       # this one plays
	_ahead(s, 12.0, func(): return s.state == "shopWait")
	if m == "family": return                       # and this one
	_ahead(s, 12.0, func(): return s.state == "shopOrder")
	_ahead(s, 0.6)
	if m == "order": return
	if m == "end":
		s.ui.clear_bubbles()
		Game.show_end_card()
		main.cover.snap(true)
		_no_focus()
		return
	s.grab_tub(); _ahead(s, 1.2)
	if m == "scoop": return
	_scoop(s)
	_ahead(s, 8.0, func(): return s.kid.pose_name == "hold")
	_ahead(s, 0.5)

func _go_olympus(_me: int) -> void:
	Game.ending = true
	Game.goto("olympus")
	var s := scene()
	var m: String = moment.olympus
	if m == "rise": return                         # this one plays
	for what in ["table", "oldstars", "dust", "belt", "nails"]:
		_ahead(s, 15.0, func(): return s.state == what)
		_ahead(s, 1.0)
		if m == what: return
		s.finish_step()
	_ahead(s, 25.0, func(): return s.lines != null)
	_ahead(s, 1.8)
	if m == "end":
		s.hush(); _ahead(s, 0.6)
		Game.olympus_card_shown.emit()
		main.cover.snap(true)
		_no_focus()

func _go_cards() -> void:
	for c in main.world.get_children(): c.queue_free()
	Game.scene = "cover"
	match moment.cards:
		"title": main.cover.show_title()
		"opening": main.cover.show_card(Game.brand, "Opening day", "")
		"end": main.cover.show_end()
		"olympus": main.cover.show_olympus()
	main.cover.snap(true)
	_no_focus()

## Take the keyboard off the cover's buttons, so Enter doesn't press one
func _no_focus() -> void:
	(func(): get_viewport().gui_release_focus()).call_deferred()

## One set of finds, big and turning, with the name, price and little picture of each
func _go_finds() -> void:
	Game.goto("barn")
	var b := scene()
	b.done = true
	b.hoof.visible = false
	b.phases.shoeOff.reset()
	for h in b.get_node("Set").get_children():
		if h.get_script() == Holder: h.visible = false
	var kinds := []
	for tier in Game.rules.FIND_TIERS[int(moment.finds)]: kinds.append_array(tier)
	if moment.finds == "2": kinds.append("goldnail")
	var room := get_viewport().get_visible_rect().size
	if panel.visible: room.x -= WIDE
	var across := ceili(kinds.size() / 2.0)
	for i in kinds.size():
		var at := Vector2(room.x * (i % across + 0.5) / across, room.y * (0.2 + 0.46 * (i / across)))
		var m: Node3D = FindsScript.make_mesh(kinds[i])
		b.add_child(m)
		m.global_position = b.cam.project_position(at, 1.0)
		m.scale = Vector3.ONE * 1.5
		spinning.append(m)
		var f: Dictionary = Game.FINDS[kinds[i]]
		var card := Look.card()
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		card.add_child(row)
		var ic: Control = Icon.new(kinds[i], 32.0)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		for w in [[f.n, 13, Look.INK], ["%s · %s" % [f.tier, Game.money(f.v)] if f.v > 0 else f.tier, 13, Look.MUTED]]:
			var l := Look.label(w[0], Look.body(true), w[1], w[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var most: float = room.x / across - 44.0           # a long name goes on two lines
			if Look.width(w[0], Look.body(true), w[1]) > most:
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.custom_minimum_size.x = most
			row.add_child(l)
		finds_box.add_child(card)
		card.reset_size()
		card.position = (at + Vector2(-card.size.x / 2.0, room.y * 0.105)).round()

func _process(dt: float) -> void:
	if tab.visible:
		var size := get_viewport().get_visible_rect().size
		if get_viewport().get_mouse_position().x > size.x - 60.0: tab_left = maxf(tab_left, 1.0)
		tab_left -= dt
		tab.modulate.a = clampf(tab_left / 0.4, 0.0, 1.0)
		tab.mouse_filter = Control.MOUSE_FILTER_STOP if tab.modulate.a > 0.1 else Control.MOUSE_FILTER_IGNORE
	for m in spinning:
		if is_instance_valid(m): m.rotate_y(dt * 0.9)
	_follow()

## If the game itself moved on (you clicked Head home, Go to bed, Join them...), the panel follows
func _follow() -> void:
	if busy or place == "cards" or Game.scene == ("barn" if place == "finds" else place): return
	if not Game.scene in ["barn", "kitchen", "ending", "olympus"]: return
	place = Game.scene
	day = clampi(Game.day, 1, LAST_DAY)
	if place == "barn":
		animal = Game.animal().id
		step = "shoe" if _shod() else "muddy"
	else: moment[place] = MOMENTS[place][0][0]
	_inset()
	render()

## A menu or popup over the barn
var _find_n := 0
var _says_n := 0
func popup(which: String) -> void:
	_clear_over()
	if which == "find" and not show_hud:
		show_hud = true                            # it's one of the game's cards
		render()
	match which:
		"shed": Game.open_tool_shed()
		"arrive": Game.animal_arrived.emit(Game.horse, Vector3.ZERO)
		"talk": Game.day_talk(true)
		"lesson":
			Game.open_tool_shed()
			main.shed.show_lesson()
		"says":
			var words: Array = Game.rules.LESSONS.values() + Game.rules.LINES.values()
			Game.talk_started.emit([words[_says_n % words.size()]], Callable())          # each of his lessons and remarks in turn
			_says_n += 1
		"find":
			var kinds := []
			for tier in Game.rules.FIND_TIERS[Game.act() - 1]: kinds.append_array(tier)
			Game.toast.emit(kinds[_find_n % kinds.size()])
			_find_n += 1
		"carrot":
			if step == "wall": step = "muddy"; go()
			var c: Node3D = scene().carrots
			c.held = false; c.new_animal()          # (still eating the last one? start again, or the new carrot is invisible)
			c.mouse = get_viewport().get_visible_rect().size * Vector2(0.45, 0.35)
			c._take()
		"pause": main.pause.open()


# =====================================================================
#   self-test, in parts that can run side by side:
#     -- --test-viewer=1        every animal, step and tool on day 1   (=2 to =5: those days; needs a window)
#     -- --test-viewer=scenes   every moment of the kitchen, the shop, Olympus, the cards and the finds (needs a window)
#     -- --test-viewer=rest     the popups, the save, the keys, fast changes, Close (needs a window)
#   Prints PASS and FAIL lines and saves pictures to user://view_*.png
# =====================================================================

var _fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: _fails += 1
	print(("PASS " if ok else "FAIL ") + what)

func _shot(n: String) -> void:
	for i in 3: await get_tree().process_frame
	if DisplayServer.get_name() == "headless": return
	await Game.drawn()
	get_viewport().get_texture().get_image().save_png("user://view_%s.png" % n)

func _there() -> void:
	while busy: await get_tree().process_frame

func _self_test(part: String) -> void:
	await _there()
	match part:
		"1": await _test_barn([1])
		"2": await _test_barn([2])
		"3": await _test_barn([3])
		"4": await _test_barn([4])
		"5": await _test_barn([5])
		"scenes": await _test_scenes()
		_: await _test_rest()
	print("VIEWER TEST %s: %d failed" % [part, _fails])
	get_tree().quit()

func _test_barn(days: Array) -> void:
	var slowest := 0
	for d in days:
		set_day(d)
		for id in Game.rules.DAY_ANIMALS[d - 1]:
			animal = id
			for s in _steps():
				step = s[0]
				var t0 := Time.get_ticks_msec()
				go()
				slowest = maxi(slowest, Time.get_ticks_msec() - t0)
				await get_tree().process_frame
				var b := scene()
				var want: String = {"shoe": "shoeOff", "muddy": "pick", "half": "pick", "golden": "pick", "find": "pick", "wall": "pick", "rag": "wipe", "trim": "trim", "nail": "shoeOn", "sore": "mend", "wrapped": "mend", "done": "shoeOn" if _shod() else "pick"}[step]
				_check(Game.animal().id == id and b.phase == want and Game.day == d, "day %d, %s, %s" % [d, id, step])
				if step == "find": _check(b.finds.buried.size() == 1 and b.finds.buried[0].kind == find and b.hoof.layers[b.finds.buried[0].k] <= 1, "day %d, %s: a %s peeps out" % [d, id, find])
				if step == "wall" and id == Game.rules.DAY_ANIMALS[d - 1][0]:
					for w in ["left", "right"]:
						wall = w; go(); await _shot("%d_wall_%s" % [d, w])
					wall = "all"; go(); b = scene()
				if step == "wall": _check(b.keepsakes.things.values().any(func(n): return n.visible) and not b.hoof.visible, "day %d: the wall shows" % d)
				if step in ["muddy", "half", "rag"]: _check(tool_showing(b), "day %d, %s, %s: the tool shows" % [d, id, step])
				if id in ["quarter", "goat", "ox", "satyr"] or step in ["muddy", "golden"] or step in ["find", "wall"] and id == Game.rules.DAY_ANIMALS[d - 1][0]: await _shot("%d_%s_%s" % [d, id, step])
		animal = {1: "quarter", 2: "pony", 3: "ox", 4: "reindeer", 5: "centaur"}[d]
		for line in Game.TOOL_LINES:
			for n in Game.TOOLS[line].tiers.size():
				set_tool(line, n)
				await _shot("tool_%d_%s_%d" % [d, line, n])
				_check(Game.tools[line] == n, "day %d: %s" % [d, Game.tool_tier(line).name])
	print("SLOWEST barn jump: %d ms" % slowest)

func _test_scenes() -> void:
	for p in ["kitchen", "ending", "olympus", "cards", "finds"]:
		place = p
		for m in MOMENTS[p]:
			moment[p] = m[0]
			var t0 := Time.get_ticks_msec()
			go()
			await _there()
			var took := Time.get_ticks_msec() - t0
			await _shot("%s_%s" % [p, m[0]])
			var s := scene()
			var state: String = s.state if s and "state" in s else ""
			var want: String = {"kitchen open": "open", "kitchen plain": "open", "kitchen vanilla": "scoop", "kitchen hold": "lid", "kitchen lid": "scoop", "kitchen half": "scoop", "kitchen bin": "finishing",
				"ending family": "shopWait", "ending order": "shopOrder", "ending scoop": "scoop", "ending happy": "served", "olympus table": "table", "olympus oldstars": "oldstars", "olympus dust": "dust", "olympus belt": "belt", "olympus nails": "nails", "olympus stars": "sky"}.get(p + " " + m[0], state)
			_check(state == want, "%s, %s: %s (%d ms)" % [p, m[0], state, took])

func _find_chip(words: String) -> Button:
	for b in col.find_children("*", "Button", true, false):
		if b.text == words and not b.is_queued_for_deletion(): return b
	return null

func _click(b: Button) -> void:
	for i in 2: await get_tree().process_frame       # new buttons get their places first
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = b.get_global_rect().get_center()
		get_viewport().push_input(e, true)
	await _there()
	for i in 3: await get_tree().process_frame

func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	get_viewport().push_input(e, true)
	await _there()
	for i in 3: await get_tree().process_frame

func _test_rest() -> void:
	const GUARD := '{"version": 1, "day": 3, "coins": 77, "brand": "Guarded"}'
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)      # a save to guard
	f.store_string(GUARD)
	f.close()
	var first := hash(scene().hoof.layers)
	go()
	_check(hash(scene().hoof.layers) == first, "the same mud every time")
	for p in ["shed", "lesson", "arrive", "talk", "says", "find", "pause"]:
		popup(p)
		await get_tree().create_timer(1.2).timeout
		await _shot("popup_" + p)
	go()
	_check(not Game.paused and not Game.shed_open and not main.pause.visible, "a jump shuts what's open")
	# finish a hoof for real: paid, no save, and the same animal again
	step = "trim"; go()
	scene().finish_hoof()
	_check(Game.animal().id == animal, "the same animal comes back")
	_check(FileAccess.get_file_as_string(Game.save_path) == GUARD, "finishing a hoof doesn't touch the save")
	show_hud = false
	await _click(panel.find_child("HidePanel", true, false))
	_check(not panel.visible and tab.visible, "the Hide button hides the panel")
	await _shot("no_panel")
	tab_left = 0.0
	for i in 3: await get_tree().process_frame
	_check(tab.modulate.a == 0.0 and tab.mouse_filter == Control.MOUSE_FILTER_IGNORE, "and its way back fades out")
	await _shot("no_panel_clear")
	show_panel(false)
	await _click(tab)
	_check(panel.visible, "the Show panel button brings it back")
	for p in PLACES:                                # every kind of scene, with nothing in the way
		place = p[0]; go(); show_panel(false)
		await _there()
		await get_tree().create_timer(1.0).timeout
		tab_left = 0.0
		await _shot("clear_" + p[0])
		_check(main.hud.offset_right == 0.0 and not panel.visible, "all of %s shows" % p[1])
	show_panel(true)
	place = "barn"; go(); await _there()
	animal = "minotaur"; day = LAST_DAY
	next(1)
	_check(animal == "quarter" and day == 1, "arrows go round from the last animal to the first")
	# real clicks and keys
	step = "muddy"; go(); await _there()
	await _click(_find_chip("2"))
	await _click(_find_chip("Pony"))
	_check(animal == "pony" and Game.animal().id == "pony", "clicking Pony shows the pony")
	await _click(_find_chip("4"))
	_check(day == 4 and Game.animal().id == "reindeer", "clicking day 4 shows its first animal")
	await _key(KEY_RIGHT)
	_check(animal == "bison", "the right arrow goes to the next animal")
	await _key(KEY_TAB)
	_check(not panel.visible, "Tab hides the panel")
	await _key(KEY_TAB)
	await _click(_find_chip("Title and cards"))
	await _click(main.cover.column.find_child("Start", true, false))
	await _key(KEY_ENTER)
	_check(place == "cards" and Game.scene == "cover" and main.cover.showing, "the title's buttons do nothing in here")
	await _click(_find_chip("Barn"))
	_check(place == "barn" and Game.scene == "barn" and not main.cover.visible, "clicking Barn goes back to the barn")
	Game.enter_kitchen()                    # the game moving on by itself
	await get_tree().create_timer(0.5).timeout
	_check(place == "kitchen", "the panel follows the game to the kitchen")
	place = "kitchen"; go(); place = "ending"; go(); place = "barn"; go()
	await get_tree().create_timer(1.0).timeout
	_check(Game.scene == "barn" and main.world.get_child_count() == 1 and not busy, "fast changes end on the last one")
	main.to_main_menu(false)
	_check(not Game.viewing and main.cover.showing and Game.scene == "cover", "Exit goes back to the title")
	_check(FileAccess.get_file_as_string(Game.save_path) == GUARD, "the save is still there")
	_check(main.hud.offset_right == 0.0, "the game's cards are back in place")
