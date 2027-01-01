extends Node3D
## The hoof wall's rim: the ring of horn that stands proud of the clean sole, ragged and uneven,
## until the nippers bite it down to an even line just above the sole.
## It sits on the hoof (a child of barn.hoof) from the moment a hoof arrives; the old shoe rests
## on it and the new shoe is nailed onto it. Get it with  Rim.of(barn).
##
## The rim is M points around the wall. Each point has a height above the wall top (h). The
## trim phase cuts points down to TGT; a point counts as trimmed once it's within TOL of that.
## A cloven hoof has two claws, so its M points make two closed loops, one round each claw
## (loop_of, starts, counts); neighbours wrap round within their own loop (nb).
##
## Ports the demo's RIM, buildRim, rimVert, flushRim, resetRim, nearestRim, the cutting part of
## biteAt, glowLeftovers' colors, and shoeOrder (which part of the rim the shoe covers).

const Kit := preload("res://scripts/shoes/kit.gd")
const Pix := preload("res://scripts/look/pix.gd")

const M := 160            # points around the wall (demo: RIM_M)
const TGT := 0.008        # trimmed height (RIM_TGT)
const TOL := 0.0035       # close enough to count as trimmed (RIM_TOL)
const BOT := -0.012       # how far down the rim's sides go (RIM_BOT)

# colors (demo: RIMCOL)
const C_OLD := Color("7d6b59")
const C_OLD_HI := Color("a08a6e")
# this animal's own uncut horn: the brown above, or a shade of its HORN (hoof.gd) if it has one
var old := C_OLD
var old_hi := C_OLD_HI
const C_CUT_IN := Color("fbf0d4")
const C_CUT_OUT := Color("c9a377")
const C_SIDE := Color("6e5034")
const C_SIDE_HI := Color("8a6a48")

var inner := PackedVector2Array()    # inner edge of the wall at each point (hoof x/y)
var outer := PackedVector2Array()    # outer edge
var mid := PackedVector2Array()      # halfway between: where you aim the nippers
var h := PackedFloat32Array()        # height above the wall top
var cut := PackedByteArray()         # 1 = freshly trimmed (shows pale new horn)
var jitter := PackedFloat32Array()   # tiny brightness wobble per point
var bulb := PackedByteArray()        # 1 = the heel bulbs at the back, which never need trimming
var loop_of := PackedInt32Array()    # which loop (claw) each point is on
var starts := PackedInt32Array()     # each loop's first point...
var counts := PackedInt32Array()     # ...and how many points it has
var glowing := false

var _pos := PackedVector3Array()
var _col := PackedColorArray()
var _uv := PackedVector2Array()
var _idx := PackedInt32Array()
var _mesh := ArrayMesh.new()
var _order := []                     # cached shoeOrder(), one per loop (claw)
var _mi: MeshInstance3D


## The hoof's rim, made the first time it's asked for
static func of(barn: Node3D) -> Node3D:
	var r = barn.hoof.get_node_or_null("ShoesRim")
	if r == null:
		r = load("res://scripts/shoes/rim.gd").new()
		r.name = "ShoesRim"
		barn.hoof.add_child(r)
		r.build(barn.hoof)
	return r


