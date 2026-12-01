extends Node
## Sound effects. Loaded once for the whole game (an "autoload"), so any script can call
## Sfx.play("name"). Scripts add their own sounds from their own _ready() with
## Sfx.bake(name, recipe) for code-made ones or Sfx.register(name, paths) for recordings,
## so nobody has to edit this file to add a sound.
##
## Two kinds:
## - Code-made sounds (the scraping you liked in the demo). Godot can't build sounds on the fly the
##   way the browser did, so at startup we "bake" a few takes of each one into little recordings,
##   using the same recipe as the demo: filtered noise with a quick fade in and out.
## - Real recordings (the Kenney packs), in res://sounds/.

const RATE := 22050          # samples per second for the baked sounds
const TAKES := 5             # takes baked per sound, picked at random so it isn't repetitive

var _baked := {}             # name -> Array of AudioStreamWAV
var _recorded := {}          # name -> Array of AudioStream
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_scrape := -1.0
var _last_played := {}
var _buf := PackedFloat32Array()   # the take being baked


func _ready() -> void:
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# scraping, one sound per mud layer (demo: sfx.scrapeLayer)
	bake("crust", func():
		noise("bandpass", randf_range(2400, 3400), 1.4, 0.2, 0.07)
		noise("highpass", 4000, 0.7, 0.05, 0.04))
	bake("packed", func():
		noise("bandpass", randf_range(700, 1100), 1.1, 0.24, 0.11))
	bake("muck", func():
		noise("lowpass", randf_range(380, 520), 2.5, 0.26, 0.14)
		tone(randf_range(140, 180), 0.08, 0.05, 90))
	# dry grit, three versions (barn/mud.gd GRIT_LOOKS): a sandy hiss, a gravel crunch, soft dust
	bake("grit_sand", func():
		noise("highpass", randf_range(3200, 3900), 0.7, 0.16, 0.09)
		noise("bandpass", randf_range(1600, 2000), 0.8, 0.08, 0.06))
	bake("grit_gravel", func():
		noise("bandpass", randf_range(1500, 2200), 3.0, 0.22, 0.05, 0.002)
		noise("highpass", 5000, 0.7, 0.08, 0.03, 0.002)
		noise("bandpass", randf_range(800, 1000), 2.0, 0.12, 0.04, 0.002))
	bake("grit_dust", func():
		noise("lowpass", randf_range(1200, 1600), 0.8, 0.2, 0.1)
		noise("bandpass", randf_range(2400, 2800), 1.2, 0.06, 0.06))
	# the pick chattering over the top when you go too fast (demo: sfx.crunch)
	bake("crunch", func():
		noise("bandpass", 3200, 2.0, 0.14, 0.06))
	# Recordings picked in the recordings lab (see docs/project-notes.md). takes() = path_000..004.ogg
	register("clump", takes("impact-sounds/impactSoft_medium", 5))     # mud clump falls off the pick
	register("nail", takes("impact-sounds/impactMetal_light", 5))      # nail taps (rate rises 1 + 0.12*hit)
	register("shoeOff", takes("impact-sounds/impactMetal_heavy", 5))   # old shoe comes off (then 0.5x vol on landing... see demo shoeBounce)
	register("settle", takes("impact-sounds/impactMetal_light", 5))    # new shoe settles on
	register("creak", ["rpg-audio/creak1.ogg", "rpg-audio/creak2.ogg", "rpg-audio/creak3.ogg"])   # shoe peel (still being re-picked)
	register("nailOut", takes("impact-sounds/impactTin_medium", 5))    # nails popping out in the peel
	register("rag", ["rpg-audio/handleSmallLeather.ogg", "rpg-audio/handleSmallLeather2.ogg"])
	register("snip", takes("impact-sounds/impactWood_light", 5))       # nippers
	register("dayBell", takes("impact-sounds/impactBell_heavy", 5))    # end of shift


