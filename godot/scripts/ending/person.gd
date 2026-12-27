extends Node3D
## A person in the shop (the kid, mom and dad on opening day): what the ending asks of them. Their
## shapes and paint are made in Blender (blender/family_people/build.py), and person_painted.gd moves the parts.
##
##   var kid = PersonScript.new()
##   kid.build("kid")          # or "mom", "dad"
##
## Feet stand at y = 0; the person faces +z.
## Liam picked these people on Dec 26, halfway between the cartoon ones and a more natural version. The other
## looks (A to E) are in the git history before that.

const Painted = preload("res://scripts/ending/person_painted.gd")

var painted: Painted      # the model, and the code that moves it
var pose_name := "stand"  # "stand", "ask" (a hand out for the cone) or "hold" (the cone up by the face)
var pose_k := 1.0         # how far into that pose, 0..1

var arms := []            # the two shoulder joints (each has meta "hand" and "elbow")
var legs := []            # the two thigh joints
var head: Node3D
var head_top := 0.0       # height of the top of the head
var base := 0.0           # extra height (for hopping)
var floor_y := 0.0        # how high the thing under their feet is (the kid's step stool)
var walk := 0.0           # walking speed (0 = standing)
var blink_t := 0.0
var blinking := false
var mood := "open"


func build(who: String) -> void:
	rotation_order = EULER_ORDER_XYZ
	painted = Painted.new()
	painted.build(self, who)
	blink_t = randf_range(1, 4)

## Change the face: "open", "blink" or "grin"
func set_mood(m: String) -> void:
	mood = m
	painted.set_face(m)

## Take up a pose, k of the way (0..1). "ask" follows "stand", and "hold" follows "ask"
## (person_painted.gd reads these every frame)
func strike(name: String, k := 1.0) -> void:
	pose_name = name
	pose_k = k

## Close the left hand round the cone (k from 0 = open to 1 = a fist)
func grip(k: float) -> void:
	painted.close_fist(k)

## Where the middle of the cone goes while the left hand holds it, and how big the cone is drawn
func cone_spot() -> Vector3:
	return painted.grip_at()

func cone_size() -> float:
	return 1.5

## The hand at the end of arm i (0 = their right, 1 = their left)
func hand(i: int) -> Node3D:
	return arms[i].get_meta("hand")

## Walking, breathing, looking about and blinking, every frame (demo: updateShop + blinkPeople)
func animate(dt: float) -> void:
	if not visible: return
	painted.animate(dt)
	_blink(dt)

func _blink(dt: float) -> void:
	if mood == "grin": return
	blink_t -= dt
	if blink_t <= 0 and not blinking:
		painted.set_face("blink")
		blink_t = 0.12; blinking = true
	elif blink_t <= 0 and blinking:
		painted.set_face("open")
		blinking = false; blink_t = randf_range(2, 5)
