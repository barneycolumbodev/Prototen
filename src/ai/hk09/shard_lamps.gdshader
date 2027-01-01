shader_type spatial;

// The HK-09's shard gun (docs/design.md §8.8h). Five windows a side light from
// the breech out as the coils fill; the five panes under the sight are the
// blades left in the rack. Measured in metres from the elbow:
// hunter_killer_baseline/arms.py, lamps().
#include "res://src/player/first_person.gdshaderinc"
uniform float charge : hint_range(0.0, 1.0);
uniform float blades : hint_range(0.0, 1.0) = 1.0;
varying flat float stage;
varying flat float pane;

void vertex() {
	pane = step(VERTEX.z, 0.15);
	stage = mix(round((VERTEX.z - 0.232) / 0.057), round((0.090 - VERTEX.x) / 0.009), pane);
	Z_CLIP_SCALE = held_depth;
}

void fragment() {
	float heat = smoothstep(stage, stage + 0.6, charge * 5.0);
	float left = step(stage + 0.01, blades * 5.0);
	vec3 coil = mix(vec3(1.0, 0.095, 0.005), vec3(1.0, 0.65, 0.23), charge * charge) * heat * (1.5 + 6.0 * charge);
	vec3 count = blades < 0.21 ? vec3(1.0, 0.07, 0.02) : vec3(1.0, 0.55, 0.16);
	ALBEDO = vec3(0.04, 0.015, 0.006);
	ROUGHNESS = 0.4;
	EMISSION = mix(coil, count * left * 3.4, pane);
}
