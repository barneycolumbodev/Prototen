shader_type spatial;
// Exhaust of a jet trooper's turbojet (docs/design.md §8.8f): a cone out of the
// nozzle, kerosene-yellow at the lip through orange to a ragged, smoky tip,
// with standing bands (shock diamonds) and flicker. Unlit and additive, no
// textures, one draw per engine. On Godot's CylinderMesh the side's UV.y runs
// 0 at the top (the nozzle) to 0.5 at the bottom (the lower half is for caps).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float thrust : hint_range(0.0, 1.5) = 1.0;
uniform float seed = 0.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float v = clamp(UV.y * 2.0, 0.0, 1.0);
	float t = TIME * 31.0 + seed * 17.0;
	float facing = abs(dot(NORMAL, VIEW));
	float soft = pow(facing, 1.6);
	float flick = 0.75 + 0.25 * noise1(t + v * 6.0) + 0.15 * sin(TIME * 63.0 + seed * 5.0);
	// Ragged tip: the visible length wanders with the flicker.
	float reach = mix(0.55, 1.0, noise1(t * 0.7)) * clamp(thrust, 0.0, 1.5);
	float body = smoothstep(reach, reach * 0.4, v) * smoothstep(0.0, 0.04, v);
	float bands = 0.82 + 0.18 * sin(v * 34.0 - TIME * 6.0);
	vec3 lip = vec3(1.0, 0.9, 0.62);
	vec3 mid = vec3(1.0, 0.46, 0.08);
	vec3 tip = vec3(0.55, 0.12, 0.03);
	vec3 col = mix(lip, mid, smoothstep(0.0, 0.35, v));
	col = mix(col, tip, smoothstep(0.35, 0.95, v));
	float a = body * soft * flick * bands;
	ALBEDO = col * a * (1.6 + 1.6 * clamp(thrust, 0.0, 1.5));
	ALPHA = clamp(a, 0.0, 1.0);
}
