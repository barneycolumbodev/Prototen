shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://src/player/first_person.gdshaderinc"

uniform float strength = 1.0;

// A thin, constant screen-space lip on the silhouette. The weapon's
// original depth hides back faces everywhere except along exposed edges.
void vertex() {
	Z_CLIP_SCALE = held_depth;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 normal = (MODELVIEW_NORMAL_MATRIX * NORMAL).xy;
	clip.xy += normal * 3.0 * clip.w / VIEWPORT_SIZE;
	POSITION = clip;
}

void fragment() {
	float edge = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = FRONT_FACING ? 0.28 * pow(edge, 7.0) : 1.0;
	ALBEDO = mix(vec3(0.42, 0.09, 1.0), vec3(1.0, 0.63, 1.45), rim * strength);
	ALPHA = rim * strength;
}
