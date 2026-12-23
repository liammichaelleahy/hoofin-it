// The sky over the shop's street: a painted picture (blender/shop_set) wrapped round twice, in big sharp pixels
shader_type sky;
uniform sampler2D pic : source_color, filter_nearest, repeat_enable;
void sky() {
	float across = atan(EYEDIR.x, EYEDIR.z) / TAU * 2.0;
	float up = asin(clamp(EYEDIR.y, -1.0, 1.0)) / radians(45.0);
	COLOR = textureLod(pic, vec2(across, 1.0 - clamp(up, 0.004, 0.996)), 0.0).rgb;
}
