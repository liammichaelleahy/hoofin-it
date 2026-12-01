extends Node
## Sound effects.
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
var _buf := PackedFloat32Array()   # the take being baked


func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# scraping, one sound per mud layer (demo: sfx.scrapeLayer)
	_bake("crust", func():
		_noise("bandpass", randf_range(2400, 3400), 1.4, 0.2, 0.07)
		_noise("highpass", 4000, 0.7, 0.05, 0.04))
	_bake("packed", func():
		_noise("bandpass", randf_range(700, 1100), 1.1, 0.24, 0.11))
	_bake("muck", func():
		_noise("lowpass", randf_range(380, 520), 2.5, 0.26, 0.14)
		_tone(randf_range(140, 180), 0.08, 0.05, 90))
	# the pick chattering over the top when you go too fast (demo: sfx.crunch)
	_bake("crunch", func():
		_noise("bandpass", 3200, 2.0, 0.14, 0.06))
	# a mud clump dropping off the pick: the Kenney recording you picked (Soft, medium)
	_recorded["clump"] = []
	for i in 5:
		_recorded["clump"].append(load("res://sounds/kenney/impact-sounds/impactSoft_medium_00%d.ogg" % i))


## Play a sound by name. vol is 0..1 (1 = as made).
func play(name: String, vol := 1.0, pitch := 1.0) -> void:
	var takes: Array = _baked.get(name, _recorded.get(name, []))
	if takes.is_empty(): return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = takes[randi() % takes.size()]
	p.volume_db = linear_to_db(vol)
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()

## The scrape for a mud layer, at most every 0.06 seconds so it doesn't pile up
func scrape(layer: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_scrape < 0.06: return
	_last_scrape = now
	play(layer if _baked.has(layer) else "packed")


# ---------- baking ----------

func _bake(name: String, recipe: Callable) -> void:
	var takes := []
	for t in TAKES:
		_buf = PackedFloat32Array()
		_buf.resize(int(RATE * 0.25))
		recipe.call()
		takes.append(_to_wav(_buf))
	_baked[name] = takes

## Filtered noise with an envelope (the demo's noise() function), mixed into the take being baked
func _noise(type: String, freq: float, q: float, vol: float, dur: float, atk := 0.012) -> void:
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
func _tone(freq: float, dur: float, vol: float, slide_to := 0.0) -> void:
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
