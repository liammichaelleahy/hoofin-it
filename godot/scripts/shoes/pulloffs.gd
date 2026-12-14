extends RefCounted
## Shoe pull-offs: the farrier's long-handled pincers for pulling an old shoe (version B of the
## shoe-off, shoe_off.gd). Built from simple parts, like the code-built nippers in tools.gd, but
## with blunt, rounded jaws that close on a nail head instead of a cutting edge, longer arms for
## leverage, and black grips (the nippers' are red), so the two read as different tools.
## The jaw tips meet at the origin (under the mouse), and it's held in the pose every tool shares
## (kit.gd TOOL_DIR: the handles lie down and to the right, the jaws open across the screen).
##   const Pulloffs := preload("res://scripts/shoes/pulloffs.gd")
##   var po := Pulloffs.make()   # add it to the camera
##   po.set_meta("want", Pulloffs.SHUT)   # then call Pulloffs.anim(po, dt) every frame

const Kit := preload("res://scripts/shoes/kit.gd")

## How far the jaws stand open (radians each half turns about the pivot)
const REST := 0.12      # just hanging in your hand
const OPEN := 0.3       # wide, over something you can grab
const SHUT := -0.015    # clamped on a nail head or the shoe

static func make() -> Node3D:
	var root := Node3D.new()
	var frame := Node3D.new()
	# handles along the shared tool direction, with the jaws opening flat across the screen so you
	# see the pincer bite (only a slight roll about the handles, for a bit of depth)
	frame.quaternion = Quaternion(Vector3.UP, Kit.TOOL_DIR.normalized()) * Quaternion(Vector3.UP, 0.35)
	root.add_child(frame)
	var steel := Kit.steel(Color("9aa1a8"), 0.38)          # a darker, well-used steel
	var bite := Kit.steel(Color("e2e6ea"), 0.25)           # the worn, shiny jaw faces
	var grip := Kit.mat(Color("232120"), 0.7)              # black dipped grips
	var halves := []
	for sign in [1.0, -1.0]:
		var g := Node3D.new()
		g.position = Vector3(0, 0.064, 0)                  # the pivot, above the jaws
		frame.add_child(g)
		# the jaw bows outward from the pivot, then hooks back in so the tips meet: a rounded pincer,
		# like a beak, wide enough to read from across the barn
		Kit.box(g, Vector3(0.022, 0.04, 0.02), steel, Vector3(sign * 0.017, -0.02, 0), Vector3(0, 0, sign * 0.45))
		Kit.box(g, Vector3(0.02, 0.032, 0.021), steel, Vector3(sign * 0.016, -0.047, 0), Vector3(0, 0, -sign * 0.55))
		Kit.box(g, Vector3(0.013, 0.014, 0.022), bite, Vector3(sign * 0.007, -0.06, 0), Vector3(0, 0, -sign * 0.9))   # the bite
		# a long, stout arm (leverage) and its grip, splaying apart toward your hand
		Kit.box(g, Vector3(0.016, 0.2, 0.012), steel, Vector3(sign * 0.026, 0.1, 0), Vector3(0, 0, -sign * 0.15))
		var hand := Node3D.new()
		hand.position = Vector3(sign * 0.052, 0.27, 0); hand.rotation = Vector3(0, 0, -sign * 0.15)
		g.add_child(hand)
		Kit.cyl(hand, 0.014, 0.016, 0.15, 8, grip)
		Kit.ball(hand, 0.015, grip, Vector3(0, 0.075, 0))
		halves.append(g)
	# the pivot bolt, a chunky boss with a bright rivet head
	Kit.cyl(frame, 0.017, 0.017, 0.028, 10, Kit.steel(Color("7d848c"), 0.4), Vector3(0, 0.064, 0), Vector3(PI / 2, 0, 0))
	Kit.cyl(frame, 0.007, 0.007, 0.032, 8, Kit.steel(Color("d6dade"), 0.25), Vector3(0, 0.064, 0), Vector3(PI / 2, 0, 0))
	root.set_meta("a", halves[0]); root.set_meta("b", halves[1])
	root.set_meta("want", REST)
	root.visible = false
	Kit.as_hand_tool(root)
	return root

## The jaws swing toward "want": they snap shut fast (a bite) and open more slowly
static func anim(po: Node3D, dt: float) -> void:
	var a: Node3D = po.get_meta("a"); var b: Node3D = po.get_meta("b")
	var want: float = po.get_meta("want")
	var rate := 40.0 if want < a.rotation.z else 12.0
	a.rotation.z += (want - a.rotation.z) * minf(1.0, dt * rate)
	b.rotation.z = -a.rotation.z
