shader_type spatial;
// Red Teak's ground (raw_assets/levels/jungle/build.py): four photo-scanned
// layers from the map's texture array (laterite, grass, leaf litter, mud)
// blended by per-vertex weights (COLOR.rgb; mud is what's left), sharpened by
// a height blend so dirt shows between grass tufts instead of a smear. Lit by
// its own baked lightmap (terrain_lightmap.png, a top-down mapping in UV2),
// the same sqrt encoding as the world shader. Real-time lights (muzzle
// flashes) add on top through ALBEDO; the sky ambient doesn't (it's baked).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D lightmap : hint_default_black, filter_linear, repeat_disable;
// texture-array layer of each ground layer, and its tile size (m)
uniform vec4 layers = vec4(0.0, 1.0, 2.0, 3.0);
uniform vec4 tiles = vec4(3.0, 4.0, 2.5, 3.0);
uniform vec4 rough = vec4(0.9, 0.85, 0.9, 0.55);
uniform float lm_max = 8.0;
uniform float lm_gain = 1.0;
// Raises deep shade (under the canopy) for playability: lm + lift / (1 + 4 lm).
uniform float shadow_lift = 0.0;
uniform float blend_sharp = 0.35;
uniform int debug_view = 0;

void fragment() {
	vec4 w = vec4(COLOR.rgb, max(0.0, 1.0 - COLOR.r - COLOR.g - COLOR.b));
	vec2 p = UV;
	vec3 a0 = vec3(0.0), a1 = vec3(0.0), a2 = vec3(0.0), a3 = vec3(0.0);
	// Skip layers that aren't there (most of the ground is one or two).
	if (w.x > 0.02) a0 = texture(albedo_arr, vec3(p / tiles.x, layers.x)).rgb;
	if (w.y > 0.02) a1 = texture(albedo_arr, vec3(p / tiles.y, layers.y)).rgb;
	if (w.z > 0.02) a2 = texture(albedo_arr, vec3(p / tiles.z, layers.z)).rgb;
	if (w.w > 0.02) a3 = texture(albedo_arr, vec3(p / tiles.w, layers.w)).rgb;
	vec4 h = vec4(dot(a0, vec3(0.33)), dot(a1, vec3(0.33)), dot(a2, vec3(0.33)), dot(a3, vec3(0.33)));
	vec4 hw = w + h * blend_sharp;
	float m = max(max(hw.x, hw.y), max(hw.z, hw.w)) - 0.12;
	vec4 b = max(hw - vec4(m), vec4(0.0)) * step(vec4(0.021), w);
	b /= max(b.x + b.y + b.z + b.w, 1e-4);
	vec3 alb = a0 * b.x + a1 * b.y + a2 * b.z + a3 * b.w;
	vec3 nm = vec3(0.5, 0.5, 1.0);
	// one normal sample, from the strongest layer
	float best = max(max(b.x, b.y), max(b.z, b.w));
	float li = b.x == best ? layers.x : (b.y == best ? layers.y : (b.z == best ? layers.z : layers.w));
	float ti = b.x == best ? tiles.x : (b.y == best ? tiles.y : (b.z == best ? tiles.z : tiles.w));
	nm = texture(normal_arr, vec3(p / ti, li)).rgb;
	vec3 lm = texture(lightmap, UV2).rgb;
	lm = lm * lm * lm_max * lm_gain;
	lm += shadow_lift / (1.0 + 4.0 * lm);
	ALBEDO = alb;
	NORMAL_MAP = nm;
	ROUGHNESS = dot(b, rough);
	METALLIC = 0.0;
	SPECULAR = 0.4;
	AO = 0.0;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = alb * lm;
	if (debug_view == 1) {
		EMISSION = alb;
	} else if (debug_view == 2) {
		EMISSION = lm * 0.5;
		ALBEDO = vec3(0.0);
	}
}
