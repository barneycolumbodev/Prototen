shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float phase;

// A short split exposure at the edges. No screen copy, no blur at the sights.
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float a = atan(d.y, d.x + 0.0001) * 0.159155 + 0.5;
	float ray = fract(sin(floor(a * 258.0) * 74.73) * 2113.7);
	float w = smoothstep(0.36, 1.18, r);
	float band = abs(r - 0.28 - phase * 1.6 + 0.08 * ray);
	float rim = exp(-band * 14.0);
	float line = smoothstep(0.69, 1.0, ray) * smoothstep(0.26 + phase * 0.88, 1.15 + phase * 0.88, r);
	float split = smoothstep(-0.12, 0.12, d.x + d.y * 0.5);
	vec3 tone = mix(vec3(0.10, 0.83, 1.0), vec3(1.0, 0.45, 0.11), split);
	COLOR = vec4(tone * (w * 0.34 + rim * 0.54 + line) + rim * 0.19, pow(1.0 - phase, 1.75));
}
