shader_type spatial;
// The match flame at a flamethrower's nozzle (FuelHose): a small tongue while
// the igniter burns, a wide lick round the mouth while fuel pours through it.
// Held in the hands, so it uses the first-person depth.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://src/player/first_person.gdshaderinc"

uniform float now = 0.0;
uniform float strength = 0.0;
uniform sampler2D pool : hint_default_black, filter_linear_mipmap, repeat_disable;

varying flat vec4 v_cells;
varying flat float v_blend;

vec2 cell(float f) {
	return vec2(mod(f, 8.0), floor(f / 8.0)) / 8.0;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - origin);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	float s = mix(0.02, 0.085, strength);
	vec3 p = origin + right * VERTEX.x * s + vec3(0.0, 1.0, 0.0) * (VERTEX.y * 0.95 + 0.82) * s * mix(1.3, 1.0, strength);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	Z_CLIP_SCALE = held_depth;
	float f = mod(now * 34.0, 64.0);
	v_cells = vec4(cell(floor(f)), cell(mod(floor(f) + 1.0, 64.0)));
	v_blend = fract(f);
}

void fragment() {
	vec2 uv = clamp(UV, 0.004, 0.996) / 8.0;
	vec3 a = mix(texture(pool, uv + v_cells.xy).rgb, texture(pool, uv + v_cells.zw).rgb, v_blend);
	float h = a.r * 1.3;
	vec3 c = mix(vec3(0.9, 0.16, 0.015) * smoothstep(0.02, 0.35, h), vec3(1.7, 0.95, 0.3), smoothstep(0.35, 1.1, h));
	ALBEDO = c * (0.6 + 0.9 * h);
	ALPHA = clamp(a.g * 0.5, 0.0, 1.0);
}
