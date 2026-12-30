extends Node3D
## Your old tools, hung on a wood board under the barn's shelf (Liam, Dec 27 and 30): every tool you own from this tool
## shed but aren't using. Click one to swap it with the one in your hand ("if someone likes the rasp, or wants a smaller
## knife"). When the tool shed starts over, that shed's tools come down for good (Liam: "the old days' tools don't need
## to show on the new days").
## Each tool hangs the way it would for real: a hammer by its head on a two-pronged fork, a knife from a leather loop,
## nippers with a hook between their handles (HANG). The board and hooks are in blender/keepsakes/build.py.
##
## Made by keepsakes.gd, which hands over the models. barn.gd passes it every mouse event (on_input).

const Pix := preload("res://scripts/look/pix.gd")
const Tools := preload("res://scripts/shoes/tools.gd")
const Picks := preload("res://scripts/barn/picks.gd")

const LINES := ["pick", "trim", "hammer"]
const BOARD := Vector3(-3.07, 0.42, -3.585)       # the middle of the board, at the back of the plank
const WIDE := 110.0                               # how wide it is, in cm (as built in Blender)
const FRONT := 0.024                              # the plank's thickness: hooks start here
const OUT := 5.0                                  # how far out along its hook a tool hangs, in cm
const MOST := 1.15                                # tools hang about their real size, a little bigger if there's room
const GAP := [3.0, 9.0]                           # cm between tools: at least, at most
const DROP := 4.9                                 # a leather loop puts the end of the handle this far under its hook

## How each tool hangs: [what from, which side faces you, where it rests (cm along the tool from its working end), how far
## the handle is off the tool's middle line, how wide the fork is]. "loop": by the end of its handle, working end down.
## "fork" and "hook": working end up. "grip": a nailer, the hook through its frame.
const HANG := {
	"hoof_pick_wood": ["loop", "x", -14.8, 3.4], "loop_knife": ["loop", "y", -20.0, -0.2], "hoof_knife": ["loop", "x", -18.4, 1.7],
	"hoof_grinder": ["fork", "-y", -8.6, 0.0],
	"trail_pick": ["loop", "x", -14.0, 3.7], "ice_chisel": ["loop", "y", -19.1, 0.0], "mud_scraper": ["loop", "y", -18.9, 0.0],
	"steam_plow": ["loop", "y", -28.7, 0.0],
	"bronze_pick": ["loop", "x", -14.0, 3.6], "silver_pick": ["loop", "x", -18.2, 5.3], "golden_scraper": ["loop", "y", -18.8, 0.0],
	"trident": ["loop", "y", -27.4, 0.0],
	"nippers": ["hook", "y", -9.6, 0.0], "field_nippers": ["hook", "y", -9.4, 0.0], "bronze_shears": ["hook", "y", -9.4, 0.0],
	"hoof_rasp": ["loop", "y", -26.3, 0.0], "draw_rasp": ["loop", "y", -24.4, 0.0], "silver_rasp": ["loop", "y", -26.5, 0.0],
	"electric_trimmer": ["fork", "y", -11.8, 0.0, 1.2], "angle_grinder": ["fork", "y", -11.4, 0.0, 1.35], "lightning_trimmer": ["fork", "y", -12.6, 0.0, 1.2],
	"rounding_hammer": ["fork", "x", -3.0, 5.6], "driving_hammer": ["fork", "x", -2.6, 6.0], "iron_hammer": ["fork", "x", -3.0, 5.6],
	"sledge": ["fork", "x", -3.4, 6.1], "bronze_hammer": ["fork", "x", -3.0, 5.6], "silver_hammer": ["fork", "x", -2.6, 6.0],
	"hephaestus_hammer": ["fork", "x", -3.7, 6.5],
	"power_nailer": ["grip", "x", -12.0, -2.2], "steam_nailer": ["grip", "x", -11.0, -4.0], "twin_nailer": ["grip", "x", -10.0, -4.0],
}

var barn: Node3D
var parts: Node3D                  # keepsakes.glb's hooks, to copy
var board: Node3D
var hung := {}                     # "act line tier" -> {node, line, tier, box, at}
var left := 0.0                    # where the tools start on the board
var moved := 0.0                   # how long the window has cut the board off somewhere else
var over := ""                     # the one under your mouse
var held := false                  # you're pressing on something else: the rack keeps out of it until you let go


