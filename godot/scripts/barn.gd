extends Node3D
## The barn: one hoof at a time, worked through in phases:
##   shoeOff -> pick -> wipe (rag) -> trim -> shoeOn -> paid, next hoof.
## This file runs the pick phase itself and hands the others to the phase nodes under
## $Phases (scripts/phases/*.gd), which call next_phase() when they're done.
##
## Pick phase: drag across the hoof to pick the mud out. Each stroke takes one layer off
## whatever the pick passes over; the mud builds up on the pick as a chunk and drops off when
## you let go. Too fast and the pick chatters over the top and takes nothing. Once a spot is
## clean the tip shaves the sole: thin it to pink and Hollis warns you; scrape it raw and the
## horse winces and your pay for this hoof drops 15%.
##
## Ported from the HTML demo (handleBarnMove, scrapeSeg, hurtHorse, growChunk, breakChunk,
## spawnCrumb, ragIfReady, finishWipe, finishHoof, endShift, nextHoof, enterBarn, and the barn
## part of the animate loop: camera sway and shake, the hoof's idle sway).
## The barn's dressing is in scripts/barn/barn_set.gd, finds in scripts/barn/finds.gd.

const TOO_FAST := 2.1        # mouse speed (pixels per millisecond) where the pick starts skipping
const BIG_HOOF := 1.22       # hooves bigger than this (the moose's) pull the camera back a touch (_place_camera)
const HoofScript := preload("res://scripts/hoof.gd")
const Clods := preload("res://scripts/barn/clods.gd")
const Shapes := preload("res://scripts/barn/shapes.gd")
const Picks := preload("res://scripts/barn/picks.gd")
const ToolLayer := preload("res://scripts/barn/tool_layer.gd")
const Tools := preload("res://scripts/shoes/tools.gd")
const Mud := preload("res://scripts/barn/mud.gd")
const TweezersScript := preload("res://scripts/barn/tweezers.gd")
const KeepsakesScript := preload("res://scripts/barn/keepsakes.gd")
const CarrotsScript := preload("res://scripts/barn/carrots.gd")
const StuckScript := preload("res://scripts/barn/stuck.gd")
const BarnSounds := preload("res://scripts/barn/barn_sounds.gd")
const FindsScript := preload("res://scripts/barn/finds.gd")
const MendScript := preload("res://scripts/phases/mend.gd")
const GoldenScript := preload("res://scripts/barn/golden.gd")
const BarnSet := preload("res://scripts/barn/barn_set.gd")

@onready var cam: Camera3D = $Camera3D
@onready var hoof: Node3D = $Hoof
@onready var phases := {"shoeOff": $Phases/ShoeOff, "wipe": $Phases/Rag, "trim": $Phases/Trim, "shoeOn": $Phases/ShoeOn}

const ORDER := ["shoeOff", "pick", "wipe", "trim", "shoeOn"]       # a shod animal's hoof
const UNSHOD_ORDER := ["pick", "wipe", "trim"]                      # no shoes: no shoe off or on
var order: Array = ORDER      # this hoof's steps, set in new_hoof from the animal
var phase := "pick"

var pick: Node3D             # all four pick models; the one you own is shown
var pick_tier := -1
var finds: Node
var golden: Node            # the golden nail's moment (barn/golden.gd), the full game's last day
var stroke_id := 0
var down := false
var last_uv = null           # the grid point the pick was last at during this stroke (or null)
var last_mouse := Vector2.ZERO
var last_ms := 0
var mouse_at := Vector2.INF  # where the mouse was last seen in the barn
var press := 0.0             # 0..1: the pick pressed into the hoof while you hold the button (Liam, Dec 26)
var chattering := false
var stroke_raw := 0          # sole points scraped raw in this stroke (5 = the horse feels it)
var stroke_hurt := false
var hint_shown := false
var done := false            # this hoof is finished and paid
var wiped := false           # the mud is all off this hoof
var hoof_no := 0             # counts hooves, so a delayed step can tell the hoof changed

# the chunk of mud that builds up on the pick
var chunk: MeshInstance3D = null
var chunk_amt := 0.0
var chunk_dir := Vector3(1, 0, 0)
var chunk_last = null

var debris := []             # bits of mud flying off: {node, vel, spin, life}
var layer_mats := {}
var keepsakes: Node3D       # what the animals leave you, your old tools on the wall, the season (barn/keepsakes.gd)
var carrots: Node3D         # the pail of carrots on the shelf (barn/carrots.gd)
var tweezers: Node          # the extraction tool (barn/tweezers.gd), full game
var magic: Node3D            # steam, lightning, embers and glitter off the tools (look/magic.gd)
var stuck: Node             # stones wedged in the mud (barn/stuck.gd), full game
var feather_mat: StandardMaterial3D     # the pegasus's feathers (_flutter)

# the camera's resting spot, its gentle sway, and a shake when something jolts (demo animate loop)
var cam_pos := Vector3.ZERO
var cam_look := Vector3(0, -0.05, 0.1)
var shake := 0.0             # seconds of shaking left; other phases may set it (e.g. the old shoe coming off)
var time := 0.0
var hoof_moving := 0         # hoof animations running (the idle sway waits for them)


func _ready() -> void:
	BarnSounds.setup()
	_place_camera()
	get_viewport().size_changed.connect(_place_camera)
	pick = Picks.make_all()
	ToolLayer.apply(pick)
	pick.visible = false
	cam.add_child(pick)
	finds = FindsScript.new()
	finds.name = "Finds"
	finds.barn = self
	add_child(finds)
	golden = GoldenScript.new()
	golden.name = "Golden"
	golden.barn = self
	add_child(golden)
	stuck = StuckScript.new()
	stuck.name = "Stuck"
	stuck.barn = self
	add_child(stuck)
	magic = preload("res://scripts/look/magic.gd").new()
	magic.name = "Magic"
	magic.barn = self
	add_child(magic)
	carrots = CarrotsScript.new()
	carrots.name = "Carrots"
	carrots.barn = self
	add_child(carrots)
	keepsakes = KeepsakesScript.new()
	keepsakes.name = "Keepsakes"
	keepsakes.barn = self
	add_child(keepsakes)
	tweezers = TweezersScript.new()
	tweezers.name = "Tweezers"
	tweezers.barn = self
	add_child(tweezers)
	phases["mend"] = MendScript.new()         # patching up a sore spot, if you hurt the animal
	phases.mend.name = "Mend"
	$Phases.add_child(phases.mend)
	for ph in phases.values(): ph.barn = self
	Game.scene = "barn"
	_test_args()
	enter_barn()
	if "--shot" in OS.get_cmdline_user_args(): _self_test()
	if "--hoof=all" in OS.get_cmdline_user_args(): _hoof_sheet()
	preload("res://scripts/look/hoof_lab.gd").start(self)
	if "--pick-looks" in OS.get_cmdline_user_args(): _pick_looks()
	if "--trim-looks" in OS.get_cmdline_user_args(): _trim_looks()
	if "--rasp-looks" in OS.get_cmdline_user_args(): _rasp_looks()
	if "--hammer-looks" in OS.get_cmdline_user_args(): _hammer_looks()
	if "--ice-test" in OS.get_cmdline_user_args(): _ice_test()
	if "--clay-test" in OS.get_cmdline_user_args(): _clay_test()
	if "--flutter-test" in OS.get_cmdline_user_args(): _flutter_test()
	if "--buffalo-test" in OS.get_cmdline_user_args(): _buffalo_test()
	if "--unicorn-test" in OS.get_cmdline_user_args(): _unicorn_test()
	if "--ox-test" in OS.get_cmdline_user_args(): _ox_test()
	if "--moose-test" in OS.get_cmdline_user_args(): _moose_test()
	if "--finds-gallery" in OS.get_cmdline_user_args(): _finds_gallery()
	if "--golden-test" in OS.get_cmdline_user_args(): _golden_test()
	if "--mend-test" in OS.get_cmdline_user_args(): add_child(preload("res://scripts/test_mend.gd").new())
	if "--carrot-test" in OS.get_cmdline_user_args(): carrots.run_test()
	if "--heads-test" in OS.get_cmdline_user_args(): carrots.heads_test()
	if "--finds-test" in OS.get_cmdline_user_args(): finds.place_test()
	if "--keepsake-test" in OS.get_cmdline_user_args(): keepsakes.run_test()
	if "--keepsake-photos" in OS.get_cmdline_user_args(): keepsakes.take_photos()
	if "--keepsake-boards" in OS.get_cmdline_user_args(): keepsakes.take_boards()
	if "--keepsake-options" in OS.get_cmdline_user_args(): keepsakes.take_options()
	if "--talk-test" in OS.get_cmdline_user_args(): _talk_test()
	if "--deep-test" in OS.get_cmdline_user_args(): _deep_test()
	if "--day-over-test" in OS.get_cmdline_user_args(): _day_over_test()


## Walking into the barn: the hoof back in place, the right horse, a fresh hoof (demo enterBarn)
func enter_barn() -> void:
	hoof.position = Vector3.ZERO
	hoof.rotation = Vector3(0.22, -0.12, hoof.TURN)      # TURN: heels at the top (hoof.gd)
	hoof.set_horse()
	hint_shown = false
	new_hoof()
	Game.day_talk()        # Hollis's start-of-day talk (ui/day_talk.gd)


