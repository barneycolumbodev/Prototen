shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform float phase;
uniform bool reverse;

// Opposing wavefronts sweep up and down the displaced body. A broken
// trail of fine vertical filaments follows each bright leading edge.
void fragment() {
	float u = UV.x + (reverse ? -1.0 : 1.0) * phase * 0.26;
	float height = UV.y * 2.0;
	float split = height - 0.5 + 0.055 * sin(u * 12.566);
	float wave = abs(split) - 0.48 * (1.0 - pow(1.0 - phase, 3.0));
	float bar = fract(sin(floor(u * 96.0) * 47.1) * 1736.5);
	float dash = smoothstep(0.06, 0.11, fract(u * 8.0));
	float glow = exp(-abs(wave) * 26.0);
	float edge = (1.0 - smoothstep(0.004, 0.015, abs(wave))) * dash;
	float tail = smoothstep(-0.24 * bar - 0.01, 0.0, wave) * step(wave, 0.0);
	vec3 tone = (split > 0.0) != reverse ? vec3(1.0, 0.29, 0.036) : vec3(0.03, 0.82, 1.0);
	ALBEDO = tone * (0.63 * glow + edge + tail * bar * bar * 0.58) + edge * 0.52;
	ALPHA = 1.0 - smoothstep(0.32, 1.0, phase);
}
