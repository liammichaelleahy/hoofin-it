extends Node3D
## Takes a clean picture of every tool and find in the game, for the Tool shed's rows and the popups.
## tools/art/item_sprites.py runs this, then shrinks the pictures into pixel sprites (ui/art/item_*.png).
##   Godot --path godot res://scenes/sprite_shoot.tscn -- out=/abs/folder

const Pix := preload("res://scripts/look/pix.gd")
const Kit := preload("res://scripts/shoes/kit.gd")
const Finds := preload("res://scripts/barn/finds.gd")
const Full := preload("res://scripts/data/full.gd")

# each tool: the model and the side of it to show (see kit.gd posed())
const TOOLS := {
	"hoof_pick_wood": "x", "loop_knife": "y", "hoof_knife": "x", "hoof_grinder": "-y",
	"trail_pick": "x", "ice_chisel": "y", "mud_scraper": "y", "steam_plow": "y",
	"bronze_pick": "x", "silver_pick": "x", "golden_scraper": "y", "trident": "y",
	"nippers": "y", "hoof_rasp": "y", "electric_trimmer": "y",
	"field_nippers": "y", "draw_rasp": "y", "angle_grinder": "y",
	"bronze_shears": "y", "silver_rasp": "y", "lightning_trimmer": "y",
	"rounding_hammer": "x", "driving_hammer": "x", "power_nailer": "x",
	"iron_hammer": "x", "sledge": "x", "steam_nailer": "x", "twin_nailer": "x",
	"bronze_hammer": "x", "silver_hammer": "x", "hephaestus_hammer": "x"}
const PX := 512

var vp: SubViewport
var cam: Camera3D

func _ready() -> void:
	var out := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.trim_prefix("out=")
	Pix.set_smooth(true)                      # smooth: the shrinking makes the pixels
	vp = SubViewport.new()
	vp.size = Vector2i(PX, PX); vp.transparent_bg = true; vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var we := WorldEnvironment.new(); we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("e6e2f4"); we.environment.ambient_light_energy = 0.75
	vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_energy = 1.15; sun.light_color = Color("fff0d4")
	vp.add_child(sun); sun.look_at_from_position(Vector3(-2.0, 2.4, 2.6), Vector3.ZERO)
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.near = 0.01; cam.far = 100.0
	vp.add_child(cam)
	for n in TOOLS:
		var m := Pix.model("res://models/%s.glb" % n, 8.0)
		m.basis = Kit.posed(TOOLS[n], 1.0)
		await _shoot(m, out + "/tool_" + n + ".png")
	for k in Full.FINDS:
		await _shoot(Finds.make_mesh(k), out + "/find_" + k + ".png", Vector3(0.35, 0.3, 1.0))
	print("SPRITES DONE")
	get_tree().quit()

func _shoot(m: Node3D, path: String, from := Vector3(0, 0, 1)) -> void:
	vp.add_child(m)
	# frame it by its own points, seen from the camera
	cam.look_at_from_position(from.normalized() * 10.0, Vector3.ZERO)
	var inv := cam.global_transform.affine_inverse()
	var lo := Vector2.INF; var hi := -Vector2.INF
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			for p in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var q: Vector3 = inv * (mi.global_transform * p)
				lo = lo.min(Vector2(q.x, q.y)); hi = hi.max(Vector2(q.x, q.y))
	cam.size = maxf(hi.x - lo.x, hi.y - lo.y) * 1.02
	cam.global_position += cam.global_basis * Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, 0)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(path)
	m.free()
