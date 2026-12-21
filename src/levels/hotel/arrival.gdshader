shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

void fragment() {
	// Warm indicator behind a smoked lens, with a diffused halo.
	vec2 p = abs(UV * 2.0 - 1.0);
	float bulb = 1.0 - smoothstep(0.17, 0.26, length(max(p - vec2(0.15, 0.05), vec2(0.0))));
	float haze = max(1.0 - dot(p, p), 0.0);
	ALBEDO = mix(vec3(0.93, 0.09, 0.006), vec3(2.7, 0.72, 0.065), bulb);
	ALPHA = max(bulb, 0.73 * haze * haze);
}
