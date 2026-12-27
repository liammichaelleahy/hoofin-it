// A painted-pixel sky for the Olympus ending: a few flat bands from the horizon up, a checker of the two
// colours where they meet, long thin streaks of cloud, and a big low sun. Colours are set by ending/olympus.gd.
shader_type sky;
#include "res://look/pix.gdshaderinc"
uniform vec4 top : source_color = vec4(0.18, 0.39, 0.72, 1.0);
uniform vec4 horizon : source_color = vec4(0.95, 0.70, 0.43, 1.0);
uniform vec4 low : source_color = vec4(0.79, 0.72, 0.78, 1.0);
uniform vec4 sun_col : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform vec3 sun_dir = vec3(0.35, 0.16, -1.0);
uniform float sun_on = 1.0;
uniform float streaks = 1.0;
uniform float small_stars = 0.0;    // little stars all over, for a proper night (the new Olympus)

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float h2(vec2 p) {                 // evener than h() over a big sky: h() lines its stars up
	vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n1(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void sky() {
	vec3 d = EYEDIR;
	float per = pix_mode < 0.5 ? 900.0 : 110.0 / pix_size;        // pixels for each radian
	vec2 cell = floor(vec2(atan(d.x, -d.z), asin(clamp(d.y, -1.0, 1.0))) * per);
	vec2 a = (cell + 0.5) / per;
	float dith = pix_bayer(cell);
	float up = clamp(a.y / 1.15, 0.0, 1.0);
	float k = pow(up, 0.62);
	// a rosy band between the gold and the blue
	vec3 rose = mix(horizon.rgb, top.rgb, 0.45) * vec3(1.12, 0.86, 1.05);
	float steps = pix_mode < 0.5 ? 200.0 : 12.0;
	float q = floor(k * steps + 0.5 + dith * 0.9) / steps;
	vec3 c = q < 0.42 ? mix(horizon.rgb, rose, q / 0.42) : mix(rose, top.rgb, (q - 0.42) / 0.58);
	// streaks of cloud, lit from below
	float s = n1(vec2(a.x * 2.2, a.y * 26.0)) * 0.65 + n1(vec2(a.x * 7.0 + 9.0, a.y * 60.0)) * 0.35;
	s = smoothstep(0.56, 0.8, s) * smoothstep(0.02, 0.10, a.y) * (1.0 - smoothstep(0.25, 0.62, a.y));
	c = mix(c, mix(horizon.rgb, vec3(1.0), 0.45), floor(s * 3.0 + 0.5 + dith * 0.8) / 3.0 * 0.6 * streaks);
	// the sun and two rings of light round it
	vec3 sd = normalize(sun_dir);
	vec2 sc = vec2(atan(sd.x, -sd.z), asin(sd.y));
	float r = length(vec2((a.x - sc.x) * cos(sc.y), a.y - sc.y));
	float ring = 1.0 - smoothstep(0.075, 0.42, r);
	c = mix(c, sun_col.rgb, floor(ring * 5.0 + 0.5 + dith) / 5.0 * 0.5 * sun_on);
	if (r < 0.075) c = mix(c, sun_col.rgb * 1.15, sun_on);
	if (small_stars > 0.0) {
		vec2 fine = floor(vec2(atan(d.x, -d.z), asin(clamp(d.y, -1.0, 1.0))) * per * 2.6);
		float s1 = h2(fine + 900.0);
		if (s1 > 0.9955) c += vec3(0.50, 0.56, 0.80) * small_stars * smoothstep(-0.02, 0.2, a.y) * (0.25 + 0.75 * h2(fine + 1300.0)) * (0.75 + 0.25 * sin(TIME * 1.7 + s1 * 9000.0));
	}
	if (a.y < 0.0) c = mix(horizon.rgb, low.rgb, clamp(-a.y * 4.0, 0.0, 1.0));
	COLOR = c;
}
