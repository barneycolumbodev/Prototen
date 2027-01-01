shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"

// Ten lamps in the top of the HK-09's breech, just under the sight: the blades
// left in the rack, by fours (docs/design.md §8.8j). Cold while there are
// plenty, hot for the last two. Both colours are ones the scanner lets through.
uniform float blades : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	Z_CLIP_SCALE = held_depth;
}

void fragment() {
	float x = (1.0 - UV.x) * 10.0;
	float cell = floor(x);
	vec2 q = abs(vec2(fract(x), UV.y) - 0.5);
	float bar = step(q.x, 0.34) * step(q.y, 0.42);
	float lit = step(cell + 0.05, blades * 10.0);
	vec3 on = blades < 0.21 ? vec3(0.95, 0.08, 0.42) : vec3(0.0, 1.2, 1.4);
	ALBEDO = mix(vec3(0.02), mix(vec3(0.05, 0.07, 0.08), on, lit), bar);
	ALPHA = mix(0.6, 1.0, bar);
}
