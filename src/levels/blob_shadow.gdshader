shader_type spatial;
// Broad penumbra with a darker contact, keeping the floor texture visible.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform float strength = 0.6;

void fragment() {
	vec2 p = 2.0 * UV - 1.0;
	float d = dot(p, p);
	float penumbra = max(0.0, 1.0 - d);
	float contact = 1.0 - smoothstep(0.01, 0.27, d);
	ALBEDO = vec3(0.002, 0.003, 0.006);
	ALPHA = strength * (0.56 * penumbra * penumbra + 0.44 * contact);
}
