shader_type spatial;
// The infinity pool and the fountain basin: the mosaic on the bottom seen
// through moving water, caustics on it, the sky on top.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 sky_horizon : source_color = vec3(0.79, 0.88, 0.93);
uniform vec3 sky_zenith : source_color = vec3(0.24, 0.47, 0.76);
uniform vec3 sun_dir = vec3(0.41, 0.69, 0.59);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.8);
uniform float daylight = 1.35;

varying vec2 v_wp;
varying vec3 v_to_eye;
varying flat float v_layer;

void vertex() {
	v_wp = VERTEX.xz;
	v_to_eye = CAMERA_POSITION_WORLD - VERTEX;
	v_layer = floor(COLOR.a * 255.0 + 0.5);
}

void fragment() {
	vec2 n1 = texture(wave_normal, v_wp * 0.13 + vec2(TIME * 0.014, TIME * 0.009)).xy - 0.5;
	vec2 n2 = texture(wave_normal, v_wp * 0.31 - vec2(TIME * 0.019, -TIME * 0.012)).xy - 0.5;
	vec2 slope = n1 * 0.22 + n2 * 0.16;
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 v = normalize(v_to_eye);
	// The bottom, 1.2 m down, bent toward the eye.
	vec2 under = v_wp - v.xz * (0.72 / max(v.y, 0.22)) + slope * 0.55;
	vec3 tile = texture(albedo_arr, vec3(under * 0.5, v_layer)).rgb * COLOR.rgb * 2.0;
	float web = (1.0 - smoothstep(0.0, 0.02, abs(n1.x + n2.y))) + (1.0 - smoothstep(0.0, 0.03, abs(n1.y - n2.x))) * 0.6;
	float f1 = 1.0 - clamp(dot(v, n), 0.0, 1.0);
	float f2 = f1 * f1;
	float fres = 0.02 + 0.98 * f2 * f2 * f1;
	vec3 r = reflect(-v, n);
	vec3 sky = mix(sky_horizon, sky_zenith, sqrt(clamp(r.y, 0.0, 1.0)));
	float glint = pow(max(dot(n, normalize(v + sun_dir)), 0.0), 260.0) * 4.0;
	ALBEDO = tile * daylight * (1.0 + web * 0.55) * (1.0 - fres) + sky * fres + sun_color * glint;
}
