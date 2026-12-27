shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"

// A three-pin sight projected on the inside of the Ironstave's glass.
// Work in view-space slopes so the fibre tips stay on the shot line as
// the frame cants or sways. The lens mesh itself clips the projection.
uniform vec2 aim;
uniform vec2 middle;
uniform vec2 bottom;
uniform vec4 bead : source_color;
// 0..1 back on the string: the top pin's fibre lights up with it.
uniform float draw;
uniform float set_amount;

void vertex() {
	Z_CLIP_SCALE = held_depth;
}

void fragment() {
	// Milliradians around the aiming pin, Y up.
	vec2 p = 1000.0 * (VERTEX.xy / -VERTEX.z - aim);
	float aa = max(fwidth(p.y) * 0.55, 0.35);
	vec3 ink = vec3(0.004, 0.008, 0.009);
	vec3 col = ink;
	float alpha = 0.0;
	// Pins only. A ring round them reads as a crosshair (owner, 2026-12-27).
	for (int i = 0; i < 3; i++) {
		vec2 offset = i == 0 ? vec2(0.0) : 1000.0 * (i == 1 ? middle : bottom);
		// No second bead over the first when looking straight up or down.
		if (i != 0 && length(offset) < 5.0) {
			continue;
		}
		vec2 q = p - offset;
		float tip = length(q);
		float radius = i == 0 ? 2.0 + set_amount * 0.45 : 1.65;
		float stem = max(abs(q.y) - 0.85, -q.x);
		float shell = min(tip - radius - 1.35, stem - 0.6);
		float coverage = 1.0 - smoothstep(-aa, aa, shell);
		vec3 fibre = i == 0 ? bead.rgb : (i == 1 ? vec3(1.0, 0.47, 0.045) : vec3(0.18, 0.66, 1.0));
		float thread = (1.0 - smoothstep(0.35-aa, 0.35+aa, abs(q.y))) * smoothstep(4.0, 8.0, q.x);
		float lit = (1.0 - smoothstep(radius-aa, radius+aa, tip)) + thread * (i == 0 ? mix(0.25, 0.9, draw) : 0.40);
		col = mix(col, mix(ink, fibre, lit), coverage);
		alpha = max(alpha, coverage);
	}
	ALBEDO = col;
	ALPHA = alpha;
}
