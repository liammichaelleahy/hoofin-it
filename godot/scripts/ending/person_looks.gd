extends RefCounted
## Switching the ending's people between looks A, B, C and D (person.gd, person_lowpoly.gd, person_painted.gd), and a
## picture sheet to compare them. ending.gd calls in here with a few one-line hooks.
##
##   -- --people=f        start the ending with look F (e = natural, the default; f = in between; d = the cartoon ones)
##   P in the ending      the next look (E -> F -> D -> C -> B -> A); the people are rebuilt where they stand,
##                        in the same pose. While someone is moving (walking in, hopping, taking the
##                        cone) the switch waits until they stop.
##   -- --scene=ending --people-shots      pictures of every look from a few angles, then quits
##                        (user://people_shot_<look>_<view>.png)

const PersonScript = preload("res://scripts/ending/person.gd")
const LOOKS := ["e", "f", "d", "c", "b", "a"]

static var pending := ""          # a look waiting to be switched to
static var _swap_tested := false
static var _swap_at := 0


## Read -- --people=x (call before the people are built)
static func from_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--people="):
			var l := a.trim_prefix("--people=").to_lower()
			if l in LOOKS: PersonScript.look = l

## The prefix for the self-test's pictures: "ending_" normally, "people_<look>_" with --people=
static func shot_prefix() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--people="): return "people_%s_" % PersonScript.look
	return "ending_"

## P: ask for the next look
static func next(e: Node) -> void:
	var cur: String = pending if pending != "" else PersonScript.look
	pending = LOOKS[(LOOKS.find(cur) + 1) % LOOKS.size()]
	tick(e)

## Every frame: switch if a switch is waiting and nobody is in the middle of moving
static func tick(e: Node) -> void:
	if e.state == "served" and not _swap_tested and _still(e) and "--people-swap-test" in OS.get_cmdline_user_args():
		# (a second later, once the kid's two hops are over)
		if _swap_at == 0: _swap_at = Time.get_ticks_msec() + 1000
		elif Time.get_ticks_msec() > _swap_at:
			_swap_tested = true
			_swap_test(e)
	if pending == "" or not _still(e): return
	var l := pending
	pending = ""
	swap(e, l)

static func _still(e: Node) -> bool:
	for p in e.people:
		if p.walk > 0 or p.base != 0.0: return false
	if e.state == "served":
		# the cone is on its way to the kid, or the kid's hand is still closing round it
		var g: Array = e.kid.grip_args
		return g.size() > 1 and g[1] >= 1.0
	return true

## Rebuild the three people in look l, each where and how the old one was
static func swap(e: Node, l: String) -> void:
	PersonScript.look = l
	var map := {}
	var cone: Node3D = e.cone
	var held := false
	for i in e.spots.size():
		var old: PersonScript = e.spots[i][0]
		if cone.get_parent() == old.hand(1):
			held = true
			cone.reparent(e, true)
		var p := PersonScript.new()
		p.build(old.desc, e.painter)
		e.shop.add_child(p)
		p.transform = old.transform
		p.visible = old.visible
		p.walk = old.walk; p.base = old.base; p.floor_y = old.floor_y; p.phase = old.phase
		p.set_mood(old.mood)
		if old.pose_name != "stand": p.strike(old.pose_name, old.pose_k)
		if not old.grip_args.is_empty():
			p.grip(old.grip_args[0], old.grip_args[1], old.grip_args[2])
		e.spots[i][0] = p
		map[old] = p
	e.people = []
	for s in e.spots: e.people.append(s[0])
	e.kid = map[e.kid]; e.mom = map[e.mom]; e.dad = map[e.dad]
	for b in e.ui.bubbles:
		if map.has(b.person): b.person = map[b.person]
	introduce(e)
	for p in e.people: p.animate(0.0)
	if held:
		var hand: Node3D = e.kid.hand(1)
		cone.global_basis = Basis.from_scale(Vector3.ONE * e.kid.cone_size())
		cone.global_position = e.kid.cone_spot()
		cone.reparent(hand, true)
	for old in map.keys(): old.queue_free()
	print("people: look ", l.to_upper())

## Look D: tell the family about each other (mom's hand goes on the kid's shoulder) and what to look at
static func introduce(e: Node) -> void:
	if e.mom.painted and e.kid.painted: e.mom.painted.friend = e.kid.painted

