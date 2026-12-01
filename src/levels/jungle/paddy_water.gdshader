shader_type spatial;
// Paddy water and the mine pond: shallow, muddy, still. The sky shows in it
// (a sky gradient mirrored by the rippled surface, strongest at a glancing
// angle, held below the real sky's brightness so the paddies read as water,
// not ice), a slow breeze ripples it, the mud it stands on shows through,
// and the real sun puts a glint on it. The rice and the dikes stand in it.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx, shadows_disabled;

uniform vec3 mud : source_color = vec3(0.06, 0.055, 0.035);
uniform vec3 shade : source_color = vec3(0.45, 0.55, 0.62);
uniform vec3 sky_horizon : source_color = vec3(0.62, 0.7, 0.76);
uniform vec3 sky_zenith : source_color = vec3(0.2, 0.36, 0.66);
uniform float reflect_amount = 0.75;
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
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 v = normalize(cam - wpos);
	vec3 r = reflect(-v, n);
	float cosv = clamp(dot(v, n), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - cosv, 5.0);
	vec3 sky = mix(sky_horizon, sky_zenith, pow(clamp(r.y, 0.0, 1.0), 0.6));
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	// no environment reflection (it's the fake one below); the sun's glint stays
	AO = 0.0;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = mud * shade * 2.2 * (1.0 - fres) + sky * fres * reflect_amount;
}
