extends RefCounted
## Looks B and C of the people in the shop, built the way PS2-era characters were (research in
## docs/character-style-notes.md): a few hundred panels per body part shaped like a body, chunky
## stylised proportions (bigger heads, hands and shoes), hair as a few solid chunks, a painted face,
## and the shadow painted in.
##
##   B "chunky": rounded and squat like a PS2 platformer, painted cloth textures (person_paint.gd)
##   C "lean":   longer, leaner and more angular, coloured with vertex colours (no cloth textures)
##
## It fills in the same joints and fields as look A (person.gd), so the ending can walk them in,
## pose them and close the kid's hand round the cone without knowing which look it is:
## legs (thigh joints), arms (shoulders, with meta "hand" and "elbow"), hands (meta "fingers",
## "thumb", "side", "skin", "inner"), head, head_top, faces, head_mat.

const Geo = preload("res://scripts/kitchen/geo.gd")
const Kit = preload("res://scripts/ending/person_kit.gd")
const Paint = preload("res://scripts/ending/person_paint.gd")

## The numbers that make each look. Heights are shares of the person's height H; widths are shares
## of W, half the shoulder width.
const STYLES := {
	"b": {
		"head": [0.128, 0.092],      # head radius for a kid, an adult
		"elong": [1.0, 1.1],         # how much taller than wide the head is
		"hip": [0.33, 0.45],         # where the legs join
		"W": [0.13, 0.12],           # half the shoulder width
		"limb": 1.12,                # arm and leg thickness
		"wrist": 0.66,               # wrist and ankle thickness, as a share of the forearm and calf
		"hand": [1.3, 1.38],         # hand size, against look A's hands
		"foot": [1.45, 1.3],         # shoe size
		"seg": 8, "torso_seg": 12, "head_seg": 14, "head_rows": 12,
		"sq": 0.12,                  # squareness of the body's cross-sections
		"vcol": false, "spiky": 0.0, "flat": false,
		"eye": {"eye_x": 0.36, "eye_y": 0.0, "eye_rx": 0.18, "eye_ry": 0.14, "iris": 0.7, "almond": 0.15, "lid_w": 3.6,
			"brow_y": 0.33, "brow_arch": 0.06, "brow_w": 5.0, "nose_y": -0.36, "mouth_y": -0.6, "mouth_w": 0.17},
		"eye_kid": {"eye_rx": 0.21, "eye_ry": 0.18, "eye_x": 0.37, "brow_y": 0.36, "mouth_y": -0.55, "nose_y": -0.3, "iris": 0.68},
	},
	"c": {
		"head": [0.112, 0.074],
		"elong": [1.05, 1.18],
		"hip": [0.38, 0.5],
		"W": [0.115, 0.115],
		"limb": 0.95,
		"wrist": 0.55,
		"hand": [1.22, 1.3],
		"foot": [1.3, 1.25],
		"seg": 6, "torso_seg": 8, "head_seg": 12, "head_rows": 10,
		"sq": 0.42,
		"vcol": true, "spiky": 1.0, "flat": true,
		"eye": {"eye_x": 0.36, "eye_y": 0.0, "eye_rx": 0.2, "eye_ry": 0.12, "iris": 0.8, "almond": 0.55, "lid_w": 4.0,
			"brow_y": 0.3, "brow_arch": 0.03, "brow_w": 4.0, "nose_y": -0.38, "mouth_y": -0.62, "mouth_w": 0.15},
		"eye_kid": {"eye_rx": 0.21, "eye_ry": 0.16, "eye_x": 0.37, "brow_y": 0.34, "mouth_y": -0.56, "nose_y": -0.32, "iris": 0.76},
	},
}

