shader_type spatial;
// RC-6. The six pairs of side windows and the six panes above the
// sight share one mesh. The layout in rail_carbine/build.py is in mm.
render_mode unshaded;
#include "res://src/player/first_person.gdshaderinc"
uniform vec4 tint : source_color;
uniform float energy;
uniform float charge;

varying flat float stage;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	// +X toward the muzzle, +Z toward the shooter's right.
	stage = VERTEX.x > 0.1 ? round((VERTEX.x - 0.128) / 0.040)
		: round((VERTEX.z + 0.0125) / 0.005);
}

void fragment() {
	float lit = smoothstep(stage, stage + 0.85, charge * 6.0);
	ALBEDO = vec3(0.012, 0.017, 0.018) + tint.rgb * energy * lit;
}
