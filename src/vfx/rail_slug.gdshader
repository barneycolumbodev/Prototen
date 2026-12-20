shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

// A depth-tested corona around the tungsten core. Hold a minimum angular
// size at distance so the tip doesn't shrink to a subpixel down the sights.
void vertex() {
	vec3 p = MODELVIEW_MATRIX[3].xyz;
	float size = clamp(0.14 - p.z * 0.03, 0.14, 1.75);
	VERTEX = p + vec3(VERTEX.xy * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float shell = 1.0 - smoothstep(0.0, 0.065, abs(r - 0.59));
	float core = 1.0 - smoothstep(0.16, 0.52, r);
	float arc = max(0.0, 1.0 - abs(p.y) * 13.0) * (1.0 - abs(p.x));
	// Keep the blue-green band even in the centre. Neutral white gets
	// compressed to grey by the scanner's daylight gain.
	ALBEDO = vec3(0.26 * (core + 0.6 * arc), 1.65, 2.5);
	ALPHA = clamp(core + 0.6 * shell + arc + 1.4 * exp(-r * r * 4.0), 0.0, 1.0);
}