## Head shapes, from under the chin (-1) to the crown (1): [height, half width, front depth, back
## depth, forward shift, squareness], in head radii (person_kit.gd head_row)
const HEADS := {
	"kid": [[-1.0, 0.3, 0.32, 0.25, 0.22, 0.0], [-0.85, 0.58, 0.62, 0.52, 0.14, 0.15], [-0.55, 0.84, 0.82, 0.8, 0.08, 0.2],
		[-0.2, 0.95, 0.9, 0.94, 0.04, 0.15], [0.15, 0.98, 0.88, 1.0, 0.0, 0.12], [0.5, 0.93, 0.8, 0.98, -0.02, 0.1],
		[0.8, 0.72, 0.6, 0.78, -0.04, 0.0], [1.0, 0.2, 0.18, 0.22, -0.05, 0.0]],
	"man": [[-1.0, 0.4, 0.38, 0.2, 0.24, 0.5], [-0.82, 0.66, 0.66, 0.5, 0.15, 0.5], [-0.45, 0.8, 0.82, 0.74, 0.07, 0.35],
		[-0.1, 0.86, 0.9, 0.9, 0.03, 0.2], [0.2, 0.88, 0.88, 0.98, 0.0, 0.15], [0.55, 0.84, 0.78, 0.96, -0.02, 0.1],
		[0.82, 0.66, 0.56, 0.76, -0.04, 0.0], [1.0, 0.2, 0.18, 0.22, -0.05, 0.0]],
	"woman": [[-1.0, 0.24, 0.3, 0.2, 0.24, 0.0], [-0.82, 0.52, 0.6, 0.48, 0.15, 0.1], [-0.45, 0.78, 0.8, 0.74, 0.07, 0.15],
		[-0.1, 0.86, 0.88, 0.9, 0.03, 0.12], [0.2, 0.88, 0.86, 0.98, 0.0, 0.1], [0.55, 0.84, 0.78, 0.96, -0.02, 0.05],
		[0.82, 0.66, 0.56, 0.76, -0.04, 0.0], [1.0, 0.2, 0.18, 0.22, -0.05, 0.0]],
}

## Where each hair style's hairline sits: [front, sides, back] as head heights
const HAIRLINES := {"mop": [0.5, 0.02, -0.45], "long": [0.58, 0.12, -0.25], "short": [0.62, 0.16, -0.38]}


static func _put(parent: Node3D, node: Node3D, pos := Vector3.ZERO) -> Node3D:
	node.position = pos
	parent.add_child(node)
	return node

## Rings for a limb hanging down from its joint: [[height, half width, front depth?], ...]
static func _rings(rows: Array, sq := 0.0) -> Array:
	var out := []
	for r in rows:
		out.append({"y": r[0], "w": r[1], "f": r[2] if r.size() > 2 else r[1], "b": r[3] if r.size() > 3 else (r[2] if r.size() > 2 else r[1]), "z": r[4] if r.size() > 4 else 0.0, "sq": sq})
	return out


