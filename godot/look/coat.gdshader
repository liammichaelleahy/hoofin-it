// An animal's hair in painted pixels (scripts/hoof.gd, blender/legs/). The picture is painted in neutral
// greys; this tints it, and adds a marking: a white sock, dark points, a patch or stripes. UV2.x says how
// far up the leg each point is (cm above the heels / 20). The marking's edge is ragged, like hair.
shader_type spatial;
render_mode cull_disabled;
#include "res://look/pix.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 cells = vec2(256.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 mark : source_color = vec4(1.0);
uniform float mark_to = 0.0;        // the marking runs from the heels up to here (cm); below 0: from here up
uniform float ragged = 5.0;
uniform float stripes = 0.0;        // dark bands across the leg, this many cm apart, above mark_to
uniform float gain = 1.2;
uniform float levels = 11.0;
uniform float dither = 0.6;
void fragment() {
	float up = UV2.x * 20.0;
	vec2 c = floor(UV * cells / max(pix_size, 0.01)) * pix_size / cells;
	float n = textureLod(tex, c + 0.5 / cells, 1.0).g - 0.62;
	float edge = up + n * ragged;
	float k = mark_to >= 0.0 ? step(edge, mark_to) : step(-mark_to, edge);
	if (stripes > 0.0) k = step(0.72, fract((edge) / stripes));
	ALBEDO = pix_read(tex, UV, cells, mix(tint, mark, k).rgb * gain, levels, dither);
	ROUGHNESS = 0.95; SPECULAR = 0.12;
}
