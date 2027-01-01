extends Node3D
## One hoof: the wall, a bit of leg, and the sole as a live height field.
##
## Every point on the sole holds a stack of mud layers (usually dry crust, packed mud, wet muck;
## each animal's stack and the materials are in barn/mud.gd) over
## a sole that's only a few layers thick itself. One stroke of the pick takes one layer off
## whatever it passes over; once a spot is clean, the tip of the pick starts shaving the sole,
## which turns pink when it's thin and raw red when it's gone (and the horse feels that).
## Ported from the HTML demo (buildHoof, buildHeightmap, vertexLook, setupMud, setHorse,
## scrapeAt, rubDisc).
##
## The hoof is drawn in the demo's 300 x 300 "drawing space" (y pointing down),
## then shrunk into 3D. In 3D the sole faces +z, toward the camera.
##
## A hoof is one or more claws: a horse has one, a cloven hoof (goat, cow) has two side by side
## with a gap between them (see claws, set by the animal's "cloven"). Each claw has its own wall
## and cupped sole; only the horse's has a frog.
##
## Other scripts (trim, shoes) use: outline(), T(), claws, OUTER/INNER/FROG, z0, HS, N, vpx/vpy,
## and the per-point arrays below. Keep those stable.

const Tex := preload("res://scripts/barn/tex.gd")
const Shapes := preload("res://scripts/barn/shapes.gd")
const Mud := preload("res://scripts/barn/mud.gd")
const Pix := preload("res://scripts/look/pix.gd")
const Twists := preload("res://scripts/barn/twists.gd")

const N := 120               # the sole is an N x N grid of points
const HS := 0.95             # how big the hoof is in 3D
const LAYER_H := 0.0135      # thickness of one mud layer
const CHUNK_R := 4           # how far round a broken point of the unicorn's crust the sheet reaches (grid points)
const CRACKS := {"clay": 4, "hardpan": 8}     # baked-hard mud: one stroke cracks it, the next breaks out a chunk this far round
const ICE_TAPS := 2          # taps to work ice loose
const ICE_TAP_R := 20.0      # ...and how far round each tap reaches
const SMEAR_CHANCE := 0.4    # wet mud: the share of points at the pick's edge that smear a little sideways
const SMEAR_MAX := 1         # ...and how many times one point can be smeared over, so it can't go on forever
const DEPTH := 0.26          # how deep the wall is
const BEVEL_T := 0.016       # the wall's rounded top edge: how far down it goes...
const BEVEL_S := 0.008       # ...and how far it bulges out
const SOLE_STEP := 0.0035    # how much the sole sinks for each layer shaved off it
## The hoof is turned half a turn on screen (Liam, Dec 4, from his photos of hooves held up): the
## heels sit at the top next to the leg, and the toe points down. Everything is built in the
## hoof's own space (toe at +y) and turned as a whole, so add TURN wherever rotation.z is set.
const TURN := PI

# Outlines as drawing commands: M = move, L = line, C = curve (two handles, then the end point)
# Open heels (Liam, Dec 4, from his photos): the wall doesn't close round behind the frog. It
# tapers away as it turns in at each heel (where a real wall becomes the bars), and the frog
# widens and runs right back between the heels. OUTER and INNER have the same commands, so the
# wall's points pair up; along the back they're the same line, so there is no wall there. The
# old closed heels (the wall wrapped round behind the frog) were dropped; git's history has them.
const OUTER := [["M",150,28],["C",232,28,272,96,270,168],["C",268,222,246,262,214,274],["C",200,276,186,273,172,273],["L",128,273],["C",114,273,100,276,86,274],["C",54,262,32,222,30,168],["C",28,96,68,28,150,28]]
const INNER := [["M",150,46],["C",220,46,252,104,251,166],["C",250,210,234,240,212,252],["C",212,264,192,273,172,273],["L",128,273],["C",108,273,88,264,88,252],["C",66,240,50,210,49,166],["C",48,104,80,46,150,46]]
# A cloven hoof's right claw (the left one is its mirror image). Its sole outline is this, shrunk
# toward its middle. Liam chose B, pointed (Dec 1); A is kept (K flips them in the barn):
#   A beans    even, rounded claws with a straight gap between them
#   B pointed  toes that meet in a point at the front; the gap opens into a V toward the heels
const CLAWS := [
	[["M",170,34],["C",222,38,266,110,264,176],["C",262,232,238,264,208,266],["C",182,268,164,252,161,224],["C",158,176,157,112,160,70],["C",162,48,165,36,170,34]],
	[["M",157,30],["C",205,40,266,100,266,170],["C",266,228,244,262,214,266],["C",190,268,176,256,172,236],["C",168,200,160,120,155,60],["C",154,44,154,34,157,30]],
]
const CLAW_LOOKS := ["A · beans", "B · pointed"]
static var claw_look := 1        # B, pointed
const CLAW_SOLE := Vector2(0.78, 0.88)     # how much the sole outline shrinks across and lengthwise
const FROG := [["M",150,112],["C",164,146,186,200,190,238],["C",192,258,190,268,186,272],["C",176,272,164,266,158,250],["L",150,234],["L",142,250],["C",136,266,124,272,114,272],["C",110,268,108,258,110,238],["C",114,200,136,146,150,112]]

# Colors. The sole and frog follow Liam's photos (Dec 4; the demo's flat tan sole and brown frog
# were dropped): a creamy sole with grey smudges, a thin white line inside the wall, raised bars
# running forward from each heel beside the frog, dark grooves either side of the frog, and a
# grey-brown frog with a dark cleft down its back half. The mud's own colours are in barn/mud.gd.
const COL := {
	"straw": Color("c9a55a"), "weed": Color("5f8a2e"), "pebble": Color("7d766c"), "trim": Color("8f7454"),
	"sole": Color("f0e3c8"), "edge": Color("fbf3dc"), "pared": Color("f4ead2"),
	"pink": Color("dc9888"), "raw": Color("9b2a22"),
	"frog": Color("8a7468"), "frogPared": Color("bba487"), "wall": Color("6e5034"),
	"smudge": Color("aba296"), "bar": Color("d8c39a"), "groove": Color("41332a"), "cleft": Color("3a2e26"),
	"bulb": Color("e8c6bc"), "bulbEdge": Color("a29893"),
}
# A cloven claw's heel bulb (Liam, Dec 5, from his goat drawings): part of the sole like the horse's
# frog, a soft pinkish patch at the heel end of each claw that stands a little proud, with a grey edge.
# Only on animals with "bulbs" (the goat): Liam didn't want them on the cow.
# Centre and half size as fractions of the claw's sole (its c and r), toward the heel (+y in drawing space)
const BULB_AT := Vector2(0.05, 0.5)
const BULB_SIZE := Vector2(0.78, 0.46)
const BARS := [[Vector2(206, 266), Vector2(189, 200)], [Vector2(94, 266), Vector2(111, 200)]]   # heel to tip, drawing space
var wall_d := PackedFloat32Array()  # grid steps to the wall (the white line is the first one or two)
var groove := PackedFloat32Array()  # 0..1: how far into the dark groove beside the frog
var bar := PackedFloat32Array()     # 0..1: on a bar
var cleft := PackedFloat32Array()   # 0..1: in the frog's cleft
var heel := PackedFloat32Array()    # 0..1: on a cloven claw's heel bulb (1 in its middle)

var z0 := 0.0                # height of the top of the wall; the sole sits around here
var cloven := false          # two claws (goat, cow) instead of one
var bulbs := false           # heel bulbs drawn in each claw's sole (the animal's "bulbs")
var claws: Array = []        # each {outer, inner (drawing commands), c (middle), r (half size)}
var frog_cmds: Array = []    # the frog's outline (none on a cloven hoof)

# Per-point data for the sole grid (index k = j*N + i)
var inside := PackedByteArray()    # 1 if the point is on the sole
var frog := PackedByteArray()      # 1 if it's on the frog (the V in the middle)
var edge := PackedByteArray()      # 1 if it's near the wall
var layers := PackedByteArray()    # mud layers left: stack.size() (all of them) .. 0 clean (demo HM.L)
var sole := PackedByteArray()      # sole layers left: start..0. 1 = pink (thin), 0 = raw (demo HM.S)
var start := PackedByteArray()     # how thick the sole was at the start (demo HM.start)
var rub := PackedFloat32Array()    # how far the rag has rubbed into the top mud layer, 0..1 (demo HM.rub)
var base := PackedFloat32Array()   # the shape of the bare sole (cupped, with grooves by the frog)
var thick := PackedFloat32Array()  # how thick each mud layer is here
var jit := PackedFloat32Array()    # tiny brightness wobble so it doesn't look flat
var straw := PackedByteArray()     # 1 = a bit of straw, 2 = a pebble
var stroke := PackedInt32Array()   # last stroke that touched this point (one layer per stroke)
var crack := PackedByteArray()     # dry clay (the bison's): 1 once a stroke has cracked the top layer here
var smear := PackedByteArray()     # wet mud (the buffalo's): how many times the pick has smeared mud over this point
var blocked := PackedByteArray()   # 1 = under a stuck stone: can't be scraped or wiped until it's out (barn/stuck.gd)
var seed3 := [0.0, 0.0, 0.0]
var twists := Twists.new(self)     # day 5's bands, maze and cloud (barn/twists.gd)
var stack: Array = Mud.DEFAULT     # this animal's mud materials, top first (from Mud.stack_for)

var mud0 := 0                # mud points at the start
var mud := 0                 # mud points left
var hurt := 0                # times the horse was hurt on this hoof (each costs 15% of the pay)
var wounds := []             # the sore spots: {k: the grid point to treat, at: the same as a Vector2} (phases/mend.gd)
var sore := PackedFloat32Array()   # 0..1: how raw this point is, and how much green spray
var mist := PackedFloat32Array()   # and powder is on it. Only looked at when there are wounds.
var dust := PackedFloat32Array()
const MINT := Color("61ffd8")      # the spray (Liam, Dec 28: close to the one in Nate the Hoof Guy's videos)
const POWDER := Color("fffaf0")
const WOUND_IN := [9.0, 17.0]      # a sore spot is at least this far from the wall; further with a shoe to clear
var pink := 0                # strokes that thinned the sole to pink (3 or more = not a neat job)

var leg_mat: StandardMaterial3D
var feathers: Node3D

var straw_at := PackedByteArray()  # which layer that bit of straw or pebble is in
var cloud := PackedFloat32Array()  # soft blotches, 0..1: smudges on the sole, uneven mud
var clods := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]   # lumps in the mud, a different set for each layer
var _pos := PackedVector3Array()
var _col := PackedColorArray()
var _h := PackedFloat32Array()     # each point's height, and
var _look := PackedByteArray()     # its colour and wetness, as the sole's shader reads them (look/sole.gdshader)
var _h_tex: ImageTexture
var _look_tex: ImageTexture
var _sole_mat: ShaderMaterial
var _idx := PackedInt32Array()
var _uv := PackedVector2Array()
var _mesh := ArrayMesh.new()
var _dirty := false
var _claw_pts: Array = []          # each claw's sole outline, as points
var _frog_pts := PackedVector2Array()
var _wall: MeshInstance3D


