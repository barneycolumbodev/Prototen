shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The switch closes on white. The receiver loses horizontal lock, rolls
// once and cuts to black for the scanner's first field. No screen copy.
uniform float phase;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float tick = floor(phase * 24.0);
	vec2 px = floor(UV * vec2(640.0, 360.0));
	float row = hash(vec2(px.y, tick));
	float n = hash(px + vec2(tick * 53.0, 0.0));
	float roll = fract(UV.y + phase * 1.32);
	float ripple = smoothstep(0.77, 0.99, roll);
	float level = (0.08 + 0.70*n*n + 0.24*row) * (0.75 + 0.30*mod(px.y, 2.0));
	level *= 0.65 + 0.58*ripple;
	level += step(0.965, row) * 0.32;
	vec3 snow = level * vec3(0.84, 0.96, 1.0);
	snow *= 1.0 - smoothstep(0.82, 1.0, phase);
	COLOR = vec4(mix(vec3(1.0), snow, smoothstep(0.09, 0.26, phase)), 1.0);
}
