extends Control
## The pause menu (Esc or the Menu button): Resume, Sound on/off, Fullscreen on/off and Main menu,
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
var sign_btn: Button              # how the barn says there's a tool you can buy (comparing, Jan 1)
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
	var menu := Look.menu("Paused")
	menu.card.custom_minimum_size.x = 400
	center.add_child(menu.root)
	var col: VBoxContainer = menu.col
	col.add_child(Look.only(Look.label("Paused", Look.display(), 22, Look.INK), 1))

	main_btns = VBoxContainer.new()
	main_btns.add_theme_constant_override("separation", 10)
	resume_btn = Look.button_pic(Look.button("Resume", "primary"), "icon_play")
	resume_btn.pressed.connect(close)
	sound_btn = Look.button_pic(Look.button("Sound on"), "icon_sound")
	sound_btn.pressed.connect(_toggle_sound)
	full_btn = Look.button_pic(Look.button("Fullscreen off"), "icon_full")
	full_btn.pressed.connect(_toggle_fullscreen)
	talk_btn = Look.button_pic(Look.button(""), "icon_talk")
	talk_btn.pressed.connect(_toggle_talk)
	sign_btn = Look.button_pic(Look.button(""), "icon_tools")
	sign_btn.pressed.connect(_next_sign)
	var to_menu := Look.button_pic(Look.button("Main menu"), "icon_home")
	to_menu.pressed.connect(_ask_leave)
	for b in [resume_btn, sound_btn, full_btn, talk_btn, sign_btn, to_menu]: main_btns.add_child(b)
	main_btns.add_theme_constant_override("separation", 8)
	col.add_child(main_btns)

	confirm_btns = VBoxContainer.new()
	confirm_btns.add_theme_constant_override("separation", 10)
	leave_line = Look.label("", Look.body(false), 12, Look.MUTED)
	leave_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	# (a run from the title's test buttons never saves)
	leave_line.text = "Leave? You'll go back to this morning's save." if not Game.practice else "Leave? This run isn't saved."
	_show_sound()
	_show_fullscreen()
	_show_talk()
	_show_sign()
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
	_show_sound()
	Sfx.play("click")

func _show_sound() -> void:
	sound_btn.text = "Sound off" if Game.muted else "Sound on"
	Look.button_pic(sound_btn, "icon_mute" if Game.muted else "icon_sound")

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

## Comparing the ways the barn says there's a tool you can buy: the next one
func _next_sign() -> void:
	Game.shed_sign = Game.SHED_SIGNS[(Game.SHED_SIGNS.find(Game.shed_sign) + 1) % Game.SHED_SIGNS.size()]
	_show_sign()
	Sfx.play("click")
	get_tree().current_scene.hud.retell()

func _show_sign() -> void:
	sign_btn.text = "Tool sign: " + {"banner": "card at the top", "tag": "card by the button", "glow": "glowing button", "dot": "red dot (old)"}[Game.shed_sign]

func _ask_leave() -> void:
	Sfx.play("click")
	main_btns.visible = false
	confirm_btns.visible = true
	leave_btn.grab_focus()
