shader_type spatial;
// Two rows of harbour buildings. Use a custom haze term beyond the
// extinction distance of street-level fog, and fade fine detail by footprint.
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float mist = smoothstep(255.0, 475.0, wpos.z);
	vec3 c = mix(vec3(0.009, 0.017, 0.032), vec3(0.065, 0.071, 0.099), mist);
	c += vec3(0.046, 0.027, 0.015) * (1.0 - smoothstep(-2.0, 34.0, wpos.y));
	vec2 grid = vec2((wpos.x + wpos.z) * 0.31, wpos.y * 0.29);
	vec2 cell = floor(grid);
	vec2 width = clamp(fwidth(grid) * 0.5, vec2(0.01), vec2(0.45));
	vec2 pane = 1.0 - smoothstep(vec2(0.28, 0.21) - width, vec2(0.28, 0.21) + width, abs(fract(grid) - 0.5));
	float lit = smoothstep(0.64, 0.77, hash(cell));
	vec3 lamp = mix(vec3(1.0, 0.63, 0.31), vec3(0.42, 0.73, 1.0), step(0.53, hash(floor(cell * 0.21))));
	c += lamp * (pane.x * pane.y * lit * (0.36 - mist * 0.25) * (1.0 - abs(wnrm.y)));
	ALBEDO = c;
}
