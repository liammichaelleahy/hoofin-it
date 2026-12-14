extends Node3D
## A horseshoe, shaped to follow this hoof's wall: a flat steel band round the toe and both
## quarters, a little narrower toward the heels, with square-cut heel ends.
## Used for both the rusty old shoe you peel off and the new one you nail on.
## A cloven animal that's shod (the ox, Liam, Dec 13) wears a two-piece shoe instead: one of these
## per claw, each running round its own claw (build's loop) with its own nails (nail_fracs).
##
## Ports the demo's buildShoe (and SHOE_WEB), plus the old shoe's bend as it's peeled
## (the vertex part of updatePeel).

const Kit := preload("res://scripts/shoes/kit.gd")

const WEB := 0.085        # how wide the shoe is (demo: SHOE_WEB)
const THICK := 0.02       # how thick it is

var pts := PackedVector3Array()   # the nail line: one point per sample, on top of the shoe (shoe space)
var outs := []                    # outward direction at each sample (Vector2)
var nail_at: Array = Kit.NAIL_AT  # where its nails sit along it (0 = one heel, 1 = the other)
var base := PackedVector3Array()  # the corners as built, before any bending
var _pos := PackedVector3Array()
var _col := PackedColorArray()
var _uv := PackedVector2Array()
var _idx := PackedInt32Array()
var _mesh := ArrayMesh.new()
var mesh_node: MeshInstance3D

## Shape the shoe along the rim. height_at(n) gives the shoe's underside height at rim point n.
## loop: which claw (0 on a horse; 0 or 1 for each half of a two-piece shoe).
func build(rim: Node3D, height_at: Callable, mat: Material, loop := 0) -> void:
	nail_at = nail_fracs(rim, loop)
	var ord: PackedInt32Array = rim.shoe_order(loop)
	var L := ord.size()
	for i in L:
		var n := ord[i]
		var I: Vector2 = rim.inner[n]; var O: Vector2 = rim.outer[n]
		var d := (O - I).normalized() if (O - I).length() > 0 else Vector2.RIGHT
		var u := float(i) / (L - 1)
		var web := WEB * (1.0 - 0.3 * pow(absf(2.0 * u - 1.0), 3))
		var b: float = height_at.call(n)
		var o := O + d * 0.005
		var inn := o - d * web
		# 0-1 top (inner -> outer), 2-3 outer side, 4-5 bottom, 6-7 inner side
		var corners := [Vector3(inn.x, inn.y, b + THICK), Vector3(o.x, o.y, b + THICK), Vector3(o.x, o.y, b + THICK), Vector3(o.x, o.y, b),
			Vector3(o.x, o.y, b), Vector3(inn.x, inn.y, b), Vector3(inn.x, inn.y, b), Vector3(inn.x, inn.y, b + THICK)]
		var vs := [0.0, 1.0, 1.0, 0.9, 0.9, 0.0, 0.0, 0.1]
		for v in 8:
			_pos.append(corners[v])
			_uv.append(Vector2(u, 1.0 - vs[v]))     # flipped: the demo's textures were upside down
		pts.append(Vector3(o.x - d.x * web * 0.3, o.y - d.y * web * 0.3, b + THICK))
		outs.append(rim.out_dir(n))
	for i in L - 1:
		var a := i * 8; var c := (i + 1) * 8
		for f in 4:
			var p := a + f * 2; var q := c + f * 2
			_idx.append_array([p, q, p + 1, p + 1, q, q + 1])
	# square-cut heel ends
	for i in [0, L - 1]:
		var a := _pos.size()
		for v in [0, 1, 3, 5]:
			_pos.append(_pos[i * 8 + v]); _uv.append(Vector2(0.5, 0.5))
		_idx.append_array([a, a + 1, a + 2, a, a + 2, a + 3])
	_col.resize(_pos.size()); _col.fill(Color(1 / 1.35, 1 / 1.35, 1 / 1.35))
	base = _pos.duplicate()
	Kit.fill_mesh(_mesh, _pos, _col, _uv, _idx)
	mesh_node = MeshInstance3D.new()
	mesh_node.mesh = _mesh
	mesh_node.material_override = mat
	add_child(mesh_node)

## How many shoes a hoof wears: one, or two halves on a cloven hoof (one per claw)
static func pieces(rim: Node3D) -> int:
	return rim.counts.size()

## Where the nails go along the shoe on this loop (0 = one heel, 1 = the other). A horseshoe has
## six (Kit.NAIL_AT). A half-shoe has three (Kit.NAIL_HALF), all along the claw's outside wall:
## the inside wall, by the cleft between the claws, is too thin to nail into (as on a real ox).
static func nail_fracs(rim: Node3D, loop: int) -> Array:
	if rim.counts.size() < 2: return Kit.NAIL_AT
	# which end of this claw's shoe is on the outside: the one farther from the middle of the hoof
	var ord: PackedInt32Array = rim.shoe_order(loop)
	var cx: float = rim.center().x
	var a := 0.0; var b := 0.0
	var hn := ord.size() / 2
	for i in hn:
		a += absf(rim.mid[ord[i]].x - cx)
		b += absf(rim.mid[ord[ord.size() - 1 - i]].x - cx)
	if a >= b: return Kit.NAIL_HALF
	var flip := []
	for f in Kit.NAIL_HALF: flip.append(1.0 - f)
	return flip

## Turn a texture into a shoe material. Vertex colors are stored at 1/1.35 so they can brighten
## the shoe up to 1.35x where it's lifted, as the demo did.
static func shoe_mat(tex: Texture2D, tint: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(tint.r * 1.35, tint.g * 1.35, tint.b * 1.35)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## The peeled stretches lift and spread off the wall, curling more toward the free end.
## fl / fr are the first and last samples still stuck down. (demo: updatePeel)
func bend(fl: int, fr: int) -> void:
	var L := pts.size()
	var lifts := PackedFloat32Array(); lifts.resize(L)
	for smp in L:
		var dd := (fl - smp) if smp < fl else ((smp - fr) if smp > fr else 0)
		lifts[smp] = 0.008 + minf(0.05, dd * 0.0011) if dd > 0 else 0.0
	lift(lifts)

## Lift each sample of the shoe off the wall by its own amount (lifts[i], in the hoof's units):
## it rises, spreads a little outward and catches the light, like the peeled part in bend().
## The pulled-nails version of the shoe-off (B) uses this to show the shoe working loose.
func lift(lifts: PackedFloat32Array) -> void:
	var L := pts.size()
	for v in _pos.size():
		var smp: int
		if v < L * 8: smp = v / 8
		elif v < L * 8 + 4: smp = 0
		else: smp = L - 1
		var lf: float = lifts[smp]
		var o: Vector2 = outs[smp]
		_pos[v] = base[v] + Vector3(o.x * lf * 0.9, o.y * lf * 0.9, lf * 1.4)
		var cb := 1.0 + minf(0.35, lf * 10.0)
		_col[v] = Color(cb / 1.35, cb * 0.97 / 1.35, cb * 0.94 / 1.35)
	Kit.fill_mesh(_mesh, _pos, _col, _uv, _idx)
