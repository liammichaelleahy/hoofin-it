extends RefCounted
## Kitchen and ending sounds, code-made like the demo's (its sfx.scoop, munch, crunch, squish, pop,
## door, clank, thud, coin, bell and cheer). No recordings have been picked for the kitchen yet,
## so these are baked from the same recipes. They play dry (no barn echo).
##
## Call KitchenSfx.bake_all() once from a scene's _ready(); then Sfx.play("k_pop") etc.
## Names start with "k_" so they never replace a barn sound.
##
## Sfx's own noise()/tone() can't wait before starting or use a buzzy wave, and its takes are only
## a quarter second long, so the recipes here write into Sfx's take themselves (same maths).

static func bake_all() -> void:
	if Sfx._baked.has("k_cheer"): return       # already baked earlier this run
	# the shop's things to play with
	_bake("k_ding", 1.0, func():
		tone(2349, 0.95, "sine", 0.12); tone(4710, 0.5, "sine", 0.04); tone(6480, 0.2, "sine", 0.025); noise("highpass", 5000, 0.7, 0.05, 0.02))
	_bake("k_ratchet", 0.35, func():
		for i in 6: noise("bandpass", 1900 + i * 130, 3, 0.16, 0.025, i * 0.042, 0.002))
	_bake("k_chaching", 1.0, func():
		noise("lowpass", 500, 1, 0.22, 0.08); tone(1976, 0.5, "sine", 0.09); tone(2637, 0.85, "sine", 0.10, 0, 0.09); tone(5274, 0.4, "sine", 0.03, 0, 0.09)
		for i in 7: noise("bandpass", randf_range(4200, 7000), 6, 0.10, 0.04, 0.14 + i * 0.045 + randf() * 0.02, 0.002))
	_bake("k_rattle", 0.5, func():
		for i in 14: noise("bandpass", randf_range(3000, 5600), 3, 0.10, 0.022, i * 0.032 + randf() * 0.012, 0.002))
	_bake("k_clink", 0.4, func():
		tone(3520, 0.3, "sine", 0.07); tone(5587, 0.18, "sine", 0.05); tone(4186, 0.2, "sine", 0.04, 0, 0.07); noise("highpass", 5000, 0.7, 0.06, 0.02))
	_bake("k_horn", 0.6, func():                       # the van outside
		for w in [[0.0, 0.14], [0.2, 0.34]]: tone(392, w[1], "square", 0.035, 0, w[0]); tone(494, w[1], "square", 0.03, 0, w[0]))
	_bake("k_paper", 0.3, func():
		noise("highpass", 2600, 0.7, 0.09, 0.09); noise("bandpass", 4200, 1.2, 0.08, 0.14, 0.09))
	_bake("k_scoop", 0.2, func(): noise("lowpass", randf_range(500, 900), 0.7, 0.12, 0.12))
	_bake("k_thud", 0.25, func():
		noise("lowpass", 260, 1, 0.3, 0.18); tone(110, 0.12, "sine", 0.12, 60))
	_bake("k_pop", 0.2, func():
		tone(260, 0.12, "sine", 0.22, 620); noise("highpass", 2000, 0.7, 0.05, 0.05))
	_bake("k_coin", 0.4, func():
		tone(1046, 0.12, "square", 0.05); tone(1568, 0.25, "square", 0.05, 0, 0.08))
	_bake("k_door", 0.7, func():
		tone(160, 0.5, "sawtooth", 0.03, 90); noise("lowpass", 900, 0.5, 0.08, 0.6))
	_bake("k_crunch", 0.12, func(): noise("bandpass", 3200, 2, 0.14, 0.06))
	_bake("k_munch", 0.4, func():
		noise("lowpass", 900, 1.2, 0.22, 0.16); noise("lowpass", 700, 1.2, 0.18, 0.14); tone(300, 0.15, "sine", 0.05, 220, 0.18))
	_bake("k_clank", 0.25, func():
		noise("bandpass", 700, 3, 0.14, 0.16); tone(240, 0.2, "triangle", 0.06, 170); tone(95, 0.16, "sine", 0.09, 60))
	_bake("k_squish", 0.16, func():
		noise("lowpass", 500, 1, 0.12, 0.1); tone(240, 0.1, "sine", 0.04, 180))
	_bake("k_bell", 1.15, func():
		tone(1568, 0.7, "sine", 0.09); tone(2093, 0.8, "sine", 0.07, 0, 0.09); tone(2637, 0.9, "sine", 0.04, 0, 0.18))
	_bake("k_cheer", 0.7, func():
		var notes := [523, 659, 784, 1046]
		for i in notes.size(): tone(notes[i], 0.35, "triangle", 0.09, 0, i * 0.09))