## Build look `look` ("b" or "c") into the person p (person.gd), from the description o (ending.gd)
static func build(p: Node3D, o: Dictionary, painter: Node, look: String) -> void:
	var st: Dictionary = STYLES[look]
	Kit.flat = st.flat
	var H: float = o.h
	var kid: bool = o.get("kid", false)
	var ki := 0 if kid else 1
	var vcol: bool = st.vcol
	var who := "kid" if kid else ("woman" if o.get("chest", false) else "man")
	var hr: float = H * st.head[ki]
	var el: float = st.elong[ki]
	var W: float = H * st.W[ki] * (1.1 if who == "man" else (0.9 if who == "woman" else 1.0))
	var hip_y: float = H * st.hip[ki]
	var head_cy := H - hr * el * 1.02
	var neck_len := H * (0.034 if kid else 0.035)
	var sh_top := head_cy - hr * el * 0.8 - neck_len
	var sh_y := sh_top - W * 0.32
	var seg: int = st.seg
	var sq: float = st.sq
	var limb: float = st.limb
	# look A's body scale, kept so the hand (and its grip on the cone) works the same way
	var s := H / 1.2 if kid else H / 1.75
	p.s_ = s
	p.leg_len = hip_y

	# ----- materials -----
	var skin_c: Color = o.skin
	var shirt_c: Color = o.shirt
	var pants_c: Color = o.pants
	var hair_c: Color = o.hair
	var shoe_c: Color = o.get("shoe", Color("3a2a20"))
	var sole_c: Color = o.get("sole", Color("e8e2d6"))
	var denim: bool = o.get("denim", false)
	var M := {}
	if vcol:
		M.v = Kit.vcol_mat()
		for k in ["skin", "shirt", "sleeve", "pants", "hair", "shoe", "sole"]: M[k] = M.v
	else:
		var top: Dictionary = o.get("top", {}).duplicate()
		if who == "man": top["check"] = Color("5a1a14")
		M.skin = Geo.lam(Color.WHITE, painter.paint(64, 64, func(c): Paint.skin(c, skin_c)))
		M.shirt = Geo.lam(Color.WHITE, painter.paint(256, 256, func(c): Paint.shirt(c, shirt_c, top)))
		M.sleeve = Geo.lam(Color.WHITE, painter.paint(256, 256, func(c): Paint.shirt(c, shirt_c, {"check": top.get("check"), "folds": false} if top.has("check") else {"folds": false})))
		M.pants = Geo.lam(Color.WHITE, painter.paint(128, 256, func(c): Paint.pants(c, pants_c, denim)))
		M.hair = Geo.lam(Color.WHITE, painter.paint(128, 128, func(c): Paint.hair(c, hair_c)))
		M.shoe = Geo.lam(shoe_c)
		M.sole = Geo.lam(sole_c)
	# corner colours for look C (null for B, which uses the painted textures)
	var C := func(c: Color, lo := 0.72, hi := 1.06): return Kit.shade_fn(c, lo, hi) if vcol else null

	# ----- legs and shoes -----
	var shorts: bool = kid and o.get("shorts", false)
	var hx := W * (0.42 if kid else 0.4)
	var foot: float = st.foot[ki]
	var shoe_h := H * 0.05 * foot * (0.8 if kid else 1.0)
	var ankle_y := shoe_h * 0.9
	var knee_y := ankle_y + (hip_y - ankle_y) * 0.47
	var Lt := hip_y - knee_y
	var Ls := knee_y - ankle_y
	var kid_legs := 1.15 if kid and look == "b" else 1.0
	var th_r := W * 0.36 * limb * kid_legs * (1.08 if who == "woman" else 1.0)
	var calf_r := W * 0.25 * limb * kid_legs
	var ank_r: float = calf_r * st.wrist
	for sd: int in [-1, 1]:
		var thigh := _put(p, Geo.group(), Vector3(sd * hx, hip_y, 0))
		p.legs.append(thigh)
		if shorts:
			# denim shorts down to just above the knee, flaring a little at the hem, bare leg below
			thigh.add_child(Geo.mesh(Kit.loft(_rings([[-Lt * 0.62, th_r * 1.12], [-Lt * 0.55, th_r * 1.14], [-Lt * 0.3, th_r * 1.06], [0, th_r * 1.06], [W * 0.12, th_r * 0.9]], sq), seg, true, true, C.call(pants_c)), M.pants))
			thigh.add_child(Geo.mesh(Kit.loft(_rings([[-Lt - calf_r * 0.3, calf_r * 0.95], [-Lt, calf_r], [-Lt * 0.5, th_r * 0.82], [-Lt * 0.3, th_r * 0.85]], sq), seg, true, false, C.call(skin_c)), M.skin))
		else:
			thigh.add_child(Geo.mesh(Kit.loft(_rings([[-Lt - calf_r * 0.4, calf_r * 1.05], [-Lt, calf_r * 1.12], [-Lt * 0.55, th_r * 0.9], [0, th_r], [W * 0.12, th_r * 0.9]], sq), seg, true, true, C.call(pants_c)), M.pants))
		var shin := _put(thigh, Geo.group(), Vector3(0, -Lt, 0))
		var lower_c := skin_c if shorts else pants_c
		var lower_m: Material = M.skin if shorts else M.pants
		var rows := [[-Ls, ank_r * (1.0 if shorts else 1.7)], [-Ls * 0.82, ank_r * (1.0 if shorts else 1.55)], [-Ls * 0.35, calf_r * 1.05, calf_r * 1.0, calf_r * 1.12], [0, calf_r]]
		if shorts: rows = [[-Ls, ank_r], [-Ls * 0.8, ank_r * 1.05], [-Ls * 0.35, calf_r * 1.04, calf_r, calf_r * 1.1], [0, calf_r * 0.98]]
		shin.add_child(Geo.mesh(Kit.loft(_rings(rows, sq), seg, true, false, C.call(lower_c)), lower_m))
		if shorts:
			# a white sock
			var sock_c := Color("f4efe6")
			shin.add_child(Geo.mesh(Kit.loft(_rings([[-Ls - shoe_h * 0.2, ank_r * 1.15], [-Ls * 0.86, ank_r * 1.2], [-Ls * 0.82, ank_r * 1.08]], sq), seg, false, false, C.call(sock_c, 0.85, 1.05)), M.v if vcol else Geo.lam(sock_c)))
		# the shoe hangs from the shin, so it swings with the leg
		var shoe := _put(shin, Geo.group(), Vector3(0, -Ls - ankle_y, W * 0.06))
		_shoe(shoe, H * 0.16 * foot * (0.85 if kid else 1.0), W * 0.23 * foot, shoe_h, M, shoe_c, sole_c, o.get("stripeShoe"), vcol, look)

	# ----- hips, torso -----
	var crotch := hip_y - W * 0.3
	var pel_rows := [[crotch, W * 0.45, W * 0.38], [hip_y - W * 0.12, W * 0.8, W * 0.5], [hip_y + W * 0.12, W * 0.82, W * 0.5], [hip_y + W * 0.3, W * 0.78, W * 0.48]]
	_put(p, Geo.mesh(Kit.loft(_rings(pel_rows, sq), st.torso_seg, true, true, C.call(pants_c, 0.6, 1.0)), M.pants))
	var tw := sh_top - hip_y
	var waist_w := W * (0.66 if who == "woman" else (0.8 if kid else 0.76))
	var belly := W * (0.62 if kid else 0.5)
	var chest_f := W * (0.68 if who == "woman" else 0.56)
	var tuck: bool = o.get("belt", false)
	var hem_y := hip_y + (W * 0.28 if tuck else -W * 0.05)
	var t_rows := [
		{"y": hem_y, "w": W * 0.84, "f": W * 0.54, "b": W * 0.52},
		{"y": hip_y + tw * 0.32, "w": waist_w, "f": belly, "b": W * 0.48},
		{"y": hip_y + tw * 0.62, "w": W * 0.86, "f": chest_f, "b": W * 0.5, "z": W * (0.04 if who == "woman" else 0.0)},
		{"y": hip_y + tw * 0.84, "w": W * 0.97, "f": W * 0.54, "b": W * 0.5},
		{"y": sh_top - W * 0.08, "w": W * 0.98, "f": W * 0.46, "b": W * 0.46},
		{"y": sh_top, "w": W * 0.62, "f": W * 0.36, "b": W * 0.38},
		{"y": sh_top + W * 0.05, "w": W * 0.3, "f": W * 0.24, "b": W * 0.26},
	]
	for r in t_rows: r["sq"] = sq
	_put(p, Geo.mesh(Kit.loft(t_rows, st.torso_seg, true, true, C.call(shirt_c, 0.68, 1.08)), M.shirt))
	if not tuck:
		# the shirt's hem stands out a little over the trousers
		var hem := [{"y": hem_y - W * 0.02, "w": W * 0.88, "f": W * 0.58, "b": W * 0.56, "sq": sq}, {"y": hem_y + W * 0.1, "w": W * 0.86, "f": W * 0.56, "b": W * 0.54, "sq": sq}]
		_put(p, Geo.mesh(Kit.loft(hem, st.torso_seg, true, false, C.call(Paint.shade(shirt_c, 0.85), 0.8, 0.9)), M.v if vcol else Geo.lam(Paint.shade(shirt_c, 0.82))))
	else:
		var belt_c := Color("3a2416")
		var belt := [{"y": hip_y + W * 0.2, "w": W * 0.84, "f": W * 0.53, "b": W * 0.51, "sq": sq}, {"y": hip_y + W * 0.32, "w": W * 0.84, "f": W * 0.53, "b": W * 0.51, "sq": sq}]
		_put(p, Geo.mesh(Kit.loft(belt, st.torso_seg, false, false, C.call(belt_c, 0.9, 1.0)), M.v if vcol else Geo.lam(belt_c)))
		_put(p, Geo.mesh(Geo.box(W * 0.2, W * 0.13, W * 0.04), Geo.phong(Color("c9ced4"), 90)), Vector3(0, hip_y + W * 0.26, W * 0.54))
	if vcol:
		_shirt_bits(p, o, W, hip_y, tw, sh_top, t_rows)
		# a collar band where the shirt meets the neck
		var nr := hr * (0.38 if kid else (0.46 if who == "man" else 0.38))
		var band := [{"y": sh_top - W * 0.04, "w": nr * 1.5, "f": nr * 1.5, "b": nr * 1.4}, {"y": sh_top + W * 0.07, "w": nr * 1.3, "f": nr * 1.25, "b": nr * 1.3}]
		_put(p, Geo.mesh(Kit.loft(band, st.torso_seg, false, false, Kit.shade_fn(Paint.shade(shirt_c, 0.8), 0.85, 1.0)), M.v))

	# ----- neck and head -----
	var neck_r := hr * (0.38 if kid else (0.46 if who == "man" else 0.38))
	var neck := [[sh_top - W * 0.1, neck_r * 1.1], [sh_top + neck_len * 0.5, neck_r], [head_cy - hr * el * 0.45, neck_r * 0.95]]
	_put(p, Geo.mesh(Kit.loft(_rings(neck), seg, false, true, C.call(skin_c, 0.6, 0.9)), M.skin))
	p.head = _put(p, Geo.group(), Vector3(0, head_cy, 0))
	var prof: Array = HEADS[who]
	var style: String = o.get("hairStyle", "short")
	var hl: Array = HAIRLINES[style]
	var edge := func(th: float) -> float:
		var a := absf(wrapf(th, -PI, PI)) / PI           # 0 at the front, 1 at the back
		if a < 0.5: return lerpf(hl[0], hl[1], smoothstep(0.0, 1.0, a / 0.5))
		return lerpf(hl[1], hl[2], (a - 0.5) / 0.5)
	var face: Dictionary = (st.eye as Dictionary).duplicate()
	if kid: face.merge(st.eye_kid, true)
	face["w"] = Kit.head_row(prof, 0.0)[1]
	face["elong"] = el
	face["edge"] = edge
	var fo := o.duplicate()
	fo["kid"] = kid
	for mode in ["open", "blink", "grin"]:
		var m: String = mode
		p.faces[m] = painter.paint(512, 256, func(c): Paint.face(c, fo, face, m))
	p.head_mat = Geo.lam(Color.WHITE, p.faces.open)
	Kit.flat = false        # the face stays smooth even in look C, so its panels don't cut across the eyes
	p.head.add_child(Geo.mesh(Kit.head_mesh(prof, hr, el, st.head_seg, st.head_rows), p.head_mat))
	# nose: a small smooth wedge on the front of the face, its bridge fading into the brow
	var big := 0.75 if kid else 1.0
	var n_rows := []
	for q in [[-0.08, 0.1, 0.06], [0.0, 0.14, 0.15], [0.1, 0.11, 0.13], [0.22, 0.075, 0.08], [0.34, 0.05, 0.02]]:
		var ny: float = face.nose_y + q[0] * big
		var fz := Kit.head_point(prof, TAU, ny / el, hr, el).z - hr * 0.05
		n_rows.append({"y": ny * hr, "w": q[1] * hr * big, "f": (q[2] * big + 0.05) * hr, "b": hr * 0.02, "z": fz})
	var nose_c = Kit.shade_fn(skin_c, 0.85, 1.02) if vcol else null
	p.head.add_child(Geo.mesh(Kit.loft(n_rows, 6, true, true, nose_c), M.v if vcol else Geo.lam(skin_c)))
	Kit.flat = st.flat
	# ears
	for sd: int in [-1, 1]:
		var ew: float = Kit.head_row(prof, -0.08)[1] * hr
		var ear := _put(p.head, Geo.mesh(Geo.sphere(hr * 0.24, 6, 4), Geo.lam(Paint.shade(skin_c, 0.95))), Vector3(sd * ew * 0.97, -0.1 * hr * el, -hr * 0.06))
		ear.scale = Vector3(0.38, 1.0, 0.7)
		ear.rotation.y = sd * 0.35
	_hair(p.head, style, prof, hr, el, edge, M.hair, hair_c, st, vcol)

	# ----- arms -----
	var short_sleeve: bool = o.get("shortSleeve", false)
	var rolled: bool = o.get("rolled", false)
	var ua := W * 0.21 * limb * (1.08 if who == "man" else 1.0)
	var fa := ua * 0.84
	var wr: float = fa * st.wrist
	var Lu := H * (0.15 if kid else 0.165)
	var Lf := H * (0.12 if kid else 0.14)
	var hs: float = st.hand[ki]
	for sd: int in [-1, 1]:
		var sh := _put(p, Geo.group(), Vector3(sd * (W * 0.98 - ua * 0.75), sh_y, 0))
		# the upper arm, with a rounded top hidden inside the shoulder
		var up_rows := [[-Lu, ua * 0.82], [-Lu * 0.5, ua * 0.95], [0, ua], [ua * 0.55, ua * 0.8], [ua * 0.9, ua * 0.3]]
		if short_sleeve:
			sh.add_child(Geo.mesh(Kit.loft(_rings([[-Lu, ua * 0.78], [-Lu * 0.5, ua * 0.86], [-Lu * 0.3, ua * 0.88]], sq), seg, true, false, C.call(skin_c)), M.skin))
			sh.add_child(Geo.mesh(Kit.loft(_rings([[-Lu * 0.48, ua * 1.22], [-Lu * 0.4, ua * 1.2], [0, ua * 1.12], [ua * 0.6, ua * 0.88], [ua * 0.95, ua * 0.3]], sq), seg, true, true, C.call(shirt_c, 0.7, 1.05)), M.sleeve))
		else:
			sh.add_child(Geo.mesh(Kit.loft(_rings(up_rows, sq), seg, true, true, C.call(shirt_c, 0.72, 1.05)), M.sleeve))
		var elbow := _put(sh, Geo.group(), Vector3(0, -Lu, 0))
		var bare: bool = rolled or short_sleeve
		var fo_rows := [[-Lf, wr], [-Lf * 0.88, wr * 1.05], [-Lf * 0.35, fa], [0, fa * 0.95], [fa * 0.7, fa * 0.5]]
		elbow.add_child(Geo.mesh(Kit.loft(_rings(fo_rows, sq), seg, true, true, C.call(skin_c if bare else shirt_c, 0.75, 1.02)), M.skin if bare else M.sleeve))
		if rolled:
			# the sleeve rolled up thick just below the elbow
			elbow.add_child(Geo.mesh(Kit.loft(_rings([[-Lf * 0.24, fa * 1.12], [-Lf * 0.16, fa * 1.25], [-Lf * 0.04, fa * 1.25], [Lf * 0.04, fa * 1.12]], sq), seg, true, true, C.call(Paint.shade(shirt_c, 0.9), 0.8, 1.0)), M.sleeve))
		elif not short_sleeve:
			# a cuff at the wrist
			elbow.add_child(Geo.mesh(Kit.loft(_rings([[-Lf * 0.98, wr * 1.28], [-Lf * 0.86, wr * 1.3], [-Lf * 0.8, wr * 1.15]], sq), seg, true, false, C.call(Paint.shade(shirt_c, 0.85), 0.85, 1.0)), M.sleeve))
		var hand := _put(elbow, Geo.group(), Vector3(0, -Lf - 0.004 * s, 0))
		_hand(hand, sd, s, hs, skin_c, M, vcol, look)
		sh.rotation.z = sd * 0.1
		elbow.rotation.x = -0.18
		sh.set_meta("hand", hand)
		sh.set_meta("elbow", elbow)
		p.arms.append(sh)
	# how the fist round the cone is made: the hand is look A's hand scaled up hs times
	p.hand_k = {"hs": hs, "spread": 0.019, "tube": 0.0112 if look == "b" else 0.0102, "rs": 6, "ts": 10 if look == "b" else 8}
	p.head_top = head_cy + hr * el * 1.22
	Kit.flat = false


