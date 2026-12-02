extends Node3D
## Barn phase: Trim. After the sole is clean, the hoof wall stands proud of it, ragged and uneven.
## Bite it down to an even rim just above the sole. Every bit must be cut; once you stop for a few
## seconds, any leftovers pulse gold so a sliver can't hide.
##   - Nippers (starter): click along the wall, each snip takes a short stretch.
##   - Hoof rasp (tier 1, replacing the Wide nippers): two ways to try, R in the barn flips them
##     (Liam, Dec 2: prototype both, then pick):
##       "strokes": hold and scrub back and forth along the wall. Each stroke (until you turn
##         back) files the stretch it went over part way down; a few strokes bring it to the line.
##         One stroke covers at most STROKE_MAX points, the rasp's length.
##       "swipe": press, drag a straight line across the hoof and let go. Every bit of wall within
##         SWIPE_HALF of the line is levelled, on both sides at once.
##   - Electric trimmer: hold and glide around the wall; it bites as it travels, and hums.
##
## Ports the demo's startTrim, handleTrimMove, biteAt (sounds, chips and progress), trimMeter,
## glowLeftovers' timing, trimTool, animNippers / animElectric and sfx.hum / sfx.grind.
## The rim itself (heights, mesh, colors) is in scripts/shoes/rim.gd.
##
## Phase contract (barn.gd drives this):
## - barn: the Barn node (set before begin). barn.hoof is the hoof (hoof.gd), barn.cam the camera.
## - reset(): a new hoof arrived; clear anything this phase left on the hoof.
## - begin(): this phase starts now.
## - on_input(e): mouse events while this phase is active (InputEventMouseButton / InputEventMouseMotion).
## - When done, call barn.next_phase().

const Kit := preload("res://scripts/shoes/kit.gd")
const Tools := preload("res://scripts/shoes/tools.gd")
const Rim := preload("res://scripts/shoes/rim.gd")
const Fx := preload("res://scripts/shoes/fx.gd")

var barn: Node3D
var rim: Node3D
var fx: Node3D
var nippers: Node3D
var electric: Node3D
var rasp: Node3D
static var rasp_mode := "strokes"     # or "swipe": see the top of this file
const STROKE_MAX := 20                # points one rasp stroke can cover
const STROKE_FILE := 0.6              # how much of what's left above the line one stroke takes off
const SWIPE_HALF := 0.05              # half the swipe's width (hoof units; the hoof is 0.95 across)
var stroke: Array = []                # the points this stroke has gone over
var stroke_dir := 0                   # +1 / -1 round the wall, 0 = not moving yet
var stroke_last := -1                 # the wall point the rasp was last at
var swipe_from = null                 # where the swipe started (hoof-local Vector3), or null
var guide: MeshInstance3D             # the swipe's line on the hoof
var active := false
var down := false
var last_n := -1          # the wall point the electric trimmer was last at (-1 = none)
var travel := 0           # how far it has glided since its last bite
var last_bite := 0.0      # when the last bite happened (seconds)
var hum: AudioStreamPlayer
var hum_on := false
var hum_tween: Tween
var shown_tier := -1      # the trimming tier the nippers model is showing
const HUM_GAIN := 0.025   # the demo's hum volume
static var _hum_stream: AudioStreamWAV     # made once, kept for the whole game
static var _hum_db := 0.0


func _ready() -> void:
	# electric trimmer eating the wall (demo sfx.grind: "C. Low buzz"), and the empty click
	if not Game.has_meta("sfx_grind"):
		Game.set_meta("sfx_grind", true)
		Sfx.bake("grind", func(): Sfx.noise("lowpass", randf_range(1300, 1700), 1.0, 0.08, 0.07))
		Sfx.bake("click", func(): Sfx.noise("highpass", 4500, 1.0, 0.06, 0.02))
	if not Game.has_meta("sfx_rasp"):
		Game.set_meta("sfx_rasp", true)
		# a rasp stroke: a dry, gritty hiss
		Sfx.bake("rasp", func():
			Sfx.noise("bandpass", randf_range(2200, 2800), 1.2, 0.14, 0.16, 0.03)
			Sfx.noise("highpass", 4800, 0.7, 0.06, 0.14, 0.03))
		Sfx.bake("rasp_long", func():
			Sfx.noise("bandpass", randf_range(1900, 2400), 1.0, 0.16, 0.34, 0.05)
			Sfx.noise("highpass", 4500, 0.7, 0.07, 0.3, 0.05))
	if _hum_stream == null: _make_hum()
	hum = AudioStreamPlayer.new()
	hum.stream = _hum_stream
	hum.bus = &"Master"            # dry: Liam found the barn echo too much on the trimmer (Dec 1)
	add_child(hum)

