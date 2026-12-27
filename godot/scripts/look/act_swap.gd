extends Node
## Keeps a hand tool's model matched to the act you're in: act 1's farm tools, act 2's field tools and
## act 3's bronze, silver and gold ones. It sits under the tool's root node and, when the act changes,
## calls build(act) again, which throws the old model away and puts the new act's in.
##   ActSwap.add(root, func(act): ...)      # builds once straight away, then again on every new act

var act := 0
var build: Callable

static func add(root: Node3D, how: Callable) -> void:
	var s: Node = load("res://scripts/look/act_swap.gd").new()
	s.name = "ActSwap"
	s.build = how
	root.add_child(s)
	s.refresh()

func refresh() -> void:
	act = Game.act()
	build.call(act)

func _process(_dt: float) -> void:
	if Game.act() != act: refresh()
