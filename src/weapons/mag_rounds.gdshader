shader_type spatial;
// The rounds in a clear magazine (the AUG's): one mesh, each round's UV.x is
// its slot from the top (0 = top) plus 0.25 on the brass case and 0.75 on the
// copper bullet (raw_assets/weapons/aug/build.py). Rounds in slots at or past
// `rounds` have been fired: their vertices collapse to nothing.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"

uniform float rounds = 30.0;
uniform vec3 brass : source_color = vec3(0.86, 0.66, 0.36);
uniform vec3 copper : source_color = vec3(0.78, 0.45, 0.30);
// The K-40's rounds are blades (splinter/build.py): dull sintered bodies, UV.y 0
// along the edges that were ground (glTF turns V over), darker the deeper they
// stand in the rack.
uniform bool blades = false;
uniform vec3 ground : source_color = vec3(0.72, 0.69, 0.65);
uniform vec2 rack_depth = vec2(0.043, 0.053);

varying float v_kind;
varying float v_open;
varying vec3 v_at;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	float slot = floor(UV.x);
	v_kind = fract(UV.x);
	v_at = VERTEX;
	v_open = blades ? smoothstep(rack_depth.x, rack_depth.y, VERTEX.y) * (0.86 + 0.14 * sin(slot * 7.3)) : 1.0;
	if (slot >= rounds) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float bullet = step(0.5, v_kind);
	ALBEDO = mix(brass, copper, bullet);
	METALLIC = 1.0;
	ROUGHNESS = mix(0.28, 0.34, bullet);
	if (blades) {
		// Stained by the furnace, no two alike, and ground by hand
		float slot = floor(UV.x);
		float stain = 0.5 + 0.5 * sin(v_at.x * 610.0 + slot * 2.1) * sin(v_at.y * 830.0 + v_at.z * 540.0 + slot * 1.3);
		float line = 0.155 + 0.05 * sin(slot * 5.1 + v_at.x * 260.0);
		float edge = 1.0 - smoothstep(line, line + 0.05, UV.y);
		ALBEDO = mix(ALBEDO * mix(0.62, 1.15, stain), ground * mix(0.82, 1.0, stain), edge) * mix(0.25, 1.0, v_open);
		METALLIC = mix(0.5, 0.9, edge);
		ROUGHNESS = mix(0.56, 0.3, edge) - 0.12 * stain;
		AO = v_open;
		AO_LIGHT_AFFECT = 0.6;
	}
}
