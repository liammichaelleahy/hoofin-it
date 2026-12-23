extends Node3D
## A turntable for checking a model with the game's own painted-pixel shader. Run (a window opens briefly):
##   Godot --path godot res://scenes/viewer.tscn -- file=/abs/or/res/path.glb out=/abs/out.png per_cm=5
## Six views on one sheet: front-left, side, back-right, top, close-up low, and the side smooth (no pixels).
## Reads the .glb straight from disk, so nothing has to be imported first. Optional: tint=#hex, zoom=1.2

const Pix := preload("res://scripts/look/pix.gd")

func _ready() -> void:
	var o := {"per_cm": "5", "zoom": "1.0", "tint": "#ffffff"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2: o[kv[0]] = kv[1]
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(o.file), st)
	if err != OK:
		push_error("can't read " + o.file); get_tree().quit(1); return
	var model: Node3D = doc.generate_scene(st)
	for mi in model.find_children("*", "MeshInstance3D", true, false):        # give the picture mipmaps, like an import
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.albedo_texture:
				var img := m.albedo_texture.get_image(); img.generate_mipmaps()
				m.albedo_texture = ImageTexture.create_from_image(img)
	Pix.paint_model(model, float(o.per_cm), {"tint": Color(o.tint)})
	var box := AABB(); var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY; var n: Node = mi
		while n is Node3D: t = n.transform * t; n = n.get_parent()
		var b: AABB = t * mi.get_aabb()
		box = b if first else box.merge(b); first = false
	var views := [Vector3(-1, 0.6, 1), Vector3(1, 0, 0), Vector3(1, 0.5, -1), Vector3(0.001, 1, 0), Vector3(0.7, -0.35, 1), Vector3(-1, 0, 0)]
	var size := Vector2i(640, 520)
	var world := World3D.new()
	var shots := []
	var r := box.size.length() * 0.5
	for i in views.size():
		var vp := SubViewport.new()
		vp.size = size; vp.world_3d = world; vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		if i == 0:
			vp.add_child(model)
			var we := WorldEnvironment.new(); we.environment = Environment.new()
			we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color("6b7a86")
			we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			we.environment.ambient_light_color = Color("dfe3f2"); we.environment.ambient_light_energy = 0.55
			vp.add_child(we)
			var sun := DirectionalLight3D.new(); sun.light_energy = 0.9; sun.light_color = Color("fff0d4"); vp.add_child(sun)
			sun.look_at_from_position(Vector3(-1.9, 2.6, 1.9), Vector3.ZERO)
		var cam := Camera3D.new(); cam.fov = 28.0; cam.near = r * 0.05; cam.far = r * 40.0
		vp.add_child(cam)
		var d: Vector3 = views[i].normalized() * r / tan(deg_to_rad(14.0)) / float(o.zoom) * (0.55 if i == 4 else 0.95)
		cam.look_at_from_position(box.get_center() + d, box.get_center(), Vector3.UP if absf(views[i].normalized().y) < 0.95 else Vector3.LEFT)
		shots.append(vp)
	for f in 12: await get_tree().process_frame
	var sheet := Image.create(size.x * 3, size.y * 2, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		if i == 5:
			RenderingServer.global_shader_parameter_set("pix_mode", 0.0)
			for f in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im: Image = shots[i].get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, size), Vector2i(i % 3 * size.x, i / 3 * size.y))
	sheet.save_png(o.out)
	print("VIEW ", o.out)
	get_tree().quit()
