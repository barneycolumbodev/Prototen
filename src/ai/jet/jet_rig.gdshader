shader_type spatial;
// The jet troopers' pack, leg frame and flight helmet (assets/characters/jet_rig,
// docs/design.md §8.8f): one skinned mesh on the triad skeleton, one draw.
// Vertex colour R is the part ((index + 0.5) / 16: chest, hips, thigh.L, shin.L,
// foot.L, thigh.R, shin.R, foot.R, head), hidden when that limb is cut off; G is
// 1 on the nozzles, which glow with `heat`; B marks 1/3 for unit paint,
// 2/3 for pod trim, 1 for the polarised visor (a dark mirror with
// a thin-film sheen). Rim and fill light as on the men (triad_tripo.gdshader).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D emit_tex : source_color, hint_default_black, filter_linear_mipmap;
uniform int hidden_mask = 0;
uniform float heat = 0.0;
uniform float char_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rim_color : source_color = vec3(0.62, 0.72, 0.85);
uniform float rim_strength = 0.8;
uniform float rim_alive : hint_range(0.0, 1.0) = 1.0;
uniform float fill_light = 0.3;
// JetConfig selects the unit paint, pod trim and visor reflection tint.
uniform vec3 paint_color : source_color = vec3(0.1, 0.35, 0.9);
uniform vec3 accent_color : source_color = vec3(0.04, 0.08, 0.2);
uniform float paint_metallic = 0.55;
uniform float paint_rough = 0.28;
uniform vec3 visor_tint : source_color = vec3(0.35, 0.6, 1.0);

void vertex() {
	int part = clamp(int(floor(COLOR.r * 16.0)), 0, 15);
	if (((hidden_mask >> part) & 1) != 0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec3 col = texture(base_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float hot = COLOR.g * clamp(heat, 0.0, 8.0);
	col = mix(col, col * 0.55, clamp(COLOR.g * heat, 0.0, 1.0) * 0.5);
	float region = floor(COLOR.b * 3.0 + 0.5);
	float rough = orm.g;
	float metal = orm.b;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 1.0 - facing;
	vec3 sheen = vec3(0.0);
	if (region > 0.5 && region < 2.5) {
		// Paint over a light neutral bake: keeps the chips, the grime and the AO.
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float painted = smoothstep(0.32, 0.5, lum);
		vec3 shade = paint_color * (lum / 0.58);
		if (region > 1.5) {
			// Keep the narrower trim visible on the shaded sides of the pods.
			painted = smoothstep(0.03, 0.14, lum);
			shade = accent_color * (0.8 + 0.5 * clamp(lum / 0.58, 0.0, 1.5));
		}
		col = mix(col * 0.9, shade, painted);
		rough = mix(rough, paint_rough, painted);
		metal = mix(metal, paint_metallic, painted);
	} else if (region > 2.5) {
		// Smoked polarised glass, with a cool sky band in the upper lens.
		vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float sky = smoothstep(-0.50, 0.47, reflected.y);
		float horizon = 1.0 - smoothstep(0.0, 0.070, abs(reflected.y + 0.18));
		vec3 film = mix(vec3(0.065, 0.123, 0.155), visor_tint, 0.17 + 0.28 * fres);
		col = vec3(0.008, 0.012, 0.015) + film * (0.07 + 0.32 * sky);
		rough = 0.105;
		metal = 0.75;
		sheen = film * (0.06 + 0.30 * sky + 0.62 * horizon + 0.34 * fres * fres);
	}
	col = mix(col, vec3(0.03, 0.025, 0.02), char_amount * 0.8);
	ALBEDO = col;
	AO = orm.r;
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	float dist = length(VERTEX);
	float rim = fres * fres * fres * rim_strength * rim_alive * (0.25 + 0.75 * smoothstep(4.0, 24.0, dist));
	float fill = fill_light * (0.35 + 0.65 * facing) * (0.5 + 0.5 * smoothstep(3.0, 20.0, dist)) * (0.35 + 0.65 * rim_alive);
	// Glowing metal: dull red where it's warm, orange-yellow at the lip.
	// (Kept under 1: brighter tone-maps to a flat cream block, not hot metal.)
	vec3 glow = mix(vec3(0.75, 0.1, 0.02), vec3(1.0, 0.42, 0.08), clamp((hot - 1.0) * 0.5, 0.0, 1.0));
	EMISSION = rim_color * rim + col * fill + texture(emit_tex, UV).rgb + glow * min(hot, 3.0) * 0.28 + sheen * rim_alive;
}