func _ready() -> void:
	rotation_order = EULER_ORDER_XYZ      # same as three.js, so the demo's angles mean the same
	_set_claws(false)
	_build_wall()
	_build_leg()
	_build_sole_node()
	_build_heightmap()
	setup_mud()
	rotation = Vector3(0.22, -0.12, TURN)

## One claw (a horse) or two (cloven): the outlines everything else is built from
func _set_claws(two: bool) -> void:
	cloven = two
	if not two:
		claws = [{"outer": OUTER, "inner": INNER, "c": Vector2(150, 142), "r": Vector2(104, 112)}]
		frog_cmds = FROG
		return
	frog_cmds = []
	claws = []
	for side in [1, -1]:            # right claw, then its mirror on the left
		var outer: Array = _mirror(CLAWS[claw_look]) if side < 0 else CLAWS[claw_look]
		var pts := outline(outer, 10)
		var lo := Vector2(INF, INF); var hi := -lo
		for p in pts: lo = lo.min(p); hi = hi.max(p)
		var c := (lo + hi) / 2.0
		var inner := _shrink(outer, c, CLAW_SOLE)
		claws.append({"outer": outer, "inner": inner, "c": c, "r": (hi - lo) / 2.0 * CLAW_SOLE})

## Drawing commands flipped left to right (around x = 150)
func _mirror(cmds: Array) -> Array:
	var out := []
	for c in cmds:
		var n: Array = [c[0]]
		for i in range(1, c.size(), 2): n.append_array([300.0 - c[i], c[i + 1]])
		out.append(n)
	return out

## Drawing commands shrunk toward point c (a curve's handles shrink with it, so the shape holds)
func _shrink(cmds: Array, c: Vector2, k: Vector2) -> Array:
	var out := []
	for cmd in cmds:
		var n: Array = [cmd[0]]
		for i in range(1, cmd.size(), 2): n.append_array([c.x + (cmd[i] - c.x) * k.x, c.y + (cmd[i + 1] - c.y) * k.y])
		out.append(n)
	return out

## The animal's hoof shape changed (horse <-> cloven): rebuild the wall, the sole and the rim
func reshape(two: bool) -> void:
	_set_claws(two)
	_build_wall()
	_build_heightmap()
	var rim = get_node_or_null("ShoesRim")      # the trimming rim (shoes/rim.gd), if it exists yet
	if rim: rim.build(self)


# ---------- turning drawing-space points into 3D ----------

func T(x: float, y: float) -> Vector2:
	return Vector2((x - 150.0) / 300.0 * HS, -(y - 150.0) / 300.0 * HS)

func vpx(i: int) -> float: return 30.0 + float(i) / (N - 1) * 240.0
func vpy(j: int) -> float: return 28.0 + float(j) / (N - 1) * 246.0

## Turns drawing commands into a list of points (in drawing space)
func outline(cmds: Array, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cur := Vector2.ZERO
	for c in cmds:
		if c[0] == "M":
			cur = Vector2(c[1], c[2])
			pts.append(cur)
		elif c[0] == "L":
			var e := Vector2(c[1], c[2])
			for s in range(1, steps + 1):
				pts.append(cur.lerp(e, float(s) / steps))
			cur = e
		else:
			var a := Vector2(c[1], c[2])
			var b := Vector2(c[3], c[4])
			var e2 := Vector2(c[5], c[6])
			for s in range(1, steps + 1):
				pts.append(cur.bezier_interpolate(a, b, e2, float(s) / steps))
			cur = e2
	pts.remove_at(pts.size() - 1)   # the last point is the same as the first
	return pts

## A little smooth randomness, the same formula as the demo
func noise(x: float, y: float, s: Array) -> float:
	return (sin(x * 0.09 + s[0]) * sin(y * 0.11 + s[1]) + 0.5 * sin(x * 0.23 + y * 0.19 + s[2]) + 0.25 * sin(x * 0.5 - y * 0.43 + s[0] * 2.1)) / 1.75


# ---------- the wall ----------

## The hoof wall: a flat horn top with a rounded edge, the ringed outside going back to the
## leg, and the inside dropping down to the sole (demo: the extruded, bevelled wall)
func _build_wall() -> void:
	z0 = DEPTH + BEVEL_T
	var top := SurfaceTool.new()      # the flat top of the wall (horn texture)
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := SurfaceTool.new()     # the rounded edges and sides (growth-ring texture)
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	for claw in claws: _claw_wall(claw, top, side)
	if _wall == null:
		_wall = MeshInstance3D.new()
		_wall.name = "Wall"
		add_child(_wall)
	var mesh := top.commit()
	side.commit(mesh)
	_wall.mesh = mesh
	# (uvs: the wall's picture is 3.2 units long and runs from the ground edge to the hairline)
	_wall.set_surface_override_material(0, Pix.mat(load("res://look/tex/horn.png"), Vector2(170, 12), {"tint": Color("c9ab7e")}))
	_wall.set_surface_override_material(1, Pix.mat(load("res://look/tex/wall.png"), Vector2(512, 40), {"rough": 0.7, "spec": 0.35}))

## One claw's wall, added to the top and side surfaces
func _claw_wall(claw: Dictionary, top: SurfaceTool, side: SurfaceTool) -> void:
	var o := _ring3d(outline(claw.outer, 10), true)
	var inn := _ring3d(outline(claw.inner, 10), false)   # same number of points as the outer, so they pair up
	var n := o.size()
	var lo := z0 - BEVEL_T            # where the rounded edge meets the straight side
	var run_o := 0.0; var run_i := 0.0
	for i in n:
		var i2 := (i + 1) % n
		var a: Dictionary = o[i]; var b: Dictionary = o[i2]
		var c: Dictionary = inn[i]; var d: Dictionary = inn[i2]
		# no wall where the outer and inner edges are the same line (open heels: behind the frog)
		if a.p.distance_to(c.p) < 0.004 and b.p.distance_to(d.p) < 0.004:
			run_o += a.p.distance_to(b.p); run_i += c.p.distance_to(d.p)
			continue
		# top ring: uv from position, like three.js does for flat faces
		_quad(top, [a.p, b.p, d.p, c.p], [z0, z0, z0, z0], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK],
			[a.p * 3, b.p * 3, d.p * 3, c.p * 3])
		# outside: rounded edge, then straight back to the leg
		var la: float = a.p.distance_to(b.p)
		var na: Vector3 = Vector3(a.n.x, a.n.y, 0); var nb: Vector3 = Vector3(b.n.x, b.n.y, 0)
		var ua := run_o / 3.2; var ub := (run_o + la) / 3.2
		run_o += la
		_quad(side, [a.p, b.p, b.p + b.n * BEVEL_S, a.p + a.n * BEVEL_S], [z0, z0, lo, lo],
			[(na + Vector3.BACK).normalized(), (nb + Vector3.BACK).normalized(), nb, na],
			[Vector2(ua, 0.0), Vector2(ub, 0.0), Vector2(ub, BEVEL_T / z0), Vector2(ua, BEVEL_T / z0)])
		_quad(side, [a.p + a.n * BEVEL_S, b.p + b.n * BEVEL_S, b.p + b.n * BEVEL_S, a.p + a.n * BEVEL_S], [lo, lo, 0.0, 0.0],
			[na, nb, nb, na], [Vector2(ua, BEVEL_T / z0), Vector2(ub, BEVEL_T / z0), Vector2(ub, 1), Vector2(ua, 1)])
		# inside: rounded edge, then straight down past the sole
		var lc: float = c.p.distance_to(d.p)
		var nc: Vector3 = Vector3(c.n.x, c.n.y, 0); var nd: Vector3 = Vector3(d.n.x, d.n.y, 0)
		var uc := run_i / 3.2; var ud := (run_i + lc) / 3.2
		run_i += lc
		_quad(side, [d.p, c.p, c.p + c.n * BEVEL_S, d.p + d.n * BEVEL_S], [z0, z0, lo, lo],
			[(nd + Vector3.BACK).normalized(), (nc + Vector3.BACK).normalized(), nc, nd],
			[Vector2(ud, 0.0), Vector2(uc, 0.0), Vector2(uc, BEVEL_T / z0), Vector2(ud, BEVEL_T / z0)])
		_quad(side, [d.p + d.n * BEVEL_S, c.p + c.n * BEVEL_S, c.p + c.n * BEVEL_S, d.p + d.n * BEVEL_S], [lo, lo, 0.0, 0.0],
			[nd, nc, nc, nd], [Vector2(ud, BEVEL_T / z0), Vector2(uc, BEVEL_T / z0), Vector2(uc, 1), Vector2(ud, 1)])

## Outline points in 3D (x, y), each with the direction that points away from the sole
## (outward for the outer edge, inward into the hole for the inner edge, so the bevel grows the wall)
func _ring3d(pts: PackedVector2Array, outer: bool) -> Array:
	var poly := PackedVector2Array()
	for p in pts: poly.append(T(p.x, p.y))
	var out := []
	var n := poly.size()
	for i in n:
		var tg := (poly[(i + 1) % n] - poly[(i - 1 + n) % n]).normalized()
		var nrm := Vector2(tg.y, -tg.x)
		if Geometry2D.is_point_in_polygon(poly[i] + nrm * 0.004, poly): nrm = -nrm   # make it point out
		if not outer: nrm = -nrm
		out.append({"p": poly[i], "n": nrm})
	return out

## One four-cornered face: corners (x, y) at heights zs, with normals and uvs.
## Turned so Godot draws the side its normals face.
func _quad(st: SurfaceTool, ps: Array, zs: Array, ns: Array, uvs: Array) -> void:
	var v := []
	for i in 4: v.append(Vector3(ps[i].x, ps[i].y, zs[i]))
	var face: Vector3 = (v[2] - v[0]).cross(v[1] - v[0])
	var order := [0, 1, 2, 0, 2, 3]
	if face.dot(ns[0] + ns[1] + ns[2] + ns[3]) < 0: order = [0, 2, 1, 0, 3, 2]
	for i in order:
		st.set_normal(ns[i]); st.set_uv(uvs[i]); st.add_vertex(v[i])


# ---------- a bit of leg above the hoof ----------

## The Blender horse leg (blender/horse_leg/, approved by Liam on Dec 4): hairline, heel bulbs,
## pastern, fetlock, cannon and the Clydesdale's feathers, built in this hoof's own space in cm.
## The goat (blender/goat_leg/) and the cow (blender/cow_leg/), both approved by Liam on Dec 5, have
## their own Blender legs: a
## hairline round both claws, the cleft between them and dewclaws (their heel bulbs are in the sole:
## heel). An animal without one gets the code-built leg.
const LEG_GLB := "res://models/horse_leg.glb"
const OWN_LEGS := {"goat": "res://models/goat_leg.glb", "cow": "res://models/cow_leg.glb"}
const LEG_SCALE := 6.25        # the model is in metres at real size; 1 hoof unit is 16 cm
var leg_code: Node3D           # the code-built leg (and its feathers), for the cow
var leg_blender: Node3D        # the Blender horse leg, or null if the model isn't there
var legs_own := {}             # animal id -> its own Blender leg (OWN_LEGS), if the model is there
var feathers_blender: Node3D

