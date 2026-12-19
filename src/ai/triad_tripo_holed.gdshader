shader_type spatial;
// Tripo3D enemy shader variant with plasma burn-through holes (EnemyBody.add_hole) and the HV-3 flaying (EnemyBody.set_flay, src/gore/flay.gdshaderinc).
// Only swapped onto enemies with through-wounds or flaying so the
// common triad_tripo.gdshader stays free of `discard` and keeps Early-Z/FPK.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
// Holes: xyz = rest position, w = radius (negative for a tear); dirs: xyz = rest-space axis, w = glow (1 fresh .. 0 cold).
uniform vec4 holes[4];
uniform vec4 hole_dirs[4];
uniform int hole_count = 0;
#include "res://src/ai/triad_finish.gdshaderinc"
// xyz = rest position, w = radius (negative = exit wound).
uniform vec4 wounds[8];
uniform float wound_age[8];
uniform int wound_count = 0;
uniform float char_amount : hint_range(0.0, 1.0) = 0.0;
uniform float bloodied : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rim_color : source_color = vec3(0.62, 0.72, 0.85);
uniform float rim_strength = 0.8;
uniform float rim_alive : hint_range(0.0, 1.0) = 1.0;
uniform float fill_light = 0.3;
#include "res://src/ui/hk09/heat.gdshaderinc"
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

#include "res://src/gore/flay.gdshaderinc"

