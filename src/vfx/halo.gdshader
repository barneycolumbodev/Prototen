shader_type spatial;
// A tight halo round something that burns: plasma, white-hot coils (Halo in
// halo.gd). Faces the eye and is depth-tested at the thing's own surface, so
// cover hides it. No screen copy, no pass of its own.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "res://src/player/first_person.gdshaderinc"

/// Colour and strength.
instance uniform vec4 halo = vec4(1.0);

void vertex() {
	Z_CLIP_SCALE = held_depth;
	vec3 centre = MODELVIEW_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	// In front of the thing itself, along the line of sight.
	float nearer = 1.0 - min(0.2 * size / max(-centre.z, 0.05), 0.5);
	VERTEX = (centre + vec3(VERTEX.xy * size, 0.0)) * nearer;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	float edge = max(1.0 - r2, 0.0);
	ALBEDO = halo.rgb * halo.a;
	ALPHA = edge * edge / (1.0 + 14.0 * r2);
}
