shader_type spatial;
// RC-6: six pairs of side windows and six panes below the sight share one
// mesh. K-40: four of each, the panes wider and numbered from the other side.
// The layouts in rail_carbine/build.py and splinter/build.py are in mm.
render_mode unshaded;
#include "res://src/player/first_person.gdshaderinc"
uniform vec4 tint : source_color;
uniform float energy;
uniform float charge;
uniform float stages = 6.0;
// The first pane's Z and the step to the next.
uniform vec2 panes = vec2(-0.0125, 0.005);

varying flat float stage;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	// +X toward the muzzle, +Z toward the shooter's right.
	stage = VERTEX.x > 0.1 ? round((VERTEX.x - 0.128) / 0.040)
		: round((VERTEX.z - panes.x) / panes.y);
}

void fragment() {
	float lit = smoothstep(stage, stage + 0.85, charge * stages);
	ALBEDO = vec3(0.012, 0.017, 0.018) + tint.rgb * energy * lit;
}
