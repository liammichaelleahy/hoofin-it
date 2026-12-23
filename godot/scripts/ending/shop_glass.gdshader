// A pane of glass, drawn the way pixel art does it: clear, with a bright edge and a few slanting
// streaks of light in chunky pixels. It never tints what's behind it, so people stay easy to see.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec2 size_cm = vec2(100.0, 40.0);   // how big the pane is, so its pixels are the right size
uniform float per_cm = 1.6;                 // pixels per cm
uniform float streaks = 0.30;               // how strong the slanting streaks are
uniform float edge = 0.75;                  // how strong the bright edge is
uniform float every = 58.0;                 // cm between one pair of streaks and the next
uniform float shift = 12.0;
void fragment() {
	vec2 p = (floor(UV * size_cm * per_cm) + 0.5) / per_cm;
	float s = mod(p.x + p.y * 0.8 + shift, every);
	float a = 0.0;
	if (s < 9.0) a = streaks;
	else if (s > 12.0 && s < 14.5) a = streaks * 0.8;
	a *= 1.0 - 0.6 * p.y / size_cm.y;       // brighter toward the top
	// where a streak fades, it goes to a checker of pixels
	float chk = mod(floor(p.x * per_cm) + floor(p.y * per_cm), 2.0);
	a = floor(a * 8.0 + chk * 0.5) / 8.0;
	vec2 d = min(p, size_cm - p);
	if (d.y < 1.0 || d.x < 0.7) a = max(a, edge);
	ALBEDO = vec3(1.0, 0.99, 0.95);
	ALPHA = a;
}
