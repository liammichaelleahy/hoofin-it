// The game's painted-pixel look, shared by every shader that uses it (scripts/look/pix.gd).
// Like the Pixel8r plugin in Dani's video, but live: a picture is read in big square pixels, each one
// snapped to a few steps of light and dark with a dither pattern (a checker of two shades) between steps.
// pix_size and pix_mode are project-wide settings, so the whole game changes together (F4 in the game).
global uniform float pix_size;     // how big the pixels are: 1 = as designed, 2 = twice as chunky
global uniform float pix_mode;     // 1 = painted pixels, 0 = smooth (the picture as painted)

vec3 pix_to_lab(vec3 c) {          // OKLab: light/dark (x) kept apart from colour (y, z), as eyes see it
	c = max(c, vec3(0.0));
	float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
	float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
	float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
	vec3 k = pow(vec3(l, m, s), vec3(1.0 / 3.0));
	return vec3(0.2104542553 * k.x + 0.7936177850 * k.y - 0.0040720468 * k.z,
		1.9779984951 * k.x - 2.4285922050 * k.y + 0.4505937099 * k.z,
		0.0259040371 * k.x + 0.7827717662 * k.y - 0.8086757660 * k.z);
}
vec3 pix_from_lab(vec3 c) {
	float l = c.x + 0.3963377774 * c.y + 0.2158037573 * c.z;
	float m = c.x - 0.1055613458 * c.y - 0.0638541728 * c.z;
	float s = c.x - 0.0894841775 * c.y - 1.2914855480 * c.z;
	l = l * l * l; m = m * m * m; s = s * s * s;
	return max(vec3(0.0), vec3(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
		-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
		-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s));
}
float pix_bayer(vec2 cell) {       // a 4 x 4 dither pattern, -0.5 .. 0.5
	ivec2 p = ivec2(mod(cell, 4.0));
	int a = p.x ^ p.y;
	int v = ((a & 1) << 3) | ((p.y & 1) << 2) | ((a & 2)) | ((p.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0 - 0.5;
}
// One pixel's colour snapped to `levels` steps of light and dark
vec3 pix_snap(vec3 col, vec2 cell, float levels, float dither) {
	vec3 lab = pix_to_lab(col);
	lab.x = floor(lab.x * levels + 0.5 + pix_bayer(cell) * dither) / levels;
	float cs = levels * 9.0;       // colour in much finer steps: coarse ones flip greys between green and pink
	lab.yz = floor(lab.yz * cs + 0.5) / cs;
	return pix_from_lab(lab);
}
vec3 pix_cell(sampler2D t, vec2 cell, vec2 cells, float lod, vec3 tint, float levels, float dither) {
	return pix_snap(textureLod(t, (cell + 0.5) / cells, lod).rgb * tint, cell, levels, dither);
}
// Picture t read as `cells` x `cells` big pixels. Their edges are sharp but smoothed over one screen
// pixel, so they don't crawl as the camera sways; far away it fades to the plain picture.
vec3 pix_read(sampler2D t, vec2 uv, vec2 cells, vec3 tint, float levels, float dither) {
	vec3 smooth_c = texture(t, uv).rgb * tint;
	if (pix_mode < 0.5) return smooth_c;
	cells = max(vec2(1.0), floor(cells / pix_size + 0.5));
	vec2 p = uv * cells - 0.5;
	vec2 fw = max(fwidth(uv * cells), vec2(1e-5));
	float far = smoothstep(0.7, 1.4, max(fw.x, fw.y));
	vec2 base = floor(p);
	vec2 f = clamp((p - base - 0.5) / fw + 0.5, 0.0, 1.0);
	float lod = max(0.0, log2(max(float(textureSize(t, 0).x) / cells.x, float(textureSize(t, 0).y) / cells.y)));
	vec3 a = pix_cell(t, base, cells, lod, tint, levels, dither);
	vec3 b = pix_cell(t, base + vec2(1.0, 0.0), cells, lod, tint, levels, dither);
	vec3 c = pix_cell(t, base + vec2(0.0, 1.0), cells, lod, tint, levels, dither);
	vec3 d = pix_cell(t, base + vec2(1.0), cells, lod, tint, levels, dither);
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), smooth_c, far);
}
