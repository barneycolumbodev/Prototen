shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"

// Coated windows on the open reflex sights. Derive the clear aperture
// from the imported lens bounds. Keep a clear centre even on a two-pane
// optic and concentrate the colour in the off-axis reflection.
uniform vec4 aperture;
varying vec2 pane;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	pane = (VERTEX.zy - aperture.xy) * aperture.zw;
}

void fragment() {
	vec2 tilt = (VIEW - NORMAL).xy;
	vec2 q = abs(pane);
	float r = length(max(q - vec2(0.57), vec2(0.0))) + min(0.0, max(q.x, q.y) - 0.57);
	float border = smoothstep(0.21, 0.48, r);
	float flare = smoothstep(0.24, 0.40, pane.y - pane.x * 0.48 + tilt.y * 2.0);
	float side = smoothstep(0.02, 0.38, length(tilt));
	ALBEDO = mix(vec3(0.020, 0.077, 0.091), vec3(0.123, 0.275, 0.369), flare);
	ALBEDO += vec3(0.093, 0.105, 0.094) * border;
	ALPHA = 0.029 + border * 0.113 + side * (0.029 + 0.092 * flare);
}
