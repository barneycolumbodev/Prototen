shader_type spatial;

// Preserve the original chassis maps. Give both alloys a cool edge and some
// fill, like the jet troopers, so the moving silhouette reads on night maps.
uniform bool chassis = false;
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D emit_tex : source_color, hint_default_black, filter_linear_mipmap;
uniform float heat : hint_range(0.0, 1.5) = 0.4;

void fragment() {
	vec3 paint = COLOR.rgb;
	vec3 glow;
	if (chassis) {
		paint = texture(base_tex, UV).rgb;
		vec3 orm = texture(orm_tex, UV).rgb;
		AO = orm.r;
		ROUGHNESS = orm.g;
		METALLIC = orm.b;
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		glow = texture(emit_tex, UV).rgb * 24.0;
	} else {
		// Gold enamel marks the turbine rims, navigation lights and seekers.
		float lamp = step(0.91, paint.r) * step(0.32, paint.g) * (1.0 - step(0.012, paint.b));
		METALLIC = 0.62;
		ROUGHNESS = 0.36;
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		glow = vec3(1.0, 0.08 + heat * 0.3, 0.025 * heat) * lamp * heat * 5.0;
	}
	ALBEDO = paint;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0);
	EMISSION = vec3(0.23, 0.33, 0.45) * rim + paint * (0.21 + 0.17 * facing) + glow;
}
