// The patch of night sky you clean on Olympus (ending/olympus_sky.gd): it's shaped like a hoof. Stardust lies
// over it (dust_tex says how thick, point by point); under that is a deep clear night with the ghost of a horseshoe
// in it, which fills with gold at the end. All in the game's painted pixels.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;
#include "res://look/pix.gdshaderinc"
uniform sampler2D dust_tex : filter_linear, repeat_disable;   // r: how thick the dust is, g: where the patch is
uniform float size = 1.6;          // how wide the square is, in the hoof's units
uniform float fade = 0.0;          // 0 = not there yet, 1 = there
uniform float ghost = 0.0;         // the horseshoe's faint outline
uniform float shoe = 0.0;          // 0..1: it fills with gold, from the toe up both sides
uniform float settle = 0.0;        // the gold thins to a drawing behind the stars, as in an old star chart
uniform float clear_out = 0.0;     // the patch melts into the sky round it, and leaves the shoe

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n1(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return n1(p) * 0.5 + n1(p * 2.1 + 7.0) * 0.3 + n1(p * 4.3 + 3.0) * 0.2; }

vec3 ramp(float v) {               // stardust, dark to light
	vec3 c[6] = {vec3(0.012, 0.010, 0.060), vec3(0.030, 0.050, 0.200), vec3(0.075, 0.180, 0.460), vec3(0.230, 0.460, 0.720), vec3(0.620, 0.780, 0.880), vec3(1.0, 0.93, 0.66)};
	float x = clamp(v, 0.0, 0.999) * 5.0;
	int i = int(x);
	return mix(c[i], c[i + 1], fract(x));
}

void fragment() {
	float per = pix_mode < 0.5 ? 900.0 : 150.0 / pix_size;     // pixels to a unit
	vec2 cell = floor(UV * size * per);
	vec2 uv = (cell + 0.5) / (size * per);
	vec2 p = (uv - 0.5) * size; p.y = -p.y;
	float dith = pix_bayer(cell);
	vec2 t = texture(dust_tex, uv).rg;
	float a = step(0.5, t.g * fade * (1.0 - clear_out) + dith * 0.98 * step(0.001, t.g * fade));
	// the clear night: deep blue, a faint milky band, little stars
	float milky = fbm(p * 3.0 + 4.0) * exp(-pow((p.x * 0.6 + p.y - 0.05) * 3.2, 2.0));
	vec3 c = mix(vec3(0.010, 0.010, 0.045), vec3(0.060, 0.050, 0.200), floor(clamp(milky * 1.5 + 0.18 * (1.0 - length(p)), 0.0, 1.0) * 6.0 + 0.5 + dith) / 6.0);
	float s = h(cell);
	if (s > 0.9935) c += vec3(0.55, 0.6, 0.85) * (0.35 + 0.65 * step(0.4, fract(s * 917.0 + TIME * 0.35)));
	// the horseshoe, open end up: a bar bent round, a groove along it
	vec2 q = vec2(p.x, (p.y - 0.02) / 1.15);
	float r = length(q); float ang = atan(q.x, -q.y);          // 0 at the toe, +-PI at the open end
	float open_at = 2.50;
	float bar = abs(r - 0.40) - 0.078;
	vec2 heel = vec2(sin(open_at), -cos(open_at)) * 0.40;
	float d = abs(ang) < open_at ? bar : length(vec2(abs(q.x), q.y) - heel) - 0.078;
	if (d < 0.0) {
		float lit = 0.62 + 0.30 * dot(normalize(q + 1e-4), normalize(vec2(-0.5, 0.8))) * sign(r - 0.40) + 0.16 * n1(p * 40.0);
		if (abs(r - 0.405) < 0.012 && abs(ang) < open_at - 0.12) lit -= 0.42;
		if (d > -0.014) lit += 0.2;
		lit = floor(clamp(lit, 0.0, 1.0) * 5.0 + 0.5 + dith * 0.7) / 5.0;
		vec3 gold = mix(mix(vec3(0.25, 0.07, 0.03), vec3(0.85, 0.40, 0.03), smoothstep(0.0, 0.5, lit)), vec3(1.0, 0.86, 0.36), smoothstep(0.5, 1.0, lit));
		float on = step(abs(ang) / 2.7 + dith * 0.12, shoe * 1.25 - 0.06);
		c = mix(c, gold, on * 0.92);
		if (on < 0.5 && (d > -0.012)) c = mix(c, vec3(0.42, 0.38, 0.75), ghost * (0.55 + dith * 0.6));
		if (on > 0.5) a = 1.0;
	}
	// the dust on top: lumps lit from the upper left, a dark edge where it stops
	float edge = t.r + dith * 0.16 - 0.36;
	if (edge > 0.0 && t.g > 0.02) {
		vec2 e = vec2(0.012, 0.0);
		vec2 o = p + vec2(-0.018, 0.018);
		float m = fbm(p * 5.0) + 0.22 * fbm(p * 15.0);
		float slope = (m - fbm(o * 5.0) - 0.22 * fbm(o * 15.0)) * 1.5;
		// the frog: two grooves running from the heels down to a point, so it reads as a hoof
		float side = abs(p.x) - 0.20 * clamp((p.y + 0.16) / 0.62, 0.0, 1.0);
		float groove = (p.y > -0.18 && p.y < 0.52) ? exp(-pow(side / 0.020, 2.0)) : 0.0;
		slope += 0.07 * step(side, 0.0) * step(-0.18, p.y) - 0.30 * groove;
		float v = 0.10 + m * 0.62 + slope + (texture(dust_tex, uv + vec2(0.008, 0.008)).r - t.r) * 0.5;
		if (edge < 0.10) v -= 0.22;
		v = floor(v * 9.0 + 0.5 + dith * 0.8) / 9.0;
		c = ramp(v);
		if (s > 0.990) c = mix(c, vec3(1.0, 0.95, 0.8), step(0.45, fract(s * 531.0 + TIME * 0.6)));
	}
	ALBEDO = c;
	ALPHA = a * (d < 0.0 ? 1.0 - settle * 0.38 : 1.0);
}
