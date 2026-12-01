shader_type spatial;
// Paddy water and the mine pond: shallow, muddy, still. The sky shows in it
// (a sky gradient mirrored by the rippled surface, strongest at a glancing
// angle, held below the real sky's brightness so the paddies read as water,
// not ice), a slow breeze ripples it, the mud it stands on shows through,
// and the real sun puts a glint on it. The rice and the dikes stand in it.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform vec3 mud : source_color = vec3(0.06, 0.055, 0.035);
uniform vec3 shade : source_color = vec3(0.45, 0.55, 0.62);
uniform vec3 sky_horizon : source_color = vec3(0.62, 0.7, 0.76);
uniform vec3 sky_zenith : source_color = vec3(0.2, 0.36, 0.66);
uniform vec3 sun_dir = vec3(0.6, 0.74, 0.22);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.8);
uniform float reflect_amount = 0.75;
uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float ripple = 0.18;

varying vec2 v_wp;
varying vec3 v_to_cam;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wp = wpos.xz;
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_to_cam = cam - wpos;
}

void fragment() {
	vec2 n1 = texture(wave_normal, v_wp * 0.21 + vec2(TIME * 0.012, TIME * 0.008)).xy * 2.0 - 1.0;
	vec2 n2 = texture(wave_normal, v_wp * 0.53 - vec2(TIME * 0.01, -TIME * 0.017)).xy * 2.0 - 1.0;
	vec2 slope = (n1 * 0.6 + n2 * 0.4) * ripple;
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 v = normalize(v_to_cam);
	vec3 r = reflect(-v, n);
	float cosv = clamp(dot(v, n), 0.0, 1.0);
	float f1 = 1.0 - cosv;
	float f2 = f1 * f1;
	float fres = 0.02 + 0.98 * (f2 * f2 * f1);
	vec3 sky = mix(sky_horizon, sky_zenith, pow(clamp(r.y, 0.0, 1.0), 0.6));
	vec3 h = normalize(v + sun_dir);
	float ndh = max(dot(n, h), 0.0);
	float glint = pow(ndh, 192.0) * 4.5 + pow(ndh, 24.0) * 0.16;
	ALBEDO = mud * shade * 2.2 * (1.0 - fres) + sky * fres * reflect_amount + sun_color * glint;
}