## Coronet, pastern and fetlock going up and away from you from the heels (-y in the hoof's own
## space, the top of the screen once TURN is applied), in the horse's hair colour, and the long
## white feathers a Clydesdale has round its hoof (demo buildHoof, which had the leg at the toe)
func _build_leg() -> void:
	leg_mat = Shapes.mat(Game.ANIMALS[0].leg, 0.95, 0.0, Tex.hair(), Vector2(3, 1))
	_build_leg_blender()
	_load_new_legs()
	leg_code = Node3D.new()
	leg_code.name = "LegCode"
	add_child(leg_code)
	var coronet := Shapes.add(leg_code, Shapes.cyl(0.3, 0.38, 0.12, 16, false), leg_mat, Vector3(0, -0.02, -0.03))
	coronet.rotation.x = PI / 2
	var leg := Shapes.add(leg_code, Shapes.cyl(0.2, 0.27, 2.3, 14, false), leg_mat, Vector3(0, -0.82, -0.86))
	leg.rotation.x = PI / 4
	var fet := Shapes.add(leg_code, Shapes.sphere(0.235, 14, 10), leg_mat, Vector3(0, -0.5, -0.56))
	fet.scale = Vector3(1, 1.2, 0.95)
	feathers = Node3D.new()
	feathers.name = "Feathers"
	leg_code.add_child(feathers)
	var fm := Shapes.mat(Color("f3efe6"), 0.95, 0.0, Tex.hair())
	for i in 16:
		var a := i / 16.0 * TAU
		var at := Vector3(cos(a) * 0.34, -0.12 + sin(a) * 0.34, -0.18)
		var to := Vector3(cos(a) * 0.9, -0.12 + sin(a) * 0.9, 0.05)
		var cone := Shapes.add(feathers, Shapes.cyl(0.0, 0.09, 0.5, 4), fm, at)
		cone.quaternion = Quaternion(Vector3.UP, (to - at).normalized())   # the tip points outward
	feathers.visible = false

## The Blender leg: glTF's Y-up turned back into the hoof's space (x across, +y toe, +z sole),
## its coat sharing leg_mat so it takes each animal's colour and the hair texture
func _build_leg_blender() -> void:
	leg_blender = _load_leg(LEG_GLB, "LegBlender")
	if leg_blender:
		# the Clydesdale's feathers (approved by Liam on Dec 5): curtains of hair hanging down each side
		# of the hoof past the toe, a skirt below the toe, hair over the pastern and a fringe over the
		# heels, in the game's hair texture along each lock, seen from both sides (the locks are flat)
		feathers_blender = leg_blender.find_child("feathers", true, false) as Node3D
		if feathers_blender:
			var fm := Shapes.mat(Color("e8e2d6"), 0.95, 0.0, Tex.hair(), Vector2(1, 2))
			fm.cull_mode = BaseMaterial3D.CULL_DISABLED
			for c in feathers_blender.find_children("*", "MeshInstance3D", true, false) + [feathers_blender]:
				if c is MeshInstance3D: c.material_override = fm
	for id in OWN_LEGS:
		var n := _load_leg(OWN_LEGS[id], "Leg_" + id)
		if n: legs_own[id] = n

func _load_leg(path: String, node_name: String) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var n: Node3D = load(path).instantiate()
	n.name = node_name
	n.basis = Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)).scaled(Vector3.ONE * LEG_SCALE)
	add_child(n)
	_coat_to(n)
	return n

