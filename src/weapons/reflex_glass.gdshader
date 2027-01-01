shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "res://src/player/first_person.gdshaderinc"

// Coated windows on the open reflex sights. Derive the clear aperture
// from the imported lens bounds. Keep a clear centre even on a two-pane
// optic and concentrate the colour in the off-axis reflection.
uniform vec4 aperture;
uniform bool projected = false;
uniform bool triangle = false;
// The K-40's: three blades closing on a small dot from below, so nothing covers
// what's over it. They jump open with a shot (`kick`) and close on a man.
uniform bool shards = false;
uniform float kick = 0.0;
uniform float enemy = 0.0;
uniform float aim = 0.0;
uniform vec4 ink : source_color = vec4(1.0, 0.055, 0.025, 1.0);
varying vec2 pane;

// A blade with its point towards the dot: from `near` pixels out to `far`, widest at `belly`.
float shard(vec2 p, vec2 along, float near, float belly, float far, float wide) {
	float t = dot(p, along);
	float w = wide * min((t - near) / (belly - near), (far - t) / (far - belly));
	return max(abs(p.x * along.y - p.y * along.x) - w, max(near - t, t - far));
}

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
	if (projected) {
		// A distant aim point, clipped by the actual moving window. Units
		// are pixels at 720p, independent of lens distance and resolution.
		vec2 p = (SCREEN_UV - 0.5) * vec2(VIEWPORT_SIZE.x, -VIEWPORT_SIZE.y) * (720.0 / VIEWPORT_SIZE.y);
		float aa = max(720.0 / VIEWPORT_SIZE.y, 0.45);
		float rad = length(p);
		float d = rad - 2.65;
		if (triangle) {
			// Filled green point, centred on the shot. Six pixels wide at 720p.
			d = max(-p.y, 0.8660254 * abs(p.x) + 0.5 * p.y) - 1.74;
		}
		if (shards) {
			float open = 5.0 * kick * kick - 1.0 * enemy;
			float pair = shard(vec2(abs(p.x), p.y), vec2(0.8387, -0.5446), 5.4 + open, 12.0 + open, 18.5 + open, 2.15);
			float keel = shard(p, vec2(0.0, -1.0), 5.4 + open, 10.0 + open, 20.0 + open, 1.8);
			d = min(rad - 2.25, min(pair, keel));
		}
		float visible = smoothstep(0.5, 0.86, aim) * smoothstep(0.5, 0.84, dot(NORMAL, VIEW));
		float core = (1.0 - smoothstep(-0.5 * aa, 0.5 * aa, d)) * visible;
		float rim = triangle ? 0.15 : 0.38;
		float edge = (1.0 - smoothstep(rim, rim + aa, d)) * visible;
		float spill = 0.17 * exp(-(triangle ? 0.14 : 0.05) * dot(p, p)) * visible;
		// Seat the luminous mark against a thin dark keyline on sunlit walls.
		// Composite in the same pass as the glass, leaving clear air outside.
		float a = mix(ALPHA, 0.84, edge);
		vec3 light = ALBEDO * ALPHA * (1.0 - edge) + ink.rgb * spill;
		ALPHA = mix(min(a + spill, 1.0), 1.0, core);
		ALBEDO = mix(light, ink.rgb * 1.45, core) / max(ALPHA, 0.001);
	}
}
