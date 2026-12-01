shader_type spatial;
// Paddy water and the mine pond: shallow, muddy, still. The sky shows in it
// (the environment's sky reflection, strongest at a glancing angle), a slow
// breeze ripples it, and the colour underneath is the mud it stands on.
// The rice and the dikes stand in it (drawn after the opaque world).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx, shadows_disabled;

uniform vec3 mud : source_color = vec3(0.06, 0.055, 0.035);
uniform vec3 shade : source_color = vec3(0.45, 0.55, 0.62);
uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float ripple = 0.18;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 n1 = texture(wave_normal, p * 0.21 + vec2(TIME * 0.012, TIME * 0.008)).xy * 2.0 - 1.0;
	vec2 n2 = texture(wave_normal, p * 0.53 - vec2(TIME * 0.01, -TIME * 0.017)).xy * 2.0 - 1.0;
	vec2 slope = (n1 * 0.6 + n2 * 0.4) * ripple;
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mud;
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.28;
	// a faint sky tint even straight down (the bake doesn't light water)
	EMISSION = mud * shade * 2.2 + shade * 0.06 * (1.0 - facing);
}