func _wire() -> void:
	if rim != null: return
	rim = Rim.of(barn)
	fx = Fx.of(barn)
	nippers = Tools.nippers()
	electric = Tools.electric()
	barn.cam.add_child(nippers)
	barn.cam.add_child(electric)
	rasp = Tools.rasp()
	barn.cam.add_child(rasp)
	guide = MeshInstance3D.new()
	guide.mesh = ImmediateMesh.new()
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(1.0, 0.95, 0.8, 0.35)
	gm.no_depth_test = true
	guide.material_override = gm
	barn.hoof.add_child(guide)

## Swap in fresh nippers and trimmer (B in the barn flips Blender/code, see shoes/tools.gd)
func rebuild_tools() -> void:
	if nippers == null: return
	var was_n := nippers.visible; var was_e := electric.visible
	var at := tool().position
	nippers.queue_free(); electric.queue_free()
	nippers = Tools.nippers(); electric = Tools.electric()
	barn.cam.add_child(nippers); barn.cam.add_child(electric)
	shown_tier = -1
	nippers.visible = was_n; electric.visible = was_e
	nippers.position = at; electric.position = at

func electric_on() -> bool:
	return Game.tools.trim >= 2

func rasp_on() -> bool:
	return Game.tools.trim == 1

func tool() -> Node3D:
	if electric_on(): return electric
	return rasp if rasp_on() else nippers

func hide_tools() -> void:
	nippers.visible = false
	electric.visible = false
	rasp.visible = false

## R in the barn: the rasp's other way of working
func flip_rasp_mode() -> void:
	rasp_mode = "swipe" if rasp_mode == "strokes" else "strokes"
	_end_stroke(); swipe_from = null; _draw_guide(Vector3.ZERO, Vector3.ZERO)


# ---------- phase contract ----------

## A new hoof: a fresh ragged wall (demo: resetRim, called from setupMud)
func reset() -> void:
	_wire()
	rim.reset()
	active = false
	down = false
	hide_tools()

## (demo: startTrim)
func begin() -> void:
	_wire()
	active = true
	hide_tools()
	Game.say("trim")
	if electric_on():
		Game.hint.emit("" if Game.get_meta("seen_electric", false) else "Hold and glide around the wall")
		Game.set_meta("seen_electric", true)
	elif rasp_on():
		Game.hint.emit("Hold and file back and forth along the wall" if rasp_mode == "strokes"
			else "Drag a line across the hoof to rasp it level")
	else:
		Game.hint.emit("Click along the wall to trim" if Game.day == 1 and Game.hooves < 1 else "")
	last_bite = Kit.now()
	rim.glowing = false
	meter(rim.even())

func on_input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		down = e.pressed
		last_n = -1
		if e.pressed: _move(e.position, true)
		elif rasp_on(): _rasp_release(e.position)
	elif e is InputEventMouseMotion:
		_move(e.position, false)


# ---------- trimming ----------

## The mouse moved or was pressed (demo: handleTrimMove)
func _move(mouse: Vector2, press: bool) -> void:
	var p = Kit.plane_hit(barn, mouse)
	var t := tool()
	if p == null:
		hide_tools()
		return
	t.visible = true
	Kit.place_tool(t, barn.cam, p)
	if not down or barn.done or Game.shift_done: return
	var lp: Vector3 = barn.hoof.global_transform.affine_inverse() * p
	if rasp_on() and rasp_mode == "swipe":
		if press: swipe_from = lp
		if swipe_from != null: _draw_guide(swipe_from, lp)
		return
	var near: Dictionary = rim.nearest(lp)
	if near.d > 0.11:
		last_n = -1
		if rasp_on(): _end_stroke()
		return
	Game.hint.emit("")
	if rasp_on():
		if rasp_mode == "strokes": _stroke_move(near.any, press)
		return
	if not electric_on():
		if press: _bite(near.n)       # nippers: one snip per click
		return
	if press or last_n < 0:
		last_n = near.n; travel = 0
		_bite(near.n)
		return
	var dn := absi(near.n - last_n)
	dn = mini(dn, Rim.M - dn)
	travel += mini(dn, 12)
	last_n = near.n
	if travel >= 4:
		travel = 0
		_bite(near.n)

