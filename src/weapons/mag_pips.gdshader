shader_type spatial;
// The Hati's sight (raw_assets/weapons/hati/build.py, lamp()): four pips
// across its back plate, 6.9 mm apart, one for each quarter of the magazine.
render_mode unshaded;
#include "res://src/player/first_person.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0, 0.13, 0.05, 1.0);
uniform int lit = 4;
varying flat float pip;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	pip = round((VERTEX.z + 0.01035) / 0.0069);
}

void fragment() {
	ALBEDO = vec3(0.016, 0.006, 0.005) + tint.rgb * (pip < float(lit) - 0.5 ? 0.85 : 0.0);
}
