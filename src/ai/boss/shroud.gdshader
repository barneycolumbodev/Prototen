shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

// The edges and broken scan rows stay readable against both sky and alley.
uniform float shimmer = 0.15;
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float band = fract(VERTEX.y * 5.0 + TIME * 1.6);
	float noise = fract(sin(dot(floor(FRAGCOORD.xy / 3.0) + floor(TIME * 13.0), vec2(12.989, 78.233))) * 43758.5);
	float scan = step(0.86, band) * noise;
	ALBEDO = mix(vec3(0.012, 0.052, 0.068), vec3(0.35, 1.0, 0.93), rim + scan);
	ALPHA = clamp((0.09 + rim + scan) * shimmer, 0.0, 0.85);
}