# ---------- phases ----------

func new_hoof() -> void:
	hoof_no += 1
	# a newly unlocked animal (not the one you start with): its arrival moment
	var first_ever := Game.animals_met.is_empty()
	if Game.meet(Game.animal().breed) and not first_ever:
		Game.animal_arrived.emit(Game.horse, hoof.get_parent().to_global(Vector3.ZERO))    # where the hoof rests
	Game.hoof_up.emit(Game.animal().breed)
	_place_camera()                  # a moose-sized hoof pulls the camera back a touch
	hoof.setup_mud()
	if stuck: stuck.place()
	finds.bury()                     # after the rocks and weeds, so it can keep clear of them
	if tweezers: tweezers.reset()
	if carrots: carrots.new_animal()
	done = false
	wiped = false
	down = false
	break_chunk(false)
	for ph in phases.values(): ph.reset()
	order = ORDER if Game.animal().shod else UNSHOD_ORDER
	_start_phase(order[0])

func _start_phase(name: String) -> void:
	phase = name
	if name != "wipe": pick.visible = false     # the rag takes the pick's place, so it needs to know where it was
	if name == "pick":
		Game.hint.emit("Drag slowly to scrape" if Game.day == 1 and Game.hooves < 1 else "")
		Game.teach("step_mud")
		stuck.explain()
	else:
		phases[name].begin()
	_in_hand()

## The new step's tool is in your hand straight away, where the mouse already is
func _in_hand() -> void:
	if mouse_at == Vector2.INF or done or Game.paused: return
	var e := InputEventMouseMotion.new()
	e.position = mouse_at
	_unhandled_input(e)

## A phase calls this when it's finished
func next_phase() -> void:
	var i := order.find(phase)
	if i + 1 < order.size(): _start_phase(order[i + 1])
	else: finish_hoof()

## The mud's all off (the rag finished, or the pick got it all in one stroke): the last flecks
## go, and after a beat it's on to trimming (demo finishWipe)
func finish_wipe() -> void:
	if wiped or (phase != "pick" and phase != "wipe"): return
	wiped = true
	phase = "wipe"
	down = false
	last_uv = null
	break_chunk(false)
	pick.visible = false
	hoof.clear_mud()
	Sfx.play("coin")
	var n := hoof_no
	later(0.35, func():
		if n != hoof_no: return
		phases.wipe.hide_rag()
		next_phase())

## The hoof is done: get paid, then the next hoof (demo finishHoof)
func finish_hoof() -> void:
	done = true
	break_chunk(false)
	finds.lose_all()      # any find you didn't pull out is gone (Liam, Dec 1)
	Game.hint.emit("")
	var h: Dictionary = Game.animal()
	var neat: bool = hoof.hurt == 0 and hoof.pink < 3
	var pay := roundi(h.pay * Game.level_pay(h.breed) * Game.mix_pay()) + (4 if neat else 0)
	var medicine := Game.med_cost(pay, hoof.hurt, h.pay)      # the pay never goes below $0 (Liam, Dec 28)
	Game.add_coins(maxi(0, pay - medicine))
	if hoof.hurt > 0: Game.teach("medicine", 1.8)     # (once you've seen what it cost)
	Game.count_hoof(h.breed)
	Sfx.play("coin")
	Game.paid.emit("+$%d" % pay + (" · neat trim" if neat else ""), "gold" if neat else "", medicine, hoof.hurt, hoof.global_position + Vector3(0, 0.1, 0.3))
	# Move on to the next hoof's animal right away, so if you head home now,
	# tomorrow starts on the next one, not this one again. The hoof on screen keeps its look until
	# it swings away (next_hoof calls set_horse).
	# Every hoof is its own animal (Liam, Dec 9), so there's no full-horse bonus.
	Game.horse = Game.pick_next_animal()
	if Game.animal().id == "clyde" and h.id != "clyde": Game.say("clyde", 2.0)    # once its hoof is up: "Clydesdale next"
	Game.changed.emit()
	later(0.5, keepsakes.hoof_done)      # a new animal's thank-you turns up on the wall
	Game.autosave()           # saves after every hoof, so quitting mid-day loses nothing (Dec 5)
	later(1.3 if hoof.hurt == 0 else 0.8, func():      # (after a bandage it's 1 s in all, with mend.gd _wrapped: Liam, Dec 30)
		if Game.golden_found: return       # the golden nail's moment has taken over
		if Game.home_time(): _off_home()
		else: next_hoof())

## Day 1's goal is earned: Hollis says the day's over, then it's home to the first pint (Liam, Dec 26 and 31).
## It waits for an open menu to shut.
func _off_home() -> void:
	if Game.scene != "barn": return
	if Game.paused: later(0.3, _off_home)
	else: Game.day_over_talk()

## The finished hoof drops away and the next one rises into place (demo nextHoof)
func next_hoof() -> void:
	if Game.scene != "barn": return
	hoof_moving += 1
	var tw := create_tween()
	tw.tween_method(func(k: float):
		hoof.position.y = -_ease_in_out(k) * 1.6
		hoof.rotation.z = hoof.TURN + k * 0.4, 0.0, 1.0, 0.45)
	tw.tween_callback(func():
		hoof.set_horse()          # the animal already moved on in finish_hoof
		new_hoof())
	tw.tween_method(func(k: float):
		hoof.position.y = -1.6 + _ease_out(k) * 1.6
		hoof.rotation.z = hoof.TURN + 0.4 * (1 - k), 0.0, 1.0, 0.55)
	tw.tween_callback(func(): hoof_moving -= 1)

## Run fn after sec seconds, unless the barn has gone by then
func later(sec: float, fn: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = sec
	add_child(t)
	t.timeout.connect(func():
		t.queue_free()
		fn.call())
	t.start()

static func _ease_out(t: float) -> float: return 1.0 - pow(1.0 - t, 3)
static func _ease_in_out(t: float) -> float: return 2 * t * t if t < 0.5 else 1.0 - pow(-2 * t + 2, 2) / 2


# ---------- the camera ----------

## Pulled back a little on narrow windows so the whole hoof fits (same as the demo), and for a
## hoof bigger than the Clydesdale's (the moose's, scale 1.35): back just enough that its toe clears
## the bottom of the screen and a little leg shows, so it still looks huge next to the others
func _place_camera() -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(1.0, size.y)
	var big := maxf(1.0, Game.animal().get("scale", 1.0) / BIG_HOOF)
	cam_pos = Vector3(0.05, 0.08, maxf(1.95, 0.56 / (0.364 * aspect)) * big)
	cam.look_at_from_position(cam_pos, cam_look)

## Every frame: the camera sways a touch (and shakes after a jolt), the hoof sways gently,
## mud bits fall, and the pick shown matches the one you own (demo animate loop)
func _process(dt: float) -> void:
	time += dt
	shake = maxf(0.0, shake - dt)
	var sk := shake * 0.06
	cam.position = cam_pos + Vector3(sin(time * 0.35) * 0.03 + randf_range(-sk, sk), sin(time * 0.5) * 0.015 + randf_range(-sk, sk), 0)
	cam.look_at(cam_look)
	if hoof_moving == 0: hoof.rotation.z = hoof.TURN + sin(time * 0.8) * 0.025
	if Game.tools.pick != pick_tier:
		pick_tier = Game.tools.pick
		Picks.show_tier(pick, pick_tier)
	# the grinder's motor runs while you hold the button down on the hoof
	Picks.set_running(pick, pick_tier, down and phase == "pick" and pick.visible and not done
		and not Game.paused and Game.scene == "barn")
	# pressing in: the pick leans into the hoof while you hold the button, and springs back when you let go
	press = move_toward(press, 1.0 if down and phase == "pick" and not done else 0.0, dt * (14.0 if down else 8.0))
	var lean := press * press * (3.0 - 2.0 * press)
	pick.rotation = Vector3(-0.16 * lean, 0.0, 0.10 * lean)
	pick.scale = Vector3.ONE * (1.0 - 0.07 * lean)
	_update_debris(dt)
	# the magic: what's in your hand, and is it at work?
	var trim: Node3D = phases.trim
	if phase == "trim" and trim.tool() != null and trim.tool().visible:
		magic.tools(Game.tool_tier("trim").name, trim.tool().global_position, trim.down and trim.active and not Game.paused, dt)
	else:
		magic.tools(Game.tool_tier("pick").name, pick.global_position, down and phase == "pick" and pick.visible and not done and not Game.paused, dt, pick)


# ---------- the hoof pick, held in the camera's space ----------

func pick_r() -> float:
	return Game.tool_tier("pick").r

## Material for a crumb of this mud material (or "pared" sole)
func layer_mat(layer: String, on_top := false) -> Material:
	var key := layer + ("+" if on_top else "")
	if layer == "rainbow":          # the unicorn's crust sparkles off in every colour (Liam, Dec 13)
		key += str(randi() % 6)
	if not layer_mats.has(key):
		if layer == "rainbow":
			var c := Color.from_hsv(int(key[-1]) / 6.0, 0.5, 1.0)
			layer_mats[key] = Clods.mud(c, on_top, c * 0.5)
		else:
			layer_mats[key] = Clods.mud(Mud.color(layer) if Mud.MATERIALS.has(layer) else HoofScript.COL.get(layer, Mud.color("packed")), on_top)
	return layer_mats[key]


# ---------- mouse ----------

func _unhandled_input(e: InputEvent) -> void:
	if Game.paused:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed: _drop_all()
		return
	if not (e is InputEventMouseButton or e is InputEventMouseMotion): return
	mouse_at = e.position
	if carrots.on_input(e): return           # a carrot from the pail, for whoever's hoof this is
	if keepsakes.rack.on_input(e): return    # an old tool on the wall, to swap to
	if tweezers.on_input(e): return          # the tweezers have it (full game)
	if phase != "pick":
		phases[phase].on_input(e)
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			down = true
			stroke_id += 1
			chattering = false
			stroke_raw = 0
			stroke_hurt = false
			last_uv = null
			chunk_last = null
			last_mouse = e.position; last_ms = Time.get_ticks_msec()
			if _tap(e.position): return
			_move(e.position)
		else:
			down = false
			last_uv = null
			break_chunk(false)
			_rag_if_ready()
	elif e is InputEventMouseMotion:
		_move(e.position)

## The button came up while the game was stopped (a menu, or Hollis talking): nothing is held any more.
## Without this the barn thought you were still scraping, and the tweezers never came out (Dec 26).
func _drop_all() -> void:
	down = false
	keepsakes.rack.held = false
	last_uv = null
	for ph in phases.values(): if "down" in ph: ph.down = false
	if tweezers.grip != null: tweezers._let_go()

## A click that's a tap: on a barnacle, or on ice (the reindeer: crack it, then work it loose; the ice
## chisel and the steam plow don't need to). Returns true if that's all this click does.
func _tap(mouse: Vector2) -> bool:
	if done: return false
	var h: Dictionary = hoof.hit(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
	if h.is_empty(): return false
	var tier := Game.tool_tier("pick")
	var b = stuck.barnacle_at(h.ci, h.cj)
	if b != null:
		Game.hint.emit("")
		shake = maxf(shake, 0.06)
		var off: bool = stuck.tap(b, tier.get("barnacle", false) or tier.get("plow", false))
		_burst([hoof.at_grid(b.k)], "silt" if off else "packed", 6 if off else 3)
		return true
	if tier.get("ice", false) or tier.get("plow", false): return false
	var t: Dictionary = hoof.tap_at(h.ci, h.cj)
	if t.hit < 8: return false
	Game.hint.emit("")
	Game.set_meta("seen_ice", true)
	shake = maxf(shake, 0.08)
	Sfx.play("crunch", 0.7, 1.5 if t.loose < 8 else 1.1)
	if t.loose >= 8: Sfx.play("clump", 0.5, 1.4)
	_burst([h.point], "ice", 3 if t.loose < 8 else 8)
	return false

## Bits of this material thrown up from these places
func _burst(at: Array, material: String, each: int) -> void:
	for p in at:
		for c in each:
			spawn_crumb(p + Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03), 0.015),
				Vector3(randf_range(-0.7, 0.7), randf_range(0.2, 0.9), randf_range(0.3, 0.8)), layer_mat(material), randf_range(0.8, 1.8))

