// The ice cream in painted pixels (scripts/kitchen/ice.gd), like the hoof's sole.gdshader: two small
// pictures, one pixel per grid point, hold its colour and its height, and each point is drawn as one flat
// pixel that catches the light by its slope, darkens in the hollows and lightens on the ridges.
shader_type spatial;
render_mode cull_disabled;
#include "res://look/pix.gdshaderinc"

uniform sampler2D look_tex : filter_nearest, repeat_disable;     // rgb: colour (sRGB)
uniform sampler2D height_tex : filter_nearest, repeat_disable;   // height in the pint's units
uniform int points = 112;
uniform float spacing = 0.00265;
uniform float bottom = -0.132;
uniform float levels = 14.0;
uniform float dither = 0.4;
varying vec2 grid;

float at(ivec2 p) {                 // its height, plus how far a mix-in stands proud (the colour picture's 4th channel)
	p = clamp(p, ivec2(0), ivec2(points - 1));
	return texelFetch(height_tex, p, 0).r + texelFetch(look_tex, p, 0).a * 0.0075;
}

void vertex() { grid = UV; }        // the grid point's own column and row

void point_look(ivec2 p, out vec3 col, out vec3 n) {
	vec3 t = texelFetch(look_tex, clamp(p, ivec2(0), ivec2(points - 1)), 0).rgb;
	col = mix(t / 12.92, pow((t + 0.055) / 1.055, vec3(2.4)), step(0.04045, t));
	float h = at(p);
	float l = at(p + ivec2(-1, 0)); float r = at(p + ivec2(1, 0));
	float u = at(p + ivec2(0, -1)); float d = at(p + ivec2(0, 1));
	n = normalize(vec3(-(r - l) / (2.0 * spacing), 1.4, -(d - u) / (2.0 * spacing)));
	float wide = (at(p + ivec2(-5, 0)) + at(p + ivec2(5, 0)) + at(p + ivec2(0, -5)) + at(p + ivec2(0, 5))
		+ at(p + ivec2(-3, -3)) + at(p + ivec2(3, -3)) + at(p + ivec2(-3, 3)) + at(p + ivec2(3, 3))) / 8.0;
	float cav = clamp((h - (l + r + u + d) * 0.25) * 60.0, -0.16, 0.16) + clamp((h - wide) * 16.0, -0.36, 0.2);
	float deep = clamp(-h / 0.26 + 0.5, 0.0, 1.0);                       // further down the pint is dimmer
	col *= mix(vec3(1.0), vec3(0.86, 0.76, 0.74), deep * 0.8);
	col *= cav < 0.0 ? mix(vec3(1.0), vec3(0.74, 0.55, 0.50), -cav * 1.7) : vec3(1.0) + vec3(0.55, 0.5, 0.4) * cav;
	col = pix_snap(min(col, vec3(1.0)), vec2(p), levels, dither);
}
void fragment() {
	float s = pix_mode > 0.5 ? max(1.0, pix_size) : 1.0;
	vec2 g = (grid + 0.5) / s;
	vec2 fw = max(fwidth(g), vec2(1e-5));
	vec2 b = floor(g - 0.5);
	vec2 f = clamp((g - 0.5 - b - 0.5) / fw + 0.5, 0.0, 1.0);
	if (pix_mode < 0.5) f = g - 0.5 - b;
	vec3 col = vec3(0.0); vec3 n = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		vec2 o = vec2(float(k & 1), float(k >> 1));
		float w = (o.x > 0.5 ? f.x : 1.0 - f.x) * (o.y > 0.5 ? f.y : 1.0 - f.y);
		if (w < 0.004) continue;
		vec3 c1; vec3 n1;
		point_look(ivec2(floor((b + o + 0.5) * s)), c1, n1);
		col += c1 * w; n += n1 * w;
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(n), 0.0)).xyz);
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
}
