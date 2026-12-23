extends RefCounted
## Shoe pull-offs: the farrier's long-handled pincers for pulling an old shoe (version B of the
## shoe-off, shoe_off.gd). A Blender model (blender/pulloffs/build.py) with blunt, rounded jaws that
## close on a nail head instead of a cutting edge, long arms for leverage, and black grips (the
## nippers' are red), so the two read as different tools.
## The jaw tips meet at the origin (under the mouse), and it's held in the pose every tool shares
## (kit.gd posed(): the handles lie down and to the right, the jaws open across the screen).
##   const Pulloffs := preload("res://scripts/shoes/pulloffs.gd")
##   var po := Pulloffs.make()   # add it to the camera
##   po.set_meta("want", Pulloffs.SHUT)   # then call Pulloffs.anim(po, dt) every frame

const Kit := preload("res://scripts/shoes/kit.gd")

## How far the jaws stand open (radians each half turns about the pivot)
const REST := 0.12      # just hanging in your hand
const OPEN := 0.3       # wide, over something you can grab
const SHUT := -0.015    # clamped on a nail head or the shoe
const SCALE := 1.25     # its size in your hand

static func make() -> Node3D:
	var root := Node3D.new()
	var m: Node3D = load("res://models/pulloffs.glb").instantiate()
	m.basis = Kit.posed("y", SCALE)
	root.add_child(m)
	root.set_meta("a", m.find_child("half_a", true, false)); root.set_meta("b", m.find_child("half_b", true, false))
	root.set_meta("want", REST)
	root.visible = false
	Kit.as_hand_tool(root)
	return root

## The jaws swing toward "want": they snap shut fast (a bite) and open more slowly. The bolt they turn about is each
## half's own Y
static func anim(po: Node3D, dt: float) -> void:
	var a: Node3D = po.get_meta("a"); var b: Node3D = po.get_meta("b")
	var want: float = po.get_meta("want")
	var rate := 40.0 if want < a.rotation.y else 12.0
	a.rotation.y += (want - a.rotation.y) * minf(1.0, dt * rate)
	b.rotation.y = -a.rotation.y
