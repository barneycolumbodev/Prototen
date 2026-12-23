shader_type spatial;
// Lean shader for Tripo3D whole-body triad enemies (EnemyBody): their colour,
// clothes, tattoos and stubble are already baked into base_tex/orm_tex/normal_tex.
// Intact bodies keep Mali Early-Z and Forward Pixel Kill. The first
// perforation switches this body to
// triad_tripo_holed.gdshader on that body alone.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
#include "res://src/ai/triad_finish.gdshaderinc"
#include "res://src/ai/face.gdshaderinc"
#include "res://src/ai/loose_cloth.gdshaderinc"
#include "res://src/gore/wound_surface.gdshaderinc"
uniform float char_amount : hint_range(0.0, 1.0) = 0.0;
// Overall blood on the body (heavy hits, lying in a pool).
uniform float bloodied : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rim_color : source_color = vec3(0.62, 0.72, 0.85);
uniform float rim_strength = 0.8;
uniform float rim_alive : hint_range(0.0, 1.0) = 1.0;
uniform float fill_light = 0.3;
#include "res://src/ai/character_light.gdshaderinc"
#include "res://src/ui/hk09/heat.gdshaderinc"
// Severed pieces (EnemyBody.SEGMENT_ORDER): bit i hides segment i + 1.
uniform int severed_mask = 0;

varying vec3 rest_pos;
varying vec3 rest_nrm;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

varying vec3 v_place;

void vertex() {
	v_place = place_light(normalize(MODEL_NORMAL_MATRIX * NORMAL));
	rest_pos = CUSTOM0.xyz;
	rest_nrm = CUSTOM1.xyz;
	int seg = int(CUSTOM0.w + 0.5) % 16;
	if (hem > 0.0) {
		VERTEX = flap(VERTEX, NORMAL, rest_pos, seg);
	}
	if (seg > 0 && ((severed_mask >> (seg - 1)) & 1) != 0) {
		VERTEX = vec3(0.0);  // collapsed: nothing to draw
	}
}

void fragment() {
	vec3 col, orm, bump, lamp;
	street_finish(UV, rest_pos, rest_nrm, col, orm, bump, lamp);
	float rough = orm.g;
	if (UV.x < 1.0) {
		face(rest_pos, col, rough);
	}
	float metal = orm.b;

	float n1 = 0.0;
	if (bloodied > 0.0 || char_amount > 0.0) {
		n1 = vnoise(rest_pos * 90.0);
	}
	vec3 blood = vec3(0.22, 0.008, 0.008);
	float wet = 0.0;
	if (wound_count > 0) {
		paint_wounds(rest_pos, rest_nrm, 1.0, col, wet);
	}
	if (bloodied > 0.0) {
		col = mix(col, blood * (0.8 + 0.4 * n1), bloodied * smoothstep(0.35, 0.75, n1) * 0.8);
		wet = max(wet, bloodied * 0.6);
	}
	float c = 0.0;
	if (char_amount > 0.0) {
		c = char_amount * smoothstep(0.25, 0.75, n1 + 0.35 * char_amount);
		col = mix(col, vec3(0.03, 0.025, 0.02), c);
	}
	ALBEDO = col;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = lamp * rim_alive * (1.0 - c) * (1.0 - wet) + character_light(col, NORMAL, v_place, facing, length(VERTEX), orm.r) * (1.0 - c);
	hk09_signature(facing, ALBEDO, EMISSION);
	ROUGHNESS = mix(mix(rough, 0.18, wet), 0.95, c);
	METALLIC = metal * (1.0 - wet);
	SPECULAR = mix(0.5, 0.65, wet);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.4;
	NORMAL_MAP = bump;
}
