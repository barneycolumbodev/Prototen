shader_type spatial;
// Hunter-Killer armour: the robots' own maps, or their weapons' vertex colours,
// lit like the men by the place they stand in (character_light.gdshaderinc).
// Plain PBR metal has nothing to reflect away from a lamp and went black.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D emit_tex : source_color, hint_default_black, filter_linear_mipmap;
uniform float metal_factor = 1.0;
uniform float rough_factor = 1.0;
// 1: the finish is in the vertex colours (rail cannon, saw, hammer, lift frame)
uniform float vertex_paint = 0.0;
// Emission strength; 0 = powered down.
uniform float glow = 0.0;
uniform vec3 rim_color : source_color = vec3(0.62, 0.72, 0.85);
uniform float rim_strength = 0.8;
uniform float rim_alive : hint_range(0.0, 1.0) = 1.0;
uniform float fill_light = 0.5;
#include "res://src/ai/character_light.gdshaderinc"

varying vec3 v_place;

void vertex() {
	// Metal shows what it reflects, so it takes the light from over there.
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 seen = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
	v_place = place_light(normalize(mix(wn, reflect(seen, wn), 0.55 * metal_factor)));
}

void fragment() {
	vec3 col = texture(base_tex, UV).rgb * mix(vec3(1.0), COLOR.rgb, vertex_paint);
	vec3 orm = texture(orm_tex, UV).rgb;
	float metal = orm.b * metal_factor;
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = orm.g * rough_factor;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	AO = orm.r;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = character_light(col, NORMAL, v_place, facing, length(VERTEX), orm.r)
			+ texture(emit_tex, UV).rgb * glow;
}
