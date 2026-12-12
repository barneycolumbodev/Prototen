shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float density;
varying float phase;
varying float opacity;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	phase = float(INSTANCE_ID) * 2.4;
	// Fade close billboards before they cross the eye or the forearm.
	opacity = density * smoothstep(0.45, 2.1, -MODELVIEW_MATRIX[3].z);
}

void fragment() {
	vec2 p = UV - 0.5;
	float a = sin(21.0 * p.x + 6.0 * p.y + TIME * 2.0 + phase);
	float b = sin(14.0 * p.y + 2.2 * a - TIME * 1.8 + phase);
	float billow = 0.69 + 0.13 * a + 0.18 * b;
	ALBEDO = mix(vec3(0.20, 0.29, 0.35), vec3(0.78, 0.87, 0.93), billow);
	ALPHA = opacity * billow * (1.0 - smoothstep(0.05, 0.5, length(p) + b * 0.03));
}