const NOTES := [1.0, 1.125, 1.25, 1.5, 1.667, 2.0]     # the rainbow's six notes, going up

## A band of the rainbow finished, or a claw's maze fallen (barn/twists.gd)
func _show_twists() -> void:
	for ev in hoof.twists.events:
		var at: Array = ev.at.map(func(k): return hoof.at_grid(k))
		if ev.kind == "band":
			Sfx.play("coin", 0.8, NOTES[ev.n])
			at.shuffle()
			_burst(at.slice(0, 18), "rainbow", 1)
			Game.hint.emit("")
		else:
			Sfx.play("clump", 1.0, 0.6)
			Sfx.play("crunch", 0.8, 0.6, false, 0.08)
			shake = 0.3
			at.shuffle()
			_burst(at.slice(0, 22), "stonedust", 1)
	hoof.twists.events.clear()

## The pick follows the mouse; while the button is down it scrapes (demo handleBarnMove + scrapeSeg)
func _move(mouse: Vector2) -> void:
	var h: Dictionary = hoof.hit(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
	if h.is_empty():
		# off the hoof: the pick stays in your hand (Liam, Dec 26), it just has nothing to scrape
		last_uv = null
		chunk_last = null
		h = hoof.over(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
		pick.visible = not done and not h.is_empty()
		if pick.visible:
			pick.position = cam.to_local(h.point) + Vector3(0, 0, 0.025)
			_place_chunk()
		return
	pick.visible = not done
	var lp := cam.to_local(h.point) + Vector3(0, 0, 0.025)
	pick.position = lp
	# the chunk trails behind the pick, in the direction it's moving
	if chunk_last != null:
		var dv: Vector3 = lp - chunk_last; dv.z = 0
		if dv.length_squared() > 1e-7: chunk_dir = chunk_dir.lerp(dv.normalized(), 0.35).normalized()
	chunk_last = lp
	_place_chunk()
	if not down or done: return

	var now := Time.get_ticks_msec()
	var speed := mouse.distance_to(last_mouse) / maxf(8.0, now - last_ms)
	last_mouse = mouse; last_ms = now
	if not hint_shown:
		hint_shown = true
		Game.hint.emit("")
	if speed > TOO_FAST and last_uv != null:
		# too fast: the pick chatters over the top and takes nothing
		pick.position += Vector3(randf_range(-0.006, 0.006), randf_range(-0.006, 0.006), 0)
		if not chattering:
			chattering = true
			Sfx.play("crunch")
			if Game.animal().get("flutter", false): _flutter(h.point)
		last_uv = Vector2(h.ci, h.cj)
		return

	var from: Vector2 = last_uv if (last_uv != null and last_uv.distance_to(Vector2(h.ci, h.cj)) < 30) else Vector2(h.ci, h.cj)
	var tier := Game.tool_tier("pick")
	var out: Dictionary = hoof.scrape_seg(from.x, from.y, h.ci, h.cj, tier.r, stroke_id, tier.get("plow", false))
	last_uv = Vector2(h.ci, h.cj)
	pick.position += Vector3(randf_range(-0.0015, 0.0015), randf_range(-0.0015, 0.0015), 0)
	var amt: float = out.mud + out.sole * 0.6
	if out.skid > 12 and amt == 0 and not chattering:
		# solid ice, or a band of the rainbow that isn't loose yet: the pick skids and takes nothing
		pick.position += Vector3(randf_range(-0.004, 0.004), randf_range(-0.004, 0.004), 0)
		if out.skid_on == "rainbow":
			Game.hint.emit("The %s comes off first" % hoof.twists.BAND_NAMES[mini(hoof.twists.band_now, 5)])
		else:
			Sfx.scrape("grit_gravel")
			if not Game.get_meta("seen_ice", false): Game.hint.emit("Tap the ice to crack it")
	_show_twists()
	if out.crack > 0 and amt == 0 and not chattering:
		Sfx.scrape("crust")              # dry clay cracking under the pick
	if out.chunk > 6:
		# a chunk of dry clay (or a sheet of the unicorn's crust) breaks away: a few big pieces tumble off
		for c in mini(4, 1 + out.chunk / 12):
			spawn_crumb(h.point + Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03), 0.015),
				Vector3(randf_range(-0.5, 0.5), randf_range(0.1, 0.6), randf_range(0.3, 0.7)), layer_mat(out.layer if out.layer in ["rainbow", "hardpan"] else "clay"), randf_range(2.2, 3.6))
	if amt > 0:
		var layer: String = out.layer if out.layer != "" else "packed"
		grow_chunk(amt, layer)
		for c in mini(3, floori(amt / 8)):
			spawn_crumb(h.point + Vector3(randf_range(-0.02, 0.02), randf_range(-0.02, 0.02), 0.01),
				Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 0.9), randf_range(0.4, 0.9)), layer_mat(layer), randf_range(0.6, 1.2))
		Sfx.scrape(Mud.sound(out.layer))
	# the sole: too thin and Hollis warns you; scrape it raw and the horse feels it
	stroke_raw += out.raw
	if out.pink:
		hoof.pink += 1
		Game.say("frog" if out.frog else "pink")
	if stroke_raw >= 5 and not stroke_hurt:
		stroke_hurt = true
		hurt_horse(h.point, h.ci, h.cj)
	# scraped it all in one go: no rag needed. Otherwise the rag waits until you let go.
	if phase == "pick" and hoof.mud <= maxi(2, int(hoof.mud0 * 0.002)):
		break_chunk(false)
		finish_wipe()

## The pegasus (Liam, Dec 13): work too fast and it flutters its wings. The hoof jolts and a puff of
## white feathers drifts off, with no text popup (Liam: no "Flutter!"). It costs nothing but time: the
## pick takes nothing while it chatters.
func _flutter(at: Vector3) -> void:
	shake = 0.2
	if feather_mat == null:
		feather_mat = StandardMaterial3D.new()
		feather_mat.albedo_color = Color("fbf8f0")
	for n in 10:
		spawn_crumb(at + Vector3(randf_range(-0.04, 0.04), randf_range(-0.02, 0.04), 0.02),
			Vector3(randf_range(-0.7, 0.7), randf_range(0.4, 1.1), randf_range(0.2, 0.6)), feather_mat, randf_range(1.2, 2.0))

