shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://src/player/first_person.gdshaderinc"
#include "res://src/body/equipment_finish.gdshaderinc"

// Weapon atlas or an unbaked mechanical part with the player's livery.
uniform bool baked = false;
uniform float steel_contrast = 0.0;
uniform sampler2D tex_albedo : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D tex_emission : source_color, hint_default_black, filter_linear_mipmap;
uniform vec3 lamp = vec3(0.0);
uniform vec4 base : source_color = vec4(1.0);
uniform float roughness = 1.0;
uniform float metallic = 1.0;
uniform float fabric = 0.0;
uniform vec3 ocular = vec3(0.0);
varying vec3 lens;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	// A deployed augment uses its own UVs, never the skinned vertex
	// position. The pattern stays attached as the mechanism unfolds.
	service_uv = baked ? finish_projection(VERTEX) : UV;
	lens = vec3(VERTEX.z, VERTEX.y - ocular.y, VERTEX.x - ocular.x);
}

void fragment() {
	vec3 finish = base.rgb;
	float rough = roughness;
	float metal = metallic;
	float cavity = 1.0;
	vec3 reflected_glow = vec3(0.0);
	RADIANCE = vec4(0.0);
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	if (baked) {
		vec3 orm = texture(tex_orm, UV).rgb;
		finish *= texture(tex_albedo, UV).rgb;
		rough *= orm.g;
		metal *= orm.b;
		cavity = orm.r;
		NORMAL_MAP = texture(tex_normal, UV).rgb;
		if (steel_contrast > 0.0) {
			// The sky panorama has a uniform grey floor and misses the hands.
			// Approximate their occlusion in the bright metal only. Fit the
			// falloff to the 629 photo's cylinder, but follow the reflected
			// ray so the band of light travels as the gun rolls.
			float steel = smoothstep(0.83, 0.97, metal) * (1.0 - smoothstep(0.1, 0.28, finish.r - finish.b));
			steel *= steel_contrast * (1.0 - smoothstep(0.35, 0.5, rough));
			vec2 xy = NORMAL_MAP.rg * 2.0 - 1.0;
			vec3 n = normalize(mat3(TANGENT, BINORMAL, NORMAL) * vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy)))));
			vec3 ray = reflect(-VIEW, n);
			float up = (INV_VIEW_MATRIX * vec4(mix(ray, n, 0.53), 0.0)).y;
			float ground = 1.0 - smoothstep(-0.42, 0.09, up);
			float sky = smoothstep(0.16, 0.66, up);
			float hand = smoothstep(0.65, 0.99, ray.z) * (1.0 - smoothstep(-0.24, 0.28, up));
			float shade = max(max(ground * 0.98, sky * 0.88), hand * 0.82) * steel;
			RADIANCE = vec4(vec3(0.005, 0.008, 0.012), shade);
			cavity *= 1.0 - 0.63 * shade;
			finish *= mix(vec3(1.0 + 0.1 * steel), vec3(0.46, 0.51, 0.56), shade);
		}
		if (any(greaterThan(lamp, vec3(0.0)))) {
			reflected_glow = texture(tex_emission, UV).rgb * lamp;
		}
	}
	reflected_glow += equipment_finish(finish, rough, metal, cavity, fabric, NORMAL, VIEW, service_uv);
	// The ocular is part of the opaque atlas. A recessed blue-green coating
	// and an off-axis crescent move across the glass as the gun rolls.
	if (ocular.z > 0.0 && abs(lens.z) < 0.00055 && dot(lens.xy, lens.xy) < ocular.z * ocular.z) {
		vec2 p = lens.xy / ocular.z;
		vec2 eye = (VIEW - NORMAL).xy;
		float rim = smoothstep(0.68, 0.97, length(p));
		float crescent = smoothstep(0.78, 1.28, length(p + eye * 0.56 - vec2(0.09, 0.16)));
		float sky = smoothstep(-0.15, 0.20, p.y - p.x * 0.45 + eye.y);
		finish = vec3(0.009, 0.021, 0.032);
		reflected_glow = mix(vec3(0.003, 0.009, 0.013), vec3(0.012, 0.038, 0.056), sky);
		reflected_glow += crescent * vec3(0.031, 0.073, 0.087);
		reflected_glow *= 1.0 - rim * 0.87;
		metal = 0.15;
		rough = 0.095;
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	}
	ALBEDO = finish;
	METALLIC = metal;
	ROUGHNESS = rough;
	AO = cavity;
	EMISSION = reflected_glow;
}
