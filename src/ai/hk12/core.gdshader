shader_type spatial;
render_mode cull_disabled;

// The hammer's capacitor bank. Idles cyan with a slow pulse, goes white-hot
// from the thrusters forward on a blow, goes dark with the power (heat < 0).
#include "res://src/player/first_person.gdshaderinc"
uniform float heat = 0.0;
varying float behind;

void vertex() {
	behind = clamp(0.5 - VERTEX.z * 2.0, 0.0, 1.0);
	Z_CLIP_SCALE = held_depth;
}

void fragment() {
	float live = step(0.0, heat);
	float h = max(heat, 0.0);
	float pulse = 0.82 + 0.18 * sin(TIME * 5.0 + UV.y * 9.0);
	vec3 cool = vec3(0.03, 0.55, 0.85);
	vec3 hot = vec3(0.62, 0.95, 1.0);
	ALBEDO = vec3(0.02, 0.05, 0.06);
	ROUGHNESS = 0.25;
	EMISSION = live * mix(cool * pulse * 1.7, hot * (4.0 + 5.0 * behind), h);
}