## One bite at wall point n (demo: biteAt).
## Starter nippers take 3 either side, Wide nippers 7 (the original width), the electric trimmer 5.
func _bite(n: int) -> void:
	var w := 5 if electric_on() else (7 if Game.tools.trim >= 1 else 3)
	var removed: float = rim.bite(n, w)
	if electric_on(): electric.set_meta("kick", 0.15)
	else: nippers.set_meta("snap", 0.14)
	last_bite = Kit.now()
	if removed <= 0:
		Sfx.play("click")
		return
	# a curl of horn springs off the wall
	var hoof: Node3D = barn.hoof
	var m: Vector2 = rim.mid[n]
	var wp := hoof.to_global(Vector3(m.x, m.y, hoof.z0 + 0.02))
	var cen := hoof.to_global(Vector3(0, 0, hoof.z0))
	var out := (wp - cen).normalized()
	var curl := Kit.arc_mesh(0.045, 0.006 + minf(0.006, removed * 0.012), minf(2.2, 0.7 + removed * 2.2))
	fx.crumb(wp, Vector3(out.x * randf_range(0.7, 1.2), out.y * randf_range(0.5, 1.0) + 0.7, randf_range(0.5, 0.9)), Kit.trim_mat(), curl)
	if electric_on():
		Sfx.play("grind")                  # dry, like the hum
		for i in 3:
			fx.crumb(wp, Vector3(randf_range(-0.6, 0.6), randf_range(0.3, 0.9), randf_range(0.4, 0.9)), Kit.trim_mat(), null, randf_range(0.4, 0.8))
	else:
		Sfx.play("snip", 0.5)
	var ev: float = rim.even()
	meter(ev)
	if ev >= 1.0 and not barn.done and active:
		_finish()

# ---------- the hoof rasp ----------

## Strokes: the rasp moved to wall point n while held. Going the same way round the wall adds the
## points it passed to this stroke (up to the rasp's length); turning back files the stroke.
func _stroke_move(n: int, press: bool) -> void:
	if press or stroke_last < 0:
		_end_stroke()
		stroke_last = n
		stroke = [n]
		return
	var d: int = rim.steps_signed(stroke_last, n)
	if d == 0:
		if rim.loop_of[n] != rim.loop_of[stroke_last]:     # jumped to the other claw
			_end_stroke(); stroke_last = n; stroke = [n]
		return
	d = clampi(d, -12, 12)
	var dir := signi(d)
	if stroke_dir != 0 and dir != stroke_dir:
		var turn := stroke_last
		_end_stroke()                       # turned back: that stroke is done
		stroke = [turn]
		stroke_last = turn
	stroke_dir = dir
	for k in range(1, absi(d) + 1):
		var q: int = rim.nb(stroke_last, k * dir)
		if stroke.size() < STROKE_MAX and not stroke.has(q): stroke.append(q)
	stroke_last = n

## File the stroke just made, if it went anywhere
func _end_stroke() -> void:
	var pts := stroke
	stroke = []; stroke_dir = 0
	if pts.size() < 3: return
	var removed: float = rim.file(pts, STROKE_FILE)
	_rasped(pts, removed, "rasp")

## Let go. Strokes: file the last stroke. Swipe: level every bit of wall within SWIPE_HALF of the
## line from press to here.
func _rasp_release(mouse: Vector2) -> void:
	_end_stroke()
	stroke_last = -1
	if rasp_mode != "swipe" or swipe_from == null:
		return
	var a: Vector3 = swipe_from
	swipe_from = null
	_draw_guide(Vector3.ZERO, Vector3.ZERO)
	if barn.done or Game.shift_done: return
	var p = Kit.plane_hit(barn, mouse)
	if p == null: return
	var b: Vector3 = barn.hoof.global_transform.affine_inverse() * p
	var a2 := Vector2(a.x, a.y); var b2 := Vector2(b.x, b.y)
	if a2.distance_to(b2) < 0.08: return            # a click, not a swipe
	var pts := []
	for n in Rim.M:
		if not rim.needs_cut(n): continue
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(rim.mid[n], a2, b2)
		if c.distance_to(rim.mid[n]) <= SWIPE_HALF: pts.append(n)
	var removed: float = rim.file(pts, 1.0)
	_rasped(pts, removed, "rasp_long")

## After a stroke or swipe: horn dust off the filed points, the sound, the meter
func _rasped(pts: Array, removed: float, sound: String) -> void:
	last_bite = Kit.now()
	if removed <= 0:
		return
	var hoof: Node3D = barn.hoof
	var cen := hoof.to_global(Vector3(0, 0, hoof.z0))
	for i in range(0, pts.size(), 3):
		var m: Vector2 = rim.mid[pts[i]]
		var wp := hoof.to_global(Vector3(m.x, m.y, hoof.z0 + 0.02))
		var out := (wp - cen).normalized()
		fx.crumb(wp, Vector3(out.x * randf_range(0.3, 0.8), out.y * randf_range(0.3, 0.8) + 0.5, randf_range(0.4, 0.8)), Kit.trim_mat(), null, randf_range(0.35, 0.7))
	Sfx.play(sound, 0.8)
	var ev: float = rim.even()
	meter(ev)
	if ev >= 1.0 and not barn.done and active:
		_finish()

