shader_type spatial;
// Moths at a lamp (Wildlife, docs/design.md §7.4). All of the motion is in here:
// each one circles its lamp on its own three beats and flutters.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
varying vec3 lit;
varying float near;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;  // two phases, how wide, how bright
	float t = TIME * (1.7 + own.x) + own.y * 40.0;
	vec3 at = vec3(sin(t * 1.9) + 0.4 * sin(t * 5.3), 0.6 * sin(t * 2.7 + own.x * 9.0) + 0.3 * sin(t * 7.1),
			cos(t * 1.6) + 0.4 * cos(t * 4.7)) * own.z;
	vec3 view = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	near = 1.0 - smoothstep(12.0, 20.0, -view.z);
	float beat = 0.35 + 0.65 * abs(sin(TIME * 34.0 + own.y * 30.0));
	float roll = t * 2.3;
	vec2 c = VERTEX.xy * vec2(beat, 1.0) * step(0.01, near);
	c = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll))) * c;
	POSITION = PROJECTION_MATRIX * vec4(view + vec3(c, 0.0), 1.0);
	// Brightest close in.
	lit = vec3(0.95, 0.86, 0.7) * own.w * (1.0 - 0.5 * clamp(length(at) / (own.z * 2.0), 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Two wings.
	float wings = 1.0 - smoothstep(0.6, 1.0, length(vec2(abs(p.x) - 0.45, p.y + 0.3 * abs(p.x)) * vec2(1.9, 1.3)));
	ALBEDO = lit;
	ALPHA = wings * near * 0.85;
}
