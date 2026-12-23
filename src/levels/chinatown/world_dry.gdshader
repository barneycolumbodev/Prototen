shader_type spatial;
// Static indoor world geometry (Hotel): same texture-array and baked lightmap
// pipeline as world.gdshader, without rain wetness, puddle noise, ripples or
// world-space derivatives.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray orm_arr : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D lightmap : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float lm_max = 8.0;
uniform float lm_gain = 1.0;
uniform float emission_gain = 1.0;
#include "res://src/levels/chinatown/bounce.gdshaderinc"
#include "res://src/levels/lamps_out.gdshaderinc"
// 0 = normal, 1 = albedo only, 2 = lightmap only, 3 = UV (debug captures)
uniform int debug_view = 0;

varying flat float v_layer;
varying float v_emit;
varying float wing_x;
const float DAMASK = 14.0; // assets/env/hotel/materials.json
const float CARPET = 22.0;

void vertex() {
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_emit = still_lit(CUSTOM0.x, at);
	wing_x = at.x;
}

void fragment() {
	vec3 uvw = vec3(UV, v_layer);
	vec4 a = texture(albedo_arr, uvw);
	vec3 orm = texture(orm_arr, uvw).rgb;
	vec3 nm = texture(normal_arr, uvw).rgb;
	vec3 alb = a.rgb * COLOR.rgb * 2.0;
	// Distinguish the matching wings, retaining the damask gold thread.
	if (v_layer == DAMASK || v_layer == CARPET) {
		float silk = smoothstep(0.015, 0.13, alb.r - 1.8 * alb.g);
		vec3 burgundy = alb * vec3(0.65, 0.82, 0.93) + vec3(0.018, 0.006, 0.012);
		vec3 jade = vec3(0.035, 0.26, 0.23) * alb.r + alb.g * 0.4;
		alb = mix(alb, mix(burgundy, jade, step(20.0, wing_x)), silk);
	}

	vec3 lm = texture(lightmap, UV2).rgb;
	lm = lm * lm * lm_max * lm_gain;
	// Roll off the marble highlights before tonemapping the whole scene.
	lm = bounced_light(lm) / (1.0 + 0.073 * max(lm.r - 1.0, 0.0));
	float micro_ao = mix(1.0, orm.r, 0.85);

	ALBEDO = alb;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = nm;
	SPECULAR = 0.5;
	// Retain grain in very dark lacquer and marble on the unlit side.
	vec3 floor_light = 0.012 * alb / (alb + 0.019);
	EMISSION = (alb * lm + floor_light) * micro_ao + alb * a.a * v_emit * emission_gain;
	if (debug_view == 1) {
		EMISSION = alb;
	} else if (debug_view == 3) {
		EMISSION = vec3(fract(UV), 0.0);
		ALBEDO = vec3(0.0);
	} else if (debug_view == 2) {
		EMISSION = lm * 0.5;
		ALBEDO = vec3(0.0);
	}
}