## Make the rim's points and mesh (demo: buildRim). Run again when the hoof changes shape.
func build(hoof: Node3D) -> void:
	position.z = hoof.z0
	inner.clear(); outer.clear(); mid.clear(); starts.clear(); counts.clear(); _idx.clear()
	_order = []
	h.resize(M); cut.resize(M); jitter.resize(M); bulb.resize(M); loop_of.resize(M)
	var claws: Array = hoof.claws
	for ci in claws.size():
		var s := ci * (M / claws.size())
		var cnt: int = (M if ci == claws.size() - 1 else s + M / claws.size()) - s
		starts.append(s); counts.append(cnt)
		var o := Kit.spaced_points(claws[ci].outer, cnt, hoof.HS)
		var i := Kit.spaced_points(claws[ci].inner, cnt, hoof.HS)
		for n in cnt:
			outer.append(o[n]); inner.append(i[n]); mid.append((o[n] + i[n]) / 2.0)
			loop_of[s + n] = ci
	# the heel bulbs: straight back from the middle of each claw (a claw's are narrower)
	var w := 0.4 if claws.size() == 1 else 0.22
	for l in starts.size():
		var c := loop_center(l)
		for n in range(starts[l], starts[l] + counts[l]):
			bulb[n] = 1 if absf(atan2(mid[n].y - c.y, mid[n].x - c.x) + PI / 2) <= w else 0
			# the open heels (hoof.gd OUTER): where the wall has tapered away there's nothing to trim
			if outer[n].distance_to(inner[n]) < 0.006: bulb[n] = 1
	# 6 corners per point: 0 inner-top, 1 outer-top (top strip); 2 outer-top, 3 outer-bottom
	# (outer side); 4 inner-top, 5 inner-bottom (inner side)
	_pos.resize(M * 6); _col.resize(M * 6); _uv.resize(M * 6)
	for n in M:
		var a := n * 6; var b := nb(n, 1) * 6
		_idx.append_array([a, b, a + 1, a + 1, b, b + 1])
		_idx.append_array([a + 2, b + 2, a + 3, a + 3, b + 2, b + 3])
		_idx.append_array([a + 4, a + 5, b + 4, b + 4, a + 5, b + 5])
		# its picture runs round the hoof, out and back so there's no seam, and from the inner edge out
		var u := absf(2.0 * (n - starts[loop_of[n]]) / counts[loop_of[n]] - 1.0) * counts[loop_of[n]] / M
		for v in 6: _uv[a + v] = Vector2(u, [0.03, 0.97, 0.97, 0.8, 0.03, 0.25][v])
	var mat := Pix.mat(load("res://look/tex/horn.png"), Vector2(170, 12), {"vcol": true, "vcol_srgb": true, "two_sided": true, "rough": 0.9})
	if _mi == null:
		_mi = MeshInstance3D.new()
		_mi.mesh = _mesh
		add_child(_mi)
	_mi.material_override = mat

func center() -> Vector2:
	var c := Vector2.ZERO
	for m in mid: c += m
	return c / M

## The middle of one loop (a claw)
func loop_center(l: int) -> Vector2:
	var c := Vector2.ZERO
	for n in range(starts[l], starts[l] + counts[l]): c += mid[n]
	return c / counts[l]

## The point d steps along from n, wrapping round n's own loop
func nb(n: int, d: int) -> int:
	var l := loop_of[n]
	return starts[l] + posmod(n - starts[l] + d, counts[l])

## How many steps apart two points are round their loop (a big number if on different claws)
func steps_apart(a: int, b: int) -> int:
	if loop_of[a] != loop_of[b]: return 1 << 20
	var d := absi(a - b)
	return mini(d, counts[loop_of[a]] - d)

func needs_cut(n: int) -> bool:
	return h[n] > TGT + TOL


## Set the corners and colors of point n from its height (demo: rimVert)
func vert(n: int) -> void:
	var hh := h[n]; var I := inner[n]; var O := outer[n]; var jt := jitter[n]
	var P := [Vector3(I.x, I.y, hh), Vector3(O.x, O.y, hh), Vector3(O.x, O.y, hh), Vector3(O.x, O.y, BOT), Vector3(I.x, I.y, hh), Vector3(I.x, I.y, BOT)]
	var top: Array
	if bulb[n]: top = [C_SIDE, C_SIDE]
	elif cut[n] and not needs_cut(n): top = [C_CUT_IN, C_CUT_OUT]
	elif cut[n]: top = [old_hi.lerp(C_CUT_OUT, 0.35), old.lerp(C_CUT_OUT, 0.2)]     # filed, but not down yet: only pale once it's done (Liam, Dec 26)
	else: top = [old_hi if jt > 1.02 else old, old]
	var C := [top[0], top[1], C_SIDE, C_SIDE, C_SIDE_HI, C_SIDE]
	for v in 6:
		_pos[n * 6 + v] = P[v]
		var cc: Color = C[v]
		_col[n * 6 + v] = Color(cc.r * jt, cc.g * jt, cc.b * jt)

