shader_type canvas_item;
render_mode unshaded, blend_disabled;

// One read per pixel. A rolling line clock and horizontal sync errors are
// applied to the sampling address. The projected aim point stays fixed.
uniform sampler2D feed : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec4 signal_state; // age, shock, recent damage, link remaining [0..1]

void fragment() {
	float age = signal_state.x;
	float kick = signal_state.y;
	float damage = signal_state.z;
	float loss = 1.0 - smoothstep(0.0, 0.10, signal_state.w);
	float startup = 1.0 - smoothstep(0.03, 0.42, age);
	vec2 p = 2.0 * SCREEN_UV - 1.0;
	vec2 edge = abs(p);
	float line = floor(FRAGCOORD.y);
	float clock = floor(age * 24.0);
	float row = fract(52.982 * fract(0.005837 * floor(line * 0.33) + clock * 0.0061));
	float sync = max(0.44 * kick, max(startup, damage)) + loss * 0.25;
	vec2 uv = SCREEN_UV;
	uv.x += (row - 0.92) * step(0.84, row) * sync * edge.y * SCREEN_PIXEL_SIZE.x * 155.0;
	vec3 src = texture(feed, uv).rgb;

	// Cold iron in shadow, silver highlights. Give dark rooms enough gain
	// without washing out the sky or losing the shapes of the weapons.
	float luma = dot(src, vec3(0.275, 0.595, 0.130));
	float gain = 0.46 * sqrt(luma) + 0.54 * luma;
	vec3 ir = mix(vec3(0.008, 0.012, 0.021), vec3(0.54, 0.636, 0.66), gain);
	ir += vec3(0.11, 0.075, 0.038) * smoothstep(0.60, 1.0, luma);

	// The personnel band is encoded by the existing body materials. It
	// inherits occlusion, fog, animation and actual limb damage.
	float band = min(src.r, src.b) - src.g;
	float response = smoothstep(0.060, 0.24, band) * smoothstep(0.25, 0.59, src.r);
	float heat = clamp((src.r + src.b - 0.97) * 1.04, 0.0, 1.0);
	vec3 hot = mix(vec3(0.98, 0.135, 0.035), vec3(1.0, 0.75, 0.28), heat);
	hot += vec3(0.0, 0.23, 0.65) * smoothstep(0.56, 1.0, heat);
	ir = mix(ir, hot, response);

	// Separate the saturated cyan of an ion wake from the warm personnel
	// band. The existing world pass still handles depth, smoke and cover.
	float ion = min(src.g, src.b);
	float arc = smoothstep(0.16, 0.40, ion - src.r) * smoothstep(0.54, 0.88, ion);
	ir = mix(ir, vec3(0.03 + src.r * 1.78, 0.83 + src.r * 0.38, 1.0), arc);

	float roll = fract(SCREEN_UV.y - age * 0.28);
	float grain = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.005837)) + clock * 0.009));
	ir *= 1.0 - 0.048 * step(0.66, fract(line / 3.0));
	ir += (grain - 0.5) * (0.029 + 0.17 * sync) + 0.019 * smoothstep(0.91, 1.0, roll);
	ir += vec3(0.095, 0.07, 0.042) * kick * kick;
	ir *= 1.0 - 0.35 * startup;

	// Recessed viewer with a cropped aperture. The two dark rails keep
	// controls and instrument ticks readable even against a white sky.
	float shade = smoothstep(0.48, 1.80, dot(p, p));
	float rails = smoothstep(0.70, 0.99, edge.y);
	ir *= 1.0 - 0.45 * shade;
	ir *= 1.0 - 0.79 * rails;
	ir += vec3(0.53, 0.082, 0.017) * damage * shade;
	float corner = edge.x + 0.62 * edge.y;
	ir *= 1.0 - smoothstep(1.555, 1.56, corner);
	COLOR = vec4(ir, 1.0);
}
