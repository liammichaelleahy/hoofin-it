extends Control
## The pause menu (Esc or the Menu button): Resume, Sound on/off, Fullscreen on/off, +$99,999 (testing) and Main menu,
## which asks first ("Leave? This run isn't saved."). The game is paused while it's open.
##
## Ported from the demo's #pause dialog, openPause, closePause and toMainMenu.
## (The demo's "Look" button for comparing button styles isn't here: Saddle stitch was chosen.)

const Look := preload("res://scripts/ui/look.gd")

signal main_menu

var main_btns: VBoxContainer
var confirm_btns: VBoxContainer
var sound_btn: Button
var full_btn: Button
var talk_btn: Button              # Hollis's start-of-day talk: which version (comparing, Dec 13)
var resume_btn: Button
var leave_btn: Button
var leave_line: Label             # the warning above "Go to main menu"; depends on demo or full game
var paused_before := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.047, 0.03, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := Look.card()
	var sb = Look.card_box()
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 16; sb.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", sb.done())
	card.custom_minimum_size.x = 360
	center.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	col.add_child(Look.label("Paused", Look.display(), 22, Look.INK))

	main_btns = VBoxContainer.new()
	main_btns.add_theme_constant_override("separation", 10)
	resume_btn = Look.button("Resume", "primary")
	resume_btn.pressed.connect(close)
	sound_btn = Look.button("Sound on")
	sound_btn.pressed.connect(_toggle_sound)
	full_btn = Look.button("Fullscreen off")
	full_btn.pressed.connect(_toggle_fullscreen)
	talk_btn = Look.button("")
	talk_btn.pressed.connect(_toggle_talk)
	var cash := Look.button("+$99,999 (testing)")
	cash.pressed.connect(_free_money)
	var to_menu := Look.button("Main menu")
	to_menu.pressed.connect(_ask_leave)
	for b in [resume_btn, sound_btn, full_btn, talk_btn, cash, to_menu]: main_btns.add_child(b)
	col.add_child(main_btns)

	confirm_btns = VBoxContainer.new()
	confirm_btns.add_theme_constant_override("separation", 10)
	leave_line = Look.label("", Look.body(false), 12, Look.MUTED)
	confirm_btns.add_child(leave_line)
	leave_btn = Look.button("Go to main menu", "primary")
	leave_btn.pressed.connect(func(): Sfx.play("click"); close(); main_menu.emit())
	var stay := Look.button("Keep playing")
	stay.pressed.connect(close)
	confirm_btns.add_child(leave_btn)
	confirm_btns.add_child(stay)
	col.add_child(confirm_btns)
	visible = false

## Open it (demo: openPause)
func open() -> void:
	if visible: return
	paused_before = Game.paused
	Game.paused = true
	main_btns.visible = true
	confirm_btns.visible = false
	# the full game saves each morning; the demo never saves
	leave_line.text = "Leave? You'll go back to this morning's save." if Game.mode == "full" else "Leave? This run isn't saved."
	sound_btn.text = "Sound off" if Game.muted else "Sound on"
	_show_fullscreen()
	_show_talk()
	talk_btn.visible = Game.mode == "full"
	visible = true
	resume_btn.grab_focus()

## Close it (demo: closePause)
func close() -> void:
	if not visible: return
	visible = false
	Game.paused = paused_before
	Sfx.play("click")

func _toggle_sound() -> void:
	Game.muted = not Game.muted
	sound_btn.text = "Sound off" if Game.muted else "Sound on"
	Sfx.play("click")

func _toggle_fullscreen() -> void:
	Game.toggle_fullscreen()
	Sfx.play("click")

## The window takes a moment to switch (on a Mac it slides), and the keys can switch it too,
## so the button keeps checking while the menu is open
func _process(_dt: float) -> void:
	if visible: _show_fullscreen()

func _show_fullscreen() -> void:
	full_btn.text = "Fullscreen on" if Game.is_fullscreen() else "Fullscreen off"

## Comparing Hollis's two start-of-day talks: switch, and (in the barn) hear today's again that way
func _toggle_talk() -> void:
	Game.talk_style = "moment" if Game.talk_style == "card" else "card"
	_show_talk()
	if Game.scene == "barn":
		close()
		Game.day_talk(true)
	else:
		Sfx.play("click")

func _show_talk() -> void:
	talk_btn.text = "Hollis talks: " + ("big, in the middle" if Game.talk_style == "moment" else "in his corner card")

## Testing helper: free money, so upgrades can be tried without re-earning
func _free_money() -> void:
	Game.coins += 99999
	Sfx.play("coin")
	Game.changed.emit()

func _ask_leave() -> void:
	Sfx.play("click")
	main_btns.visible = false
	confirm_btns.visible = true
	leave_btn.grab_focus()
