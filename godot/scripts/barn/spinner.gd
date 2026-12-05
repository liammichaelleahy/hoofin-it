extends Node
## Spins its parent (a Blender part, like the grinder's disc) about the parent's own Z axis.
## Picks.gd adds one under any part a pick version names in "spin".
## It's a motor (Liam, Dec 4): it rests until on is set (barn.gd, while you hold the button), then
## spins up fast, buzzes and shakes the tool in your hand; let go and it winds down slowly. The buzz
## is the electric trimmer's hum (trim.gd), pitched down, until a recording is picked.

const Trim := preload("res://scripts/phases/trim.gd")

const TOP_SPEED := 60.0   # radians a second: a blur, not a real 10,000 rpm (the electric trimmer's)
const SPIN_UP := 8.0      # how quickly it gets there (the trimmer's)
const WIND_DOWN := 2.0
const PITCH := 0.75       # the trimmer's hum, pitched down
const SHAKE := 0.006      # how far the tool jitters in the hand while running (model units)

var on := false
var speed := 0.0
var shake_node: Node3D    # the model that shakes (picks.gd sets it)
var hum: AudioStreamPlayer
var hum_on := false
var hum_tween: Tween


func _process(delta: float) -> void:
	var p := get_parent() as Node3D
	if p == null: return
	var running := on and p.is_visible_in_tree()
	speed += ((TOP_SPEED if running else 0.0) - speed) * minf(1.0, delta * (SPIN_UP if running else WIND_DOWN))
	if speed > 0.01: p.rotate_object_local(Vector3(0, 0, 1), speed * delta)
	if shake_node:
		var j := SHAKE * speed / TOP_SPEED if running else 0.0
		shake_node.position = Vector3(randf_range(-j, j), randf_range(-j, j), 0)
	_set_hum(running)

## Fade the buzz in (0.12 s) or out (0.15 s), like the electric trimmer's
func _set_hum(want: bool) -> void:
	if Game.muted: want = false
	if want == hum_on: return
	if want and hum == null:
		if Trim._hum_stream == null: return       # the trimmer makes it when the barn opens
		hum = AudioStreamPlayer.new()
		hum.stream = Trim._hum_stream
		hum.pitch_scale = PITCH
		hum.bus = &"Master"                       # dry, like the trimmer (Liam, Dec 1)
		add_child(hum)
	if hum == null: return
	hum_on = want
	if hum_tween: hum_tween.kill()
	hum_tween = create_tween()
	if want:
		hum.volume_db = -80.0
		hum.play()
		hum_tween.tween_property(hum, "volume_db", Trim._hum_db, 0.12)
	else:
		hum_tween.tween_property(hum, "volume_db", -80.0, 0.15)
		hum_tween.tween_callback(hum.stop)

func _exit_tree() -> void:
	if hum: hum.stop()