## The swipe's line on the hoof, from a to b (hoof-local); a == b clears it
func _draw_guide(a: Vector3, b: Vector3) -> void:
	var im := guide.mesh as ImmediateMesh
	im.clear_surfaces()
	var a2 := Vector2(a.x, a.y); var b2 := Vector2(b.x, b.y)
	if a2.distance_to(b2) < 0.01: return
	var side := (b2 - a2).normalized().orthogonal() * SWIPE_HALF
	var z: float = barn.hoof.z0 + 0.045
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [a2 + side, a2 - side, b2 - side, a2 + side, b2 - side, b2 + side]:
		im.surface_add_vertex(Vector3(q.x, q.y, z))
	im.surface_end()

## The whole wall is even: on to the new shoe (demo: startShoeOn is called straight from biteAt)
func _finish() -> void:
	active = false
	down = false
	hide_tools()
	stroke = []; stroke_last = -1; swipe_from = null
	_draw_guide(Vector3.ZERO, Vector3.ZERO)
	_set_hum(false)
	barn.next_phase()

## The progress card shows Trim (demo: trimMeter). It only reads 100% once every bit is cut.
func meter(ev: float) -> void:
	var label: String = barn.meter_label()   # includes " · pay ×0.8" once the horse has been hurt
	Game.meter.emit(label, "Trim", minf(ev, 0.999 + (0.001 if ev >= 1.0 else 0.0)))


# ---------- every frame ----------

func _process(dt: float) -> void:
	if nippers == null: return
	# a tool bought in the shed mid-hoof shows up straight away (demo: syncToolFlags)
	if Game.tools.trim != shown_tier:
		shown_tier = Game.tools.trim
		Tools.set_nippers_tier(nippers, false)     # tier 1 is the rasp now
		if nippers.visible or electric.visible:    # swap nippers <-> electric in the hand
			hide_tools()
			tool().visible = true
	if Game.paused: hide_tools()       # the tool shed is open (demo: openTack)
	var on := down and active and electric_on() and Game.scene == "barn" and not Game.paused
	Tools.anim_nippers(nippers, dt)
	Tools.anim_electric(electric, on, dt)
	_set_hum(on and electric.visible)
	if active and not barn.done:
		rim.glow_leftovers(Kit.now() - last_bite, Kit.now())


# ---------- the electric trimmer's hum ----------
## The demo's sfx.hum: a 100 Hz square wave through a 380 Hz low-pass filter, very quiet (the demo
## put it through the barn echo; Liam found that too much, so it plays dry). Godot can't run a
## live oscillator simply, so we make one second of it once
## (exactly 100 waves, so it loops without a click) and loop that.

func _make_hum() -> void:
	var rate := 44100                     # 441 samples per wave at 100 Hz
	var total := rate * 2
	# the browser's low-pass filter (its Q of 1 is in decibels for this filter type)
	var w := TAU * 380.0 / rate
	var q := pow(10.0, 1.0 / 20.0)
	var alpha := sin(w) / (2.0 * q)
	var cw := cos(w)
	var b0 := (1 - cw) / 2; var b1 := 1 - cw; var b2 := (1 - cw) / 2
	var a0 := 1 + alpha; var a1 := -2 * cw; var a2 := 1 - alpha
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	var wave := PackedFloat32Array(); wave.resize(rate)
	var peak := 0.0
	for s in total:
		var x := 1.0 if (s % 441) < 220 else -1.0
		var y := (b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1; x1 = x; y2 = y1; y1 = y
		if s >= rate:                     # keep the second, settled second
			wave[s - rate] = y
			peak = maxf(peak, absf(y))
	var data := PackedByteArray(); data.resize(rate * 2)
	for i in rate: data.encode_s16(i * 2, int(wave[i] / peak * 32000.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = rate
	st.stereo = false
	st.data = data
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = rate
	_hum_stream = st
	_hum_db = linear_to_db(HUM_GAIN * peak / (32000.0 / 32767.0))

## Fade the hum in (0.12 s) or out (0.15 s), like the demo's gain ramps
func _set_hum(on: bool) -> void:
	if Game.muted: on = false
	if on == hum_on: return
	hum_on = on
	if hum_tween: hum_tween.kill()
	hum_tween = create_tween()
	if on:
		hum.volume_db = -80.0
		hum.play()
		hum_tween.tween_property(hum, "volume_db", _hum_db, 0.12)
	else:
		hum_tween.tween_property(hum, "volume_db", -80.0, 0.15)
		hum_tween.tween_callback(hum.stop)

## The mouse left the window: hide the tool (demo: pointerleave)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT and nippers != null:
		hide_tools()

func _exit_tree() -> void:
	if hum: hum.stop()
