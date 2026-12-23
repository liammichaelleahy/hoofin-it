extends RefCounted
## Tools in your hand draw on top of the hoof, so they never sink into the mud or the shoe.
##
## The demo did this with a second render pass (tools on their own layer, drawn after the
## scene with the depth cleared). Here every tool material gets a tiny shader that pulls its
## depth right up to the camera: the tool still hides its own back faces properly, but
## nothing else in the barn can cover it.
##
## Build a tool with ordinary StandardMaterial3Ds, then call
##     ToolLayer.apply(tool_node)
## and every mesh under it is switched to the "drawn on top" version of its material.
## Painted Blender models (blender/lib/paint.py) become painted pixels, drawn on top the same way
## (look/pix.gd's on_top); a mesh that already has its painted material is left as it is.
##   const ToolLayer := preload("res://scripts/barn/tool_layer.gd")

const Pix := preload("res://scripts/look/pix.gd")
const Kit := preload("res://scripts/shoes/kit.gd")

const CODE := """
shader_type spatial;
render_mode CULL, depth_draw_opaque;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 uv_scale = vec3(1.0);
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform bool use_vcol = false;
uniform vec3 emission : source_color = vec3(0.0);

void vertex() {
	UV = UV * uv_scale.xy;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Godot's depth runs 1 (nearest) to 0 (far). Squeeze the tool into 0.75..1 so it is
	// always in front of the barn, while keeping its own parts in the right order.
	POSITION.z = POSITION.z * 0.25 + POSITION.w * 0.75;
}

void fragment() {
	vec3 c = albedo.rgb * texture(tex, UV).rgb;
	if (use_vcol) c *= COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
	EMISSION = emission;
}
"""

static var _shaders := {}
static var _made := {}       # StandardMaterial3D -> its layered ShaderMaterial (so shared materials stay shared)

static func _shader(double_sided: bool) -> Shader:
	var key := "two" if double_sided else "one"
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = CODE.replace("CULL", "cull_disabled" if double_sided else "cull_back")
		_shaders[key] = s
	return _shaders[key]

## The "drawn on top" twin of an ordinary material
static func layered(m: Material) -> Material:
	if not (m is StandardMaterial3D): return m
	if _made.has(m) and is_instance_valid(_made[m]): return _made[m]
	var sm := m as StandardMaterial3D
	var out := ShaderMaterial.new()
	out.shader = _shader(sm.cull_mode == BaseMaterial3D.CULL_DISABLED)
	out.set_shader_parameter("albedo", sm.albedo_color)
	if sm.albedo_texture: out.set_shader_parameter("tex", sm.albedo_texture)
	out.set_shader_parameter("uv_scale", sm.uv1_scale)
	out.set_shader_parameter("roughness", sm.roughness)
	out.set_shader_parameter("metallic", sm.metallic)
	out.set_shader_parameter("specular", sm.metallic_specular)
	out.set_shader_parameter("use_vcol", sm.vertex_color_use_as_albedo)
	if sm.emission_enabled: out.set_shader_parameter("emission", sm.emission * sm.emission_energy_multiplier)
	_made[m] = out
	return out

## Switch every mesh under node (and node itself) to draw on top. Tools also stop casting shadows.
static func apply(node: Node, size := 1.0) -> void:
	if node is Node3D: size *= (node as Node3D).basis.get_scale().x
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.material_override:
			mi.material_override = layered(mi.material_override)
		elif mi.mesh:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m is StandardMaterial3D and m.resource_name.begins_with("painted_"):
					Kit.paint_tool(mi, size)
					break
				if m: mi.set_surface_override_material(s, layered(m))
	for c in node.get_children(): apply(c, size)