## A sore spot at this point of the sole: it needs patching up before the animal goes (phases/mend.gd)
func add_sore(ci: float, cj: float) -> void:
	hoof.hurt += 1
	hoof.add_wound(ci, cj)
	if not "mend" in order: order = order + ["mend"]

## Scraped the sole raw: the horse winces and jerks its hoof, and you'll have to patch it up, medicine and
## all (Liam, Dec 28; before that the hoof just paid 15% less). The stroke ends there (demo hurtHorse)
func hurt_horse(at: Vector3, ci: float, cj: float) -> void:
	add_sore(ci, cj)
	BarnSounds.wince()
	Game.teach("hurt")
	Game.float_text.emit("Ouch!", at, "bad")
	shake = 0.35 * Game.animal().get("hurt_shake", 1.0)    # the minotaur stamps hard (Liam, Dec 13)
	var rx: float = hoof.rotation.x
	hoof_moving += 1
	var tw := create_tween()
	tw.tween_method(func(k: float):
		hoof.rotation.x = rx + sin(k * PI) * 0.16 * (1 - k * 0.5)
		hoof.position.y = sin(k * PI * 3) * 0.03 * (1 - k), 0.0, 1.0, 0.5)
	tw.tween_callback(func(): hoof_moving -= 1)
	break_chunk(true)
	down = false
	last_uv = null

## Past 95% clean, the rag takes over the moment you lift the pick (never mid-stroke) (demo ragIfReady)
func _rag_if_ready() -> void:
	if phase != "pick" or hoof.clean_fraction() < 0.95 or wiped or stuck.has("barnacle"): return
	hoof.twists.tumble_all()
	_show_twists()
	break_chunk(false)
	next_phase()


# ---------- the chunk on the pick ----------

func grow_chunk(amount: float, layer: String) -> void:
	if chunk == null:
		chunk = MeshInstance3D.new()
		chunk.mesh = Clods.clod()
		chunk.rotation = Vector3(randf(), randf(), randf_range(0, 6))
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk_amt = 0
		cam.add_child(chunk)
	chunk_amt += amount
	chunk.material_override = layer_mat(layer, true)    # drawn over the hoof while on the pick
	chunk.set_meta("layer", layer)
	chunk.scale = Vector3.ONE * (0.008 + sqrt(chunk_amt) * 0.0038) * Clods.CHUNK
	if chunk_amt > 90: break_chunk(true)

func _place_chunk() -> void:
	if chunk == null: return
	var r := chunk.scale.x / Clods.CHUNK
	chunk.position = pick.position + chunk_dir * (r * 1.1 + 0.008) + Vector3(0, 0, 0.006)
	chunk.rotation.z += 0.02

## The chunk drops off the pick (mid = it got too big partway through a stroke)
func break_chunk(mid: bool) -> void:
	if chunk == null: return
	var c := chunk; chunk = null
	var xf := c.global_transform
	cam.remove_child(c)
	add_child(c)
	c.global_transform = xf
	var m := layer_mat(c.get_meta("layer"))
	c.material_override = m
	var dir_w := cam.global_transform.basis * chunk_dir
	debris.append({"node": c, "vel": Vector3(dir_w.x * randf_range(0.6, 1.1), randf_range(0.5, 1.0), randf_range(0.5, 0.9)), "spin": _spin(), "life": 0.0})
	if chunk_amt > 25: Sfx.play("clump", 0.5)
	if mid:
		for i in 3:
			spawn_crumb(c.global_position, Vector3(randf_range(-0.6, 0.6), randf_range(0.3, 1), randf_range(0.3, 0.8)), m, randf_range(0.8, 1.4))
	chunk_amt = 0


# ---------- crumbs and falling mud ----------

func spawn_crumb(at: Vector3, vel: Vector3, mat: Material, size: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Clods.clod()
	m.material_override = mat
	m.scale = Vector3.ONE * size * Clods.CRUMB
	add_child(m)
	m.global_position = at
	m.rotation = Vector3(randf_range(0, 6), randf_range(0, 6), randf_range(0, 6))
	debris.append({"node": m, "vel": vel, "spin": _spin(), "life": 0.0})

func _spin() -> Vector3:
	return Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))

func _update_debris(dt: float) -> void:
	for i in range(debris.size() - 1, -1, -1):
		var d: Dictionary = debris[i]
		var n: Node3D = d.node
		d.life += dt
		d.vel.y -= 3.4 * dt
		n.position += d.vel * dt
		n.rotation += d.spin * dt
		if n.position.y < -1.0:     # bounce on the straw
			n.position.y = -1.0
			d.vel *= 0.3; d.vel.y = absf(d.vel.y) * 0.3; d.spin *= 0.5
		if d.life > 2.6:
			n.queue_free()
			debris.remove_at(i)


# ---------- self-test, for checking the build from the command line ----------

## Testing flags:  --horse=N starts on that animal (its place in ANIMALS), --pick=3 gives you the hoof grinder, --trim=1 the
## hoof rasp
func _test_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--horse="): Game.horse = int(a.trim_prefix("--horse="))
		if a.begins_with("--pick="): Game.tools.pick = int(a.trim_prefix("--pick="))
		if a.begins_with("--trim="): Game.tools.trim = int(a.trim_prefix("--trim="))   # 1 = the hoof rasp
		if a.begins_with("--hammer="): Game.tools.hammer = int(a.trim_prefix("--hammer="))   # 1 driving hammer, 2 power nailer
		if a.begins_with("--day="): Game.day = int(a.trim_prefix("--day="))   # e.g. 4: act 2's tool shed
		if a.begins_with("--hoof="):          # one animal's hoof, by id, or "all" for the sheet
			Game.horse = Game.animal_index(a.trim_prefix("--hoof="))

## Testing: G flips between the dry grit versions (barn/mud.gd) on an animal that has grit;
## K flips between the cloven claw shapes (hoof.gd CLAWS) on a goat or cow, with fresh mud
## B, while trimming, flips the nippers and trimmer between the Blender models and the code-built ones;
## while shoeing, the hammers
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed): return
	if e.keycode == KEY_G and "grit" in hoof.stack:
		set_grit_look((Mud.grit_look + 1) % Mud.GRIT_LOOKS.size())
	elif e.keycode == KEY_B and phase == "trim":
		Tools.blender = not Tools.blender
		phases.trim.rebuild_tools()
		Game.toast.emit("Trimming tools: " + ("Blender" if Tools.blender else "code-built"))
	elif e.keycode == KEY_B and phase == "shoeOn":
		Tools.blender = not Tools.blender
		phases.shoeOn.rebuild_hammer()
		Game.toast.emit("Hammers: " + ("Blender" if Tools.blender else "code-built"))
	elif e.keycode == KEY_K and hoof.cloven:
		set_claw_look((hoof.claw_look + 1) % hoof.CLAWS.size())
	else:
		return
	get_viewport().set_input_as_handled()

func set_claw_look(n: int) -> void:
	hoof.claw_look = n
	hoof.reshape(true)
	new_hoof()
	Game.toast.emit("Claws: " + hoof.CLAW_LOOKS[n])

func set_grit_look(n: int) -> void:
	Mud.grit_look = n
	layer_mats.erase("grit")        # crumbs in the new colour
	hoof.refresh_all()
	Game.toast.emit("Grit: " + Mud.GRIT_LOOKS[n].look)

## Run with:  Godot --path godot -- --hoof=all
## Every animal's hoof in turn, with the same "random" mud each time (a fixed seed), saved to
## user://hoof_<id>.png. Prints a fingerprint of each hoof's mud: if a change to the hoof code
## should look the same, the fingerprints before and after must match.
## Run with:  Godot --path godot -- --pick-looks
## Each pick in hand mid-scrape (user://pick_<tier>.png), then quits
func _pick_looks() -> void:
	await _wait(0.6)
	_start_phase("pick")
	seed(1234)
	for pass_n in 2:
		await _drag(_screen(80, 140 + 22 * pass_n), _screen(200, 140 + 22 * pass_n), 30)
	get_tree().current_scene.get_node("UI").visible = false
	for t in Picks.PICKS.size():
		Game.tools.pick = t
		Picks.show_tier(pick, t)
		_move(_screen(160, 150))
		await _wait(0.4)
		pick.visible = true          # it hides when the mouse rests; keep it in the shot
		await _wait(0.05)
		_shot("pick_%d" % t)
	# the grinder's motor: resting, held for half a second, then let go for a second and a half
	var sp = pick.get_child(3).get_meta("spinner")
	print("GRINDER resting: speed %.1f, buzzing %s" % [sp.speed, sp.hum_on])
	var press := InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true; press.position = _screen(160, 150)
	_unhandled_input(press)
	await _wait(0.5)
	print("GRINDER held 0.5 s: speed %.1f, buzzing %s" % [sp.speed, sp.hum_on])
	var rel := InputEventMouseButton.new(); rel.button_index = MOUSE_BUTTON_LEFT; rel.pressed = false; rel.position = _screen(160, 150)
	_unhandled_input(rel)
	await _wait(1.5)
	print("GRINDER let go 1.5 s: speed %.1f, buzzing %s" % [sp.speed, sp.hum_on])
	get_tree().quit()

