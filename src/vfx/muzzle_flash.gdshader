shader_type spatial;
// Hot core, separated tongues of unburnt propellant and a short amber tail.
// Normal depth testing keeps flashes behind cover.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://src/player/first_person.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.42);
uniform float phase = 0.0;
uniform float seed = 0.0;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	// Burn out from the muzzle as the plume expands, in game time.
	VERTEX.x += phase * 0.044;
	VERTEX.yz *= 0.85 + 0.34 * phase;
	if (UV.x > 3.5) {
		// The halo faces the eye: its corners are laid out across the view.
		mat3 view = mat3(MODELVIEW_MATRIX);
		VERTEX = vec3(VERTEX.x, 0.0, 0.0) + (VERTEX.y * vec3(view[0][0], view[1][0], view[2][0])
				+ VERTEX.z * vec3(view[0][1], view[1][1], view[2][1])) / length(view[0]);
	}
}

void fragment() {
	float heat = 0.0;
	float haze;
	if (UV.x > 3.5) {
		vec2 p = UV * 2.0 - vec2(9.0, 1.0);
		float r2 = dot(p, p);
		haze = max(0.0, 1.0 - r2) * inversesqrt(1.0 + 10.0 * r2) * 1.3;
	} else if (UV.x > 1.5) {
		vec2 p = UV * 2.0 - vec2(5.0, 1.0);
		float r = length(p);
		float radial = atan(p.y, p.x + 0.0001);
		float lobes = sin(5.0 * radial + seed) * 0.12 + sin(9.0 * radial + phase * 2.1) * 0.075;
		heat = 1.0 - smoothstep(0.06, 0.39 + lobes, r);
		haze = max(0.0, 1.0 - r);
	} else {
		float x = UV.x;
		float y = UV.y * 2.0 - 1.0;
		float wave = sin(20.0 * x + 3.0 * y + seed - phase * 4.0);
		float spread = (0.27 + 0.47 * x + 0.1 * wave) * (1.0 - x * x);
		float r = abs(y - wave * 0.09 * x);
		heat = (1.0 - smoothstep(0.0, max(spread, 0.001), r)) * (1.0 - x);
		haze = max(0.0, 1.0 - r * 1.4 - x * x);
	}
	float burn = (1.0 - phase) * (1.0 - 0.68 * phase);
	vec3 hot = mix(tint, vec3(1.0, 0.89, 0.62), heat * burn);
	ALBEDO = hot * heat * heat * 4.4 + tint * haze * haze * 0.33;
	ALPHA = burn;
}
