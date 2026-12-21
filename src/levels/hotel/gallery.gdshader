shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

// The shared hotel atlas is layer 24 in assets/env/hotel/materials.json.
uniform sampler2DArray art : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec3 pigment = COLOR.rgb;
	if (pigment.g > 0.9) {
		pigment = texture(art, vec3(UV, 24.0)).rgb;
	}
	float spot = 1.0 - smoothstep(0.0, 0.83, length(UV2 - vec2(0.5, 0.13)));
	ALBEDO = pigment * vec3(1.0, 0.875, 0.72) * (0.38 + 0.77 * spot);
}