func _coat_to(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.mesh:
			for i in c.mesh.get_surface_count():
				var m: Material = c.mesh.surface_get_material(i)
				if m and m.resource_name == "coat": c.set_surface_override_material(i, leg_mat)
		_coat_to(c)

## Which leg shows: the Blender horse leg on a one-claw hoof, an animal's own (OWN_LEGS) if it has
## one, else the code-built one
func show_leg() -> void:
	var h: Dictionary = Game.animal()
	var is_new := leg_detail == 3 and not new_legs.is_empty()
	for n in new_legs.values(): n.visible = false
	if is_new:
		leg_code.visible = false
		if leg_blender: leg_blender.visible = false
		for n in legs_own.values(): n.visible = false
		_show_new_leg(h)
		return
	var use_b := leg_blender != null and not cloven
	var id: String = h.get("id", "")
	if leg_detail == 2: id = BORROW_LEGS.get(id, id)     # more detail: borrow the goat's or cow's leg
	var own: Node3D = legs_own.get(id) if cloven else null
	leg_code.visible = not use_b and own == null
	if leg_blender: leg_blender.visible = use_b
	for n in legs_own.values(): n.visible = n == own
	feathers.visible = h.feather
	if feathers_blender: feathers_blender.visible = h.feather
	# a borrowed leg's pale dewclaws read as a pair of eyes on a dark coat: darken them to match it
	if own: _tint_dewclaws(own, leg_mat.albedo_color.darkened(0.6) if id != h.get("id", "") else Color(0, 0, 0, 0))
	_build_extras(h, id if own else ("horse" if use_b else ""))

## The dewclaws' colour on a goat or cow leg; a clear colour puts back the model's own
func _tint_dewclaws(n: Node, col: Color) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		for i in c.mesh.get_surface_count():
			var m: Material = c.mesh.surface_get_material(i)
			if m and m.resource_name == "dewclaw_horn":
				c.set_surface_override_material(i, null if col.a == 0.0 else Shapes.mat(col, 0.55))

## The animal changed: its leg colour, feathers, size and hoof shape (demo setHorse)
func set_horse() -> void:
	var h: Dictionary = Game.animal()
	var want_bulbs: bool = h.get("bulbs", false)
	if h.get("cloven", false) != cloven or want_bulbs != bulbs:
		bulbs = want_bulbs
		reshape(h.get("cloven", false))
	leg_mat.albedo_color = h.leg
	if leg_detail == 2: leg_mat.albedo_color = LEG_EXTRAS.get(h.get("id", ""), {}).get("coat", h.leg)
	show_leg()
	scale = Vector3.ONE * h.scale


# ---------- the painted legs (Dec 23, 2026: version 3, the default) ----------

## Built in blender/legs/ from Liam's photos: a waist at the pastern, the fetlock swelling out above it,
## heel bulbs, tendons, dewclaws and hair in fat clumps. One model for one-toed animals, one for big
## cloven ones and one for small ones; what shows and its colours are set per animal here:
##   kind: which model (left out: horse, or cow if it's cloven)
##   mark, mark_to: a second colour from the heels up to so many cm (a sock); below 0, from there up
##   stripes: bands of the mark colour, so many cm apart;  hair: the fringe and tuft's colour
##   shag / feathers: the long hair;  skin: the heel bulbs' tint
const NEW_LEGS := {"horse": "res://models/leg_horse.glb", "cow": "res://models/leg_cow.glb", "goat": "res://models/leg_goat.glb"}
# The horn (the hoof's rim and its outside) of animals whose isn't the usual tan, so each foot has its own outline
const HORN := {"goat": Color("e6c288"), "cow": Color("d9bb92"), "bison": Color("8d859c"), "reindeer": Color("aeb0bd"), "buffalo": Color("8f959f"),
	"ox": Color("dcb27c"), "moose": Color("b59a7c"), "satyr": Color("c08c50"), "minotaur": Color("b4604a"), "donkey": Color("b3a596"),
	"pegasus": Color("eee2cc"), "unicorn": Color("f3d3e2"), "hippocampus": Color("a3d6c4"), "centaur": Color("a9785a")}
const LEG_LOOKS := {
	"quarter": {"mark": Color("f3ead8"), "mark_to": 3.7, "hair": Color("f3ead8")},
	"draft": {"mark": Color("e9dfcb"), "mark_to": 4.0, "hair": Color("e9dfcb"), "shag": true},
	"clyde": {"feathers": true, "hair": Color("f6f0e2")},
	"pony": {"mark": Color("6b4a34"), "mark_to": 3.4, "hair": Color("f0dfb8"), "shag": true, "shag_col": Color("d8b57c")},
	"donkey": {"mark": Color("4f4745"), "mark_to": 0.0, "stripes": 4.6, "hair": Color("d5cabb")},
	"goat": {"kind": "goat", "hair": Color("f0e8d8")},
	"cow": {"mark": Color("35302f"), "mark_to": -4.6, "hair": Color("f2ede4")},
	"reindeer": {"kind": "goat", "mark": Color("efe8da"), "mark_to": 3.6, "hair": Color("efe8da"), "shag": true, "shag_col": Color("a8957f")},
	"bison": {"shag": true, "hair": Color("3a281f"), "shag_col": Color("5b3f2c")},
	"buffalo": {"mark": Color("8d8a83"), "mark_to": 4.2, "hair": Color("4a4c4f")},
	"ox": {"mark": Color("ecdcc2"), "mark_to": 3.6, "hair": Color("ecdcc2")},
	"moose": {"coat": Color("a3978a"), "mark": Color("3d3029"), "mark_to": -7.0, "hair": Color("7d7063")},
	"centaur": {"mark": Color("3a2620"), "mark_to": 4.4, "hair": Color("3a2620")},
	"satyr": {"kind": "goat", "shag": true, "hair": Color("4b382c"), "shag_col": Color("7d6248")},
	"pegasus": {"hair": Color("fffdf6"), "wings": true},
	"hippocampus": {"mark": Color("a5dcc4"), "mark_to": 0.0, "stripes": 2.3, "hair": Color("a5dcc4"), "fins": true, "skin": Color(0.5, 0.86, 0.86)},
	"unicorn": {"feathers": true, "hair": Color("fff3f8"), "skin": Color(1.05, 0.88, 0.98)},
	"minotaur": {"shag": true, "hair": Color("2a1c17"), "shag_col": Color("503a2d")},
}
var new_legs := {}

func _load_new_legs() -> void:
	for id in NEW_LEGS:
		var n := _load_leg(NEW_LEGS[id], "NewLeg_" + id)
		if n:
			new_legs[id] = n
			n.visible = false

func _show_new_leg(h: Dictionary) -> void:
	var look: Dictionary = LEG_LOOKS.get(h.get("id", ""), {})
	var leg: Node3D = new_legs.get(look.get("kind", "cow" if cloven else "horse"))
	if leg == null: return
	leg.visible = true
	var horn: Color = HORN.get(h.get("id", ""), Color("c9ab7e"))
	var r = get_node_or_null("ShoesRim")
	if r:
		r.old = horn.darkened(0.3) if HORN.has(h.get("id", "")) else r.C_OLD
		r.old_hi = horn.darkened(0.14) if HORN.has(h.get("id", "")) else r.C_OLD_HI
		if r.M > 0:
			for n in r.M: r.vert(n)
			r.flush()
	if _wall:
		_wall.get_surface_override_material(0).set_shader_parameter("tint", horn)
		_wall.get_surface_override_material(1).set_shader_parameter("tint", Color(1.0, 1.0, 1.0).lerp(Color(horn.r / 0.788, horn.g / 0.671, horn.b / 0.494), 0.7))
	var coat: Color = look.get("coat", h.leg)
	var hair: Color = look.get("hair", coat)
	for c in leg.find_children("*", "MeshInstance3D", true, false):
		var part := String(c.name)
		c.visible = {"shag": look.get("shag", false), "feathers": look.get("feathers", false),
			"fringe": not look.get("shag", false) and not look.get("feathers", false), "tuft": not look.get("shag", false) and not look.get("feathers", false)}.get(part, true)
		if not c.visible: continue
		var sm: StandardMaterial3D = c.mesh.surface_get_material(0)
		var cm := sm.resource_name.trim_prefix("painted_").get_slice("__", 0).replace("_", ".").to_float()
		var px := maxf(8.0, roundf(cm * 10.0))          # 10 pixels a cm, like the sole
		if part in ["bulbs", "claws"]:
			c.set_surface_override_material(0, Pix.mat(sm.albedo_texture, px, {"tint": look.get("skin", Color.WHITE) if part == "bulbs" else Color.WHITE, "rough": 0.8}))
			continue
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/coat.gdshader")
		m.set_shader_parameter("tex", sm.albedo_texture)
		m.set_shader_parameter("cells", Vector2(px, px))
		m.set_shader_parameter("gain", lerpf(1.35, 0.88, smoothstep(0.35, 0.95, (hair if part != "leg" else coat).get_luminance())))
		m.set_shader_parameter("tint", {"leg": coat, "shag": look.get("shag_col", hair)}.get(part, hair))
		m.set_shader_parameter("mark", look.get("mark", coat) if part == "leg" else look.get("shag_col", hair).darkened(0.25))
		m.set_shader_parameter("mark_to", look.get("mark_to", 0.0) if part == "leg" else 0.0)
		m.set_shader_parameter("stripes", look.get("stripes", 0.0) if part == "leg" else 0.0)
		c.set_surface_override_material(0, m)
	_build_extras(h, "horse")


# ---------- more leg detail (a version to compare) ----------

## Liam (Dec 13): "the animals' legs need more detail". Two versions, Shift+L in the barn flips them
## (barn/holder.gd), or start with -- --leg-detail=2:
##   1: the legs as approved (the default)
##   2: more detail: the tendons down the back of the cannon, a tuft of hair at the fetlock, and each
##      animal's own extras below (LEG_EXTRAS); the cloven animals without a Blender leg of their own
##      borrow the goat's or the cow's (BORROW_LEGS) instead of the old code-built tube
## The camera looks at the back of the leg (the heels' side), so that's where the detail goes. Hair
## hangs with gravity (down the screen, toward the toe) and always stays behind the wall, so the hoof
## covers it and it never hides the sole.
static var leg_detail := 3        # 3: the painted legs above
## (all the cow's: the goat leg's dewclaws face the camera, and on these animals they read as a pair of
## eyes; the cow's sit round toward the sides)
const BORROW_LEGS := {"satyr": "cow", "reindeer": "cow", "moose": "cow", "bison": "cow", "buffalo": "cow",
	"ox": "cow", "minotaur": "cow"}
## Per animal (anything left out uses the defaults in _build_extras):
##   tuft: how long the hair at the back of the fetlock is (hoof units: 1 is about 16 cm), 0 for none
##   tuft_col: its colour if not the coat's;  shag: long locks over the cannon and fetlock (bison, satyr)
##   curtain: long hair falling each side of the hoof (unicorn's silky feathering, reindeer's thick hair)
##   bands: dark stripes round the leg (a donkey's leg barring);  coat: a different leg colour (the
##   moose's pale stockings);  fins: the hippocampus's sea fins;  wings: little feathers (the pegasus)
const LEG_EXTRAS := {
	"quarter": {"tuft": 0.22},
	"pony": {"tuft": 0.34, "shag": 0.3},
	"clyde": {"tuft": 0.0},                        # its feathers already cover the fetlock
	"donkey": {"tuft": 0.2, "bands": 3},
	"goat": {"tuft": 0.2},
	"cow": {"tuft": 0.14},
	"reindeer": {"tuft": 0.3, "curtain": 0.34, "curtain_col": Color("e9e2d2")},
	"bison": {"tuft": 0.4, "shag": 0.62, "tuft_col": Color("2e2016")},
	"buffalo": {"tuft": 0.1},
	"ox": {"tuft": 0.18},
	"moose": {"tuft": 0.24, "coat": Color("9a8e7c")},
	"centaur": {"tuft": 0.24},
	"satyr": {"tuft": 0.4, "shag": 0.55},
	"pegasus": {"tuft": 0.16, "wings": true},     # a little fan of feathers each side of the pastern
	"hippocampus": {"tuft": 0.0, "fins": true},
	"unicorn": {"tuft": 0.5, "curtain": 0.62, "curtain_col": Color("fbf3f4"), "tuft_col": Color("fbf3f4")},
	"minotaur": {"tuft": 0.34, "shag": 0.3, "tuft_col": Color("1f1510")},
}
## Where each Blender leg runs, from its build.py (cm turned into hoof units): the pastern leaves the
## heels at 40 degrees, the fetlock bends the cannon 35 degrees further, nearly along the sole's plane
const LEG_LINES := {
	"horse": {"pastern": 10.5, "fet_d": 8.5, "can_w": 8.5, "can_d": 7.0},
	"goat": {"pastern": 11.0, "fet_d": 8.6, "can_w": 7.5, "can_d": 6.5},
	"cow": {"pastern": 9.0, "fet_d": 7.6, "can_w": 7.0, "can_d": 6.2},
}
var leg_extra: Node3D

## The extras for this animal on the leg that's showing ("horse", "goat", "cow", or "" for the
## code-built one, which gets none)
func _build_extras(h: Dictionary, leg: String) -> void:
	if leg_extra: leg_extra.queue_free()
	leg_extra = null
	var x: Dictionary = LEG_EXTRAS.get(h.get("id", ""), {})
	if leg_detail == 3: x = {"tuft": 0.0, "fins": x.get("fins", false), "wings": x.get("wings", false)}
	if leg_detail == 1 or not LEG_LINES.has(leg) or (leg_detail == 3 and not x.fins and not x.wings): return
	leg_extra = Node3D.new()
	leg_extra.name = "LegExtra"
	add_child(leg_extra)
	var line: Dictionary = LEG_LINES[leg]
	var cm := 1.0 / 16.0
	var d1 := Vector3(0, -cos(deg_to_rad(40.0)), -sin(deg_to_rad(40.0)))     # up the pastern
	var d2 := Vector3(0, -cos(deg_to_rad(5.0)), -sin(deg_to_rad(5.0)))       # up the cannon
	var back1 := Vector3(0, -0.643, 0.766)          # the back of the pastern, facing the camera
	var back2 := Vector3(0, -0.087, 0.996)          # the back of the cannon
	var s0 := Vector3(0, -4.2, -2.4) * cm
	var fet: Vector3 = s0 + d1 * float(line.pastern) * cm
	var can_w: float = line.can_w * cm / 2; var can_d: float = line.can_d * cm / 2
	var g := _gravity()
	var coat: Color = leg_mat.albedo_color
	if leg_detail == 2:
		# the flexor tendons: a long, low ridge down the middle of the back of the cannon
		var ten := Shapes.add(leg_extra, Shapes.sphere(1.0, 12, 8), leg_mat, fet + d2 * 0.95 + back2 * (can_d - 0.045))
		ten.basis = Basis(Vector3.RIGHT, d2, back2) * Basis.from_scale(Vector3(can_w * 0.42, 0.78, 0.08))
		# a soft bump where the fetlock joint shows at its back
		var bump := Shapes.add(leg_extra, Shapes.sphere(1.0, 12, 8), leg_mat, fet + back1 * (line.fet_d * cm / 2 - 0.02))
		bump.basis = Basis(Vector3.RIGHT, d1, back1) * Basis.from_scale(Vector3(can_w * 0.7, 0.16, 0.06))
	var hair := {}                                  # colour -> SurfaceTool, so each colour is one mesh
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(h.get("id", ""))
	# the tuft at the back of the fetlock: a fan of locks starting down the leg, then falling
	var tuft: float = x.get("tuft", 0.2)
	if tuft > 0.0:
		var col: Color = x.get("tuft_col", coat.darkened(0.15))
		for i in 15:
			var a := (i - 7) / 7.0
			var root: Vector3 = fet + back1 * (line.fet_d * cm / 2 - 0.01) * sqrt(1.0 - a * a * 0.6) + Vector3(a * can_w * 0.75, 0, 0) - d1 * rnd.randf_range(0.0, 0.08)
			var dir := (-d1 * 0.6 + Vector3(a * 0.3, 0, 0) + back1 * 0.35).normalized()
			_lock(hair, col.lightened(rnd.randf_range(-0.08, 0.08)), root, dir, g, tuft * rnd.randf_range(0.6, 1.1), 0.045, 0.006, 0.85, back1)
	# two faint creases across the back of a horse's pastern, where it folds (ref/held_up_rasp.webp);
	# not on the cloven legs, where with the dewclaws they made a face
	if leg == "horse":
		for t in [0.25, 0.38]:
			var c: Vector3 = s0 + d1 * t
			var pts := []
			for k in 7:
				var a := lerpf(-0.75, 0.75, k / 6.0)
				pts.append(c + Vector3(sin(a) * 0.265, 0, 0) + back1 * (cos(a) * 0.215 + 0.003))
			_band(hair, coat.darkened(0.2), pts, d1, 0.007)
	# shaggy locks over the cannon and fetlock (bison, satyr, pony, minotaur)
	var shag: float = x.get("shag", 0.0)
	if shag > 0.0:
		for i in 26:
			var t := rnd.randf_range(0.0, 1.6)
			var a := rnd.randf_range(-1.0, 1.0)
			var root: Vector3 = fet + d2 * t + back2 * can_d * sqrt(1.0 - a * a) * 0.95 + Vector3(a * can_w, 0, 0)
			var dir := (g + Vector3(a * 0.4, 0, 0)).normalized()
			_lock(hair, coat.darkened(rnd.randf_range(0.05, 0.3)), root, dir, g, shag * rnd.randf_range(0.6, 1.0), 0.09, 0.015, 0.8, back2)
	# a curtain of long hair falling past each side of the hoof (unicorn, reindeer)
	var curtain: float = x.get("curtain", 0.0)
	if curtain > 0.0:
		var col: Color = x.get("curtain_col", coat)
		for side in [1, -1]:
			var out := 1.1 if side > 0 else 0.7      # the hoof is turned a little, hiding more of the +x side
			for i in 13:
				var k := i / 12.0
				var root: Vector3 = s0 + d1 * lerpf(0.05, 0.65, k) + Vector3(side * 0.27, 0, 0) + back1 * 0.12
				var dir := (g + Vector3(side * out, 0, 0)).normalized()
				_lock(hair, col.darkened(rnd.randf_range(0.0, 0.12)), root, dir, g, curtain * rnd.randf_range(0.75, 1.05), 0.1, 0.012, 0.6, Vector3(0, 0, 1))
	# the donkey's dark leg stripes: thin bands round the cannon
	for i in x.get("bands", 0):
		var band := Shapes.add(leg_extra, Shapes.cyl(1.0, 1.0, 1.0, 16, false), Shapes.mat(coat.darkened(0.55), 0.95), fet + d2 * (0.45 + i * 0.32))
		band.basis = Basis(Vector3.RIGHT, d2, back2) * Basis.from_scale(Vector3(can_w + 0.012, 0.05, can_d + 0.012))
	# the hippocampus's fins: broad sea-green fans out of each side of the fetlock and the cannon
	if x.get("fins", false):
		for side in [1, -1]:
			for i in 6:
				var root: Vector3 = s0 + d1 * (0.12 + i * 0.09) + Vector3(side * 0.25, 0, 0)
				var dir := (Vector3(side * (1.4 if side > 0 else 1.0), 0, 0) + g * 0.5 - d1 * 0.4).normalized()
				_lock(hair, Color(0.45, 0.95, 0.85, 0.8), root, dir, g, 0.36 - absf(i - 2.5) * 0.04, 0.16, 0.03, 0.25, Vector3(0, 0, 1))
	# the pegasus: a little fan of white feathers at each side of the fetlock
	if x.get("wings", false):
		for side in [1, -1]:
			for i in 6:
				var root: Vector3 = s0 + d1 * (0.4 + i * 0.04) + Vector3(side * 0.24, 0, 0)
				var dir := (Vector3(side, 0, 0) * 0.8 - d1 * (0.1 + i * 0.18)).normalized()
				_lock(hair, Color("fbf8f0"), root, dir, g, 0.26 + i * 0.03, 0.02, 0.0, 0.1, Vector3(0, 0, 1), true)
	for col in hair:
		var m := Shapes.mat(col, 0.95, 0.0, Tex.hair(), Vector2(1, 1.5))
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if col.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var pm: Material = m
		if leg_detail == 3: pm = Pix.mat(load("res://look/tex/horn.png"), Vector2(60, 24), {"tint": col.lightened(0.45), "alpha": col.a, "two_sided": true, "uv": Vector2(0.3, 1.0)})
		var mi := MeshInstance3D.new()
		mi.mesh = hair[col].commit()
		mi.material_override = pm
		leg_extra.add_child(mi)

## A thin strip through pts, w wide along across (a crease or a stripe lying on the leg)
func _band(tools: Dictionary, col: Color, pts: Array, across: Vector3, w: float) -> void:
	if not tools.has(col):
		var st0 := SurfaceTool.new()
		st0.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[col] = st0
	var st: SurfaceTool = tools[col]
	for j in pts.size() - 1:
		var a: Vector3 = pts[j]; var b: Vector3 = pts[j + 1]
		var nrm := (b - a).cross(across).normalized()
		for v in [a - across * w, a + across * w, b + across * w, a - across * w, b + across * w, b - across * w]:
			st.set_normal(nrm); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(v)

## Straight down (the barn's floor) in the hoof's own space, as barn.gd turns it to rest
func _gravity() -> Vector3:
	return Basis.from_euler(Vector3(0.22, -0.12, TURN), EULER_ORDER_XYZ).inverse() * Vector3.DOWN

## One flat lock of hair: from root along dir, bending toward gravity g as it goes (droop 0..1),
## w0 wide at the root narrowing to w1, its flat side toward face. leaf: widest in the middle (a
## feather). It never comes out past the back of the wall, so the hoof hides it from there on.
func _lock(tools: Dictionary, col: Color, root: Vector3, dir: Vector3, g: Vector3, length: float,
		w0: float, w1: float, droop: float, face: Vector3, leaf := false) -> void:
	if not tools.has(col):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[col] = st
	var st: SurfaceTool = tools[col]
	var n := 6
	var pts := [root]
	for j in n:
		var k := float(j + 1) / n
		var p: Vector3 = pts[-1] + dir.lerp(g, droop * k).normalized() * (length / n)
		p.z = minf(p.z, -0.01)
		pts.append(p)
	var rows := []
	for j in n + 1:
		var k := float(j) / n
		var tg: Vector3 = (pts[mini(j + 1, n)] - pts[maxi(j - 1, 0)]).normalized()
		var side := tg.cross(face).normalized()
		if side.length() < 0.5: side = Vector3.RIGHT
		var w := lerpf(w0, w1, k) if not leaf else 0.09 * sin(PI * minf(1.0, k * 1.1)) + 0.01
		rows.append([pts[j] - side * w / 2, pts[j] + side * w / 2, k])
	var nrm := face.normalized()
	for j in n:
		var a: Array = rows[j]; var b: Array = rows[j + 1]
		for v in [[a[0], 0.0, a[2]], [a[1], 1.0, a[2]], [b[1], 1.0, b[2]], [a[0], 0.0, a[2]], [b[1], 1.0, b[2]], [b[0], 0.0, b[2]]]:
			st.set_normal(nrm); st.set_uv(Vector2(v[1], v[2])); st.add_vertex(v[0])


# ---------- the sole as a height field ----------

## The sole's mesh node, made once (its grid is rebuilt by _build_heightmap)
func _build_sole_node() -> void:
	_sole_mat = ShaderMaterial.new()
	_sole_mat.shader = load("res://look/sole.gdshader")
	_sole_mat.set_shader_parameter("spacing", 240.0 / (N - 1) / 300.0 * HS)
	var mi := MeshInstance3D.new()
	mi.name = "Sole"
	mi.mesh = _mesh
	mi.material_override = _sole_mat
	mi.position.z = z0
	add_child(mi)

func _build_heightmap() -> void:
	var n := N * N
	inside.resize(n); frog.resize(n); edge.resize(n); layers.resize(n); straw.resize(n)
	sole.resize(n); start.resize(n); rub.resize(n); crack.resize(n); smear.resize(n)
	base.resize(n); thick.resize(n); jit.resize(n); stroke.resize(n); blocked.resize(n)
	_pos.resize(n); _col.resize(n); _uv.resize(n); _h.resize(n); _look.resize(n * 4); straw_at.resize(n)
	_idx.clear()
	_claw_pts = []
	for claw in claws: _claw_pts.append(outline(claw.inner, 10))
	_frog_pts = outline(frog_cmds, 10) if not frog_cmds.is_empty() else PackedVector2Array()
	var claw_of := PackedInt32Array(); claw_of.resize(n)     # which claw each point is on

	for j in N:
		for i in N:
			var k := j * N + i
			var px := vpx(i); var py := vpy(j)
			var p := T(px, py)
			_pos[k] = Vector3(p.x, p.y, -0.012)
			_uv[k] = Vector2(float(i) / (N - 1), float(j) / (N - 1))
			var ins := false
			for c in _claw_pts.size():
				if Geometry2D.is_point_in_polygon(Vector2(px, py), _claw_pts[c]):
					ins = true; claw_of[k] = c
					break
			inside[k] = 1 if ins else 0
			frog[k] = 1 if ins and not _frog_pts.is_empty() and Geometry2D.is_point_in_polygon(Vector2(px, py), _frog_pts) else 0

	# points within 4 steps of the wall count as "edge"
	for j in N:
		for i in N:
			var k := j * N + i
			if not inside[k]: continue
			var near_wall := false
			for dj in range(-4, 5):
				for di in range(-4, 5):
					var ii := i + di; var jj := j + dj
					if ii < 0 or jj < 0 or ii >= N or jj >= N: continue
					if not inside[jj * N + ii]: near_wall = true
			edge[k] = 1 if near_wall else 0

	# real hoof depth: a cupped sole that falls into deep grooves either side of the frog,
	# a frog that rises out of them, and a cleft down the middle of the frog
	var to_frog := _steps_from(func(k): return frog[k] == 1)
	var in_frog := _steps_from(func(k): return frog[k] == 0)
	for j in N:
		for i in N:
			var k := j * N + i
			if not inside[k]: continue
			var px := vpx(i); var py := vpy(j)
			var cl: Dictionary = claws[claw_of[k]]     # each claw's sole is cupped around its own middle
			var dx: float = (px - cl.c.x) / cl.r.x; var dy: float = (py - cl.c.y) / cl.r.y
			var b := -0.03 * (1.0 - minf(1.0, dx * dx + dy * dy))
			if frog[k]:
				var e := minf(1.0, in_frog[k] / 5.0)
				b = b - 0.03 + 0.036 * sqrt(e)
				if absf(px - 150.0) < 4.0 and py > 175.0:
					b -= 0.016 * (1.0 - absf(px - 150.0) / 4.0)
			else:
				var g := to_frog[k]
				b -= 0.034 * maxf(0.0, 1.0 - g / 5.0) + 0.012 * maxf(0.0, 1.0 - g / 18.0)
			base[k] = b

	# the marks from Liam's photos: white line, grooves, bars, cleft
	var to_wall := _steps_from(func(k): return inside[k] == 0)
	wall_d.resize(n); groove.resize(n); bar.resize(n); cleft.resize(n); heel.resize(n)
	for j in N:
		for i in N:
			var k := j * N + i
			wall_d[k] = to_wall[k]; groove[k] = 0.0; bar[k] = 0.0; cleft[k] = 0.0; heel[k] = 0.0
			if not inside[k]: continue
			var px := vpx(i); var py := vpy(j)
			if cloven:
				if not bulbs: continue
				# the heel bulb: an oval at the claw's heel end, nudged toward the claw's outer side
				var cl: Dictionary = claws[claw_of[k]]
				var side := signf(cl.c.x - 150.0)
				var bc := Vector2(cl.c.x + side * BULB_AT.x * cl.r.x, cl.c.y + BULB_AT.y * cl.r.y)
				var q := Vector2((px - bc.x) / (cl.r.x * BULB_SIZE.x), (py - bc.y) / (cl.r.y * BULB_SIZE.y))
				heel[k] = clampf(1.0 - q.length_squared(), 0.0, 1.0)
				base[k] += 0.02 * sqrt(heel[k])          # it stands a little proud, rounded
				continue
			if _frog_pts.is_empty(): continue
			if frog[k]:
				if py > 175.0: cleft[k] = maxf(0.0, 1.0 - absf(px - 150.0) / 4.0) * minf(1.0, (py - 175.0) / 20.0)
				continue
			groove[k] = clampf(1.0 - (to_frog[k] - 1.0) / 2.5, 0.0, 1.0)
			if to_frog[k] < 2.0: continue
			for seg in BARS:
				var q := Geometry2D.get_closest_point_to_segment(Vector2(px, py), seg[0], seg[1])
				var along: float = clampf((seg[0].y - q.y) / (seg[0].y - seg[1].y), 0.0, 1.0)
				var wdt := 6.0 * (1.0 - 0.6 * along)          # wide at the heel, narrowing to its tip
				bar[k] = maxf(bar[k], clampf(1.0 - q.distance_to(Vector2(px, py)) / wdt, 0.0, 1.0))
			if bar[k] > 0.0: base[k] += 0.014 * bar[k]   # the bars stand a little proud
	# soften the grid's stair steps along the frog: blur the depth and the marks a little
	for field in [base, groove, bar, cleft, heel]:
		for pass_n in 2: _blur_inside(field)

	for y in N - 1:
		for x in N - 1:
			var a := y * N + x; var bq := a + 1; var c := a + N; var d := c + 1
			if inside[a] or inside[bq] or inside[c] or inside[d]:
				_idx.append_array([a, bq, c, bq, d, c])
	# the sheet of points itself never changes: the shader lifts each one to its height
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pos
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _idx
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.custom_aabb = AABB(Vector3(-0.6, -0.6, -0.2), Vector3(1.2, 1.2, 0.4))
	_make_clods()

## Lumps in the mud: rounded clods with dark seams between them, a different set for each layer down
func _make_clods() -> void:
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	fn.fractal_type = FastNoiseLite.FRACTAL_NONE
	for l in clods.size():
		fn.seed = 40 + l; fn.frequency = [0.085, 0.12, 0.055][l]
		var c: PackedFloat32Array = clods[l]
		c.resize(N * N)
		for j in N:
			for i in N: c[j * N + i] = clampf((fn.get_noise_2d(i, j) + 1.0) * 2.2, 0.0, 1.0)   # 0 in the seams, 1 on top
		clods[l] = c
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM; fn.fractal_octaves = 3
	fn.frequency = 0.045
	cloud.resize(N * N)
	for j in N:
		for i in N: cloud[j * N + i] = clampf(fn.get_noise_2d(i, j) * 0.9 + 0.5, 0.0, 1.0)

## One 3 x 3 blur of a per-point field, over the sole only (points off the sole stay as they are)
func _blur_inside(f: PackedFloat32Array) -> void:
	var src := f.duplicate()
	for j in range(1, N - 1):
		for i in range(1, N - 1):
			var k := j * N + i
			if not inside[k]: continue
			var s := 0.0; var w := 0.0
			for dj in range(-1, 2):
				for di in range(-1, 2):
					var q := k + dj * N + di
					if inside[q]:
						var wt := 2.0 if (di == 0 and dj == 0) else 1.0
						s += src[q] * wt; w += wt
			f[k] = s / w

## How many grid steps each point is from the nearest point where seed_fn is true
func _steps_from(seed_fn: Callable) -> PackedFloat32Array:
	var d := PackedFloat32Array(); d.resize(N * N); d.fill(1e9)
	var q := PackedInt32Array()
	for k in N * N:
		if seed_fn.call(k): d[k] = 0; q.append(k)
	var h := 0
	while h < q.size():
		var k2 := q[h]; h += 1
		var x := k2 % N; var y := k2 / N
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var xx: int = x + o.x; var yy: int = y + o.y
			if xx < 0 or yy < 0 or xx >= N or yy >= N: continue
			var kk := yy * N + xx
			if d[kk] > d[k2] + 1: d[kk] = d[k2] + 1; q.append(kk)
	return d


## What the layer is made of when L layers are left at a point (L = 1 is the bottom one)
func mat_at(L: int) -> String:
	return stack[stack.size() - L]

## Whether a find can hide at point k: the top layer still on there is one finds hide in
func finds_at(k: int) -> bool:
	return layers[k] > 0 and Mud.MATERIALS[mat_at(layers[k])].finds

## Fresh mud on the hoof: blobs of this animal's mud (usually crust over packed mud over muck),
## thickest in the middle of each blob, with straw and pebbles.
## The sole under it starts 3 layers thick (2 at the frog), plus whatever the hoof hardener
## or balm adds (demo setupMud)
func setup_mud() -> void:
	stack = Mud.stack_for(Game.animal())
	var n_layers := stack.size()
	var layer_step := 0.3 if n_layers <= 4 else 0.9 / (n_layers - 1)
	seed3 = [randf_range(0, 6), randf_range(0, 6), randf_range(0, 6)]
	var spots := [[95,112],[205,115],[150,80],[118,168],[184,170],[150,206],[98,200],[204,202],[150,145],[78,158],[224,158],[130,118],[172,122]]
	var blobs := []
	for s in spots:
		if randf() < 0.8: blobs.append([s[0] + randf_range(-10, 10), s[1] + randf_range(-10, 10), randf_range(26, 46)])
	blobs.append([150, 192, 36])
	mud0 = 0; hurt = 0; pink = 0
	wounds.clear()
	for a in [sore, mist, dust]: a.resize(N * N); a.fill(0.0)
	blocked.fill(0); crack.fill(0); smear.fill(0)
	var extra: int = Game.sole_extra()
	for j in N:
		for i in N:
			var k := j * N + i
			stroke[k] = -1
			jit[k] = randf_range(0.9, 1.06)
			rub[k] = 0.0
			if not inside[k]:
				layers[k] = 0; sole[k] = 0
				continue
			var px := vpx(i); var py := vpy(j); var f := 0.0
			for b in blobs:
				f = maxf(f, 1.0 - Vector2(px - b[0], py - b[1]).length() / b[2])
			var t := f + noise(px, py, seed3) * 0.2
			# 1 layer from t > 0.03, then one more every 0.3 (3 layers: 0.03, 0.3, 0.6). A stack deeper
			# than 4 (the moose's bog) packs its steps closer, so its top layers still show
			var L := 0
			if t > 0.03: L = 1
			for m in range(2, n_layers + 1):
				if t > layer_step * (m - 1): L = m
			if frog[k] and py > 168: L = maxi(L, mini(2, n_layers))
			if L > 0 and stack[0] == "cloud": L = mini(L + 1, n_layers)      # a good deep bank of it
			if stack[0] == "rainbow": L = maxi(L, 2)                          # it glazes the whole sole
			layers[k] = L
			start[k] = (2 if frog[k] else 3) + extra
			sole[k] = start[k]
			thick[k] = LAYER_H * (1.0 + 0.5 * (cloud[(k + int(seed3[1] * 1900.0)) % (N * N)] - 0.5))
			var r := randf()
			straw[k] = 2 if (L > 0 and r < 0.012) else 0
			straw_at[k] = L if r < 0.007 else maxi(1, L - 1)
	_lay_straw()
	twists.setup()
	for k in N * N:
		if layers[k] > 0: mud0 += 1
	mud = mud0
	refresh_all()


## Bits caught in the mud: stalks of straw lying every way (most on top, some a layer or two down), or
## little clumps where the material has bits of its own (the moss's mushrooms, the barnacles' shells)
func _lay_straw() -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(seed3)
	for n in 48:                   # (half what it was: more made the mud read as camouflage)
		var i := rnd.randi_range(4, N - 5); var j := rnd.randi_range(4, N - 5)
		var L := layers[j * N + i]
		if L == 0: continue
		var deep := maxi(1, L - (0 if rnd.randf() < 0.6 else rnd.randi_range(1, 2)))
		var m: Dictionary = Mud.info(mat_at(L))
		var stalk: bool = not m.has("specks") or m.get("stalks", false)
		var a := rnd.randf_range(0, TAU)
		var dir := Vector2(cos(a), sin(a))
		var bend := rnd.randf_range(-0.06, 0.06)
		var p := Vector2(i, j)
		for s in (rnd.randi_range(5, 13) if stalk else 1):
			for o in ([Vector2i.ZERO] if stalk else [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]):
				var x: int = clampi(roundi(p.x) + o.x, 0, N - 1); var y: int = clampi(roundi(p.y) + o.y, 0, N - 1)
				var k := y * N + x
				if layers[k] >= deep: straw[k] = 1; straw_at[k] = deep if stalk else layers[k]
			p += dir; dir = dir.rotated(bend)

## Height and color of one point, from its mud layers and how much sole is left (demo vertexLook)
func vertex_look(k: int) -> void:
	var c: Color
	var z: float
	var wet := 0.0
	if not inside[k]:
		z = -0.012; c = COL.wall
	else:
		var L := layers[k]; var S := sole[k]; var st := start[k]
		z = base[k] - (st - S) * SOLE_STEP
		if L > 0:
			var rb := rub[k]
			var i := k % N; var j := k / N
			z += (L - rb * 0.8) * thick[k] + (cloud[(k + L * 2711) % (N * N)] - 0.5) * 0.008 
			var m: Dictionary = Mud.info(mat_at(L))
			c = m.color
			wet = m.get("wet", 0.0)
			# lumpy: rounded clods, darker down in the seams (thinner as the rag rubs it away)
			var lump: float = clods[L % 3][k]
			z += (lump - 0.6) * m.get("clod", 0.007) * (1.0 - rb)
			c = c.darkened((1.0 - lump) * 0.22).lerp(c.lightened(0.1), lump * 0.5)
			if m.has("grain"):
				# speckled: each point a little lighter or darker, some a light pebble
				var deep := stack.size() - L
				if m.has("deep_col"): c = c.lerp(m.deep_col, deep / 2.0)   # ice: bluer, not darker, deeper down (wet mud: wetter)
				else: c = c.darkened(m.get("deep_dark", 0.14) * deep)      # a shade darker deeper down, so each layer shows
				var h := fposmod(sin(k * 12.9898 + L * 4.1) * 43758.5453, 1.0)
				if h < m.pebbles: c = c.lightened(0.35)
				else: c = Color(c * (1.0 - m.grain + 2.0 * m.grain * fposmod(h * 7.31, 1.0)), 1.0)
			if mat_at(L) == "rainbow":
				# the unicorn's crust: six bands of colour (barn/twists.gd). The one that's loose is bright and
				# glittering; the ones still held down are duller and lie flatter
				var glint := fposmod(sin(k * 78.233 + L * 9.1) * 43758.5453, 1.0)
				c = twists.band_color(k)
				if L == stack.size(): c = c.lightened(0.14)
				if twists.held(k): c = c.lerp(Color("8d8496"), 0.42)
				else:
					z += 0.007
					if glint < 0.16: c = Color("fffdf6")
			if blocked[k] == Twists.WALL:
				# the minotaur's maze: a pale stone wall with mortar lines, standing up out of the dust
				z += LAYER_H * 1.6
				c = Color("e3d6b4") if (i + (j / 4 % 2) * 4) % 8 > 0 and j % 4 > 0 else Color("a08f6c")
				var gap := false
				for q in [k - 1, k + 1, k - N, k + N]: if blocked[q] != Twists.WALL: gap = true
				if gap: c = c.darkened(0.22)
			elif mat_at(L) == "stonedust": c = c.darkened(0.16)
			if crack[k] and mat_at(L) == "ice":
				# cracked ice: blue splits running through it, frosted all over once it's loose
				var ix := vpx(i) * 0.13; var iy := vpy(j) * 0.13
				var split := minf(absf(sin(ix * 1.6 + iy * 0.9 + sin(iy * 1.7))), absf(sin(iy * 1.5 - ix * 1.1 + sin(ix * 1.4) * 1.3)))
				if split < (0.13 if crack[k] == 1 else 0.2): c = Color("4f86ad"); z -= 0.002
				elif crack[k] >= ICE_TAPS: c = Color("ffffff").darkened(0.12 * (1.0 - lump)); wet = 0.1; z += 0.003
			if crack[k] and CRACKS.has(mat_at(L)):
				# cracked dry clay: dark crazing lines between lifted, paler plates
				var cx := vpx(i) * 0.16; var cy := vpy(j) * 0.16
				var web := absf(sin(cx * 1.7 + sin(cy * 1.3) * 1.6)) * absf(sin(cy * 1.9 + sin(cx * 1.1) * 1.4))
				c = c.darkened(0.6) if web < 0.2 else c.lightened(0.12)
				z += 0.0015
			if mat_at(L) == "wet":
				# wet paddy mud: soft glossy patches where the light catches the wet, and smeared-over
				# points streaked a bit paler, so you can see where the pick dragged it
				var sh := noise(vpx(i) * 2.2, vpy(j) * 2.2, seed3)
				if sh > 0.35: c = c.lightened(minf((sh - 0.35) * 1.4, 0.45))
				if smear[k]: c = c.lerp(Color("7a7266"), 0.45 + 0.25 * absf(sin(vpx(i) * 0.5)))
				z += 0.001
			var specks: Array = m.get("specks", [COL.weed if mat_at(L) == "bog" else COL.straw, COL.pebble])   # the satyr's moss: mushrooms and vine; bog muck: bits of pond weed
			if straw[k] and straw_at[k] == L:
				c = specks[straw[k] - 1]
				if straw[k] == 1: c = c.darkened(0.25 * fposmod(sin(k * 3.7) * 91.7, 1.0))
				z += 0.0045 * (1.0 - rb); wet *= 0.3
			if rb > 0:
				# the rag has thinned this layer: blend toward what's underneath
				var under: Color = Mud.color(mat_at(L - 1)) if L >= 2 else clean_color(k)
				c = c.lerp(under, rb * 0.85)
		elif S == 0: c = COL.raw
		elif S == 1: c = COL.pink
		elif S < st:
			c = COL.frogPared if frog[k] else COL.pared.lerp(COL.bar, bar[k] * 0.5)
		else: c = clean_color(k)
		if L == 0 and not wounds.is_empty():
			# a sore spot: raw in the middle, tender round it. Then the green spray on it, and the powder on that
			var h := fposmod(sin(k * 12.9898) * 43758.5453, 1.0)
			if sore[k] > 0.0: c = c.lerp(COL.raw if sore[k] > 0.6 else COL.pink, 0.9)
			if mist[k] > 0.0:
				c = c.lerp(MINT, clampf(mist[k] * 1.2 - h * 0.3, 0.0, 0.88))
				wet = 0.6 * mist[k]
			if dust[k] > h * 0.8 + 0.1:
				c = c.lerp(POWDER, 0.92)
				z += 0.003; wet = 0.0
	var jt := lerpf(1.0, jit[k], 0.5) * (maxf(0.62, 1.0 + base[k] * 5.5) if inside[k] else 1.0)
	_h[k] = z if inside[k] else 9.0
	_col[k] = Color(c.r * jt, c.g * jt, c.b * jt)
	_look[k * 4] = clampi(roundi(c.r * jt * 255.0), 0, 255); _look[k * 4 + 1] = clampi(roundi(c.g * jt * 255.0), 0, 255)
	_look[k * 4 + 2] = clampi(roundi(c.b * jt * 255.0), 0, 255); _look[k * 4 + 3] = roundi(wet * 255.0)

## The colour of the clean, untouched sole or frog at point k
func clean_color(k: int) -> Color:
	var i := k % N; var j := k / N
	if frog[k]:
		return COL.frog.lerp(COL.cleft, cleft[k] * 0.85)
	# a creamy sole, smudged grey here and there (the smudges move with each hoof's seed)
	var sm := clampf((cloud[(k + int(seed3[0] * 1900.0)) % (N * N)] - 0.5) * 0.9, 0.0, 0.2)
	var c: Color = COL.sole.lerp(COL.smudge, sm)
	# fine fibres running out from the middle, and a little darker toward the wall
	var px := vpx(i) - 150.0; var py := vpy(j) - 150.0
	c = c.darkened(0.05 * (0.5 + 0.5 * sin(atan2(py, px) * 46.0 + cloud[k] * 9.0)) + 0.1 * clampf(1.0 - wall_d[k] / 14.0, 0.0, 1.0))
	c = c.lerp(COL.bar, bar[k] * 0.8)
	if heel[k] > 0.0:          # a cloven claw's heel bulb: pink in the middle, a grey band round its edge
		var h := heel[k]
		c = c.lerp(COL.bulbEdge, clampf(h * 4.0, 0.0, 1.0) * 0.7).lerp(COL.bulb, clampf((h - 0.3) * 3.0, 0.0, 1.0))
	if wall_d.size() == N * N and wall_d[k] <= 2.0:        # the white line just inside the wall
		c = c.lerp(COL.edge, 1.0 if wall_d[k] <= 1.0 else 0.5)
	return c.lerp(COL.groove, groove[k] * 0.85)

func refresh_all() -> void:
	for k in N * N: vertex_look(k)
	_dirty = true

## Ask for the sole mesh to be rebuilt this frame (after changing points with vertex_look)
func mark_dirty() -> void:
	_dirty = true


func _process(_dt: float) -> void:
	if _dirty: _flush()

## Hand the sole's heights and colours to its shader after scraping (at most once a frame)
func _flush() -> void:
	_dirty = false
	var hi := Image.create_from_data(N, N, false, Image.FORMAT_RF, _h.to_byte_array())
	var li := Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, _look)
	if _h_tex == null:
		_h_tex = ImageTexture.create_from_image(hi); _look_tex = ImageTexture.create_from_image(li)
		_sole_mat.set_shader_parameter("height_tex", _h_tex); _sole_mat.set_shader_parameter("look_tex", _look_tex)
	else:
		_h_tex.update(hi); _look_tex.update(li)


