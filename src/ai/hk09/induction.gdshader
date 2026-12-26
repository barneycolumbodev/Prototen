shader_type spatial;

// Six insulated windows on each rail fill in firing order, then the muzzle.
#include "res://src/player/first_person.gdshaderinc"
uniform float charge : hint_range(0.0, 1.0);
varying float stage;

void vertex() {
	stage = VERTEX.z > 0.68 ? 0.58 : clamp((VERTEX.z - 0.34) / 0.34, 0.0, 0.92);
	Z_CLIP_SCALE = held_depth;
}

void fragment() {
	float heat = smoothstep(stage, stage + 0.09, charge);
	ALBEDO = vec3(0.04, 0.015, 0.006);
	EMISSION = mix(vec3(1.0, 0.095, 0.005), vec3(1.0, 0.65, 0.23), charge * charge) * heat * (1.5 + 6.0 * charge);
}
