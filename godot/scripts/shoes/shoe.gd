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
const Pix := preload("res://scripts/look/pix.gd")

const WEB := 0.085        # how wide the shoe is (demo: SHOE_WEB)
const THICK := 0.034      # how thick it is (about 5 mm)
## Its shape cut across, from the outer foot round over the face to the inner foot: how far in from the
## outer edge (0..1 of the web), how high (0..1 of the thickness) and where that is on its picture.
## The dip is the fuller, the groove the nails sit in; it fades out at the toe and the heels.
const PROFILE := [[0.0, 0.0, 0.0], [0.0, 0.72, 0.09], [0.0, 0.72, 0.09], [0.08, 1.0, 0.14], [0.08, 1.0, 0.14], [0.21, 1.0, 0.24], [0.21, 1.0, 0.24], [0.25, 0.5, 0.27],
	[0.25, 0.5, 0.27], [0.36, 0.5, 0.36], [0.36, 0.5, 0.36], [0.4, 1.0, 0.39], [0.4, 1.0, 0.39], [0.9, 1.0, 0.86], [0.9, 1.0, 0.86], [1.0, 0.72, 0.91], [1.0, 0.72, 0.91], [1.0, 0.0, 1.0]]
const RING := 18          # corners in that (each edge has its own pair, so it stays crisp)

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
		var groove := smoothstep(0.06, 0.1, u) * smoothstep(0.42, 0.38, u) if u < 0.5 else smoothstep(0.94, 0.9, u) * smoothstep(0.58, 0.62, u)
		if rim.counts.size() > 1: groove = smoothstep(0.03, 0.08, u) * smoothstep(0.97, 0.92, u)
		for c in PROFILE:
			var hh: float = c[1] if c[1] != 0.5 else lerpf(1.0, 0.5, groove)
			var q := o - d * web * float(c[0])
			_pos.append(Vector3(q.x, q.y, b + THICK * hh))
			_uv.append(Vector2(u, c[2]))
		pts.append(Vector3(o.x - d.x * web * 0.3, o.y - d.y * web * 0.3, b + THICK))
		outs.append(rim.out_dir(n))
	for i in L - 1:
		var a := i * RING; var c := (i + 1) * RING
		for f in RING / 2:
			var p := a + f * 2; var q := c + f * 2
			_idx.append_array([p, p + 1, q, p + 1, q + 1, q])
	# square-cut heel ends
	for i in [0, L - 1]:
		var a := _pos.size()
		for v in RING:
			_pos.append(_pos[i * RING + v]); _uv.append(Vector2(0.02, 0.3 + 0.4 * PROFILE[v][1]))
		for v in range(1, RING - 1):
			_idx.append_array([a, a + v, a + v + 1] if i == 0 else [a, a + v + 1, a + v])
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
static func shoe_mat(tex: Texture2D, tint: Color, rough: float, metal: float) -> ShaderMaterial:
	return Pix.mat(tex, Vector2(340, 18), {"tint": Color(tint.r * 1.35, tint.g * 1.35, tint.b * 1.35), "vcol": true, "vcol_srgb": true,
		"rough": rough, "metal": metal, "spec": 0.5, "two_sided": true, "levels": 10.0})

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
		if v < L * RING: smp = v / RING
		elif v < L * RING + RING: smp = 0
		else: smp = L - 1
		var lf: float = lifts[smp]
		var o: Vector2 = outs[smp]
		_pos[v] = base[v] + Vector3(o.x * lf * 0.9, o.y * lf * 0.9, lf * 1.4)
		var cb := 1.0 + minf(0.35, lf * 10.0)
		_col[v] = Color(cb / 1.35, cb * 0.97 / 1.35, cb * 0.94 / 1.35)
	Kit.fill_mesh(_mesh, _pos, _col, _uv, _idx)
