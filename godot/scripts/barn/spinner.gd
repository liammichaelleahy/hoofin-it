extends Node
## Spins its parent (a Blender part, like the grinder's disc) about the parent's own Z axis.
## Picks.gd adds one under any part a pick version names in "spin".

var speed := 40.0     # radians a second: a blur, not a real 10,000 rpm


func _process(delta: float) -> void:
	var p := get_parent() as Node3D
	if p and p.is_visible_in_tree():
		p.rotate_object_local(Vector3(0, 0, 1), speed * delta)
