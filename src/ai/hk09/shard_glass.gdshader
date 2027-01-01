shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"

// The pane between the blades of the HK-09's sight (docs/design.md §8.8j), for
// work across a room: a wide ring you put round somebody, open at the bottom,
// and a dot for when he's further off. Both stand on the aim point, at
// infinity, and the pane's own edge clips them. They're the saturated cyan that
// the scanner lets through (scanner.gdshader), so they lie cold over a hot man.
uniform vec2 half_size = vec2(0.03);
uniform float aim = 0.0;
varying vec2 pane;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	pane = VERTEX.xy / half_size;
}

float line(float d, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - 0.5 * aa, half_width + 0.5 * aa, abs(d));
}

void fragment() {
	vec2 q = abs(pane);
	float border = smoothstep(0.86, 1.0, max(q.x, q.y));
	float flare = smoothstep(0.55, 1.15, pane.y - pane.x * 0.4);
	// Pixels at 720p, whatever the resolution.
	vec2 p = (SCREEN_UV - 0.5) * vec2(VIEWPORT_SIZE.x, -VIEWPORT_SIZE.y) * (720.0 / VIEWPORT_SIZE.y);
	float aa = max(720.0 / VIEWPORT_SIZE.y, 0.5);
	float r = length(p);
	float gap = smoothstep(0.62, 0.72, -p.y / max(r, 0.001));
	float ring = line(r - 46.0, 1.25, aa) * (1.0 - gap);
	float ticks = (line(p.y, 1.1, aa) * step(39.0, abs(p.x)) + line(p.x, 1.1, aa) * step(39.0, p.y)) * step(r, 54.0);
	float dot_ = 1.0 - smoothstep(2.6 - 0.5 * aa, 2.6 + 0.5 * aa, r);
	float on = smoothstep(0.55, 0.9, aim);
	float mark = clamp(max(max(ring, ticks), dot_), 0.0, 1.0) * on;
	float dark = (1.0 - smoothstep(2.6, 4.4, r)) * on * 0.6;
	float a = 0.05 + 0.16 * border + 0.10 * flare;
	a = max(a, dark);
	ALPHA = mix(a, 1.0, mark);
	ALBEDO = mix(mix(vec3(0.05, 0.10, 0.12), vec3(0.20, 0.34, 0.40), flare) * (1.0 - dark), vec3(0.0, 1.35, 1.6), mark);
}
