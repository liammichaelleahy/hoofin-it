extends RefCounted
## The painted-pixel look (Dec 23, after Liam's tip about Dani's Pixel8r plugin): pictures drawn in big
## sharp pixels, in a few steps of light and dark with dithering between them. The drawing itself is in
## look/pix.gdshaderinc; this makes materials that use it.
##   const Pix := preload("res://scripts/look/pix.gd")
##   Pix.mat(tex, 96)                          96 pixels across the picture
##   Pix.pixelate(node, 50.0)                   every ordinary material under node, 50 pixels per unit
##   Pix.model("res://models/x.glb", 5.0)      a painted Blender model (blender/lib/paint.py)
## opts: tint (Color), uv (Vector2 repeat), levels (steps of light and dark), dither (0..1.5), rough,
##   metal, spec, two_sided, vcol (vertex colours), on_top (tools in hand), glow (Color), alpha (0..1)

const LOOKS := ["Painted pixels", "Chunky pixels", "Smooth"]
static var look := 0

static var _shaders := {}
static var _made := {}

const CODE := """
shader_type spatial;
render_mode RENDER_FLAGS;
#include "res://look/pix.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D tex : source_color, FILTER, repeat_enable, hint_default_white;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform vec2 cells = vec2(64.0);
uniform float levels = 11.0;
uniform float dither = 0.6;
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform float specular = 0.3;
uniform bool use_vcol = false;
uniform bool vcol_srgb = false;
uniform vec3 emission : source_color = vec3(0.0);
void vertex() {
	UV = UV * uv_scale + uv_offset;
	ON_TOP
}
void fragment() {
	vec3 t = tint.rgb;
	if (use_vcol) t *= vcol_srgb ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb;
	ALBEDO = pix_read(tex, UV, cells, t, levels, dither);
	ROUGHNESS = roughness; METALLIC = metallic; SPECULAR = specular; EMISSION = emission;
	ALPHA_LINE
}
"""
# tools in your hand: always drawn in front of the barn (see barn/tool_layer.gd)
const ON_TOP := "POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0); POSITION.z = POSITION.z * 0.25 + POSITION.w * 0.75;"

static func _shader(two_sided: bool, on_top: bool, alpha: bool, cutout := false) -> Shader:
	var key := "%s%s%s%s" % [two_sided, on_top, alpha, cutout]
	if not _shaders.has(key):
		var s := Shader.new()
		var a := ""
		if alpha: a = "ALPHA = tint.a * texture(tex, UV).a;"
		if cutout: a = "ALPHA = textureLod(tex, (floor(UV * cells / pix_size) + 0.5) * pix_size / cells, 0.0).a; ALPHA_SCISSOR_THRESHOLD = 0.5;"
		s.code = CODE.replace("RENDER_FLAGS", ("cull_disabled" if two_sided else "cull_back")) \
			.replace("ON_TOP", ON_TOP if on_top else "").replace("ALPHA_LINE", a) \
			.replace("FILTER", "filter_linear_mipmap_anisotropic")
		_shaders[key] = s
	return _shaders[key]

