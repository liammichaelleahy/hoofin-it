extends Node
## Main: the frame the whole game runs in.
## - $World holds whichever scene is on (barn, kitchen, ending...). Switch with Game.goto("kitchen").
## - $UI holds the screens drawn on top (HUD, cards, menus) at full sharpness.
## - The 3D is drawn at a low resolution (at most 520 lines tall) and scaled up smoothly, which
##   gives the soft, chunky PS2 look the demo has. The text and buttons stay crisp.
##
## Owned by the front-end agent: it replaces the placeholder HUD below with the real one and
## starts the game at the intro and title screen.

const LOW_RES_HEIGHT := 520.0

@onready var world: Node = $World
@onready var info: Label = $UI/PlaceholderHUD

func _ready() -> void:
	Game.goto_requested.connect(_goto)
	get_viewport().size_changed.connect(_rescale)
	_rescale()
	# placeholder HUD: just shows what the game is saying, until the real HUD exists
	Game.meter.connect(func(label, title, frac): _show("%s — %s %d%%" % [label, title, int(frac * 100)]))
	Game.said.connect(func(key): _show("Hollis: " + str(Game.LINES.get(key, key))))
	Game.float_text.connect(func(text, _pos, _kind): _show(text))
	_goto(_start_scene())

## The scene to start on. Testing: run with  -- --scene=kitchen
func _start_scene() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="): return a.trim_prefix("--scene=")
	return "barn"

func _rescale() -> void:
	var h := float(DisplayServer.window_get_size().y)
	get_viewport().scaling_3d_scale = minf(1.0, LOW_RES_HEIGHT / maxf(1.0, h))

func _goto(name: String) -> void:
	for c in world.get_children(): c.queue_free()
	var packed: PackedScene = load("res://scenes/%s.tscn" % name)
	if packed == null:
		push_error("No scene called " + name)
		return
	world.add_child(packed.instantiate())

func _show(text: String) -> void:
	info.text = text
