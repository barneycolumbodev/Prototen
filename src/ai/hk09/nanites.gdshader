shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

// A front of flickering repair sites climbs from the springs to the optic.
uniform float progress;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec3 cell = floor(point * 90.0);
	float seed = fract(dot(fract(cell * vec3(0.133, 0.217, 0.317)), vec3(17.1, 13.7, 11.5)));
	float band = point.y - (progress * 2.7 - 0.35);
	float glow = 1.0 - smoothstep(0.0, 0.27, abs(band));
	float fleck = step(0.77, seed) * step(0.0, sin(seed * 78.0 + progress * 84.0));
	ALBEDO = vec3(0.22, 1.35, 1.8);
	ALPHA = glow * (0.12 + fleck * 0.86) + 0.24 * fleck * step(band, 0.0);
}
