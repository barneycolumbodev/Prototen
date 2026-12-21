shader_type spatial;
// Small pools of light scattered by damp air around fixtures. Depth-tested
// at the lamp, so a passing enemy, awning, or wall occludes them. One batch
// per map, no screen copy, independent of optional full-screen bloom.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec3 light_rgb;

void vertex() {
	vec3 centre = MODELVIEW_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float d = length(centre);
	// Ease out when approaching a fixture to bound screen coverage.
	float close = smoothstep(size * 0.62, size * 1.5, d);
	float vis = close * (1.0 - smoothstep(35.0, 74.0, d));
	light_rgb = INSTANCE_CUSTOM.rgb * (INSTANCE_CUSTOM.a * vis);
	vec2 corner = VERTEX.xy * size * step(0.001, vis);
	POSITION = PROJECTION_MATRIX * vec4(centre + vec3(corner, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p,p);
	float falloff = max(1.0 - r2, 0.0);
	ALBEDO = light_rgb;
	ALPHA = falloff * falloff / (1.0 + 12.0 * r2);
}
