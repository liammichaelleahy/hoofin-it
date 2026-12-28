// What lies over the night sky while you work on it (ending/olympus_sky.gd). It's see-through: the sky itself is
// look/pix_sky.gdshader. The stardust is a thin, round cloud in the night's own blues (dust_tex says how
// thick, point by point); wiping it away leaves the clear sky. Then the faint outline of a horseshoe, which fills
// with gold at the end. All in the game's painted pixels.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;
#include "res://look/pix.gdshaderinc"
uniform sampler2D dust_tex : filter_linear, repeat_disable;   // r: how thick the dust is
uniform float size = 1.9;          // how wide the square is, in the hoof's units
uniform float fade = 0.0;          // 0 = not there yet, 1 = there
uniform float last_bit = 0.0;      // 1 = only a little dust left: it shines so you can find it
uniform float ghost = 0.0;         // the horseshoe's faint outline
uniform float shoe = 0.0;          // 0..1: it fills with gold, from the toe up both sides
uniform float settle = 0.0;        // the gold thins to a drawing behind the stars, as in an old star chart

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n1(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return n1(p) * 0.5 + n1(p * 2.1 + 7.0) * 0.3 + n1(p * 4.3 + 3.0) * 0.2; }

void fragment() {
	float per = pix_mode < 0.5 ? 900.0 : 150.0 / pix_size;     // pixels to a unit
	vec2 cell = floor(UV * size * per);
	vec2 uv = (cell + 0.5) / (size * per);
	vec2 p = (uv - 0.5) * size; p.y = -p.y;
	float dith = pix_bayer(cell);
	// the stardust: hazy light with a darker lane winding through it, and a sprinkle of tiny stars
	float thick = texture(dust_tex, uv).r * fade;
	vec2 b = mat2(vec2(0.900, 0.435), vec2(-0.435, 0.900)) * (p + vec2(0.0, 0.03));       // along the bank, and across it
	float m = fbm(b * vec2(3.2, 5.5) + 4.0);
	float lane = exp(-pow((b.y + 0.10 * sin(b.x * 5.0) - 0.02) * 9.0, 2.0)) * n1(b * 6.0 + 2.0);
	float v = clamp(thick * (0.25 + 1.05 * m) - 0.42 * lane * thick, 0.0, 1.0);
	v = floor(v * 7.0 + 0.5 + dith * 0.9) / 7.0;
	vec3 c = v < 0.5 ? mix(vec3(0.045, 0.062, 0.215), vec3(0.085, 0.115, 0.350), v * 2.0) : mix(vec3(0.085, 0.115, 0.350), vec3(0.300, 0.360, 0.660), v * 2.0 - 1.0);
	float a = floor(clamp(thick * 1.15, 0.0, 1.0) * (0.16 + 0.62 * m) * (1.0 + 0.9 * last_bit) * 8.0 + 0.5 + dith * 0.95) / 8.0;      // thin enough to see the night through
	c += vec3(0.10, 0.12, 0.16) * last_bit;
	float s = h(cell);
	if (s > 0.988 && thick > 0.15) { c += vec3(0.42, 0.46, 0.62) * (0.3 + 0.7 * h(cell + 5.0)); a = max(a, 0.6); }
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
		if (on > 0.5) { c = gold; a = 0.94 * (1.0 - settle * 0.38); }
		else if (d > -0.012 && ghost > 0.0) { c = vec3(0.30, 0.36, 0.72); a = ghost * (0.6 + dith * 0.5); }
	}
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0);
}
