shader_type canvas_item;
render_mode unshaded;

// A translucent eye box over the main camera. No scene texture or second viewport.
// xy = displacement in lens radii, z = raise, w = radius / viewport height.
uniform vec4 eye;

float band(float d, float r, float width) {
	return 1.0 - smoothstep(0.0, width, abs(d - r));
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float opened = smoothstep(0.46, 1.0, eye.z);
	float radius = eye.w * (0.52 + 0.48 * opened);
	p /= radius;
	// The rubber cup follows the gun. A second, offset exit pupil cuts
	// a crescent out of the image when the eye leaves the optical axis.
	vec2 lens = p - eye.xy;
	float d = length(lens);
	float pupil = length(p + eye.xy * 1.45);
	float rim = smoothstep(0.988, 1.004, d);
	float shade = smoothstep(0.68, 1.05, pupil);
	float falloff = smoothstep(0.49, 1.0, d);
	vec3 glass = vec3(0.056, 0.15, 0.175) * (1.0 - shade);
	float alpha = 0.036 + 0.17 * falloff + 0.74 * shade;
	// Darken the ocular as it replaces the mesh, then acquire the image.
	alpha = mix(1.0, alpha, opened);
	vec3 rubber = vec3(0.009, 0.012, 0.016);
	float highlight = clamp(0.36 - 0.48 * lens.y - 0.34 * lens.x, 0.0, 1.0);
	rubber += vec3(0.20, 0.24, 0.27) * highlight *
		(band(d, 1.025, 0.019) + 0.48 * band(d, 1.076, 0.012));
	rubber += vec3(0.14, 0.096, 0.055) * band(d, 1.052, 0.007);
	glass += vec3(0.08, 0.25, 0.28) * highlight * band(d, 0.976, 0.025);
	vec3 color = mix(glass, rubber, rim);
	float opacity = mix(alpha, 1.0 - 0.076 * smoothstep(1.09, 1.36, d), rim);
	COLOR = vec4(color, opacity * smoothstep(0.0, 0.49, eye.z));
}