func setup(from: Node3D) -> void:
	parts = Node3D.new()
	for n in ["fork", "hook", "loop"]:
		var p: Node3D = from.get_node(n)
		from.remove_child(p); parts.add_child(p)
	board = from.get_node("rail_tools")
	from.remove_child(board); add_child(board)
	board.position = BOARD

func _exit_tree() -> void:
	if over != "": Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if parts: parts.free(); parts = null


# ---------- what's up ----------

## The old tools that belong on the wall now: [[act, line, tier], ...]
static func old_tools() -> Array:
	var out := []
	for line in LINES:
		for t in Game.owned(line) + 1:
			if t != int(Game.tools[line]): out.append([Game.act(), line, t])
	return out

## Hang what should be up, spread along the board. Returns the ones that weren't there before.
func refresh() -> Array:
	var want := {}
	for t in old_tools(): want["%d %s %d" % [t[0], t[1], t[2]]] = t
	for key in hung.keys():
		if not want.has(key):
			hung[key].node.queue_free()
			hung.erase(key)
			if over == key: _leave()
	var fresh := []
	board.visible = not want.is_empty()
	if want.is_empty(): return fresh
	for key in want:
		if hung.has(key): continue
		var t: Array = want[key]
		hung[key] = _hang(t[0], t[1], t[2])
		hung[key].merge({"line": t[1], "tier": t[2]})
		add_child(hung[key].node)
		fresh.append(key)
	_spread()
	return fresh

## Side by side, as wide as each one is, on the part of the board you can see: a squarer window (a MacBook's) cuts off
## its left end
func _spread() -> void:
	left = _left_edge()
	var wide := 0.0
	for key in hung: wide += hung[key].box.size.x
	var right := BOARD.x + WIDE / 200.0 - 0.03
	var room := (right - left) * 100.0
	var size := minf(MOST, (room - GAP[0] * (hung.size() - 1)) / wide)
	var gap := minf(GAP[1], (room - wide * size) / maxf(1.0, hung.size() - 1.0))
	var x := ((left + right) / 2.0 - BOARD.x) * 100.0 - (wide * size + gap * (hung.size() - 1)) / 2.0
	for key in _in_order():
		var h: Dictionary = hung[key]
		h.at = BOARD + Vector3((x - h.box.position.x * size) / 100.0, 0, FRONT)
		h.node.position = h.at
		h.node.scale = Vector3.ONE * size
		x += h.box.size.x * size + gap

## Picks, then trimming tools, then hammers, each from the first to the best
func _in_order() -> Array:
	var keys := hung.keys()
	keys.sort_custom(func(a, b): return LINES.find(hung[a].line) * 10 + hung[a].tier < LINES.find(hung[b].line) * 10 + hung[b].tier)
	return keys

## Where the tools can start: the end of the board, or the edge of the window if that's further in
func _left_edge() -> float:
	var end := BOARD.x - WIDE / 200.0 + 0.03
	var p := Vector2(8, barn.cam.unproject_position(BOARD).y)
	var from: Vector3 = barn.cam.project_ray_origin(p); var dir: Vector3 = barn.cam.project_ray_normal(p)
	if dir.z >= 0.0: return end
	return clampf((from + dir * ((BOARD.z + 0.08 - from.z) / dir.z)).x, end, BOARD.x)

static func _file(act: int, line: String, tier: int) -> String:
	match line:
		"pick": return [Picks.PICKS, Picks.PICKS_ACT2, Picks.PICKS_ACT3][act - 1][tier].file
		"trim": return [Tools.NIPPERS, Tools.RASPS, Tools.ELECTRICS][tier][act - 1].file
	return Tools.HAMMERS[act - 1][tier].file

