shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add;

void fragment() {
	float band = fract(UV.y * 38.0 - TIME * 5.0);
	float pulse = 0.7 + 0.3 * sin(TIME * 23.0 + floor(UV.y * 29.0));
	ALBEDO = vec3(1.0, 0.39, 0.12);
	ALPHA = (0.11 + step(0.76, band) * 0.47) * pulse * sin(3.14159 * UV.y);
}
