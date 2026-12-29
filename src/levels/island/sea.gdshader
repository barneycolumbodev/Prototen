shader_type spatial;
// The sea round Deep Water: pale over the sand, turquoise past the bar, blue
// where the island falls away, all from the distance to the shore baked into
// the vertices (COLOR.r: metres offshore / 60; COLOR.g: fine near the beach,
// (12 - metres) / 16). Opaque, unshaded, two samples of one wave texture:
// swell and chop tilt a mirror of the sky, the sun glitters on it, and low
// surf rolls in and breaks up over the last ten metres.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shoal : source_color = vec3(0.81, 0.80, 0.71);
uniform vec3 lagoon : source_color = vec3(0.40, 0.75, 0.75);
uniform vec3 reef : source_color = vec3(0.15, 0.55, 0.65);
uniform vec3 deep : source_color = vec3(0.09, 0.32, 0.48);
uniform vec3 sky_horizon : source_color = vec3(0.79, 0.88, 0.93);
uniform vec3 sky_zenith : source_color = vec3(0.24, 0.47, 0.76);
uniform vec3 sun_dir = vec3(0.41, 0.69, 0.59);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.8);
uniform float chop = 0.34;
uniform float reflect_amount = 0.85;

varying vec2 v_wp;
varying vec3 v_to_eye;
varying vec2 v_shore;

void vertex() {
	// The sea is one mesh in world coordinates.
	v_wp = VERTEX.xz;
	v_to_eye = CAMERA_POSITION_WORLD - VERTEX;
	v_shore = COLOR.rg;
}

void fragment() {
	float off = v_shore.g > 0.001 ? 12.0 - v_shore.g * 16.0 : v_shore.r * 60.0;
	float dist = length(v_to_eye);
	vec3 v = v_to_eye / dist;
	// Waves flatten with distance: a far one is smaller than a pixel.
	float calm = clamp(1.0 - dist / 260.0, 0.10, 1.0);
	vec4 n1 = texture(wave_normal, v_wp * 0.043 + vec2(TIME * 0.0075, TIME * 0.0042));
	vec4 n2 = texture(wave_normal, v_wp * 0.187 + vec2(-TIME * 0.016, TIME * 0.021));
	vec2 slope = ((n1.xy - 0.5) * 1.1 + (n2.xy - 0.5) * 0.9) * chop * calm;
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	float cosv = clamp(dot(v, n), 0.0, 1.0);
	float f1 = 1.0 - cosv;
	float f2 = f1 * f1;
	float fres = 0.02 + 0.98 * f2 * f2 * f1;
	vec3 r = reflect(-v, n);
	vec3 sky = mix(sky_horizon, sky_zenith, sqrt(clamp(abs(r.y), 0.0, 1.0)));
	float k1 = clamp(off * 0.25, 0.0, 1.0);
	float k2 = clamp((off - 4.0) * 0.0625, 0.0, 1.0);
	float k3 = clamp((off - 18.0) * 0.0143, 0.0, 1.0);
	// Patches of weed and coral, and light gathering in the shallows.
	float mottle = n1.x * 0.6 + n2.y * 0.4;
	vec3 body = mix(mix(mix(shoal, lagoon, k1), reef, k2), deep, k3);
	body *= 0.86 + 0.32 * mottle;
	float web = smoothstep(0.52, 0.60, n2.x) * (1.0 - smoothstep(0.52, 0.60, n1.y)) * (1.0 - k2);
	body += vec3(0.16, 0.18, 0.12) * web;
	vec3 h = normalize(v + sun_dir);
	float glint = pow(max(dot(n, h), 0.0), 320.0) * 6.0;
	vec3 col = body * (1.0 - fres) + sky * fres * reflect_amount + sun_color * glint;
	if (off < 11.0) {
		// Low surf: lines that roll in from ten metres out, steepen and tear.
		float phase = off * 0.21 + TIME * 0.105 + (n1.x - 0.5) * 0.9;
		float roll = fract(phase);
		float rise = 1.0 - smoothstep(6.5, 10.5, off);
		float crest = smoothstep(0.80, 0.97, roll) * (1.0 - smoothstep(0.97, 1.0, roll));
		float wash = (1.0 - smoothstep(0.0, 0.34, roll)) * smoothstep(0.50, 0.58, n2.y);
		float hem = 1.0 - smoothstep(0.0, 0.9, abs(off - 0.15 - 0.35 * sin(TIME * 0.62 + v_wp.x * 0.13)));
		float foam = clamp((crest * 0.95 + wash * 0.55) * rise + hem * 0.7 * smoothstep(0.44, 0.56, n2.x + 0.1), 0.0, 1.0);
		col = mix(col, vec3(0.93, 0.97, 0.97), foam * 0.82);
	}
	ALBEDO = col;
}
