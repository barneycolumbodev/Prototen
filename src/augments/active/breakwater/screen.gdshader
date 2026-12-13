shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float power = 0.0;
uniform float rise = 0.0;
uniform float impact = 0.0;
uniform vec2 contact;
uniform float advancing = 0.0;

void fragment() {
	vec2 m = (UV - 0.5) * vec2(2.8, 2.0);
	vec2 edge = vec2(1.4, 1.0) - abs(m);
	// Smoked laminate, fine horizontal filaments and registration marks.
	float trace = 1.0 - smoothstep(0.0, 0.12, abs(fract(m.y * 24.0) - 0.5));
	float frame = 1.0 - smoothstep(0.012, 0.022, min(edge.x, edge.y));
	float brackets = step(min(edge.x, edge.y), 0.047) * step(max(edge.x, edge.y), 0.19);
	float ticks = step(edge.x, 0.10) * step(fract(m.y * 8.0), 0.08);
	// Paired segmented charge gauges inside the rails.
	float gauge = step(abs(edge.x - 0.125), 0.012) * step(abs(m.y), 0.8);
	gauge *= step(fract((m.y + 0.8) * 7.5), 0.84);
	float lit = step(1.0 - power, UV.y * 1.25 - 0.125);
	float front = rise - (1.0 - UV.y);
	float wake = 1.0 - smoothstep(0.0, 0.035, abs(front));
	float ripple = 1.0 - smoothstep(0.0, 0.085, abs(length(m - contact) - (1.0 - impact)));
	float flash = impact * ripple + wake;
	float amber = max(gauge * lit, max(brackets, advancing * frame));
	float ink = max(frame * 0.55 + ticks, max(amber, gauge * 0.36));
	vec3 glass = mix(vec3(0.045, 0.073, 0.085), vec3(0.53, 0.61, 0.62), ink);
	ALBEDO = mix(glass, vec3(1.0, 0.46, 0.095), amber) + vec3(1.0, 0.85, 0.61) * flash;
	ALPHA = clamp(0.13 + 0.065 * trace + ink * 0.82 + flash * 0.68, 0.0, 1.0) * step(0.0, front);
}
