shader_type spatial;
// Fuel on a surface (FuelFx), one flat quad a pool: unlit it is a dark, wet,
// glistening splash; while it burns the middle glows under the flames; then it
// is a burnt patch that fades. INSTANCE_CUSTOM = (birth, seed, lit at, out at),
// game seconds. One MultiMesh for all of them.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float now = 0.0;
uniform float char_time = 26.0;

varying flat vec4 v_c;

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_c = INSTANCE_CUSTOM;
	if (now > v_c.a + char_time) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = vnoise(p * 2.6 + v_c.g * 31.0) * 0.6 + vnoise(p * 7.0 + v_c.g * 13.0) * 0.4;
	float r = length(p);
	float grow = 0.55 + 0.45 * smoothstep(0.0, 0.5, now - v_c.r);
	float edge = r / grow + (n - 0.5) * 0.85;
	float shape = smoothstep(0.86, 0.74, edge);
	float lit = step(v_c.b, now);
	float burn = lit * (1.0 - smoothstep(v_c.a - 1.2, v_c.a + 0.6, now));
	float after = 1.0 - smoothstep(v_c.a + char_time * 0.6, v_c.a + char_time, now);
	// Wet: thick brown gel, see-through at its thin edge, the sky sliding over a
	// lumpy skin. The slope of the skin comes from the noise under it.
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec2 q = p * 3.4 + v_c.g * 23.0;
	float h0 = vnoise(q);
	vec2 slope = vec2(vnoise(q + vec2(0.12, 0.0)) - h0, vnoise(q + vec2(0.0, 0.12)) - h0) * 2.2;
	vec3 skin = normalize(vec3(-slope.x, 1.0, -slope.y));
	float up_facing = clamp(abs(v.y), 0.0, 1.0);
	float fres = 0.015 + 0.22 * pow(1.0 - up_facing, 5.0);
	float spark = pow(max(dot(reflect(-v, skin), normalize(vec3(0.35, 0.8, -0.45))), 0.0), 60.0);
	float thick = smoothstep(0.86, 0.45, edge);
	vec3 wet = mix(vec3(0.034, 0.019, 0.007), vec3(0.011, 0.007, 0.003), thick);
	wet += vec3(0.42, 0.45, 0.48) * fres * smoothstep(-0.25, 0.35, slope.x + slope.y) + vec3(0.8, 0.74, 0.62) * spark * 0.7;
	float soot = smoothstep(1.05, 0.35, edge);
	vec3 burnt = vec3(0.010, 0.009, 0.008);
	float ember = smoothstep(0.45, 0.8, vnoise(p * 6.0 + vec2(now * 0.35, v_c.g * 9.0))) * smoothstep(0.8, 0.2, edge);
	burnt += vec3(1.5, 0.34, 0.04) * ember * burn;
	ALBEDO = mix(wet, burnt, lit);
	ALPHA = mix(shape * mix(0.45, 0.86, thick), soot * 0.86, lit) * after;
}
