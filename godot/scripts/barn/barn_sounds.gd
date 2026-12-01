extends RefCounted
## The barn's code-made sounds that the shared Sfx doesn't have yet. Each is "baked" once at
## start (a few takes each) and played with Sfx.play(name).
##   - "pared":  the pick shaving clean sole (demo sfx.scrapeLayer's last case)
##   - "ding":   a find pops out (demo sfx.ding); no recording picked yet
##   - "coin":   getting paid (demo sfx.coin); no recording picked yet
##   - "wince_squeal" / "wince_whine": the horse when you scrape the sole raw (demo sfx.snort,
##     which picks one of the two at random). Built like the demo's voice(): a buzzy tone
##     through three "throat" filters, with a wobble and a little breath.
##
## Sfx's own noise()/tone() only make sine tones, so the extra wave shapes (triangle, square,
## sawtooth) are made here, into a take that's then handed to Sfx to keep.

const RATE := 22050

static var _ready_done := false

static func setup() -> void:
	if _ready_done: return
	_ready_done = true
	Sfx.bake("pared", func(): Sfx.noise("bandpass", randf_range(4200, 5200), 2.0, 0.12, 0.06))
	Sfx.bake("ding", func():
		var b := _buf(0.6)
		_tone(b, 880, 0.35, "triangle", 0.12)
		_tone(b, 1320, 0.45, "triangle", 0.1, 0.0, 0.09)
		Sfx._buf = b)
	Sfx.bake("coin", func():
		var b := _buf(0.4)
		_tone(b, 1046, 0.12, "square", 0.05)
		_tone(b, 1568, 0.25, "square", 0.05, 0.0, 0.08)
		Sfx._buf = b)
	# A. Short squeal
	Sfx.bake("wince_squeal", func():
		Sfx._buf = _voice([[0.0, 620.0], [0.08, 820.0], [0.32, 500.0]], 7.0, 12.0, 0.11, 0.03))
	# C. Trembling whine
	Sfx.bake("wince_whine", func():
		Sfx._buf = _voice([[0.0, 470.0], [0.1, 560.0], [0.55, 360.0]], 11.0, 28.0, 0.08, 0.03))

## The horse winces: one of the two voices at random, through the barn echo (demo sfx.snort)
static func wince() -> void:
	Sfx.play("wince_squeal" if randf() < 0.5 else "wince_whine", 1.0, 1.0, true)


# ---------- making the takes ----------

static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * seconds))
	return b

## A tone with a quick swell and an exponential fade (demo tone()), mixed into b
static func _tone(b: PackedFloat32Array, freq: float, dur: float, wave: String, vol: float, slide_to := 0.0, delay := 0.0) -> void:
	var ph := 0.0
	var s0 := int(delay * RATE)
	for s in range(s0, mini(b.size(), s0 + int((dur + 0.05) * RATE))):
		var t := float(s - s0) / RATE
		var f := freq * pow(slide_to / freq, minf(1.0, t / dur)) if slide_to > 0 else freq
		ph = fmod(ph + f / RATE, 1.0)
		b[s] += _wave(wave, ph) * _env(t, vol, 0.01, dur)

static func _wave(wave: String, ph: float) -> float:
	match wave:
		"triangle": return 1.0 - 4.0 * absf(ph - 0.5)
		"square": return 1.0 if ph < 0.5 else -1.0
		"sawtooth": return 2.0 * ph - 1.0
	return sin(ph * TAU)

static func _env(t: float, vol: float, atk: float, dur: float) -> float:
	if t < atk: return 0.0001 * pow(vol / 0.0001, t / atk)
	if t < dur: return vol * pow(0.0001 / vol, (t - atk) / (dur - atk))
	return 0.0

## The demo's voice(): a sawtooth sliding through pitch points pts [[time, pitch], ...],
## wobbled by vib (times a second) by vib_amt (pitch), shaped by three bandpass "formants"
## (600, 1300 and 2600 Hz, like a horse's throat and nose), plus a breath of noise.
static func _voice(pts: Array, vib: float, vib_amt: float, vol: float, breath: float) -> PackedFloat32Array:
	var dur: float = pts[-1][0]
	var b := _buf(dur + 0.1)
	var forms := [[600.0, 8.0, 1.0], [1300.0, 8.0, 0.6], [2600.0, 10.0, 0.25]]
	var filt := []
	for f in forms: filt.append(Biquad.new("bandpass", f[0], f[1]))
	var breath_f := Biquad.new("bandpass", 1200.0, 0.7)
	var soft := Biquad.new("lowpass", 3200.0, 1.122)    # the browser's default lowpass Q (1 dB)
	var ph := 0.0
	for s in b.size():
		var t := float(s) / RATE
		# pitch: exponential slides between the points, plus the wobble
		var f: float = pts[-1][1]
		for i in range(1, pts.size()):
			if t <= pts[i][0]:
				var t0: float = pts[i - 1][0]; var t1: float = pts[i][0]
				f = pts[i - 1][1] * pow(pts[i][1] / pts[i - 1][1], (t - t0) / (t1 - t0))
				break
		f += sin(TAU * vib * t) * vib_amt
		ph = fmod(ph + f / RATE, 1.0)
		var src := 2.0 * ph - 1.0
		var sum := 0.0
		for i in 3: sum += filt[i].run(src) * forms[i][2]
		sum += breath_f.run(randf() * 2.0 - 1.0) * breath * 8.0
		var y: float = soft.run(sum)
		# envelope: swell in 0.03 s, hold until 60% of the way, then fade out
		var e := 0.0
		if t < 0.03: e = 0.0001 * pow(vol / 0.0001, t / 0.03)
		elif t < dur * 0.6: e = vol
		elif t < dur: e = vol * pow(0.0001 / vol, (t - dur * 0.6) / (dur * 0.4))
		b[s] = y * e
	return b

## One browser-style filter (biquad), run a sample at a time
class Biquad:
	var b0: float; var b1: float; var b2: float; var a1: float; var a2: float
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	func _init(type: String, freq: float, q: float) -> void:
		var w := TAU * freq / 22050.0
		var alpha := sin(w) / (2.0 * q)
		var cw := cos(w)
		var a0 := 1.0 + alpha
		if type == "lowpass":
			b0 = (1 - cw) / 2; b1 = 1 - cw; b2 = (1 - cw) / 2
		else:
			b0 = alpha; b1 = 0; b2 = -alpha
		b0 /= a0; b1 /= a0; b2 /= a0
		a1 = -2.0 * cw / a0; a2 = (1.0 - alpha) / a0
	func run(x: float) -> float:
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1; x1 = x; y2 = y1; y1 = y
		return y
