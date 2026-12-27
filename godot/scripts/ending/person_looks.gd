extends RefCounted
## Who the family looks at, and a picture sheet of them. ending.gd calls in here.
##
##   -- --scene=ending --people-shots      pictures of the family from a few angles, then quits
##                                         (user://people_shot_<view>.png)

## Tell the family about each other (mom's hand goes on the kid's shoulder) and what to look at
static func introduce(e: Node) -> void:
	e.mom.painted.friend = e.kid.painted

static func glance(e: Node) -> void:
	if e.kid == null: return
	var you: Vector3 = e.cam.global_position
	var face: Vector3 = e.kid.global_position + Vector3(0, 1.0, 0)
	var s := Time.get_ticks_msec() * 0.001
	e.kid.painted.look_at = you
	if e.state == "served": e.kid.painted.look_at = e.cone.global_position if e.kid.pose_name != "hold" or fposmod(s, 5.0) < 2.4 else you
	elif e.state == "shopOrder" and fposmod(s, 4.0) < 1.8: e.kid.painted.look_at = e.tub.global_position      # that one!
	# the grown-ups look at you, and down at the kid now and then
	e.mom.painted.look_at = face if fposmod(s, 9.0) < 3.0 or (e.state == "served" and fposmod(s, 6.0) < 3.0) else you
	e.dad.painted.look_at = face if fposmod(s + 4.0, 11.0) < 2.6 else you
	# everyone looks when you ring something
	if e.toys.look_here != null:
		for p in [e.kid, e.mom, e.dad]: p.painted.look_at = e.toys.look_here


# ---------- the picture sheet ----------

static func _shot(e: Node, name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = e.get_viewport().get_texture().get_image()
	var path := "user://people_shot_%s.png" % name
	img.save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))

static func _view(e: Node, pos: Vector3, look_at: Vector3) -> void:
	e.cur_pos = pos; e.cur_look = look_at
	e.cam_pos = pos; e.cam_look = look_at
	e._place_cam()

## From the counter, close up and from the side, with the kid grinning in one
static func shots(e: Node) -> void:
	e.state = "shots"
	e.ui.clear_bubbles()
	for s in e.spots:
		s[0].visible = true
		s[0].position = s[1]
		s[0].walk = 0
	e.kid.floor_y = e.STEP
	if e.painter.busy(): await e.painter.flushed
	await e.get_tree().process_frame
	e._counter_cam()
	_view(e, e.cam_pos, e.cam_look)
	await _shot(e, "1_counter")
	_view(e, Vector3(0.25, 1.35, 0.75), Vector3(0.25, 1.15, -1.0))
	await _shot(e, "2_family")
	var kh: Vector3 = e.kid.to_global(Vector3(0, e.kid.head_top - 0.25, 0))
	_view(e, kh + Vector3(0.0, 0.05, 0.75), kh - Vector3(0, 0.08, 0))
	await _shot(e, "3_kid")
	e.kid.set_mood("grin"); e.mom.set_mood("grin"); e.dad.set_mood("grin")
	await _shot(e, "4_grin")
	e.kid.set_mood("open"); e.mom.set_mood("open"); e.dad.set_mood("open")
	var mh: Vector3 = e.mom.to_global(Vector3(0, e.mom.head_top - 0.2, 0))
	_view(e, mh + Vector3(0.15, 0.0, 0.7), mh - Vector3(0, 0.05, 0))
	await _shot(e, "5_mom")
	var dh: Vector3 = e.dad.to_global(Vector3(0, e.dad.head_top - 0.2, 0))
	_view(e, dh + Vector3(-0.15, 0.0, 0.7), dh - Vector3(0, 0.05, 0))
	await _shot(e, "6_dad")
	# whole bodies from the side of the shop (the counter hides their legs from behind it)
	_view(e, Vector3(2.7, 1.1, -0.2), Vector3(0.2, 0.8, -1.0))
	await _shot(e, "7_side")
	_view(e, Vector3(1.9, 1.35, -2.25), Vector3(0.1, 0.85, -0.9))
	await _shot(e, "8_back")
	# mid-stride, from the side (the feet should stay on the floor)
	e.kid.position.z -= 0.45                  # (off the step stool)
	for s in e.spots:
		s[0].floor_y = 0.0
		s[0].walk = 3
		s[0].animate(0.0)
	_view(e, Vector3(2.7, 1.1, -0.2), Vector3(0.2, 0.8, -1.0))
	await _shot(e, "9_walk")
	e.kid.position.z += 0.45
	for s in e.spots:
		s[0].walk = 0
		s[0].floor_y = e.STEP if s[0] == e.kid else 0.0
		s[0].animate(0.0)
	e.get_tree().quit()