static func glance(e: Node) -> void:
	if e.kid == null or e.kid.painted == null: return
	var you: Vector3 = e.cam.global_position
	var face: Vector3 = e.kid.global_position + Vector3(0, 1.0, 0)
	var s := Time.get_ticks_msec() * 0.001
	e.kid.painted.look_at = you if e.state != "served" else (e.cone.global_position if fposmod(s, 5.0) < 2.4 else you)
	# the grown-ups look at you, and down at the kid now and then
	e.mom.painted.look_at = face if fposmod(s, 9.0) < 3.0 or (e.state == "served" and fposmod(s, 6.0) < 3.0) else you
	e.dad.painted.look_at = face if fposmod(s + 4.0, 11.0) < 2.6 else you


## Self-test (with --test-ending): once the kid holds the cone, switch looks twice and photograph the
## fist and the family each time (user://people_swap_<n>_<look>_*.png)
static func _swap_test(e: Node) -> void:
	e.ui.clear_bubbles()
	e.state = "swaptest"      # (keeps the camera still while it's moved here)
	for n in 2:
		next(e)
		if e.painter.busy(): await e.painter.flushed
		await e.get_tree().process_frame
		var cp: Vector3 = e.cone.global_position
		_view(e, cp + Vector3(0.02, 0.06, 0.16), cp)
		await _shot(e, "swap%d_%s_hand" % [n, PersonScript.look])
		e._counter_cam()
		_view(e, e.cam_pos, e.cam_look)
		await _shot(e, "swap%d_%s_counter" % [n, PersonScript.look])
	e.state = "served"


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

## Every look from the counter, close up and from the side, with the kid grinning in one
static func shots(e: Node) -> void:
	e.state = "shots"
	e.ui.clear_bubbles()
	for s in e.spots:
		s[0].visible = true
		s[0].position = s[1]
		s[0].walk = 0
	e.kid.floor_y = e.STEP
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--people="): only = a.trim_prefix("--people=")
	for l in LOOKS:
		if only != "" and l != only: continue
		swap(e, l)
		for s in e.spots: s[0].phase = 0.0
		if e.painter.busy(): await e.painter.flushed
		await e.get_tree().process_frame
		e._counter_cam()
		_view(e, e.cam_pos, e.cam_look)
		await _shot(e, l + "_1_counter")
		_view(e, Vector3(0.25, 1.35, 0.75), Vector3(0.25, 1.15, -1.0))
		await _shot(e, l + "_2_family")
		var kh: Vector3 = e.kid.to_global(Vector3(0, e.kid.head_top - 0.25, 0))
		_view(e, kh + Vector3(0.0, 0.05, 0.75), kh - Vector3(0, 0.08, 0))
		await _shot(e, l + "_3_kid")
		e.kid.set_mood("grin"); e.mom.set_mood("grin"); e.dad.set_mood("grin")
		await _shot(e, l + "_4_grin")
		e.kid.set_mood("open"); e.mom.set_mood("open"); e.dad.set_mood("open")
		var mh: Vector3 = e.mom.to_global(Vector3(0, e.mom.head_top - 0.2, 0))
		_view(e, mh + Vector3(0.15, 0.0, 0.7), mh - Vector3(0, 0.05, 0))
		await _shot(e, l + "_5_mom")
		var dh: Vector3 = e.dad.to_global(Vector3(0, e.dad.head_top - 0.2, 0))
		_view(e, dh + Vector3(-0.15, 0.0, 0.7), dh - Vector3(0, 0.05, 0))
		await _shot(e, l + "_6_dad")
		# whole bodies from the side of the shop (the counter hides their legs from behind it)
		_view(e, Vector3(2.7, 1.1, -0.2), Vector3(0.2, 0.8, -1.0))
		await _shot(e, l + "_7_side")
		_view(e, Vector3(1.9, 1.35, -2.25), Vector3(0.1, 0.85, -0.9))
		await _shot(e, l + "_8_back")
		# mid-stride, from the side (the feet should stay on the floor)
		e.kid.position.z -= 0.45                  # (off the step stool)
		for s in e.spots:
			s[0].floor_y = 0.0
			s[0].walk = 3
			s[0].phase = PI / 3.0
			s[0].animate(0.0)
		_view(e, Vector3(2.7, 1.1, -0.2), Vector3(0.2, 0.8, -1.0))
		await _shot(e, l + "_9_walk")
		e.kid.position.z += 0.45
		for s in e.spots:
			s[0].walk = 0
			s[0].floor_y = e.STEP if s[0] == e.kid else 0.0
			s[0].animate(0.0)
	e.get_tree().quit()