## A chunky shoe: a tube running heel to toe, with a sole round its bottom. len and half width wS,
## height h; ground at the group's y = 0, the ankle over the heel half.
static func _shoe(g: Node3D, ln: float, wS: float, h: float, M: Dictionary, shoe_c: Color, sole_c: Color, stripe, vcol: bool, look: String) -> void:
	# stations along the foot: [forward, half width, centre height, depth below, height above]
	var pointy := 1.0 if look == "b" else 0.8
	var sta := [[-0.32, 0.72, 0.45, 0.45, 0.42], [-0.26, 0.92, 0.5, 0.5, 0.5], [0.0, 1.0, 0.5, 0.5, 0.55], [0.3, 1.04, 0.38, 0.38, 0.4], [0.55, 0.9 * pointy, 0.32, 0.32, 0.3], [0.66, 0.5 * pointy, 0.3, 0.28, 0.16]]
	var up := []; var sole := []
	for q in sta:
		up.append({"y": q[0] * ln, "w": q[1] * wS, "f": q[3] * h, "b": q[4] * h, "z": -q[2] * h, "sq": 0.3})
		sole.append({"y": q[0] * ln * 1.03, "w": q[1] * wS * 1.07, "f": h * 0.12, "b": h * 0.14, "z": -h * 0.12, "sq": 0.5})
	var shade_up = Kit.shade_fn(shoe_c, 0.7, 1.1) if vcol else null
	var m := Geo.mesh(Kit.loft(up, 8, true, true, shade_up), M.shoe)
	m.rotation.x = PI / 2          # the tube's length runs forward (+z), its "front" faces down
	g.add_child(m)
	var so := Geo.mesh(Kit.loft(sole, 8, true, true, Kit.shade_fn(sole_c, 0.85, 1.0) if vcol else null), M.sole)
	so.rotation.x = PI / 2
	g.add_child(so)
	if stripe != null:
		var stp := []
		for q in [[-0.2, 0.96], [0.0, 1.02], [0.2, 1.05]]:
			stp.append({"y": q[0] * ln, "w": q[1] * wS, "f": h * 0.08, "b": h * 0.08, "z": -h * 0.42, "sq": 0.3})
		var sm := Geo.mesh(Kit.loft(stp, 8, true, true, Kit.shade_fn(stripe, 0.9, 1.0) if vcol else null), M.v if vcol else Geo.lam(stripe))
		sm.rotation.x = PI / 2
		g.add_child(sm)