## Play a sound by name. vol is 0..1 (1 = as made). echo = through the barn echo (code-made barn
## sounds used it in the demo; recordings play dry). delay = seconds to wait first.
## gap = skip if this sound played less than gap seconds ago.
func play(name: String, vol := 1.0, pitch := 1.0, echo := false, delay := 0.0, gap := 0.0) -> void:
	if Game.muted: return
	var list: Array = _baked.get(name, _recorded.get(name, []))
	if list.is_empty():
		push_warning("Sfx: no sound called " + name)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if gap > 0.0 and now - float(_last_played.get(name, -99.0)) < gap: return
	_last_played[name] = now
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = list[randi() % list.size()]
	p.volume_db = linear_to_db(maxf(vol, 0.0001))
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.bus = &"Echo" if echo else &"Master"
	p.play()

## Add recorded sounds under a name. paths are relative to res://sounds/kenney/ (or full res:// paths).
func register(name: String, paths: Array) -> void:
	var list := []
	for path in paths:
		var full: String = path if path.begins_with("res://") else "res://sounds/kenney/" + path
		var st = load(full)
		if st: list.append(st)
		else: push_warning("Sfx: couldn't load " + full)
	_recorded[name] = list

## path_000.ogg .. path_00(n-1).ogg
func takes(path: String, n: int) -> Array:
	var a := []
	for i in n: a.append(path + "_00%d.ogg" % i)
	return a

## The scrape for a mud layer, at most every 0.06 seconds so it doesn't pile up
func scrape(layer: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_scrape < 0.06: return
	_last_scrape = now
	play(layer if _baked.has(layer) else "packed")


# ---------- baking ----------

## Make a code-made sound: recipe is a function that calls noise()/tone() to fill one take.
## It's run TAKES times (use randf_range inside for variety).
func bake(name: String, recipe: Callable) -> void:
	var made := []
	for t in TAKES:
		_buf = PackedFloat32Array()
		_buf.resize(int(RATE * 0.25))
		recipe.call()
		made.append(_to_wav(_buf))
	_baked[name] = made

## Filtered noise with an envelope (the demo's noise() function), mixed into the take being baked
func noise(type: String, freq: float, q: float, vol: float, dur: float, atk := 0.012) -> void:
	# a "biquad" filter: the standard recipe browsers use, so it sounds the same
	var w := TAU * freq / RATE
	var alpha := sin(w) / (2.0 * q)
	var cw := cos(w)
	var b0: float; var b1: float; var b2: float
	if type == "lowpass":
		b0 = (1 - cw) / 2; b1 = 1 - cw; b2 = (1 - cw) / 2
	elif type == "highpass":
		b0 = (1 + cw) / 2; b1 = -(1 + cw); b2 = (1 + cw) / 2
	else:   # bandpass
		b0 = alpha; b1 = 0; b2 = -alpha
	var a0 := 1 + alpha; var a1 := -2 * cw; var a2 := 1 - alpha
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	var n := mini(_buf.size(), int(RATE * (dur + 0.05)))
	for s in n:
		var x := randf() * 2.0 - 1.0
		var y := (b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1; x1 = x; y2 = y1; y1 = y
		_buf[s] += y * _env(float(s) / RATE, vol, atk, dur)

## A sine tone that slides in pitch (the demo's tone() function), mixed into the take being baked
func tone(freq: float, dur: float, vol: float, slide_to := 0.0) -> void:
	var ph := 0.0
	var n := mini(_buf.size(), int(RATE * (dur + 0.05)))
	for s in n:
		var t := float(s) / RATE
		var f := freq * pow(slide_to / freq, minf(1.0, t / dur)) if slide_to > 0 else freq
		ph += TAU * f / RATE
		_buf[s] += sin(ph) * _env(t, vol, 0.01, dur)

## Quick swell up to vol, then a fade out by dur (exponential, like the browser's ramps)
func _env(t: float, vol: float, atk: float, dur: float) -> float:
	if t < atk: return 0.0001 * pow(vol / 0.0001, t / atk)
	if t < dur: return vol * pow(0.0001 / vol, (t - atk) / (dur - atk))
	return 0.0

func _to_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