## Run with:  Godot --path godot -- --full --rasp-looks
## The hoof rasp (trim.gd): scrubbing strokes along the wall, with shots (user://rasp_*.png).
## Then, without and with the leeway, the same walls filed stretch by stretch until the
## hoof is done, printing how many strokes it took. Then quits.
func _rasp_looks() -> void:
	await _wait(0.6)
	Game.tools.trim = 1
	phases.shoeOff.reset()          # take the old shoe off, so the wall shows
	_start_phase("trim")
	await _wait(0.3)
	var tr = phases.trim
	var rim = tr.rim
	var at := func(n: int) -> Vector2:
		var m: Vector2 = rim.mid[n]
		return cam.unproject_position(hoof.global_transform * Vector3(m.x, m.y, hoof.z0 + 0.02))
	# strokes: back and forth over the same stretch at the toe
	var n0: int = rim.starts[0] + rim.counts[0] / 4
	var press := InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true; press.position = at.call(n0)
	_unhandled_input(press)
	for s in 6:
		for k in 19:
			var n: int = rim.nb(n0, k if s % 2 == 0 else 18 - k)
			var mv := InputEventMouseMotion.new(); mv.position = at.call(n)
			last_ms -= 20
			_unhandled_input(mv)
			await get_tree().process_frame
		print("RASP strokes: after stroke %d the wall is %d%% trimmed" % [s + 1, roundi(rim.even() * 100)])
		if s == 0: _shot("rasp_strokes_1")
	var rel := InputEventMouseButton.new(); rel.button_index = MOUSE_BUTTON_LEFT; rel.pressed = false; rel.position = at.call(n0)
	_unhandled_input(rel)
	await _wait(0.4)
	_shot("rasp_strokes_6")
	# leeway: the same 10 walls (fixed seeds) for each, filed in stretches of 19 round the hoof,
	# each stretch stroked until it's down, until the hoof is finished
	for lw in [false, true]:
		tr.leeway = lw
		var total := 0
		for w in 10:
			seed(500 + w)
			phases.trim.reset(); _start_phase("trim")
			var strokes := 0
			while tr.active and strokes < 400:
				var todo := -1
				for n in rim.M:
					if rim.needs_cut(n): todo = n; break
				if todo < 0: break
				var pts := []
				for k in 19: pts.append(rim.nb(todo, k))
				tr.stroke = pts
				tr._end_stroke()
				strokes += 1
			total += strokes
		print("RASP %s: %.1f strokes a hoof on average" % ["with leeway" if lw else "no leeway", total / 10.0])
	tr.leeway = true
	get_tree().quit()

## Run with:  Godot --path godot -- --full --trim-looks
## The nippers and the electric trimmer in hand while trimming, the Blender models and the
## code-built ones (user://trim_<tool>_<look>.png), then quits
func _trim_looks() -> void:
	await _wait(0.6)
	phases.shoeOff.reset()          # take the old shoe off, so the wall shows
	_start_phase("trim")
	await _wait(0.3)
	get_tree().current_scene.get_node("UI").visible = false
	for look in [true, false]:
		Tools.blender = look
		phases.trim.rebuild_tools()
		for t in [0, 1, 2]:
			if t == 1 and not look: continue          # the rasp has no code-built version
			Game.tools.trim = t
			await _wait(0.1)
			_wipe_hover(_screen(160, 150))
			await _wait(0.4)
			phases.trim.tool().visible = true
			await _wait(0.3)
			_shot("trim_%s_%s" % [["nippers", "rasp", "electric"][t], "blender" if look else "code"])
	get_tree().quit()

## Run with:  Godot --path godot -- --full --hammer-looks
## Each shoeing tier in hand over the new shoe, the Blender models and the code-built ones, resting
## and mid-tap (user://hammer_<tier>_<look>[_tap].png), then quits
func _hammer_looks() -> void:
	await _wait(0.6)
	phases.shoeOff.reset()
	_start_phase("shoeOn")
	await _wait(0.8)
	get_tree().current_scene.get_node("UI").visible = false
	var on = phases.shoeOn
	var at: Vector2 = cam.unproject_position(on.shoe.to_global(on.spots[0].p))
	for look in [true, false]:
		Tools.blender = look
		on.rebuild_hammer()
		for t in 3:
			Game.tools.hammer = t
			await _wait(0.1)
			_wipe_hover(at)
			await _wait(0.3)
			var name := "hammer_%d_%s" % [t, "blender" if look else "code"]
			_shot(name)
			on.hammer.set_meta("swing", 0.16 * 0.75)     # just as the face lands
			await get_tree().process_frame
			_shot(name + "_tap")
			await _wait(0.3)
	get_tree().quit()

func _hoof_sheet() -> void:
	for a in Game.ANIMALS: Game.animals_met[a.breed] = 0     # met them all: no arrival badges
	for i in Game.ANIMALS.size():
		var id: String = Game.ANIMALS[i].id
		Game.horse = i
		hoof.set_horse()
		seed(1234)
		new_hoof()
		await _wait(0.6)
		print("HOOF %s layers=%d colours=%d mud=%d" % [id, hash(hoof.layers), hash(hoof._col), hoof.mud0])
		_shot("hoof_" + id)
		if "grit" in hoof.stack:        # each grit version, plain and with a few pick strokes through it
			_start_phase("pick")
			await _wait(0.3)
			for n in Mud.GRIT_LOOKS.size():
				set_grit_look(n)
				await _wait(0.3)
				_shot("hoof_%s_%s" % [id, "ABC"[n]])
			for pass_n in 3:
				await _drag(_screen(80, 120 + 30 * pass_n), _screen(220, 120 + 30 * pass_n), 30)
			for n in Mud.GRIT_LOOKS.size():
				set_grit_look(n)
				await _wait(0.3)
				_shot("hoof_%s_%s_scraped" % [id, "ABC"[n]])
			set_grit_look(0)
		if hoof.cloven:                 # each claw shape, with the same mud, the cards hidden
			var ui: CanvasLayer = get_tree().current_scene.get_node("UI")
			ui.visible = false
			var chosen: int = hoof.claw_look
			for n in hoof.CLAWS.size():
				seed(1234)
				set_claw_look(n)
				await _wait(0.5)
				_shot("hoof_%s_%s" % [id, "AB"[n]])
			set_claw_look(chosen)
			hoof.clear_mud()            # the bare soles, to see the heel bulbs
			await _wait(0.3)
			_shot("hoof_%s_clean" % id)
			ui.visible = true
	print("HOOF SHEET DONE")
	get_tree().quit()

## Run with:  Godot --path godot -- --shot
## It scrapes, hurts the sole, digs up a find, scrubs with the rag, gets paid, and saves
## screenshots to user://barncore_*.png, then quits.
func _self_test() -> void:
	Game.day = 2                  # (day 1 would go home by itself)
	await _wait(0.6)
	_start_phase("pick")          # skip the old shoe (another phase's job)
	finds.bury(true)              # make sure there's something to find
	# 1. scrape three strokes across the middle
	for pass_n in 3:
		var y := 135.0 + 22 * pass_n
		await _drag(_screen(80, y), _screen(220, y), 30)
	await _wait(0.3)
	_move(_screen(160, 120))
	_shot("barncore_scrape")
	# 2. dig up a find: scrape over the first one until it pops
	var f: Dictionary = finds.buried[0]
	var fp := Vector2(hoof.vpx(f.k % hoof.N), hoof.vpy(f.k / hoof.N))
	for pass_n in 4:
		if f.popped: break
		await _drag(_screen(fp.x - 16, fp.y - 3 + pass_n * 2), _screen(fp.x + 16, fp.y - 3 + pass_n * 2), 16)
	await _wait(0.25)
	_shot("barncore_find")
	print("FIND ", f.kind, " popped=", f.popped, " coins=", Game.coins)
	# 3. hurt the sole: keep scraping one line until the horse feels it
	for pass_n in 8:
		await _drag(_screen(95, 175), _screen(205, 175), 30)
		if hoof.hurt > 0: break
	await _wait(0.8)
	pick.visible = false
	_shot("barncore_hurt")
	print("HURT hurt=", hoof.hurt, " pink=", hoof.pink)
	# 4. the rag: clean most of the hoof (a test shortcut), lift the pick, then scrub
	for k in hoof.N * hoof.N:
		if hoof.clean_fraction() >= 0.955: break
		if hoof.layers[k] > 0 and randf() < 0.98:
			hoof.layers[k] = 0; hoof.mud -= 1; hoof.vertex_look(k)
	hoof.mark_dirty()
	await _drag(_screen(150, 150), _screen(152, 150), 2)
	print("PHASE after lifting the pick: ", phase)
	var rag_shot := false
	for pass_n in 16:
		if phase != "wipe" or wiped: break
		var y := 90.0 + (pass_n % 6) * 25
		await _drag(_screen(60, y), _screen(240, y), 14)
		if pass_n == 1 and not rag_shot:
			rag_shot = true
			_wipe_hover(_screen(170, 140))
			await _wait(0.1)
			_shot("barncore_rag")
	print("WIPED ", wiped, " clean=", hoof.clean_fraction())
	# 5. trim and shoe-on are stubs in this branch: they finish at once, then we're paid
	await _wait(0.5)
	_shot("barncore_paid")
	print("PAID coins=", Game.coins, " hooves=", Game.hooves)
	var hud = get_tree().current_scene.get("hud")
	var home := func() -> String: return "shown" if hud.action_button("Head home") else "hidden"
	# Head home waits for the day's goal (Liam, Dec 5)
	print("GOAL today=$%d of $%d, Head home %s" % [Game.today, Game.day_goal, home.call()])
	Game.add_coins(Game.day_goal - Game.today)
	await _wait(0.2)
	print("GOAL reached=%s, Head home %s" % [Game.goal_reached(), home.call()])
	await _wait(1.6)
	_shot("barncore_next")
	# 6. the plow on Duchess
	Game.horse = Game.animal_index("clyde"); Game.tools.pick = 3
	hoof.set_horse()
	new_hoof()
	await _wait(0.3)
	_start_phase("pick")
	_move(_screen(150, 140))
	await _wait(0.3)
	_shot("barncore_duchess_plow")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