# ---------- scraping ----------

## Where a camera ray lands on the sole. Returns {} if it misses,
## or {ci, cj (grid position), point (3D, world space)}.
func hit(ray_from: Vector3, ray_dir: Vector3) -> Dictionary:
	var inv := global_transform.affine_inverse()
	var lf: Vector3 = inv * ray_from
	var ld: Vector3 = (inv.basis * ray_dir).normalized()
	if absf(ld.z) < 1e-5: return {}
	var t := (z0 - 0.02 - lf.z) / ld.z
	if t < 0: return {}
	var p := lf + ld * t
	var px := p.x / HS * 300.0 + 150.0
	var py := -p.y / HS * 300.0 + 150.0
	var ci := (px - 30.0) / 240.0 * (N - 1)
	var cj := (py - 28.0) / 246.0 * (N - 1)
	var i := roundi(ci); var j := roundi(cj)
	if i < 0 or j < 0 or i >= N or j >= N or not inside[j * N + i]: return {}
	var local := Vector3(p.x, p.y, z0 + _h[j * N + i])
	return {"ci": ci, "cj": cj, "point": global_transform * local}

## Where a ray crosses the sole's plane, on the hoof or not: the grid position and the point. For tools
## that stay in your hand off the hoof, and a rag big enough to rub both claws from the gap between them.
func over(ray_from: Vector3, ray_dir: Vector3) -> Dictionary:
	var inv := global_transform.affine_inverse()
	var lf: Vector3 = inv * ray_from
	var ld: Vector3 = (inv.basis * ray_dir).normalized()
	if absf(ld.z) < 1e-5: return {}
	var t := (z0 - 0.02 - lf.z) / ld.z
	if t < 0: return {}
	var p := lf + ld * t
	return {"ci": (p.x / HS * 300.0 + 120.0) / 240.0 * (N - 1), "cj": (-p.y / HS * 300.0 + 122.0) / 246.0 * (N - 1),
		"point": global_transform * p}