## A chunky hand: palm, four fat two-part fingers and a thumb, built at look A's hand size inside an
## inner node scaled hs times (the grip in person.gd closes it the same way as look A's hand).
static func _hand(hand: Node3D, sd: int, s: float, hs: float, skin_c: Color, M: Dictionary, vcol: bool, look: String) -> void:
	var inner := Geo.group(hand)
	inner.scale = Vector3.ONE * hs
	var sk = Kit.shade_fn(skin_c, 0.8, 1.05) if vcol else null
	var mat: Material = M.skin
	var bev := 0.8 if look == "b" else 0.45
	var sides := 8 if look == "b" else 6
	_put(inner, Geo.mesh(Kit.block(0.07 * s, 0.078 * s, 0.032 * s, sides, bev, sk), mat), Vector3(0, -0.042 * s, 0))
	var fingers := []
	for f in 4:
		var fl := (0.06 if f == 1 or f == 2 else 0.052) * s
		var fw := 0.0175 * s
		var knuckle := _put(inner, Geo.group(), Vector3((f - 1.5) * 0.0175 * s, -0.078 * s, 0.002 * s))
		_put(knuckle, Geo.mesh(Kit.block(fw, fl * 0.52, fw * 1.1, sides, bev, sk), mat), Vector3(0, -fl * 0.24, 0))
		var mid := _put(knuckle, Geo.group(), Vector3(0, -fl * 0.46, 0))
		_put(mid, Geo.mesh(Kit.block(fw * 0.94, fl * 0.56, fw * 1.02, sides, bev, sk, 0.7), mat), Vector3(0, -fl * 0.26, 0))
		knuckle.rotation.x = 0.3 + f * 0.05      # relaxed: the little finger curls a bit more
		mid.rotation.x = 0.35 + f * 0.05
		fingers.append([knuckle, mid])
	var th_pos := Vector3(-sd * 0.036 * s, -0.042 * s, 0.012 * s)
	var th := _put(inner, Geo.mesh(Kit.block(0.02 * s, 0.05 * s, 0.022 * s, sides, bev, sk, 0.7), mat), th_pos)
	th.rotation = Vector3(0.2, 0, sd * 0.32)
	hand.set_meta("thumb_rest", [th_pos, th.rotation])
	hand.set_meta("fingers", fingers)
	hand.set_meta("thumb", th)
	hand.set_meta("side", sd)
	# the curled fingers of a fist (grip) are plain rings with no corner colours, so look C gives them
	# a plain skin colour
	hand.set_meta("skin", Geo.lam(Paint.shade(skin_c, 0.95)) if vcol else mat)
	hand.set_meta("inner", inner)


