shader_type spatial;
render_mode cull_back;
#include "res://src/player/first_person.gdshaderinc"
// The KB-1's blade (KnifeViewmodel): its baked maps, the blood it carries
// (owner, 2026-11-14: it builds from the tip and stays), and the part of it
// that is inside someone, which isn't drawn. The knife is drawn in front of
// the world, so without that it would lie over his chest instead of in it.
uniform sampler2D base_map : source_color, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_map : filter_linear_mipmap;
uniform float coat : hint_range(0.0, 1.0) = 0.0;
uniform float fresh : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tip = vec3(0.0);
uniform vec3 base = vec3(0.0, 0.0, 0.1);
// The surface it went in through, in view space: past it there's no blade. w is the distance.
uniform vec4 skin = vec4(0.0, 0.0, -1.0, 100.0);
varying vec3 v_local;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	Z_CLIP_SCALE = held_depth;
	v_local = VERTEX;
}

void fragment() {
	float n = noise(v_local * 90.0) * 0.6 + noise(v_local * 260.0) * 0.4;
	float out_of_him = skin.w - dot(VERTEX, skin.xyz);
	if (out_of_him + (n - 0.5) * 0.002 < 0.0) {
		discard;
	}
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 steel = texture(base_map, UV).rgb;
	vec3 axis = tip - base;
	float along = clamp(dot(v_local - base, axis) / max(dot(axis, axis), 1e-6), 0.0, 1.0);
	// Tip first; streaks run back toward the guard as the coat builds.
	float reach = coat * 1.25 - (1.0 - along) * 0.9;
	float m = smoothstep(0.0, 0.12, reach + (n - 0.5) * 0.35);
	// It wells up round the steel where it goes in.
	float lip = 1.0 - smoothstep(0.0, 0.007, out_of_him + (n - 0.5) * 0.004);
	m = max(m, lip);
	float w = max(clamp(fresh * 1.2 - n * 0.4, 0.0, 1.0), lip);
	// Wet blood runs in streaks down the blade: thick and dark in them, a thin film
	// with the steel under it between.
	vec3 across = v_local - base - axis * dot(v_local - base, axis) / max(dot(axis, axis), 1e-6);
	float runs = noise(across * 420.0 + axis * along * 26.0);
	float thick = clamp(0.35 + runs * 0.9 + lip, 0.0, 1.0);
	vec3 blood = mix(vec3(0.075, 0.006, 0.005), mix(vec3(0.25, 0.007, 0.006), vec3(0.10, 0.002, 0.002), thick), w);
	m *= mix(0.62, 0.96, thick);
	ALBEDO = mix(steel, blood, m);
	METALLIC = orm.b * (1.0 - m);
	ROUGHNESS = mix(orm.g, mix(0.55, 0.12, w), m);
	SPECULAR = mix(0.5, 0.6, m);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - m * 0.7;
}
