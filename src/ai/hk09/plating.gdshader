shader_type spatial;
// Hunter-Killer armour: the robots' own maps, or their weapons' vertex colours,
// lit like the men by the place they stand in (character_light.gdshaderinc).
// Plain PBR metal has nothing to reflect away from a lamp and went black, so it
// reflects a made-up room in camera space, as the Mk 50 does (one warm softbox,
// one cool strip, a dark horizon). No extra light, no probe, no pass.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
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
// The film of oil on blackened steel and the gloss on paint: cloth has none.
uniform float oil = 0.075;
#include "res://src/ai/character_light.gdshaderinc"
#include "res://src/player/first_person.gdshaderinc"

const vec3 KEY = vec3(-0.46, 0.70, 0.55);
const vec3 STRIP = vec3(0.86, 0.36, -0.36);

varying vec3 v_place;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	// Metal shows what it reflects, so it takes the light from over there.
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 seen = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
	v_place = place_light(normalize(mix(wn, reflect(seen, wn), 0.55 * metal_factor)));
}

void fragment() {
	vec3 col = texture(base_tex, UV).rgb * mix(vec3(1.0), COLOR.rgb, vertex_paint);
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 bump = texture(normal_tex, UV).rgb;
	vec2 nm = bump.xy * 2.0 - 1.0;
	vec3 n = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * sqrt(max(1.0 - dot(nm, nm), 0.05)));
	float metal = orm.b * metal_factor;
	float soft = orm.g * rough_factor;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float lit = dot(v_place, LUMA);
	vec3 hue = mix(vec3(1.0), min(v_place / (lit + 0.002), vec3(2.2)), 0.38 * clamp(lit * 50.0, 0.0, 1.0));

	vec3 r = reflect(-VIEW, n);
	float box = smoothstep(0.88 - soft * 0.75, 1.02, dot(r, KEY));
	float strip = smoothstep(0.86 - soft * 0.6, 1.0, dot(r, STRIP));
	vec3 room = vec3(0.10) + vec3(1.75, 1.62, 1.45) * box + vec3(0.72, 0.92, 1.2) * strip
			+ vec3(0.16, 0.14, 0.12) * smoothstep(0.1, 0.9, -r.y);
	float graze = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 sheen = col * metal + vec3(oil * (1.0 + 3.0 * graze * graze * graze) * max(0.0, 0.86 - soft));

	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = soft;
	NORMAL_MAP = bump;
	AO = orm.r;
	// The fill that keeps a man readable turns black steel to chalk and black
	// canvas to smoke: they take less of it, and almost none in their hollows.
	float shade = mix(mix(1.0, 0.46, smoothstep(0.55, 0.85, soft)), 0.30, min(metal * 1.15, 1.0));
	// Canvas has no edge light: a rim on it is a halo.
	facing = mix(facing, max(facing, 0.72), smoothstep(0.72, 0.86, soft) * (1.0 - metal));
	EMISSION = character_light(col, NORMAL, v_place, facing, length(VERTEX), orm.r) * shade * mix(0.22, 1.0, orm.r)
			+ sheen * room * hue * rim_alive * mix(0.10, 1.0, orm.r)
			+ texture(emit_tex, UV).rgb * glow;
}
