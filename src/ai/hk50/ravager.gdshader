shader_type spatial;
// The Mk 50: ablative tile, bare steel and laid wire, in the game's own people
// light. Metal here reflects a made-up room (one warm softbox, one cool strip,
// a dark horizon) in camera space, because the fill that keeps men readable in
// the dark turns polished steel to chalk. No extra light, no probe, no pass.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emit_tex : source_color, hint_default_black, filter_linear_mipmap;
// 1: laid wire. Tiled, tinted by the vertex colours, lit along the strand.
uniform float strands = 0.0;
uniform float glow = 0.0;
uniform vec3 rim_color : source_color = vec3(0.62, 0.72, 0.85);
uniform float rim_strength = 0.8;
uniform float rim_alive : hint_range(0.0, 1.0) = 1.0;
uniform float fill_light = 0.5;
// How hot it's running, and whether this is something that heats: the muscle's
// wire does, the armour over it doesn't.
uniform float rage = 0.0;
uniform float heats = 0.0;
uniform float glow_of_rage = 0.9;
#include "res://src/ai/character_light.gdshaderinc"
#include "res://src/player/first_person.gdshaderinc"

const vec3 KEY = vec3(-0.46, 0.70, 0.55);
const vec3 STRIP = vec3(0.86, 0.36, -0.36);

varying vec3 v_place;

void vertex() {
	Z_CLIP_SCALE = held_depth;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 seen = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
	v_place = place_light(normalize(mix(wn, reflect(seen, wn), 0.45)));
}

float along(vec3 t, vec3 l, vec3 v, float power) {
	float d = dot(t, normalize(l + v));
	return pow(max(1.0 - d * d, 0.0), power);
}

void fragment() {
	vec3 col = texture(base_tex, UV).rgb * mix(vec3(1.0), COLOR.rgb, strands);
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 bump = texture(normal_tex, UV).rgb;
	vec2 nm = bump.xy * 2.0 - 1.0;
	vec3 n = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * sqrt(max(1.0 - dot(nm, nm), 0.05)));
	float metal = orm.b;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float lit = dot(v_place, LUMA);
	vec3 hue = mix(vec3(1.0), min(v_place / (lit + 0.002), vec3(2.2)), 0.38 * clamp(lit * 50.0, 0.0, 1.0));

	// The room, in the steel
	vec3 r = reflect(-VIEW, n);
	float soft = orm.g;
	float box = smoothstep(0.88 - soft * 0.75, 1.02, dot(r, KEY));
	float strip = smoothstep(0.86 - soft * 0.6, 1.0, dot(r, STRIP));
	vec3 room = vec3(0.10) + vec3(1.75, 1.62, 1.45) * box + vec3(0.72, 0.92, 1.2) * strip
			+ vec3(0.16, 0.14, 0.12) * smoothstep(0.1, 0.9, -r.y);
	// Wire shines across the strand, in a band that slides over the muscle
	vec3 t = normalize(BINORMAL + n * (nm.y * 0.5));
	vec3 band = vec3(1.5, 1.4, 1.28) * along(t, KEY, VIEW, 26.0) * clamp(0.25 + dot(n, KEY), 0.0, 1.0)
			+ vec3(0.55, 0.75, 1.0) * along(t, STRIP, VIEW, 14.0) * clamp(0.1 + dot(n, STRIP), 0.0, 1.0);
	room = mix(room, vec3(0.07) + room * 0.35 + band * 2.3, strands);

	float shade = mix(1.0, 0.34, max(metal * 0.8, strands));
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = orm.g;
	NORMAL_MAP = bump;
	AO = orm.r;
	EMISSION = character_light(col, NORMAL, v_place, facing, length(VERTEX), orm.r) * shade * mix(1.0, orm.r * orm.r, strands)
			+ col * room * hue * metal * rim_alive * mix(0.4, 1.0, orm.r)
			+ texture(emit_tex, UV).rgb * glow * (1.0 + rage * 1.6)
			// The wire heats between the strands, where the air can't get at it.
			+ vec3(1.0, 0.16, 0.03) * rage * heats * (0.015 + 1.5 * pow(smoothstep(0.2, 0.62, 1.0 - orm.r), 1.5)) * glow_of_rage;
}
