extends VBoxContainer
## Bottom left in the barn (full game only): the next animal to unlock, as a dark silhouette, and
## how far away it is. When you reach it, the silhouette fills in with colour for a few seconds
## ("Unlocked!"), then the next animal's silhouette takes its place. Hidden once all have come.
## Liam's idea (Dec 1); he chose B, the bar. A is kept (keys 4 and 5 switch in the barn; 6 replays the fill):
##   A  words   "Next animal" / "4 hooves to go"
##   B  bar     "Next animal", a slim bar, "2 / 6 hooves"
## Room is left below the card for a Gallery button once there is a gallery.

const Look := preload("res://scripts/ui/look.gd")
const Silhouette := preload("res://scripts/ui/silhouette.gd")

static var look := 1          # B, the bar
const LOOKS := ["A · words", "B · bar"]

const FILL_IN := 0.7       # seconds for the colour to rise
const HOLD := 3.0          # then it stays filled this long
const SWAP := 0.5          # then the card fades to the next animal

var card: PanelContainer
var sil: Silhouette
var kicker: Label
var big: Label
var bar: Control
var bar_v: Label
var frac := 0.0            # bar fill (B)
var t := -1.0              # seconds into the unlock moment (-1 = none)
var showing := -1          # the animal in the moment
var last_unlocked := -1    # for the 6 replay


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	card = Look.card()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	sil = Silhouette.new()
	sil.custom_minimum_size = Vector2(112, 76)
	sil.pivot_offset = Vector2(56, 76)
	row.add_child(sil)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size.x = 132
	row.add_child(col)
	kicker = Look.label("Next animal", Look.body(true), 13, Look.MUTED)
	col.add_child(kicker)
	big = Look.label("", Look.display(false, true), 20, Look.INK)
	col.add_child(big)
	bar = Control.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(_draw_bar)
	col.add_child(bar)
	bar_v = Look.label("", Look.body(false), 13, Look.MUTED)
	col.add_child(bar_v)
	Game.animal_unlocked.connect(_on_unlocked)
	visible = false


func _process(dt: float) -> void:
	var here := Game.mode == "full" and Game.scene == "barn"
	if t >= 0.0:
		if not Game.paused: t += dt
		var k := clampf(t / FILL_IN, 0.0, 1.0)
		sil.fill = 1.0 - pow(1.0 - k, 2.0)
		var pop := clampf(t / 0.35, 0.0, 1.0)
		sil.scale = Vector2.ONE * (1.0 + 0.18 * sin(pop * PI))
		var end := FILL_IN + HOLD
		card.modulate.a = 1.0 - clampf((t - end) / (SWAP * 0.5), 0.0, 1.0)
		if t >= end + SWAP * 0.5:
			t = -1.0                 # swap to the next animal, then fade back in
			sil.scale = Vector2.ONE
			card.modulate.a = 0.0
		else:
			visible = here
			return
	card.modulate.a = move_toward(card.modulate.a, 1.0, dt / (SWAP * 0.5))
	var n := Game.next_unlock()
	visible = here and n >= 0
	if not visible: return
	var a: Dictionary = Game.ANIMALS[n]
	if sil.id != a.id: sil.id = a.id
	sil.fill = 0.0
	var start := Game.last_unlock_at()
	var goal := int(a.unlock)
	var left := goal - Game.hooves_total
	kicker.text = "Next animal"
	kicker.add_theme_color_override("font_color", Look.MUTED)
	frac = lerpf(frac, float(Game.hooves_total - start) / maxf(1.0, goal - start), minf(1.0, dt * 10.0))
	if look == 0:
		big.text = "%d %s to go" % [left, "hoof" if left == 1 else "hooves"]
		big.visible = true; bar.visible = false; bar_v.visible = false
	else:
		bar_v.text = "%d / %d hooves" % [Game.hooves_total - start, goal - start]
		big.visible = false; bar.visible = true; bar_v.visible = true
		bar.queue_redraw()


## Testing: 4 and 5 switch versions, 6 replays the fill-in
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed) or not visible: return
	var k: int = e.keycode - KEY_4
	if k >= 0 and k < LOOKS.size():
		look = k
	elif e.keycode == KEY_6:
		_on_unlocked(last_unlocked if last_unlocked >= 0 else maxi(0, Game.next_unlock()))
	else:
		return
	get_viewport().set_input_as_handled()


func _on_unlocked(i: int) -> void:
	last_unlocked = i
	showing = i
	var a: Dictionary = Game.ANIMALS[i]
	sil.id = a.id
	sil.fill = 0.0
	card.modulate.a = 1.0
	kicker.text = "Unlocked!"
	kicker.add_theme_color_override("font_color", Look.RUST)
	big.text = a.breed
	big.visible = true; bar.visible = false; bar_v.visible = false
	t = 0.0


## The same bar as the old cleaning meter: paper-2 trough, ink border, sage fill
func _draw_bar() -> void:
	var r := Rect2(Vector2.ZERO, bar.size)
	var trough := StyleBoxFlat.new()
	trough.bg_color = Look.PAPER_2
	trough.border_color = Look.INK
	trough.set_border_width_all(2)
	trough.set_corner_radius_all(5)
	trough.draw(bar.get_canvas_item(), r)
	if frac > 0.002:
		var f := StyleBoxFlat.new()
		f.bg_color = Look.SAGE
		f.set_corner_radius_all(3)
		var inner := r.grow(-2)
		inner.size.x *= clampf(frac, 0.0, 1.0)
		f.draw(bar.get_canvas_item(), inner)