## Where a point in the hoof's drawing space is on screen
func _screen(x: float, y: float) -> Vector2:
	var p: Vector2 = hoof.T(x, y)
	return cam.unproject_position(hoof.global_transform * Vector3(p.x, p.y, hoof.z0))

## A slow drag from a to b, through the same path as real mouse events
func _drag(a: Vector2, b: Vector2, steps: int) -> void:
	var press := InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true; press.position = a
	_unhandled_input(press)
	for s in steps + 1:
		var mv := InputEventMouseMotion.new(); mv.position = a.lerp(b, float(s) / steps)
		last_ms -= 20      # pretend the mouse moved slowly
		_unhandled_input(mv)
		await get_tree().process_frame
	var rel := InputEventMouseButton.new(); rel.button_index = MOUSE_BUTTON_LEFT; rel.pressed = false; rel.position = b
	_unhandled_input(rel)

func _wipe_hover(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new(); mv.position = at
	_unhandled_input(mv)

## Self-test: -- --day=1 --hoof=quarter --day-over-test   (works --headless, without the picture)
## What's left of the wall waits before it glows after a clip of the nippers; then day 1 ends on a hurt hoof: Hollis
## explains the medicine, says the day's over (user://day_over.png) and waits. The way home is in --test-ui.
func _day_over_test() -> void:
	var fails := [0]
	var check := func(ok: bool, what: String) -> void:
		if not ok: fails[0] += 1
		print(("PASS " if ok else "FAIL ") + what)
	await _wait(0.6)
	phases.shoeOff.reset()
	_start_phase("trim")
	await _wait(0.3)
	var rim = phases.trim.rim
	for n in rim.M:
		if rim.even() >= 0.85: break
		if rim.needs_cut(n): phases.trim._bite(n)
	await _wait(phases.trim.CLIP_GLOW - 0.3)
	check.call(not rim.glowing, "nothing glows yet %.1f s after the last clip (%d%% trimmed)" % [phases.trim.CLIP_GLOW - 0.3, roundi(rim.even() * 100)])
	await _wait(0.6)
	check.call(rim.glowing, "then what's left glows")
	var talk = get_tree().current_scene.get("day_talk")
	hoof.hurt = 1
	Game.add_coins(Game.day_goal)
	finish_hoof()
	await _wait(2.2)
	check.call(talk.visible and talk.lines == [Game.rules.LESSONS.medicine] + Game.rules.DAY_OVER[0], "a hurt last hoof: the medicine first, then the day's over")
	talk._advance(); talk._advance(); talk._advance()
	await _wait(3.0)
	check.call(Game.talking and talk.i == 1 and Game.scene == "barn", "he waits for you")
	if DisplayServer.get_name() != "headless": _shot("day_over")
	print("DAY OVER TEST: %d failed" % fails[0])
	get_tree().quit()

## Self-test: -- --day=1 --talk-test (with no --hoof: that flag keeps him quiet)
## Hollis's start-of-day talk, clicked through (user://talk_<n>.png): the barn stops, he runs straight on into the first
## hoof's lesson, and it all goes again after. Then a lesson that comes up mid-stroke waits till you let go, and one
## that was cut leaves only its tip.
func _talk_test() -> void:
	var fails := [0]
	var check := func(ok: bool, what: String) -> void:
		if not ok: fails[0] += 1
		print(("PASS " if ok else "FAIL ") + what)
	var talk = get_tree().current_scene.get("day_talk")
	var ls: Array = Game.rules.DAY_TALKS[Game.day - 1]
	Game.taught = {}; Game._lessons.clear()
	Game.day_talk(true)
	Game.teach("step_shoe")
	await _wait(1.0)
	check.call(Game.paused and talk.visible and talk.lines == ls, "the barn stops for his morning talk")
	for n in ls.size():
		talk._advance()                     # finish typing the line
		await _wait(0.1)
		_shot("talk_%d" % n)
		talk._advance()                     # on to the next
		await _wait(0.1)
	check.call(talk.visible and talk.i == ls.size() and talk.lines[-1] == Game.rules.LESSONS.step_shoe, "then straight on to the old shoe")
	talk._advance(); talk._advance()
	await _wait(0.6)
	check.call(not Game.paused and not Game.talking, "and the barn goes again")
	var press := func(on: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = Vector2(5, 300)
		Input.parse_input_event(e)
	press.call(true)
	await _wait(0.1)
	Game.say("pink")
	Game.teach("hurt")
	await _wait(0.8)
	check.call(not Game.talking, "a lesson waits while you're holding the button")
	press.call(false)
	await _wait(0.8)
	check.call(Game.talking and Game.paused and talk.lines == [Game.rules.LESSONS.hurt], "let go: he says it, without the warning that came too late (%s)" % [talk.lines])
	talk._advance(); talk._advance()
	await _wait(0.6)
	check.call(Game.teach("step_rag") and not Game.teach("step_rag"), "a lesson that was cut still shows its tip once")
	await _wait(0.8)
	check.call(not Game.talking and not Game.paused, "... and he says nothing")
	print("TALK TEST: %d failed" % fails[0])
	get_tree().quit()

## Self-test: -- --day=3 --hoof=quarter --pick=3 --deep-test
## The hoof grinder can hurt the hoof, like any pick (Liam, Jan 1; --day=4 or 5 tries the steam plow or the trident): one
## press never does, however long; each new press on clean sole goes a layer deeper. Extra sole from the crunch mix-in
## holds it off. The electric trimmer never hurts (Liam, Jan 1). Pictures: user://deep_<n>.png
func _deep_test() -> void:
	var fails := [0]
	var check := func(ok: bool, what: String) -> void:
		if not ok: fails[0] += 1
		print(("PASS " if ok else "FAIL ") + what)
	await _wait(0.6)
	phases.shoeOff.reset()
	stuck.clear(); finds.lose_all()
	_start_phase("pick")
	# a clean patch beside the frog (the frog is thinner)
	for k in hoof.N * hoof.N:
		if hoof.inside[k] and absf(hoof.vpy(k / hoof.N) - 123.0) < 26.0: hoof.layers[k] = 0; hoof.vertex_look(k)
	check.call(Game.tool_tier("pick").get("plow", false), "holding the %s" % Game.tool_tier("pick").name)
	var a := _screen(182, 120); var b := _screen(222, 126)
	await _drag(a, b, 14)
	check.call(hoof.hurt == 0 and hoof.pink == 0, "one go over clean sole: fine")
	await _drag(a, b, 14)
	check.call(hoof.hurt == 0 and hoof.pink > 0, "a second: pink")
	_shot("deep_pink")
	await _drag(a, b, 14)
	check.call(hoof.hurt == 1 and "mend" in order, "a third: it hurts, and there's a sore spot to patch up")
	await _wait(0.7)
	_shot("deep_hurt")
	for k in hoof.N * hoof.N:
		if hoof.inside[k]: hoof.start[k] += 3; hoof.sole[k] = hoof.start[k]
	var goes := 0
	while hoof.hurt == 1 and goes < 9:
		goes += 1
		await _drag(a, b, 14)
	check.call(goes == 6, "with three extra layers of sole it takes %d goes, not 3" % goes)
	print("DEEP TEST: %d failed" % fails[0])
	get_tree().quit()

func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://%s.png" % name)
	print("SHOT ", ProjectSettings.globalize_path("user://%s.png" % name))

## Self-test: -- --full --hoof=reindeer --day=4 --ice-test
## The reindeer's iced hoof fresh, after two strokes of the trail pick, and after one stroke of the
## ice chisel, to user://ice_<fresh|trail|chisel>.png, with how much ice each stroke took off.
func _ice_test() -> void:
	await _wait(0.6)
	_start_phase("pick")
	_move(_screen(160, 60))
	await _wait(0.2)
	_shot("ice_fresh")
	print("ICE tools=", Game.TOOLS.pick.tiers[0].name, " stack=", hoof.stack)
	for n in 2:
		await _drag(_screen(80, 130), _screen(220, 130), 30)
	print("ICE trail pick, 2 strokes: layers left at the stroke ", hoof.layers[_grid_k(150, 130)])
	Game.tools.pick = 1
	await _drag(_screen(80, 175), _screen(220, 175), 30)
	print("ICE ice chisel, 1 stroke: layers left at the stroke ", hoof.layers[_grid_k(150, 175)], " (", Game.tool_tier("pick").name, ")")
	_move(_screen(160, 60))
	await _wait(0.3)
	_shot("ice_strokes")
	Game.tools.pick = 0
	Game.coins = 2000
	Game.open_tool_shed()
	await _wait(0.6)
	_shot("ice_shed")
	get_tree().quit()

func _grid_k(px: float, py: float) -> int:
	var i := roundi((px - 30.0) / 240.0 * (hoof.N - 1)); var j := roundi((py - 28.0) / 246.0 * (hoof.N - 1))
	return j * hoof.N + i

## Self-test: -- --full --hoof=bison --day=4 --clay-test
## The bison's dry clay fresh, after one stroke (cracked), and after a second stroke (a chunk breaks
## out), to user://clay_<fresh|cracked|chunk>.png
func _clay_test() -> void:
	await _wait(0.6)
	_start_phase("pick")
	_move(_screen(160, 40))
	await _wait(0.2)
	_shot("clay_fresh")
	var ys := [120.0, 150.0, 180.0]
	for y in ys: await _drag(_screen(70, y), _screen(230, y), 30)
	print("CLAY after a stroke each: cracked points ", hoof.crack.count(1), ", mud left ", hoof.mud)
	_move(_screen(160, 40))
	await _wait(0.3)
	_shot("clay_cracked")
	await _drag(_screen(70, 150), _screen(230, 150), 30)
	print("CLAY after a second stroke: cracked points ", hoof.crack.count(1), ", mud left ", hoof.mud)
	_move(_screen(160, 40))
	await _wait(0.15)
	_shot("clay_chunk")
	await _wait(1.0)
	get_tree().quit()

## Self-test: -- --full --hoof=pegasus --day=5 --flutter-test
## The pegasus's hoof fresh (user://pegasus_fresh.png), then a too-fast stroke: it flutters
## (user://pegasus_flutter.png)
func _flutter_test() -> void:
	await _wait(0.6)
	_start_phase("pick")
	_move(_screen(160, 40))
	await _wait(0.2)
	_shot("pegasus_fresh")
	await _drag(_screen(60, 150), _screen(240, 150), 2)     # far too fast
	await _wait(0.25)
	_shot("pegasus_flutter")
	print("FLUTTER chattering=", chattering)
	get_tree().quit()

## Self-test: -- --full --hoof=buffalo --day=4 --buffalo-test
## The buffalo's wet mud fresh, after a few strokes of the trail pick (it smears beside the pick), and
## after the same strokes with the mud scraper (no smearing), to user://buffalo_<fresh|trail|scraper>.png
func _buffalo_test() -> void:
	await _wait(0.6)
	_start_phase("pick")
	_move(_screen(160, 40))
	await _wait(0.2)
	_shot("buffalo_fresh")
	var ys := [120.0, 150.0, 180.0]
	var smeared := 0
	for y in ys:
		await _drag(_screen(70, y), _screen(230, y), 30)
	smeared = hoof.smear.count(1)
	print("BUFFALO trail pick, 3 strokes: smeared points ", smeared, ", mud left ", hoof.mud, " of ", hoof.mud0)
	_move(_screen(160, 40))
	await _wait(0.3)
	_shot("buffalo_trail")
	Game.tools.pick = 2
	for y in ys:
		await _drag(_screen(70, y), _screen(230, y), 30)
	print("BUFFALO mud scraper (", Game.tool_tier("pick").name, "), 3 strokes: new smears ", hoof.smear.count(1) - smeared, ", mud left ", hoof.mud)
	_move(_screen(160, 40))
	await _wait(0.3)
	_shot("buffalo_scraper")
	Game.tools.pick = 0
	await _wait(1.0)
	get_tree().quit()

## Self-test: -- --full --hoof=unicorn --day=5 --unicorn-test
## The unicorn's rainbow crust fresh, after strokes with the bronze pick, then one stroke with the
## golden scraper peeling a sheet, to user://unicorn_<fresh|bronze|sheet>.png
func _unicorn_test() -> void:
	await _wait(0.6)
	_start_phase("pick")
	_move(_screen(160, 40))
	await _wait(0.2)
	_shot("unicorn_fresh")
	await _drag(_screen(70, 120), _screen(230, 120), 30)
	_move(_screen(160, 40))
	await _wait(0.15)
	_shot("unicorn_bronze")
	Game.tools.pick = 2
	await _drag(_screen(70, 180), _screen(230, 180), 30)
	_move(_screen(160, 40))
	await _wait(0.12)
	_shot("unicorn_sheet")
	print("UNICORN mud left ", hoof.mud, " of ", hoof.mud0)
	Game.tools.pick = 0
	await _wait(1.0)
	get_tree().quit()

## Self-test: -- --full --hoof=ox --day=4 --ox-test
## The ox's two-piece shoe (Liam, Dec 13): the old halves on (ox_shod), peeling the first half
## (ox_peel), one half off and the other's heels glowing (ox_half_off), the new halves on
## (ox_new_shoe), a nail driven with the sledge, its partner left alone (ox_sledge), then a fresh
## pair nailed with the twin nailer, each hit setting both halves (ox_twin, ox_twin_done).
## Screenshots to user://ox_*.png; PASS/FAIL lines in the output.
func _ox_test() -> void:
	await _wait(0.6)
	var off = phases.shoeOff
	_ox_check(phase == "shoeOff" and off.pieces.size() == 2, "the ox arrives wearing a two-piece shoe (%d pieces)" % off.pieces.size())
	_ox_check(off.pieces[0].nails.size() == 3 and off.pieces[1].nails.size() == 3, "three old nails in each half")
	_ox_mouse(Vector2(get_viewport().get_visible_rect().size.x * 0.82, 120), false, false)
	await _wait(1.5)          # let the arrival badge settle
	_shot("ox_shod")
	# peel each half from one heel to the other
	for half in 2:
		var sh: Node3D = off.shoe
		var pts: PackedVector3Array = sh.pts
		_ox_mouse(cam.unproject_position(sh.to_global(pts[0])), true, true)
		for k in range(1, pts.size()):
			if off.shoe != sh: break
			_ox_mouse(cam.unproject_position(sh.to_global(pts[k])), false, false)
			await get_tree().process_frame
			if half == 0 and k == pts.size() / 2:
				await _wait(0.1)
				_shot("ox_peel")
		_ox_mouse(Vector2.ZERO, true, false)
		if half == 0:
			await _wait(0.5)
			_ox_check(off.pieces.size() == 1 and off.shoe != null and phase == "shoeOff", "one half off, the other still to peel")
			_shot("ox_half_off")
	await _wait(0.8)
	_ox_check(phase == "pick" and off.pieces.is_empty(), "both halves off: on to the pick (phase %s)" % phase)
	# skip the mud and the rag, trim both claws' walls
	hoof.clear_mud()
	for i in 6:
		if phase == "trim": break
		next_phase()
		await _wait(0.1)
	if phases.wipe.rag: phases.wipe.rag.visible = false
	var rim: Node3D = phases.trim.rim
	for n in rim.M:
		if rim.needs_cut(n): phases.trim._bite(n)
	await _wait(0.9)
	var on = phases.shoeOn
	_ox_check(phase == "shoeOn" and on.shoes.size() == 2 and on.spots.size() == 6, "new two-piece shoe: two halves, six nail spots")
	_ox_mouse(Vector2(get_viewport().get_visible_rect().size.x * 0.82, 120), false, false)
	await _wait(0.3)
	_shot("ox_new_shoe")
	# the sledge: two hits a nail, one half at a time
	Game.tools.hammer = 1
	var a: Dictionary = on.spots[0]
	for h in 2:
		_ox_tap(on, a)
		await _wait(0.15)
	_ox_check(a.done and not a.pair.done and a.pair.nail == null, "the sledge drives one nail; the other half's is left alone")
	await _wait(0.2)
	_shot("ox_sledge")
	# the steam nailer: one hit a nail, still one half at a time
	Game.tools.hammer = 2
	var b: Dictionary = on.spots.filter(func(s): return not s.done and not s.pair.done)[0]
	_ox_tap(on, b)
	await _wait(0.15)
	_ox_check(b.done and not b.pair.done, "the steam nailer: one hit, one half (%s)" % Game.tool_tier("hammer").name)
	_shot("ox_steam")
	# a fresh shoe for the twin nailer: one hit on a nail sets it and its partner in the other half
	Game.tools.hammer = 3
	on.begin()
	await _wait(0.6)
	var coins0 := Game.coins
	var hits := 0
	for s in on.spots.duplicate():
		if s.done: continue
		_ox_tap(on, s)
		hits += 1
		if hits == 1:
			_ox_check(s.done and s.pair.done, "the twin nailer: one hit sets the nail in both halves (%s)" % Game.tool_tier("hammer").name)
			await get_tree().process_frame
			await get_tree().process_frame
			_shot("ox_twin")
		await _wait(0.2)
		if hits == 2: _shot("ox_twin_two")
	_ox_check(hits == 3, "three hits for six nails with the twin nailer (%d)" % hits)
	await _wait(0.6)
	_ox_check(Game.hooves == 1 and Game.coins > coins0, "the ox hoof is done and paid ($%d)" % (Game.coins - coins0))
	print("OX TEST DONE, %d failed" % ox_fails)
	get_tree().quit()

var ox_fails := 0
func _ox_check(ok: bool, what: String) -> void:
	if not ok: ox_fails += 1
	print(("PASS " if ok else "FAIL ") + what)

## Straight to the phase (not past the tweezers, which could grab a click near a bare find)
func _ox_mouse(at: Vector2, button: bool, pressed: bool) -> void:
	var e: InputEvent
	if button:
		e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed
	else:
		e = InputEventMouseMotion.new()
	e.position = at
	phases[phase].on_input(e)

func _ox_tap(on: Node3D, s: Dictionary) -> void:
	var at := cam.unproject_position(s.shoe.to_global(s.p))
	_ox_mouse(at, false, false)
	_ox_mouse(at, true, true)
	_ox_mouse(at, true, false)

## Self-test: -- --full --hoof=moose --day=4 --moose-test
## The moose's bog muck and pond weed fresh, after three strokes of the trail pick (the weed blocks
## them), halfway through pulling a strand out with the tweezers, and once it's out and the muck under
## it is picked, to user://moose_<fresh|strokes|pulling|weed_out>.png. Then one sweep of the steam plow.
func _moose_test() -> void:
	await _wait(0.6)
	_start_phase("pick")
	_move(_screen(160, 20))
	await _wait(0.2)
	_shot("moose_fresh")
	print("MOOSE stack=", hoof.stack, " scale=", hoof.scale.x, " weed strands=", stuck.items.size(), " blocked points=", hoof.blocked.count(1))
	for y in [110.0, 150.0, 190.0]: await _drag(_screen(60, y), _screen(240, y), 36)
	# (a stroke that starts right on a strand grabs it with the tweezers instead, as in play)
	var left: Array = stuck.items.filter(func(x): return not x.popped)
	print("MOOSE after 3 strokes: mud left ", hoof.mud, " of ", hoof.mud0, "; strands grabbed by a stroke ",
		stuck.items.size() - left.size(), "; muck under the rest still untouched: ",
		left.all(func(x): return x.cells.all(func(q): return hoof.layers[q] == hoof.stack.size())))
	_move(_screen(160, 20))
	await _wait(0.3)
	_shot("moose_strokes")
	# grab the first strand near one end and drag it away
	var w: Dictionary = left.filter(func(x): return "grab" in x)[0]      # (a stone can be wedged in too)
	var at: Vector2 = cam.unproject_position(w.mesh.to_global(w.grab[0]))
	var mv := InputEventMouseMotion.new(); mv.position = at
	_unhandled_input(mv)
	var press := InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true; press.position = at
	_unhandled_input(press)
	for s in 13:
		var m2 := InputEventMouseMotion.new(); m2.position = at + Vector2(s * 6.0, -s * 6.0)
		_unhandled_input(m2)
		await get_tree().process_frame
	_shot("moose_pulling")
	for s in range(13, 30):
		var m2 := InputEventMouseMotion.new(); m2.position = at + Vector2(s * 6.0, -s * 6.0)
		_unhandled_input(m2)
		await get_tree().process_frame
	var rel := InputEventMouseButton.new(); rel.button_index = MOUSE_BUTTON_LEFT; rel.pressed = false; rel.position = at
	_unhandled_input(rel)
	print("MOOSE strand pulled: ", w.popped, ", strands left ", stuck.items.filter(func(x): return not x.popped).size())
	# the muck it covered can be picked now
	var before: int = hoof.mud
	for q in w.cells: hoof.stroke[q] = -1
	var q0: int = w.cells[w.cells.size() / 2]
	var c: Vector2i = Vector2i(q0 % hoof.N, q0 / hoof.N)
	hoof.scrape_seg(c.x - 3, c.y, c.x + 3, c.y, 6.0, 99999)
	print("MOOSE picking where it was: layers under it now ", hoof.layers[q0], " of ", hoof.stack.size(), " (", before, " -> ", hoof.mud, " mud points)")
	_move(_screen(160, 20))
	await _wait(1.3)
	_shot("moose_weed_out")
	Game.tools.pick = 3
	await _drag(_screen(60, 230), _screen(240, 230), 36)
	print("MOOSE steam plow, 1 sweep (", Game.tool_tier("pick").name, "): layers left at the sweep ", hoof.layers[_grid_k(150, 230)])
	await _wait(0.3)
	get_tree().quit()

## Self-test: -- --full --finds-gallery
## Every find's 3D model in rows (act 1, wild, myth), with its drawn icon above, to user://finds_gallery.png
func _finds_gallery() -> void:
	await _wait(0.6)
	hoof.visible = false
	(get_tree().current_scene.get_node("UI") as CanvasLayer).visible = false
	var layer := CanvasLayer.new(); layer.layer = 50; add_child(layer)
	var vp := get_viewport().get_visible_rect().size
	for row in 3:
		var kinds := []
		for tier in Game.rules.FIND_TIERS[row]: kinds.append_array(tier)
		for n in kinds.size():
			var at := Vector2(vp.x * (0.12 + 0.76 * n / 7.0), vp.y * (0.27 + 0.27 * row))
			var m: Node3D = FindsScript.make_mesh(kinds[n])
			add_child(m)
			m.global_position = cam.project_position(at, 1.4)
			m.scale = Vector3.ONE * 0.9
			m.look_at(cam.global_position, Vector3.UP); m.rotate_object_local(Vector3.UP, PI)
			var ic := preload("res://scripts/ui/icon.gd").new(kinds[n], 56.0)
			ic.position = at - Vector2(28, 140)
			layer.add_child(ic)
	await _wait(0.4)
	_shot("finds_gallery")
	get_tree().quit()


## Self-test: -- --full --day=5 --golden-test   (add --golden-return to take the shop ending)
## Day 5's goal is reached, so the hoof holds the golden nail. It's uncovered and pulled (or, with
## --golden-miss, the hoof is finished with it still in, and it lifts itself out), the nail's
## moment plays, and a button is pressed. Saves user://golden_*.png and prints FAIL lines.
func _golden_test() -> void:
	var fails := 0
	await _wait(0.6)
	_start_phase("pick")
	Game.today = Game.day_goal
	if Game.barn_actions().any(func(a): return a.label == "Head home"):
		fails += 1; print("FAIL Head home is offered on the last day")
	finds.bury()
	if finds.buried.is_empty() or finds.buried[0].kind != "goldnail":
		fails += 1; print("FAIL the hoof has no golden nail")
	if finds.buried.is_empty(): print("FAIL nothing buried"); get_tree().quit(); return
	var f: Dictionary = finds.buried[0]
	# dig down to two layers over it (it glows through), then all the way
	var fx: int = f.k % hoof.N; var fy: int = f.k / hoof.N
	for d in [2, 0]:
		for k in hoof.N * hoof.N:
			if absi(k % hoof.N - fx) <= 7 and absi(k / hoof.N - fy) <= 7 and hoof.layers[k] > d:
				hoof.mud -= hoof.layers[k] - d
				hoof.layers[k] = d; hoof.vertex_look(k)
		hoof.mark_dirty()
		await _wait(0.5)
		_shot("golden_%s" % ("glow" if d == 2 else "exposed"))
	if "--golden-miss" in OS.get_cmdline_user_args():
		finds.lose_all()          # finishing the hoof with it still in: it lifts itself out
	else:
		finds.pop(f)
	for at in [0.4, 1.4, 2.4, 5.0, 9.5, 12.8]:
		await _wait(at - golden.t if golden.t >= 0 else at)
		_shot("golden_%04.1f" % at)
	if not Game.golden_found: fails += 1; print("FAIL not marked found")
	if "--golden-return" in OS.get_cmdline_user_args():
		# Return starts opening day (the shop ending); the barn is gone once it loads, so look at
		# the "Opening day" card and stop there
		var opened := []
		Game.card_shown.connect(func(_k, t, _b): opened.append(t))
		golden.choice.get_child(1).pressed.emit()
		await _wait(0.5)
		_shot("golden_return")
		print("CARD after Return: ", opened)
		if not ("Opening day" in opened): fails += 1; print("FAIL Return didn't start opening day")
		print("GOLDEN TEST: %d failed" % fails)
		get_tree().quit()
		return
	else:
		# Join: a white flash, then the Olympus scene takes over (and runs its own self-test,
		# which quits at the end)
		Game.set_meta("test_olympus", true)
		golden.choice.get_child(0).pressed.emit()
		await _wait(0.5)
		_shot("golden_flash")
		print("GOLDEN TEST: %d failed (Olympus follows)" % fails)