## Hair as a few solid chunks: a cap over the scalp, then locks (tapering tubes) for the style.
static func _hair(head: Node3D, style: String, prof: Array, r: float, el: float, edge: Callable, mat: Material, hair_c: Color, st: Dictionary, vcol: bool) -> void:
	var spiky: float = st.spiky
	var hc = Kit.shade_fn(hair_c, 0.7, 1.15) if vcol else null
	head.add_child(Geo.mesh(Kit.cap_mesh(prof, r, el, 0.07, st.head_seg, 6, edge, hc), mat))
	# a lock from (angle round from the front, height) to (angle, height), bulging out by `out`
	var lock := func(a0: float, t0: float, a1: float, t1: float, out: float, wid: float, dep: float) -> void:
		var root := Kit.head_point(prof, TAU + a0, t0, r, el, 0.03)
		var mid := Kit.head_point(prof, TAU + (a0 + a1) * 0.5, (t0 + t1) * 0.5, r, el, 0.07 + out)
		var tip := Kit.head_point(prof, TAU + a1, t1, r, el, 0.05 + out * (0.6 + spiky * 0.8))
		var w := wid * r * (1.0 - spiky * 0.25)
		var d := dep * r
		var path := [root, root.lerp(mid, 0.5), mid, tip]
		var tip_w := w * 0.3 * (1.0 - spiky)      # B's locks end blunt, C's in a point
		var mesh := Kit.tube(path, [w, w * 1.05, w * 0.8, tip_w], [d, d, d * 0.8, tip_w * 0.4], 5, mid.normalized(), hc)
		head.add_child(Geo.mesh(mesh, mat))
	match style:
		"mop":
			# a messy mop: a fringe of chunky locks falling forward, more round the sides and back
			for a in [-0.95, -0.55, -0.15, 0.25, 0.65, 1.0]:
				lock.call(a * 0.9, 0.9, a + 0.1, 0.44, 0.06, 0.3, 0.1)
			for sd: int in [-1, 1]:
				lock.call(sd * 1.35, 0.7, sd * 1.5, 0.0, 0.05, 0.28, 0.1)
				lock.call(sd * 1.9, 0.7, sd * 2.0, -0.15, 0.05, 0.3, 0.1)
				lock.call(sd * 2.5, 0.6, sd * 2.6, -0.45, 0.05, 0.3, 0.1)
			lock.call(PI, 0.6, PI, -0.5, 0.05, 0.32, 0.1)
			lock.call(0.3, 0.98, 2.3, 0.55, 0.07, 0.3, 0.1)
			lock.call(-0.4, 0.98, -2.2, 0.5, 0.07, 0.3, 0.1)
		"long":
			# long hair: a thick fall down the back, two locks framing the face onto the shoulders,
			# and a side-swept fringe
			var back := [Vector3(0, r * 0.75, -r * 0.55), Vector3(0, -r * 0.2, -r * 0.92), Vector3(0, -r * 1.5, -r * 0.82), Vector3(0, -r * 2.45, -r * 0.62)]
			head.add_child(Geo.mesh(Kit.tube(back, [r * 0.95, r * 1.08, r * 1.05, r * 0.7], [r * 0.38, r * 0.3, r * 0.24, r * 0.06], 8, Vector3(0, 0, -1), hc, false), mat))
			for sd: int in [-1, 1]:
				var side := [Vector3(sd * r * 0.82, r * 0.5, r * 0.1), Vector3(sd * r * 0.98, -r * 0.4, r * 0.08), Vector3(sd * r * 1.0, -r * 1.3, r * 0.12), Vector3(sd * r * 0.92, -r * 2.05 - spiky * r * 0.2, r * 0.18)]
				head.add_child(Geo.mesh(Kit.tube(side, [r * 0.3, r * 0.32, r * 0.3, 0.0], [r * 0.14, r * 0.15, r * 0.13, 0.0], 5, Vector3(sd, 0, 0), hc), mat))
				lock.call(sd * 2.1, 0.75, sd * 2.25, -0.6, 0.12, 0.42, 0.12)
			lock.call(0.75, 0.92, -0.75, 0.5, 0.08, 0.36, 0.1)
			lock.call(0.95, 0.85, 1.35, 0.2, 0.08, 0.3, 0.1)
		_:
			# short hair: a quiff at the front, neat sides, short at the back
			for a in [-0.45, 0.0, 0.45]:
				lock.call(a, 0.6, a * 0.6 - 0.1, 1.0, 0.13 - spiky * 0.04, 0.34, 0.12)
			for sd: int in [-1, 1]:
				lock.call(sd * 1.3, 0.7, sd * 1.45, 0.12, 0.03, 0.34, 0.09)
				lock.call(sd * 2.0, 0.75, sd * 2.1, -0.2, 0.03, 0.36, 0.09)
			lock.call(PI, 0.7, PI, -0.38, 0.03, 0.4, 0.09)