## Rebuild the mesh after changes (demo: flushRim)
func flush() -> void:
	Kit.fill_mesh(_mesh, _pos, _col, _uv, _idx)


## A new hoof: a ragged, overgrown wall, with a couple of flared bits and the odd old chip (demo: resetRim)
func reset() -> void:
	var s0 := randf_range(0, 6); var s1 := randf_range(0, 6)
	var flares := [randi() % M, randi() % M]
	for n in M:
		var l := loop_of[n]
		var t := float(n - starts[l]) / counts[l] * TAU
		var hh := 0.034 + 0.012 * sin(t * 2 + s0) + 0.007 * sin(t * 5 + s1) + randf_range(-0.003, 0.003)
		for f in flares:
			var d := steps_apart(n, f)
			if d < 10: hh += 0.016 * (1.0 - d / 10.0)
		if randf() < 0.05: hh -= randf_range(0.004, 0.01)    # an old chip
		h[n] = maxf(0.02, hh); cut[n] = 0; jitter[n] = randf_range(0.9, 1.07)
		if bulb[n]:
			h[n] = TGT; cut[n] = 1
		vert(n)
	glowing = false
	flush()


## The wall point to bite near local point lp (hoof space). Prefers the closest wall that still
## needs trimming, so tight spots like the heels can always be reached. Returns {n, d}. (demo: nearestRim)
func nearest(lp: Vector3) -> Dictionary:
	var best := -1; var bd := 1e9; var bu := -1; var bud := 0.11 * 0.11
	for n in M:
		var d := (mid[n].x - lp.x) * (mid[n].x - lp.x) + (mid[n].y - lp.y) * (mid[n].y - lp.y)
		if d < bd: bd = d; best = n
		if needs_cut(n) and d < bud: bud = d; bu = n
	# n: the nearest point still to cut, if one is close (the nippers aim there); any: the nearest
	# point of all (the rasp files where it is)
	if bu >= 0: return {"n": bu, "d": sqrt(bud), "any": best}
	return {"n": best, "d": sqrt(bd), "any": best}

## Cut every untrimmed point within w of n down to the line. Returns how much horn came off. (demo: biteAt)
func bite(n: int, w: int) -> float:
	var removed := 0.0
	for m in range(-w, w + 1):
		var q := nb(n, m)
		if needs_cut(q):
			var nh := TGT + randf_range(0, 0.0015)
			removed += h[q] - nh
			h[q] = nh; cut[q] = 1
			vert(q)
	if removed > 0: flush()
	return removed

## The hoof rasp: file each point in pts part of the way down toward the line (frac of what's
## left above it; once it's within near, TOL or more, it's down). Returns how much horn came off.
func file(pts: Array, frac: float, near := TOL) -> float:
	var removed := 0.0
	for q in pts:
		if not needs_cut(q): continue
		var nh: float = TGT + (h[q] - TGT) * (1.0 - frac)
		if nh <= TGT + near: nh = TGT + randf_range(0, 0.0015)
		removed += h[q] - nh
		h[q] = nh; cut[q] = 1
		vert(q)
	if removed > 0: flush()
	return removed