## One step of the pick at grid position (ci, cj) (demo scrapeAt).
## Each point loses at most one layer per stroke. Where the mud is gone, only the very tip of
## the pick (the middle quarter, at most 3 points across) shaves the sole itself.
## The hoof grinder, steam plow and trident (plow) clear every layer at once, and can cut the sole like any other
## pick: only the crunch mix-in protects it (Liam, Jan 1; till then they never did).
func scrape_at(ci: float, cj: float, r: float, stroke_id: int, out: Dictionary, plow := false) -> void:
	var sweeping: bool = not plow and stack[0] == "cloud" and twists.cloud_left > 0
	if sweeping: r *= 1.7              # cloud's light: one sweep takes a lot of it
	var r2 := r * r
	var min_s := 0
	var ice_pass: bool = Game.tool_tier("pick").get("ice", false)   # the ice chisel: all the ice in one pass
	var sheet: bool = Game.tool_tier("pick").get("sheet", false)   # the golden scraper: rainbow crust peels off in a sheet
	var broke := []                    # dry clay points broken out this call: their chunk takes neighbours
	# wet mud smears (Liam, Dec 13), unless it's the mud scraper ("mud") or the plow
	var smears: bool = not plow and not Game.tool_tier("pick").get("mud", false)
	var smeared := []                  # wet mud points taken off at the pick's edge this call: they smear
	for j in range(maxi(0, floori(cj - r)), mini(N - 1, ceili(cj + r)) + 1):
		for i in range(maxi(0, floori(ci - r)), mini(N - 1, ceili(ci + r)) + 1):
			var k := j * N + i
			if not inside[k] or stroke[k] == stroke_id or (blocked[k] and not (plow and blocked[k] == Twists.WALL)): continue
			var d2 := (i - ci) * (i - ci) + (j - cj) * (j - cj)
			if d2 > r2: continue
			if d2 > r2 * 0.55 and randf() < 0.45: continue   # ragged, chunky edges
			if layers[k] > 0:
				stroke[k] = stroke_id
				var L := layers[k]
				var what := mat_at(L)
				if sweeping and what != "cloud" and d2 > r2 * 0.35: continue
				if not plow and ((what == "ice" and not ice_pass and crack[k] < ICE_TAPS) or (what == "rainbow" and twists.held(k))):
					stroke[k] = -1             # solid ice, or a band that's still held down: the pick skids over it
					out["skid"] += 1
					out["skid_on"] = what
					continue
				var tough := CRACKS.has(what)
				if not plow and tough and crack[k] == 0:
					# dry clay (Liam, Dec 13): the first stroke only cracks it...
					crack[k] = 1
					out["crack"] += 1
					out["layer"] = what
					vertex_look(k)
					continue
				out["mud"] += 1
				out["layer"] = mat_at(L)
				if what == "rainbow" and sheet and not plow: broke.append([k, CHUNK_R])
				if CRACKS.has(what):
					crack[k] = 0
					if not plow: broke.append([k, CRACKS[what]])
				if smears and mat_at(L) == "wet" and d2 > r2 * 0.4 and randf() < SMEAR_CHANCE:
					smeared.append(k)
				if plow:
					out["mud"] += L - 1
					layers[k] = 0
					mud -= 1
					if blocked[k] == Twists.WALL: blocked[k] = 0
					if stack.has("rainbow") and L > 1: what = "rainbow"
					if stack.has("stonedust") and L > 1: what = "stonedust"
				else:
					layers[k] = L - 1
					if what == "ice":          # chiselled, or worked loose: it comes away whole
						crack[k] = 0
						while layers[k] > 0 and mat_at(layers[k]) == "ice" and mat_at(layers[k] + 1) == "ice":
							layers[k] -= 1; out["mud"] += 1
					if layers[k] == 0: mud -= 1
					if what == "cloud":
						twists.shove(k, r)
						if layers[k] > 0 and mat_at(layers[k]) == "cloud":       # all of it at once
							layers[k] -= 1; twists.shove(k, r)
				twists.took(k, what)
			elif sole[k] > min_s and d2 <= minf(r2 * 0.25, 9.0):
				# only the tip of the pick bites into clean sole
				stroke[k] = stroke_id
				sole[k] -= 1
				out["sole"] += 1
				if out["layer"] == "": out["layer"] = "pared"
				if sole[k] == 0: out["raw"] += 1
				elif sole[k] == 1: out["pink"] = true
				if frog[k] and sole[k] <= 1: out["frog"] = true
			else:
				continue
			vertex_look(k)
	# ...and the next breaks it out in a chunk wider than the pick: the clay around each broken point,
	# cracked or not, comes away with it (one layer)
	for b in broke:
		var k0: int = b[0]; var R: int = b[1]
		var i0: int = k0 % N; var j0: int = k0 / N
		for j in range(maxi(0, j0 - R), mini(N - 1, j0 + R) + 1):
			for i in range(maxi(0, i0 - R), mini(N - 1, i0 + R) + 1):
				var k := j * N + i
				if not inside[k] or blocked[k] or layers[k] == 0 or stroke[k] == stroke_id: continue
				var what := mat_at(layers[k])
				if not (CRACKS.has(what) or (what == "rainbow" and not twists.held(k))) or (i - i0) * (i - i0) + (j - j0) * (j - j0) > R * R: continue
				stroke[k] = stroke_id
				layers[k] -= 1; crack[k] = 0
				out["mud"] += 1; out["chunk"] += 1
				if layers[k] == 0: mud -= 1
				twists.took(k, what)
				vertex_look(k)
	# wet mud (Liam, Dec 13): what comes off at the pick's edge is pushed sideways, a thin wet layer on
	# the mud just beyond the pick (only where there's packed mud or one wet layer, never onto clean
	# sole, and at most SMEAR_MAX times a point), so you have to go over it again
	for k0 in smeared:
		var i0: int = k0 % N; var j0: int = k0 / N
		var dir := Vector2(i0 - ci, j0 - cj).normalized()
		var tgt := Vector2(ci, cj) + dir * (r + randf_range(1.0, 3.0))
		for n in 2:                    # the point it lands on and one next to it: a little streak
			var ti := roundi(tgt.x) + (randi_range(-1, 1) if n else 0)
			var tj := roundi(tgt.y) + (randi_range(-1, 1) if n else 0)
			if ti < 0 or tj < 0 or ti >= N or tj >= N: continue
			var k := tj * N + ti
			if not inside[k] or blocked[k] or stroke[k] == stroke_id or smear[k] >= SMEAR_MAX: continue
			if layers[k] == 0 or layers[k] >= stack.size() or mat_at(layers[k] + 1) != "wet": continue
			stroke[k] = stroke_id          # it stays on for the rest of this stroke
			layers[k] += 1; smear[k] += 1; rub[k] = 0.0
			out["smear"] += 1
			vertex_look(k)
	_dirty = true