## Look C has no cloth pictures, so the shirt's details are little shapes of their own: the kid's
## cone on the chest, the mom's V-neck, the dad's buttons and pocket.
static func _shirt_bits(p: Node3D, o: Dictionary, W: float, hip_y: float, tw: float, sh_top: float, t_rows: Array) -> void:
	var top: Dictionary = o.get("top", {})
	# how far forward the shirt's front is at height y (between the torso's rings)
	var front := func(y: float) -> float:
		for k in range(1, t_rows.size()):
			var a: Dictionary = t_rows[k - 1]; var b: Dictionary = t_rows[k]
			if y <= b.y:
				var f := clampf((y - a.y) / maxf(1e-5, b.y - a.y), 0.0, 1.0)
				return lerpf(a.f + a.get("z", 0.0), b.f + b.get("z", 0.0), f)
		return t_rows[t_rows.size() - 1].f
	if top.get("cone", false):
		var cy := hip_y + tw * 0.7
		var cone := Geo.mesh(Geo.cone(W * 0.15, W * 0.38, 3), Geo.lam(Color("d8a35c")))
		cone.rotation = Vector3(PI, 0, 0)
		cone.scale.z = 0.2
		_put(p, cone, Vector3(0, cy - W * 0.06, front.call(cy - W * 0.06) - W * 0.005))
		var sc := Geo.mesh(Geo.sphere(W * 0.16, 6, 4, 0, TAU, 0, PI * 0.5), Geo.lam(Color("f2a9b5")))
		sc.scale.z = 0.25
		_put(p, sc, Vector3(0, cy + W * 0.08, front.call(cy + W * 0.08) - W * 0.01))
	if top.get("collar", "") == "v":
		var vy := sh_top - W * 0.26
		var tri: Array[Vector3] = [Vector3(-W * 0.17, W * 0.2, 0), Vector3(W * 0.17, W * 0.2, 0), Vector3(0, -W * 0.18, 0), Vector3(0, W * 0.08, -W * 0.05)]
		_put(p, Geo.mesh(Geo.hull(tri), Geo.lam(o.get("under", Color("f1ebe0")))), Vector3(0, vy, front.call(vy) + W * 0.005))
	if top.get("placket", false):
		for b in 5:
			var y := lerpf(hip_y + W * 0.45, sh_top - W * 0.14, b / 4.0)
			_put(p, Geo.mesh(Geo.sphere(W * 0.032, 6, 4), Geo.lam(Color("f1ebe0"))), Vector3(0, y, front.call(y) - W * 0.01))
	if top.get("pocket", false):
		var py := hip_y + tw * 0.74
		var pk := _put(p, Geo.mesh(Geo.box(W * 0.24, W * 0.26, W * 0.03), Geo.lam(Paint.shade(o.shirt, 0.85))), Vector3(W * 0.4, py, front.call(py) * 0.92))
		pk.rotation.y = 0.35
