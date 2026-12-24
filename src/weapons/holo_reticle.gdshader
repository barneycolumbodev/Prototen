shader_type spatial;
// A holographic sight's reticle (the Hati, docs/design.md §4.20): a hologram
// focused at infinity. It's drawn by direction, not painted on the plate, so
// it stays on the target while the window moves round it, and goes out of the
// window when the gun isn't pointed there.
//
// The ring is the magazine: one segment a round, spent ones a ghost, gone in
// the order they were fired, clockwise from the top. The dot is the chamber.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"

uniform int rounds = 16;
uniform int capacity = 16;
uniform float chambered = 1.0;
uniform float amount = 0.0;
uniform float enemy = 0.0;
uniform float kick = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.055, 0.025, 1.0);
/// Rounds leave along the view's centre; a gun that sways doesn't change that.
/// 0 = the hologram follows the gun's axis, 1 = the view's.
uniform float steady : hint_range(0.0, 1.0) = 0.7;
// Degrees across the target.
uniform float ring_deg = 1.5;
uniform float line_deg = 0.085;
uniform float dot_deg = 0.13;

varying vec3 at;
varying flat vec3 bore;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bore = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
}

float band(float d, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - aa * 0.5, half_width + aa * 0.5, abs(d));
}

void fragment() {
	vec3 aim = normalize(mix(bore, vec3(0.0, 0.0, -1.0), steady));
	vec3 right = normalize(cross(aim, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, aim);
	vec3 dir = normalize(at);
	float ahead = max(dot(dir, aim), 0.001);
	vec2 p = vec2(dot(dir, right), dot(dir, up)) / ahead * 57.2958;
	float r = length(p);
	float aa = max(fwidth(r), 0.001);

	// It opens with the shot and closes on a man.
	float ring = ring_deg * (1.0 + 0.16 * kick * kick - 0.14 * enemy) * mix(1.5, 1.0, amount);
	float turn = fract(atan(p.x, p.y) / TAU + 1.0) * float(capacity);
	float seg = floor(turn);
	float gap = 0.5 - abs(fract(turn) - 0.5);      // 0 at a joint
	float joint = smoothstep(0.10, 0.10 + aa * float(capacity) / (TAU * ring), gap);
	float spent = step(seg + 0.5, float(capacity - rounds));
	float light = band(r - ring, max(line_deg, aa * 0.75), aa) * joint * mix(1.0, 0.14, spent);

	// Four stadia outside it, and two hold-over dots under the centre.
	vec2 q = abs(p);
	float tick = max(band(q.x, line_deg * 0.6, aa) * step(q.x, q.y), band(q.y, line_deg * 0.6, aa) * step(q.y, q.x));
	tick *= step(ring + 0.16, r) * step(r, ring + 0.46);
	light += tick * 0.8;
	for (int i = 1; i <= 2; i++) {
		light += 0.7 * (1.0 - smoothstep(0.035, 0.035 + aa, length(p + vec2(0.0, 0.42 * float(i)))));
	}
	// The dot: solid with a round chambered, a hollow pip without.
	float big = max(dot_deg, aa * 1.1);
	float core = 1.0 - smoothstep(big - aa * 0.5, big + aa * 0.5, r);
	light += mix(band(r - big, aa * 0.6, aa) * 0.7, core * 1.5, chambered);

	// Drawn over the target, not added to it: it has to read on a white wall.
	// Round it, a breath of the laser's light in the plate.
	float haze = 0.012 * exp(-r * r * 0.35);
	float hot = core * chambered;
	ALBEDO = tint.rgb * (1.2 + 0.5 * enemy) + vec3(0.9, 0.42, 0.30) * hot;
	ALPHA = clamp(light + haze, 0.0, 1.0) * smoothstep(0.05, 0.6, amount);
}
