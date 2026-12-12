shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float power = 0.0;
uniform float rise = 0.0;
uniform float impact = 0.0;
uniform vec2 contact;
uniform float advancing = 0.0;
void fragment() {
	vec2 meters = (UV - 0.5) * vec2(2.8, 2.0);
	vec2 p = meters * 7.0;
	p.x += floor(p.y) * 0.5;
	vec2 cell = abs(fract(p) - 0.5);
	float grid = smoothstep(0.46, 0.5, max(cell.x, cell.y));
	float rim = smoothstep(0.88, 1.0, max(abs(meters.x) / 1.4, abs(meters.y)));
	float scan = 1.0 - smoothstep(0.0, 0.065, abs(fract(UV.y + TIME * 0.47) - 0.5));
	float ripple = 1.0 - smoothstep(0.0, 0.11, abs(length(meters - contact) - 1.2 * (1.0 - impact)));
	float front = rise - (1.0 - UV.y);
	vec3 tint = mix(vec3(0.025, 0.97, 0.57), vec3(1.0, 0.13, 0.085), max(power, advancing));
	ALBEDO = tint * (0.03 + 0.09 * grid + 0.06 * scan + 0.28 * rim + 0.6 * impact * ripple +
		0.55 * (1.0 - smoothstep(0.0, 0.04, abs(front)))) * step(0.0, front);
	ALPHA = 1.0;
}
