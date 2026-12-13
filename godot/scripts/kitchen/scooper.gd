extends Node
## Scooper: the spoon in your hand and the ball of ice on it. Used by the kitchen (eating the
## pint) and the ending (scooping a cone). Ported from the demo's buildSpoon, handleScoop,
## startScoop, scoopTo and the start of endScoop.
##
## The scene tells it where the mouse is (move) and when the button comes up (finish). When a
## spoonful is done it emits `scooped`, and the scene decides what happens to it (eat it, or put it
## on a cone).

## The colour a spoonful takes when it digs through a mix-in
const BALL := {"dough": Color("e8c28c"), "marsh": Color("f8efe8"), "mallow": Color("f8efe8"), "honey": Color("f0c868"),
	"brittle": Color("eec27a"), "toffee": Color("d89a5a"), "brownie": Color("9a6a48")}

signal scooped       # a spoonful came out (ball is showing, sized to what was dug)

const Geo = preload("res://scripts/kitchen/geo.gd")

var cam: Camera3D
var ice                          # ice.gd node
var spoon: Node3D
var ball: MeshInstance3D         # the ice on the spoon
var ball_mat: StandardMaterial3D
var enabled := false             # true while digging is allowed (state "scoop")

## Make the spoon and the ball; both ride along with the camera
func setup(camera: Camera3D, ice_node) -> void:
	cam = camera
	ice = ice_node
	spoon = _build_spoon()
	spoon.scale = Vector3.ONE * 0.7
	spoon.visible = false
	cam.add_child(spoon)
	ball_mat = Geo.lam(Color("f7e4b6"))
	ball = Geo.mesh(Geo.sphere(1, 12, 9), ball_mat)
	ball.visible = false
	cam.add_child(ball)

## A steel spoon: a shallow bowl and a thin handle pointing back toward you (demo: buildSpoon)
func _build_spoon() -> Node3D:
	var g := Geo.group()
	var steel := Geo.phong(Color("b8bec6"), 90)
	steel.metallic = 0.6
	var dir := Vector3(0.5, -0.5, 0.7).normalized()
	var bowl := Geo.mesh(Geo.sphere(0.03, 12, 8), steel)
	bowl.scale = Vector3(0.8, 1.15, 0.3)
	bowl.quaternion = Quaternion(Vector3.UP, Vector3(dir.x, dir.y, 0).normalized())
	g.add_child(bowl)
	var handle := Geo.mesh(Geo.cyl(0.006, 0.008, 0.18, 6), steel)
	handle.quaternion = Quaternion(Vector3.UP, dir)
	handle.position = dir * 0.12
	g.add_child(handle)
	return g

## The mouse moved (or was pressed: start = true) at screen spot pos (demo: handleScoop)
func move(pos: Vector2, start: bool, down: bool) -> void:
	var lp = ice.hit_local(cam.project_ray_origin(pos), cam.project_ray_normal(pos))
	if lp == null:
		if not ice.active: spoon.visible = false
		return
	spoon.visible = true
	# the spoon sits just in front of the spot it touches (demo: placeTool)
	var world: Vector3 = ice.global_transform * lp
	var local: Vector3 = cam.global_transform.affine_inverse() * world
	local.z += 0.025
	spoon.position = local
	if ice.active and ball.visible:
		ball.position = spoon.position + Vector3(0, 0, ball.scale.x * 0.4)
	if not enabled: return
	if start:
		_start(lp)
		return
	if ice.active and down:
		_dig(lp.x, lp.z)

func _start(lp: Vector3) -> void:
	ice.start_scoop(lp)
	ball_mat.albedo_color = Color("f7e4b6")
	Game.hint.emit("")
	_dig(lp.x, lp.z)

func _dig(x: float, z: float) -> void:
	var res: Dictionary = ice.scoop_to(x, z)
	if res.removed <= 0: return
	Sfx.play("k_scoop", 1.0, 1.0, false, 0.0, 0.07)
	var br: float = ice.ball_radius()
	ball.visible = true
	ball.scale = Vector3(br, br * 0.9, br)
	ball.position = spoon.position + Vector3(0, 0, br * 0.4)
	# mix-ins you dig through: a crunch (or a squish for marshmallow) and the ball takes their colour
	for kind in res.found:
		Sfx.play("k_squish" if kind in ice.SOFT else "k_crunch")
		ball_mat.albedo_color = BALL.get(kind, Color("f0c868"))
	if ice.scoop_vol >= ice.SCOOP_CAP: finish()

## The button came up, or the spoon is full (demo: endScoop's first lines)
func finish() -> void:
	if not ice.active: return
	ice.active = false
	if ice.scoop_vol < 0.00008:
		ball.visible = false
		return
	scooped.emit()

func hide_all() -> void:
	spoon.visible = false
	ball.visible = false
	if ice: ice.active = false