## Bake one sound whose take lasts `length` seconds
static func _bake(name: String, length: float, recipe: Callable) -> void:
	Sfx.bake(name, func():
		Sfx._buf.resize(int(Sfx.RATE * length))
		Sfx._buf.fill(0.0)
		recipe.call())

## Filtered noise with a quick swell and fade (the demo's noise(type, freq, q, vol, dur, delay, atk))
static func noise(type: String, freq: float, q: float, vol: float, dur: float, delay := 0.0, atk := 0.012) -> void:
	var rate := float(Sfx.RATE)
	var w := TAU * freq / rate
	var alpha := sin(w) / (2.0 * q)
	var cw := cos(w)
	var b0: float; var b1: float; var b2: float
	if type == "lowpass":
		b0 = (1 - cw) / 2; b1 = 1 - cw; b2 = (1 - cw) / 2
	elif type == "highpass":
		b0 = (1 + cw) / 2; b1 = -(1 + cw); b2 = (1 + cw) / 2
	else:
		b0 = alpha; b1 = 0; b2 = -alpha
	var a0 := 1 + alpha; var a1 := -2 * cw; var a2 := 1 - alpha
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	var s0 := int(delay * rate)
	var n := mini(Sfx._buf.size() - s0, int(rate * (dur + 0.05)))
	for s in n:
		var x := randf() * 2.0 - 1.0
		var y := (b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1; x1 = x; y2 = y1; y1 = y
		Sfx._buf[s0 + s] += y * _env(s / rate, vol, atk, dur)

## A tone that can slide in pitch (the demo's tone(freq, dur, type, vol, slideTo, delay)).
## type: "sine", "triangle", "square" or "sawtooth" (the buzzy ones are smoothed so they don't fizz).
static func tone(freq: float, dur: float, type: String, vol: float, slide_to := 0.0, delay := 0.0) -> void:
	var rate := float(Sfx.RATE)
	var ph := 0.0      # 0..1 through each wave
	var s0 := int(delay * rate)
	var n := mini(Sfx._buf.size() - s0, int(rate * (dur + 0.05)))
	for s in n:
		var t := s / rate
		var f := freq * pow(slide_to / freq, minf(1.0, t / dur)) if slide_to > 0 else freq
		var dp := f / rate
		ph = fmod(ph + dp, 1.0)
		var v := 0.0
		match type:
			"sine": v = sin(ph * TAU)
			"triangle": v = 1.0 - 4.0 * absf(ph - 0.5)
			"sawtooth": v = 2.0 * ph - 1.0 - _blep(ph, dp)
			"square":
				v = (1.0 if ph < 0.5 else -1.0) + _blep(ph, dp) - _blep(fmod(ph + 0.5, 1.0), dp)
		Sfx._buf[s0 + s] += v * _env(t, vol, 0.01, dur)

# smooths the jump in a sawtooth/square wave so it doesn't alias (a "polyBLEP")
static func _blep(t: float, dt: float) -> float:
	if t < dt:
		t /= dt
		return t + t - t * t - 1.0
	if t > 1.0 - dt:
		t = (t - 1.0) / dt
		return t * t + t + t + 1.0
	return 0.0

static func _env(t: float, vol: float, atk: float, dur: float) -> float:
	if t < atk: return 0.0001 * pow(vol / 0.0001, t / atk)
	if t < dur: return vol * pow(0.0001 / vol, (t - atk) / (dur - atk))
	return 0.0
