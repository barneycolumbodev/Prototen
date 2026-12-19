shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The perimeter always stays on the damage boundary. A second ring counts
// down to impact. Phase is driven by physics time, including during RX-9.
uniform float phase : hint_range(0.0, 1.0);
uniform float launched : hint_range(0.0, 1.0);

float band(float d, float width, float aa) {
	return 1.0 - smoothstep(width, width + aa, abs(d));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float aa = min(0.024, fwidth(r));
	float angle = atan(p.y, p.x + 0.00001);
	float ticks = step(0.25, fract(angle * 7.63944)); // 48 divisions
	float major = step(0.32, fract(angle * 1.90986));
	float pulse = 0.5 + 0.5 * cos(phase * (13.0 + 13.0 * phase));
	float boundary = band(r - 0.983, 0.010, aa) + band(r - 0.946, 0.017, aa) * ticks;
	float reticle = band(r - 0.141, 0.01, aa) * major;
	vec2 q = vec2(max(abs(p.x), abs(p.y)), min(abs(p.x), abs(p.y)));
	reticle += band(q.y, 0.006, aa) * step(0.06, q.x) * step(q.x, 0.235);
	// Four chevrons converge on the point being painted.
	float arrow = q.x - q.y - (0.26 + 0.14 * (1.0 - phase));
	reticle += band(arrow, 0.016, aa) * step(q.y, 0.082);
	float sweep = band(r - (0.89 - phase * 0.87), 0.012, aa) * major;
	float line = clamp(boundary + reticle + sweep, 0.0, 1.0);
	float wash = (0.065 + 0.08 * pulse + 0.12 * phase) * (1.0 - smoothstep(0.92, 1.0, r));
	vec3 hot = mix(vec3(1.65, 0.10, 0.005), vec3(2.1, 0.009, 0.003), launched);
	ALBEDO = mix(vec3(0.95, 0.002, 0.0), hot, line) + vec3(1.0, 0.43, 0.13) * sweep * phase;
	ALPHA = clamp(line * (0.74 + 0.26 * pulse) + wash, 0.0, 1.0);
}
