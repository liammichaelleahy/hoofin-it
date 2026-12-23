extends RefCounted
## Bits of mud that fly off, the clod that builds up on the pick, and the stones wedged in a hoof:
## painted in Blender (blender/finds/build.py). The clods are painted in neutral greys and tinted with
## the colour of whatever mud they're made of.

const Pix := preload("res://scripts/look/pix.gd")
const PATH := "res://models/finds_clods.glb"
const CRUMB := 0.021       # a clod is 0.6 units across its middle as built: this makes a crumb of it
const CHUNK := 1.5         # ... and this the clod on the pick

static var _meshes := {"clod": [], "stone": []}
static var _tex: Texture2D
static var _cm := 0.0

static func _load() -> void:
	if _tex: return
	var all: Node3D = load(PATH).instantiate()
	for mi in all.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(mi.name).split("_")[0]].append(mi.mesh)
		var m: StandardMaterial3D = mi.mesh.surface_get_material(0)
		_tex = m.albedo_texture
		_cm = float(m.resource_name.trim_prefix("painted_").replace("_", "."))
	all.free()

static func clod() -> Mesh:
	_load()
	return _meshes.clod.pick_random()

## Mud of this colour. on_top: for the clod on the pick, drawn over the hoof like the tools
static func mud(c: Color, on_top := false, glow := Color(0, 0, 0)) -> ShaderMaterial:
	_load()
	return Pix.mat(_tex, 44, {"tint": Color(c.r * 1.3, c.g * 1.3, c.b * 1.3), "on_top": on_top, "glow": glow, "rough": 0.85, "levels": 13.0})

static func stone() -> MeshInstance3D:
	_load()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.stone.pick_random()
	mi.rotation = Vector3(0, 0, randf() * TAU)
	Pix.paint_model(mi, 2.2, {"tint": Color(0.62, 0.60, 0.62)})
	return mi