## A tap of the pick on ice (Liam, Dec 26): the first cracks it, the next works it loose so it scrapes off.
## Returns {hit: points of ice under the tap, loose: how many just came loose}.
func tap_at(ci: float, cj: float) -> Dictionary:
	var out := {"hit": 0, "loose": 0}
	if not stack.has("ice"): return out
	var turn := randf() * TAU
	for j in range(maxi(0, floori(cj - ICE_TAP_R)), mini(N - 1, ceili(cj + ICE_TAP_R)) + 1):
		for i in range(maxi(0, floori(ci - ICE_TAP_R)), mini(N - 1, ceili(ci + ICE_TAP_R)) + 1):
			var k := j * N + i
			if not inside[k] or blocked[k] or layers[k] == 0 or mat_at(layers[k]) != "ice" or crack[k] >= ICE_TAPS: continue
			var d := Vector2(i - ci, j - cj)
			if d.length() > ICE_TAP_R * (0.82 + 0.18 * sin(d.angle() * 5.0 + turn)): continue     # a jagged star
			crack[k] += 1
			out.hit += 1
			if crack[k] >= ICE_TAPS: out.loose += 1
			vertex_look(k)
	if out.hit: _dirty = true
	return out

## The middle of a claw, in grid points
func _claw_mid(claw: Dictionary) -> Vector2:
	return Vector2((claw.c.x - 30.0) / 240.0, (claw.c.y - 28.0) / 246.0) * (N - 1)

