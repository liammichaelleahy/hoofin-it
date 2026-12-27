extends Node3D
## What holds the hoof up in the barn: a cast-iron stand (Liam, Dec 26: "good and final"). The farrier's
## legs, the modern stand, the blacksmith's tripod and the floating hoof it was picked over are in the
## git history (before Dec 27), and the legs' Blender files are still in blender/farrier_legs/.
##
## Everything is built in the hoof's own space (x across, +y toward the toe, which is the bottom of
## the screen, +z out of the sole toward you), and this node follows the hoof's place but not its
## size: only the cradle grows with the hoof. Nothing here touches the hoof itself, and it all sits
## behind the sole, so it never covers what you're working on.
## Self-test: --headless ... -- --full --legs-check

const STAND_GLB := "res://models/hoof_stand.glb"
const Pix := preload("res://scripts/look/pix.gd")
const GLB_SCALE := 6.25        # the models are in metres at real size; 1 hoof unit is 16 cm
const STAND_HW := 0.389        # the half width the cradle was built to hold (the horse's hoof, wall included)
const REST_ROT := Vector3(0.22, -0.12, PI)  # how barn.gd turns the hoof (hoof.gd TURN puts the heels up)
const FLOOR_Y := -1.05                      # the barn floor's height (barn_set.gd _room)
const SOLE_Z := 0.276                       # how far the sole sits out from the back of the wall (hoof.gd z0)

var barn: Node3D
var built_for := []           # [hoof size, cloven] the parts were last built for
var parts: Node3D
var hw := 0.4                 # the hoof's half width, wall included, at this animal's size (_measure)
var toe := 0.4                # how far its toe (or toes) reach from the middle


func _ready() -> void:
	barn = get_parent().get_parent()
	if "--legs-check" in OS.get_cmdline_user_args(): _legs_check.call_deferred()

## Every frame: follow the hoof as it swings away and back between hooves (but not its gentle
## sway, so the stand stays upright), and rebuild if the animal's size changed
func _process(_dt: float) -> void:
	var hoof: Node3D = barn.hoof
	if [hoof.scale.x, hoof.cloven] != built_for: _rebuild()
	transform = Transform3D(Basis.from_euler(REST_ROT, EULER_ORDER_XYZ), hoof.position)

func _rebuild() -> void:
	var s: float = barn.hoof.scale.x
	built_for = [s, barn.hoof.cloven]
	_measure(s)
	if parts: parts.queue_free()
	parts = Node3D.new()
	parts.name = "Parts"
	add_child(parts)
	_build_stand_painted(s)


## How wide the hoof is and how far its toe reaches, from its real outline (one claw or two),
## so the cradle fits the goat's little claws and the moose's big splayed ones alike
func _measure(s: float) -> void:
	var hoof: Node3D = barn.hoof
	hw = 0.0; toe = 0.0
	for claw in hoof.claws:
		for p in hoof.outline(claw.outer, 6):
			var q: Vector2 = hoof.T(p.x, p.y)
			hw = maxf(hw, absf(q.x)); toe = maxf(toe, q.y)
	hw = (hw + 0.008) * s; toe = (toe + 0.008) * s       # the wall's rounded edge bulges out a touch


# ---------- the painted cast-iron stand ----------

## blender/hoof_stand/, after Liam's photo of a Clydesdale's hoof on one (clyde_held_up_shod.png): a steel
## cradle with leather grips, sized to the hoof, on a post that slides in a worn green column. The column
## stands straight down from the cradle to its foot on the floor
func _build_stand_painted(s: float) -> void:
	if not ResourceLoader.exists(STAND_GLB): return
	var n: Node3D = load(STAND_GLB).instantiate()
	n.name = "HoofStand"
	parts.add_child(n)
	Pix.paint_model(n, 9.0, {"rough": 0.7, "spec": 0.4})
	var cm := 1.0 / 16.0
	var turn := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)).scaled(Vector3.ONE * GLB_SCALE)
	var k := Vector3(hw / STAND_HW, maxf(hw / STAND_HW, toe / 0.395), s)      # the cradle grows with the hoof
	var cradle := n.find_child("cradle", true, false) as Node3D
	cradle.transform = Transform3D(Basis.from_scale(k) * turn, Vector3.ZERO)
	var down := basis_inv() * Vector3.DOWN
	var joint := Vector3(0, 9.6 * k.y, 1.8 * k.z) * cm
	var x := down.cross(Vector3.BACK).normalized()
	var up_right := Basis(x, down, x.cross(down))           # the column's own +Y runs down to the floor
	(n.find_child("column", true, false) as Node3D).transform = Transform3D(up_right * turn, joint)
	(n.find_child("foot", true, false) as Node3D).transform = Transform3D(up_right * turn, _to_floor(joint))


# ---------- helpers ----------

## The hoof-space-to-world turn, undone: for directions like straight down
func basis_inv() -> Basis:
	return Basis.from_euler(REST_ROT, EULER_ORDER_XYZ).inverse()

## Straight down from p (hoof space) to the barn floor
func _to_floor(p: Vector3) -> Vector3:
	var b := Basis.from_euler(REST_ROT, EULER_ORDER_XYZ)
	var drop: float = (b * p).y - FLOOR_Y
	return p + basis_inv() * Vector3.DOWN * drop

# ---------- self-test ----------

## Run with:  Godot --headless --path godot -- --full --legs-check   (no window needed)
## Every animal on the stand: checks no part of it comes out in front of the sole inside the hoof's
## outline, where it would cover the work
func _legs_check() -> void:
	await get_tree().create_timer(0.5).timeout
	var fails := 0
	var checked := 0
	for a in Game.ANIMALS:
		Game.horse = Game.animal_index(a.id)
		barn.hoof.set_horse()
		_rebuild()
		var s: float = barn.hoof.scale.x
		for mi in parts.find_children("*", "MeshInstance3D", true, false):
			var to_hoof: Transform3D = parts.global_transform.affine_inverse() * mi.global_transform
			for surf in mi.mesh.get_surface_count():
				for v in mi.mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]:
					var q: Vector3 = to_hoof * v
					checked += 1
					if q.z > SOLE_Z * s + 0.005 and absf(q.x) < hw - 0.02 and absf(q.y) < toe - 0.02:
						fails += 1
						if fails < 10: print("FAIL %s: %s covers the sole at %s" % [a.id, mi.name, q])
	print("LEGS CHECK: %d points checked, %d failed" % [checked, fails])
	get_tree().quit()