## The odd sliver left standing beside a stroke goes with it: runs of up to `most` points still up, with wall
## that's down on both sides, within reach of the points just filed (Liam, Dec 26: a touch more forgiving).
func tidy(pts: Array, most := 4) -> float:
	var removed := 0.0
	var seen := {}
	for p in pts:
		for m in range(-most, most + 1):
			var q := nb(p, m)
			if seen.has(q) or not needs_cut(q): continue
			var a := q; var b := q; var n := 1
			while n <= most and needs_cut(nb(a, -1)): a = nb(a, -1); n += 1
			while n <= most and needs_cut(nb(b, 1)): b = nb(b, 1); n += 1
			seen[q] = true
			if n <= most: removed += bite(q, 0)
	return removed

## Signed steps from a to b round their loop (0 if they're on different claws)
func steps_signed(a: int, b: int) -> int:
	if loop_of[a] != loop_of[b]: return 0
	var c := counts[loop_of[a]]
	var d := posmod(b - a, c)
	return d - c if d > c / 2 else d

## Fraction of the wall that's trimmed (demo: RIM.even)
func even() -> float:
	var e := 0
	for n in M:
		if not needs_cut(n): e += 1
	return float(e) / M


## Leftover bits pulse gold after a few idle seconds, so a sliver can't hide (demo: glowLeftovers).
## idle = seconds since the last bite; t = the running time. Once most of the wall is down they glow almost
## straight away, and brighter (Liam, Dec 26: "it can be hard to see what's left"). The nippers go a clip at a time,
## so they wait longer (late_hold, from trim.gd): it came on while you were still clipping (Liam, Dec 31).
const NEARLY := 0.75
func glow_leftovers(idle: float, t: float, late_hold := 0.35) -> void:
	var late := even() >= NEARLY
	var hold := late_hold if late else 3.0
	if idle < hold:
		if glowing:
			glowing = false
			for r in M:
				if needs_cut(r): vert(r)
			flush()
		return
	glowing = true
	var fade := minf(1.0, (idle - hold) / 0.6)
	var f := fade * ((0.95 + 0.35 * sin(t * 5.0)) if late else (0.5 + 0.5 * sin(t * 5.0)))
	var any := false
	for n in M:
		if not needs_cut(n): continue
		any = true
		for v in 2:
			var b: Color = old if v == 1 else (old_hi if jitter[n] > 1.02 else old)
			var j := jitter[n]
			_col[n * 6 + v] = Color(b.r * j + (1.0 - b.r * j) * 0.75 * f, b.g * j + (0.78 - b.g * j) * 0.75 * f, b.b * j + (0.35 - b.b * j) * 0.75 * f)
	if any: flush()


# ---------- the part of the wall a shoe covers ----------

## The rim points a shoe runs along, in order: round the toe and both quarters, stopping short of
## the heels at the back. The first is one heel and the last the other. (demo: shoeOrder)
## loop picks the claw: a cloven hoof's two-piece shoe (the ox) has one half-shoe per claw, each
## running round its own claw's loop.
func shoe_order(loop := 0) -> PackedInt32Array:
	if _order.size() > loop and _order[loop].size() > 0: return _order[loop]
	while _order.size() <= loop: _order.append(PackedInt32Array())
	var c := loop_center(loop)
	var s0 := starts[loop]
	var m0 := counts[loop]
	var keep := []
	for n in m0:
		var q := s0 + n
		var k := absf(atan2(mid[q].y - c.y, mid[q].x - c.x) + PI / 2) > 0.4
		# a claw's heel tapers away to nothing (its bulb points): a half-shoe stops before it
		if counts.size() > 1 and bulb[q]: k = false
		keep.append(k)
	var best := PackedInt32Array(); var cur := PackedInt32Array()
	for j in m0 * 2:
		var q := j % m0
		if keep[q]:
			cur.append(s0 + q)
			if cur.size() > best.size() and cur.size() < m0: best = cur.duplicate()
		else:
			cur = PackedInt32Array()
	_order[loop] = best
	return best

## Unit direction pointing out of the hoof through the wall at point n
func out_dir(n: int) -> Vector2:
	var d := outer[n] - inner[n]
	return d.normalized() if d.length() > 0 else Vector2.RIGHT