void vertex() {
	rest_pos = CUSTOM0.xyz;
	rest_nrm = CUSTOM1.xyz;
	int seg = int(CUSTOM0.w + 0.5) % 16;
	VERTEX -= NORMAL * FL_SHRINK * flay_amount;
	if (seg > 0 && ((severed_mask >> (seg - 1)) & 1) != 0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float hole_char = 0.0;
	float torn_edge = 0.0;
	float hole_ember = 0.0;
	for (int i = 0; i < 4; i++) {
		if (i >= hole_count) {
			break;
		}
		vec3 hd = rest_pos - holes[i].xyz;
		vec3 ax = hole_dirs[i].xyz;
		float along = dot(hd, ax);
		if (abs(along) > 0.4) {
			continue;
		}
		float rad = length(hd - ax * along);
		float hr = holes[i].w;
		if (hr < 0.0) {
			float torn = -hr * (0.70 + 0.58 * vnoise(rest_pos * 44.0));
			if (rad < torn) {
				discard;
			}
			torn_edge = max(torn_edge, 1.0 - smoothstep(torn, torn * 1.55, rad));
			continue;
		}
		if (rad < hr) {
			discard;
		}
		hole_char = max(hole_char, 1.0 - smoothstep(hr, hr * 1.9, rad));
		hole_ember = max(hole_ember, (1.0 - smoothstep(hr, hr * 1.35, rad)) * hole_dirs[i].w);
	}
	vec3 col, orm, bump, lamp;
	street_finish(UV, rest_pos, rest_nrm, col, orm, bump, lamp);
	float rough = orm.g;
	float metal = orm.b;

	float n1 = 0.0;
	if (bloodied > 0.0 || char_amount > 0.0) {
		n1 = vnoise(rest_pos * 90.0);
	}
	vec3 blood = vec3(0.22, 0.008, 0.008);
	float wet = 0.0;
	if (wound_count > 0) {
		for (int i = 0; i < 8; i++) {
			if (i >= wound_count) {
				break;
			}
			vec4 w = wounds[i];
			float r = abs(w.w);
			bool exit_w = w.w < 0.0;
			float age = wound_age[i];
			vec3 d = rest_pos - w.xyz;
			float len = length(d);
			float soak_r = r * (exit_w ? (1.7 + 1.6 * clamp(age / 3.0, 0.0, 1.0)) : (1.5 + 1.4 * clamp(age / 3.0, 0.0, 1.0)));
			float pop = 1.0 + 0.45 * (1.0 - smoothstep(0.0, 0.12, age));
			float below = w.y - rest_pos.y;
			float run_len = r * (2.5 + 9.0 * clamp(age / 5.0, 0.0, 1.0));
			if (len >= max(soak_r * 1.2, r * 1.34 * pop) && (below < 0.0 || below >= run_len || length(d.xz) >= r * 0.5 + 0.006)) {
				continue;
			}
			vec3 tn = normalize(cross(rest_nrm, vec3(0.0, 1.0, 0.0)) + vec3(0.0, 0.0, 0.001));
			vec3 bn = cross(rest_nrm, tn);
			float ang = atan(dot(d, bn), dot(d, tn));
			float seed = fract(w.x * 91.7 + w.z * 37.3) * 6.2832;
			float lobe = exit_w ? 1.0 + 0.22 * sin(5.0 * ang + seed) + 0.12 * sin(9.0 * ang + 2.0 * seed)
					: 1.0 + 0.07 * sin(3.0 * ang + seed);
			float dist = len / (lobe * pop);
			float wick = 1.0 + 0.13 * sin(4.0 * ang + seed * 1.7) + 0.07 * sin(7.0 * ang + seed * 3.1);
			float soak = 1.0 - smoothstep(soak_r * 0.8, soak_r, len / wick);
			float wob = length(d.xz + vec2(0.004 * sin(rest_pos.y * 120.0), 0.0));
			float run = (1.0 - smoothstep(r * 0.22, r * 0.45, wob)) * step(0.0, below) * (1.0 - smoothstep(run_len * 0.7, run_len, below));
			float stain = max(soak, run * 0.9);
			vec3 soaked = mix(vec3(0.07, 0.003, 0.003), blood, smoothstep(r * 0.8, soak_r, len));
			col = mix(col, soaked, stain);
			wet = max(wet, stain);
			float rim = 1.0 - smoothstep(r * 0.92, r, dist);
			col = mix(col, exit_w ? vec3(0.42, 0.035, 0.03) : vec3(0.15, 0.012, 0.012), rim);
			if (exit_w) {
				col = mix(col, vec3(0.2, 0.01, 0.012), (1.0 - smoothstep(r * 0.55, r * 0.75, dist)) * rim);
			}
			float hole_r = r * (exit_w ? 0.42 : 0.5);
			float hole = 1.0 - smoothstep(hole_r * 0.85, hole_r, dist);
			col = mix(col, vec3(0.015, 0.0, 0.0), hole);
			wet = max(wet, rim);
		}
	}
	if (bloodied > 0.0) {
		col = mix(col, blood * (0.8 + 0.4 * n1), bloodied * smoothstep(0.35, 0.75, n1) * 0.8);
		wet = max(wet, bloodied * 0.6);
	}
	float flay_h = 0.0;
	float flay_m = flay_apply(flay_amount, rest_pos, rest_nrm, col, rough, metal, wet, flay_h);
	float c = 0.0;
	if (char_amount > 0.0) {
		c = char_amount * smoothstep(0.25, 0.75, n1 + 0.35 * char_amount);
		col = mix(col, vec3(0.03, 0.025, 0.02), c);
	}
	col = mix(col, vec3(0.025, 0.018, 0.012), hole_char);
	col = mix(col, blood * (1.6 - torn_edge), torn_edge);
	wet = max(wet, torn_edge);
	if (!FRONT_FACING) {
		col *= 0.35;
	}
	if (flay_amount > 0.0) {
		NORMAL = normalize(mix(NORMAL, flay_bump(NORMAL, VERTEX, flay_h, 0.0022), flay_m));
	}
	ALBEDO = col;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 1.0 - facing;
	float dist = length(VERTEX);
	float rim = fres * fres * fres * rim_strength * rim_alive * (0.25 + 0.75 * smoothstep(4.0, 24.0, dist)) * (1.0 - c);
	float fill = fill_light * (0.35 + 0.65 * facing) * (0.5 + 0.5 * smoothstep(3.0, 20.0, dist)) * (0.35 + 0.65 * rim_alive);
	EMISSION = lamp * rim_alive * (1.0 - c) * (1.0 - wet) + rim_color * rim + col * fill * (1.0 - c) + vec3(1.0, 0.32, 0.05) * hole_ember * 4.0;
	hk09_signature(facing, ALBEDO, EMISSION);
	ROUGHNESS = mix(mix(rough, 0.18, wet), 0.95, c);
	METALLIC = metal * (1.0 - wet);
	SPECULAR = mix(0.5, 0.65, wet);
	AO = mix(orm.r, 1.0, flay_m);
	AO_LIGHT_AFFECT = 0.4;
	NORMAL_MAP = mix(bump, vec3(0.5, 0.5, 1.0), flay_m);
}
