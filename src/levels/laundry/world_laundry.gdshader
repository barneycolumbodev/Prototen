shader_type spatial;
// Wing Kee Laundry: world_dry.gdshader without the hotel's two wings, and with
// water on the floor where the generator says it is wet (round the machines).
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
varying flat float v_wet;

void vertex() {
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	v_emit = CUSTOM0.x > 0.0 ? still_lit(CUSTOM0.x, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) : 0.0;
	v_wet = CUSTOM0.y;
}

void fragment() {
	vec3 uvw = vec3(UV, v_layer);
	vec4 a = texture(albedo_arr, uvw);
	vec3 orm = texture(orm_arr, uvw).rgb;
	vec3 nm = texture(normal_arr, uvw).rgb;
	vec3 alb = a.rgb * COLOR.rgb * 2.0;
	float rough = orm.g;
	if (v_wet > 0.5) {
		// Water lies in the grout and in the dips of an old floor. Two slow
		// waves across the tiles stand in for the dips.
		float dip = sin(UV.x * 1.9 + 1.3 * sin(UV.y * 1.1)) * sin(UV.y * 2.3 + 0.9 * sin(UV.x * 0.7 + 1.0));
		float pool = smoothstep(0.05, 0.42, dip + (0.86 - orm.r) * 1.1);
		alb *= mix(0.78, 0.56, pool);
		rough = mix(rough * 0.62, 0.09, pool);
		nm = mix(nm, vec3(0.5, 0.5, 1.0), pool * 0.92);
	}

	vec3 lm = texture(lightmap, UV2).rgb;
	lm = lm * lm * lm_max * lm_gain;
	lm = bounced_light(lm) / (1.0 + 0.073 * max(lm.r - 1.0, 0.0));
	float micro_ao = mix(1.0, orm.r, 0.85);

	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = orm.b;
	NORMAL_MAP = nm;
	SPECULAR = 0.5;
	// Keeps the grain in the dark timber and the soot.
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
