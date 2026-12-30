// The sole of the hoof in painted pixels (scripts/hoof.gd). The hoof keeps two small pictures, one pixel
// per point of the sole: its colour (how wet it is in the alpha) and its height. Here each point becomes one
// flat, crisp pixel: it catches the light by which way it slopes, hollows go dark, lips go light, and every
// ledge of mud throws a little shadow, so you can read how deep you've dug.
shader_type spatial;
render_mode cull_disabled;
#include "res://look/pix.gdshaderinc"

uniform sampler2D look_tex : filter_nearest, repeat_disable;     // rgb: colour (sRGB), a: wetness
uniform sampler2D height_tex : filter_nearest, repeat_disable;   // height in hoof units; off the sole: 9
uniform float points = 120.0;
uniform float spacing = 0.0064;          // distance between points, in hoof units
uniform float wall_h = 0.012;            // how high the wall stands round the edge, for its shadow
uniform vec2 sun = vec2(0.62, 0.78);     // where the light comes from, in grid steps (up and left on screen)
uniform float relief = 1.5;              // how much steeper slopes look than they are
uniform float levels = 13.0;
uniform float dither = 0.55;

varying vec2 grid;

float at(ivec2 p) {
	float h = texelFetch(height_tex, clamp(p, ivec2(0), ivec2(int(points) - 1)), 0).r;
	return h > 5.0 ? wall_h : h;
}
void vertex() {
	ivec2 p = ivec2(VERTEX_ID % int(points), VERTEX_ID / int(points));
	float h = texelFetch(height_tex, p, 0).r;
	VERTEX.z = h > 5.0 ? -0.012 : h;
	grid = vec2(p);
}
// One point's colour, slope and wetness
void point_look(ivec2 p, out vec3 col, out vec3 n, out float wet) {
	vec4 t = texelFetch(look_tex, clamp(p, ivec2(0), ivec2(int(points) - 1)), 0);
	col = mix(t.rgb / 12.92, pow((t.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, t.rgb));
	wet = t.a;
	float h = at(p);
	float l = at(p + ivec2(-1, 0)); float r = at(p + ivec2(1, 0));
	float d = at(p + ivec2(0, -1)); float u = at(p + ivec2(0, 1));
	n = normalize(vec3(-(r - l) / (2.0 * spacing) * relief, (u - d) / (2.0 * spacing) * relief, 1.0));
	// hollows and lips: how far this point is below or above the ground around it, near and wide
	float near = (l + r + d + u + at(p + ivec2(-1, -1)) + at(p + ivec2(1, -1)) + at(p + ivec2(-1, 1)) + at(p + ivec2(1, 1))) / 8.0;
	float wide = (at(p + ivec2(-4, 0)) + at(p + ivec2(4, 0)) + at(p + ivec2(0, -4)) + at(p + ivec2(0, 4))
		+ at(p + ivec2(-3, -3)) + at(p + ivec2(3, -3)) + at(p + ivec2(-3, 3)) + at(p + ivec2(3, 3))) / 8.0;
	float cav = clamp((h - near) * 34.0, -0.3, 0.3) + clamp((h - wide) * 11.0, -0.34, 0.16);
	// the shadow of anything taller toward the light
	float sh = 0.0;
	for (int i = 1; i <= 5; i++) {
		float dh = at(p + ivec2(round(sun * float(i) * 1.25))) - h - float(i) * 0.0045;
		sh = max(sh, clamp(dh / 0.007, 0.0, 1.0) * (1.0 - float(i) * 0.09));
	}
	col *= mix(vec3(1.0), vec3(0.50, 0.42, 0.47), sh * 0.85);         // shadows lean cool
	col *= cav < 0.0 ? mix(vec3(1.0), vec3(0.30, 0.24, 0.27), -cav * 1.25) : vec3(1.0) + vec3(0.95, 0.85, 0.65) * cav;
	col = pix_snap(col, vec2(p), levels, dither);
}
void fragment() {
	float s = pix_mode > 0.5 ? max(1.0, pix_size) : 1.0;
	vec2 g = (grid + 0.5) / s;                      // one whole number per drawn pixel
	vec2 fw = max(fwidth(g), vec2(1e-5));
	vec2 b = floor(g - 0.5);
	vec2 f = clamp((g - 0.5 - b - 0.5) / fw + 0.5, 0.0, 1.0);
	if (pix_mode < 0.5) f = g - 0.5 - b;            // smooth: blend between points as before
	vec3 col = vec3(0.0); vec3 n = vec3(0.0); float wet = 0.0;
	for (int k = 0; k < 4; k++) {
		vec2 o = vec2(float(k & 1), float(k >> 1));
		float w = (o.x > 0.5 ? f.x : 1.0 - f.x) * (o.y > 0.5 ? f.y : 1.0 - f.y);
		if (w < 0.004) continue;
		vec3 c1; vec3 n1; float w1;
		point_look(ivec2(floor((b + o + 0.5) * s)), c1, n1, w1);
		col += c1 * w; n += n1 * w; wet += w1 * w;
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(n), 0.0)).xyz);
	// steep sides don't shine: under the moose's pond weed they caught the sky as pale spikes
	wet *= smoothstep(0.35, 0.8, normalize(n).z);
	ROUGHNESS = mix(0.95, 0.3, wet);
	SPECULAR = mix(0.15, 0.6, wet);
}
