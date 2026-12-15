shader_type spatial;
render_mode unshaded, cull_disabled;

// Match the triad rig's fill light so the painted tells survive dark rooms.
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float fill = 0.42 + 0.49 * max(0.0, dot(n, vec3(-0.34, 0.62, 0.70)));
	float edge = pow(1.0 - abs(dot(n, VIEW)), 3.0);
	// Brushed finish in object space. No additional textures or lights.
	vec3 cell = floor(local_point * vec3(120.0, 380.0, 150.0));
	vec3 seed = fract(cell * 0.1031);
	seed += dot(seed, seed.yzx + 33.33);
	float grain = fract((seed.x + seed.y) * seed.z);
	float sheen = smoothstep(0.09, 0.36, local_point.y);
	ALBEDO = COLOR.rgb * fill * (0.72 + 0.4 * grain + 0.22 * sheen)
		+ vec3(0.08, 0.12, 0.18) * (edge + 0.15 * grain);
}