## A tool on its hook. The origin is where the hook meets the board. box: the room it takes up, in cm, seen from the front.
func _hang(act: int, line: String, tier: int) -> Dictionary:
	var file := _file(act, line, tier)
	var how: Array = HANG[file.get_file().get_basename()]
	var g := Node3D.new()
	var iron: Node3D = parts.get_node("fork" if how[0] == "fork" else "hook").duplicate()
	if how.size() > 4: iron.scale.x = how[4]
	g.add_child(iron)
	var swing := Node3D.new()                      # what sways when your mouse is on it
	swing.name = "Swing"
	g.add_child(swing)
	var n: Node3D = load(file).instantiate()
	# which way round: its working end (+Z in the model) up or down, and the side that faces you
	var up := Vector3.DOWN if how[0] == "loop" else Vector3.UP
	var b: Basis
	match how[1]:
		"x": b = Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT) if how[0] == "grip" else Basis(Vector3.BACK, up.cross(Vector3.BACK), up)
		"y": b = Basis(Vector3.BACK.cross(up), Vector3.BACK, up)
		"-y": b = Basis(Vector3.FORWARD.cross(up), Vector3.FORWARD, up)
	var all := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D(); var p: Node = mi
		while p != n: t = p.transform * t; p = p.get_parent()
		var a: AABB = Transform3D(b, Vector3.ZERO) * (t * mi.mesh.get_aabb())
		all = a if first else all.merge(a); first = false
	var rest := Vector3(0, how[3], how[2]) if how[1] == "x" else Vector3(how[3], 0, how[2])
	var at := b * rest * 0.01
	at.z = all.get_center().z                      # its thickness is centred on the hook
	var to := Vector3(0, -DROP * 0.01 if how[0] == "loop" else 0.0, OUT * 0.01)
	n.transform = Transform3D(b, to - at)
	Pix.paint_model(n, 0.95, {"dither": 0.42, "spec": 0.3, "levels": 12.0})
	swing.add_child(n)
	if how[0] == "loop":
		var l: Node3D = parts.get_node("loop").duplicate()
		l.position = Vector3(0, -0.005, OUT * 0.01)
		swing.add_child(l)
	var box := Rect2((all.position.x + n.position.x) * 100.0, (all.position.y + n.position.y) * 100.0, all.size.x * 100.0, all.size.y * 100.0)
	return {"node": g, "swing": swing, "box": box.merge(Rect2(-3.8 if how[0] == "fork" else -1.7, -4.4, 7.6 if how[0] == "fork" else 3.4, 6.0))}


# ---------- swapping ----------

## barn.gd hands every mouse event here before the tool in your hand gets it. True if it was for the rack.
func on_input(e: InputEvent) -> bool:
	var press: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT
	if press and not e.pressed:                    # letting go is always for the tool in your hand
		held = false
		return false
	var now := "" if held or barn.done or not board.visible else _at(e.position)
	if now != over:
		_leave()
		over = now
		if over != "":
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
			var h: Dictionary = hung[over]
			Game.hint.emit("Swap to the %s" % String(Game.TOOLS[h.line].tiers[h.tier].name).to_lower())
	if over == "":
		if press: held = true
		return false
	if press: take(over)
	return true

func _leave() -> void:
	if over == "": return
	over = ""
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Game.hint.emit("")

## Which tool is here on the screen? (The nearest, if two are close.)
func _at(p: Vector2) -> String:
	var found := ""; var near := INF
	for key in hung:
		var r := screen_box(key)
		if not r.grow(3.0).has_point(p): continue
		var d := absf(r.get_center().x - p.x) / r.size.x
		if d < near: near = d; found = key
	return found

## The space a tool takes up on the screen
func screen_box(key: String) -> Rect2:
	var h: Dictionary = hung[key]
	var s: float = h.node.scale.x * 0.01
	var at: Vector3 = h.at + Vector3(0, 0, OUT * s)
	var a: Vector2 = barn.cam.unproject_position(at + Vector3(h.box.position.x, h.box.position.y, 0) * s)
	var b: Vector2 = barn.cam.unproject_position(at + Vector3(h.box.end.x, h.box.end.y, 0) * s)
	return Rect2(a, Vector2.ZERO).expand(b)

## Take this one down, and hang the one you had in its place
func take(key: String) -> void:
	var h: Dictionary = hung[key]
	_leave()
	Sfx.play("settle", 0.5)
	Sfx.play("k_pop", 0.5)
	Game.take_tool(h.line, h.tier)                 # (tools_changed: keepsakes.gd hangs the other one up)

func _process(dt: float) -> void:
	moved = moved + dt if not hung.is_empty() and absf(_left_edge() - left) > 0.03 else 0.0
	if moved > 0.3: _spread()          # (the window changed shape, or the camera backed off for a bigger hoof)
	for key in hung:
		var sw: Node3D = hung[key].swing
		var on: bool = key == over and not Game.paused
		sw.rotation.z = lerpf(sw.rotation.z, sin(Time.get_ticks_msec() * 0.008) * 0.07 if on else 0.0, minf(1.0, dt * 10.0))
		sw.position.z = lerpf(sw.position.z, 0.03 if on else 0.0, minf(1.0, dt * 14.0))