## A painted-pixel material. px: how many pixels across the whole picture (a Vector2 for x and y)
static func mat(tex: Texture2D, px, opts := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var a: float = opts.get("alpha", 1.0)
	m.shader = _shader(opts.get("two_sided", false), opts.get("on_top", false), a < 1.0 or opts.get("see_through", false), opts.get("cutout", false))
	if tex: m.set_shader_parameter("tex", tex)
	var t: Color = opts.get("tint", Color.WHITE)
	if a < 1.0: t.a = a
	m.set_shader_parameter("tint", t)
	m.set_shader_parameter("cells", px if px is Vector2 else Vector2(px, px))
	m.set_shader_parameter("uv_scale", opts.get("uv", Vector2.ONE))
	for o in [["levels", "levels"], ["dither", "dither"], ["rough", "roughness"], ["metal", "metallic"], ["spec", "specular"], ["vcol", "use_vcol"], ["vcol_srgb", "vcol_srgb"], ["glow", "emission"]]:
		if opts.has(o[0]): m.set_shader_parameter(o[1], opts[o[0]])
	return m

## The painted-pixel twin of an ordinary material. density: pixels across one repeat of its picture
static func from_standard(sm: StandardMaterial3D, px, on_top := false) -> ShaderMaterial:
	return mat(sm.albedo_texture, px, {"tint": sm.albedo_color, "uv": Vector2(sm.uv1_scale.x, sm.uv1_scale.y),
		"rough": sm.roughness, "metal": sm.metallic, "spec": sm.metallic_specular * 0.6, "on_top": on_top,
		"two_sided": sm.cull_mode == BaseMaterial3D.CULL_DISABLED, "vcol": sm.vertex_color_use_as_albedo, "vcol_srgb": sm.vertex_color_is_srgb,
		"glow": sm.emission * sm.emission_energy_multiplier if sm.emission_enabled else Color(0, 0, 0),
		"see_through": sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA})

## Switch every plain textured material under node to painted pixels of one real size: per_unit pixels
## for each unit of length in the world, worked out from how each mesh's picture is stretched over it.
## Skips glows, unlit things and anything named in skip.
static func pixelate(node: Node, per_unit: float, skip := []) -> void:
	if node.name in skip: return
	if node is MeshInstance3D and node.mesh:
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var sm := mi.get_active_material(s) as StandardMaterial3D
			if sm == null or sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or sm.albedo_texture == null: continue
			var key := [sm, roundi(per_unit), mi.mesh.get_instance_id()]
			if not _made.has(key):
				var units := uv_size(mi.mesh, s) * absf(mi.global_basis.determinant()) ** (1.0 / 3.0)
				_made[key] = from_standard(sm, (units * per_unit / Vector2(sm.uv1_scale.x, sm.uv1_scale.y)).round().max(Vector2.ONE))
			if mi.material_override: mi.material_override = _made[key]
			else: mi.set_surface_override_material(s, _made[key])
	for c in node.get_children(): pixelate(c, per_unit, skip)

## How many units long one whole picture is on this mesh, across and up (averaged over its triangles)
static func uv_size(mesh: Mesh, surface := 0) -> Vector2:
	var arr := mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if arr[Mesh.ARRAY_TEX_UV] == null: return Vector2.ONE
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx = arr[Mesh.ARRAY_INDEX]
	var n: int = idx.size() if idx != null and idx.size() > 0 else v.size()
	var sum := Vector2.ZERO; var wt := 0.0
	var step := maxi(1, n / 3 / 60) * 3             # 60 triangles are plenty for an average
	for t in range(0, n - 2, step):
		var i0: int = idx[t] if idx else t; var i1: int = idx[t + 1] if idx else t + 1; var i2: int = idx[t + 2] if idx else t + 2
		var e1 := v[i1] - v[i0]; var e2 := v[i2] - v[i0]
		var d1 := uv[i1] - uv[i0]; var d2 := uv[i2] - uv[i0]
		var det := d1.x * d2.y - d2.x * d1.y
		var area := e1.cross(e2).length()
		if absf(det) < 1e-9 or area < 1e-9: continue
		var du := (e1 * d2.y - e2 * d1.y) / det; var dv := (e2 * d1.x - e1 * d2.x) / det
		sum += Vector2(du.length(), dv.length()) * area; wt += area
	return sum / wt if wt > 0.0 else Vector2.ONE

## A painted Blender model: its baked picture in painted pixels, `per_cm` pixels for each real cm.
## (blender/lib/paint.py bakes the picture and writes how many cm wide it is into the material's name)
static func model(path: String, per_cm: float, opts := {}) -> Node3D:
	var n: Node3D = load(path).instantiate()
	paint_model(n, per_cm, opts)
	return n

static func paint_model(n: Node, per_cm: float, opts := {}) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if sm == null or not sm.resource_name.begins_with("painted_"): continue
			var cm := float(sm.resource_name.trim_prefix("painted_").replace("_", "."))
			var key := [sm.albedo_texture, per_cm, opts.hash()]
			if not _made.has(key):
				_made[key] = mat(sm.albedo_texture, maxf(8.0, roundf(cm * per_cm)), {"rough": 0.75, "spec": 0.35}.merged(opts, true))
			mi.set_surface_override_material(s, _made[key])

## Flip the whole game between the looks (F4)
static func set_look(n: int) -> void:
	look = posmod(n, LOOKS.size())
	RenderingServer.global_shader_parameter_set("pix_mode", 0.0 if look == 2 else 1.0)
	RenderingServer.global_shader_parameter_set("pix_size", 1.6 if look == 1 else 1.0)