## Which claw this grid point is on (or nearest to)
func claw_at(at: Vector2) -> Dictionary:
	var best: Dictionary = claws[0]
	for c in claws:
		if _claw_mid(c).distance_to(at) < _claw_mid(best).distance_to(at): best = c
	return best

## The animal was hurt here: a raw scrape. It runs in from the wall if it has to, so there's always a part of
## it that the shoe won't cover.
func add_wound(ci: float, cj: float) -> void:
	var from := Vector2(ci, cj)
	var mid := _claw_mid(claw_at(from))
	var to := from
	for n in 60:
		var k := roundi(to.y) * N + roundi(to.x)
		if inside[k] and wall_d[k] >= WOUND_IN[1 if Game.animal().shod else 0]: break
		to = to.move_toward(mid, 1.0)
	wounds.append({"k": roundi(to.y) * N + roundi(to.x), "at": to})
	for k in N * N:
		if not inside[k]: continue
		var p := Vector2(k % N, k / N)
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to)) + (jit[k] - 0.98) * 18.0
		if d < 6.5: sore[k] = maxf(sore[k], 1.0 if d < 3.4 and p.distance_to(to) < 7.0 else 0.5)
	refresh_all()

const SPOT_R := 7.0            # how big a sore spot is to treat, in grid points

## How much of sore spot n has spray (or powder) on it, 0..1
func covered(n: int, powder: bool) -> float:
	var a := dust if powder else mist
	var at: Vector2 = wounds[n].at
	var sum := 0.0; var all := 0
	for j in range(floori(at.y - SPOT_R), ceili(at.y + SPOT_R) + 1):
		for i in range(floori(at.x - SPOT_R), ceili(at.x + SPOT_R) + 1):
			if i < 0 or j < 0 or i >= N or j >= N or not inside[j * N + i] or at.distance_to(Vector2(i, j)) > SPOT_R: continue
			all += 1
			sum += minf(1.0, a[j * N + i])
	return sum / maxi(1, all)

## Spray (or powder) lands round (ci, cj): thick in the middle, speckled at the edge
func dust_disc(ci: float, cj: float, R: float, amt: float, powder: bool) -> void:
	for j in range(maxi(0, floori(cj - R)), mini(N - 1, ceili(cj + R)) + 1):
		for i in range(maxi(0, floori(ci - R)), mini(N - 1, ceili(ci + R)) + 1):
			var k := j * N + i
			if not inside[k]: continue
			var d := Vector2(i - ci, j - cj).length() / R
			if d > 1.0 or randf() < d * d * 0.9: continue
			var add := amt * (1.25 - 0.6 * d) * randf_range(0.6, 1.4)
			if powder: dust[k] = minf(1.0, dust[k] + add)
			else: mist[k] = minf(1.0, mist[k] + add)
			vertex_look(k)
	_dirty = true

## Where a grid point is in the world, just above the mud
func at_grid(k: int) -> Vector3:
	var p := T(vpx(k % N), vpy(k / N))
	return global_transform * Vector3(p.x, p.y, z0 + _h[k] + 0.01)

## The pick dragged from one grid point to another (demo scrapeSeg, the hoof part).
## Returns what came off: {mud, sole, layer, raw, pink, frog}
func scrape_seg(i0: float, j0: float, i1: float, j1: float, r: float, stroke_id: int, plow := false) -> Dictionary:
	var out := {"mud": 0, "sole": 0, "layer": "", "raw": 0, "pink": false, "frog": false, "crack": 0, "chunk": 0, "smear": 0, "skid": 0, "skid_on": ""}
	twists.push = Vector2(i1 - i0, j1 - j0).normalized()
	var steps := maxi(1, ceili(Vector2(i1 - i0, j1 - j0).length() / 2.0))
	for s in steps + 1:
		var t := float(s) / steps
		scrape_at(lerpf(i0, i1, t), lerpf(j0, j1, t), r, stroke_id, out, plow)
	twists.check()
	return out

## The rag rubbing a disc of radius R at (ci, cj): each pass thins the top layer a little,
## more in the middle of the rag than at its edge (demo rubDisc). amt = pixels rubbed / RUB_PX.
func rub_disc(ci: float, cj: float, R: float, amt: float) -> Dictionary:
	var touched := 0; var removed := 0
	for j in range(maxi(0, floori(cj - R)), mini(N - 1, ceili(cj + R)) + 1):
		for i in range(maxi(0, floori(ci - R)), mini(N - 1, ceili(ci + R)) + 1):
			var k := j * N + i
			if not inside[k] or layers[k] == 0 or blocked[k]: continue
			var d2 := (i - ci) * (i - ci) + (j - cj) * (j - cj)
			if d2 > R * R: continue
			rub[k] += amt * (1.0 - 0.6 * sqrt(d2) / R)
			touched += 1
			while rub[k] >= 1.0 and layers[k] > 0:
				rub[k] -= 1.0
				layers[k] -= 1
				if layers[k] == 0:
					mud -= 1; rub[k] = 0.0; removed += 1
			vertex_look(k)
	if touched: _dirty = true
	return {"touched": touched, "removed": removed}

## The last flecks come away: every point is clean (demo finishWipe, the hoof part)
func clear_mud() -> void:
	for k in N * N:
		if layers[k] > 0:
			layers[k] = 0
			vertex_look(k)
	mud = 0
	_dirty = true

func clean_fraction() -> float:
	return 1.0 - float(mud) / mud0 if mud0 > 0 else 1.0
