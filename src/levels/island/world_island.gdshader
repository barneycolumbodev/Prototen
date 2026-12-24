shader_type spatial;
// Deep Water's static world (the House, the Pavilion, boats, rocks, props):
// unshaded baked daylight like world_jungle.gdshader, plus the one thing this
// island is about, polish. Each texture layer has a gloss (materials.json):
// marble, lacquer, glazed roof tiles and brass mirror a sky gradient at a
// glancing angle and catch the sun where the lightmap says the sun reaches.
// CUSTOM0.y is how much open sky a corner sees (baked), so a floor indoors
// mirrors its own dim room and not the sky. No ORM array: the cavities are in
// the albedo. The normal array (half size) bends the baked light: the part of
// it that is sun by the angle to the sun, the rest by how far the surface
// turns to the sky. There are no tangents in the mesh; the frame comes from
// the way the texture runs across the screen.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D lightmap : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float layer_gloss[40];
uniform float brass_layer = -1.0;
uniform float lm_max = 8.0;
uniform float lm_gain = 1.0;
uniform float emission_gain = 1.0;
uniform float ambient_mix = 0.0;
uniform float shadow_lift = 0.0;
uniform vec3 sun_dir = vec3(0.41, 0.69, 0.59);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.8);
uniform vec3 sky_horizon : source_color = vec3(0.79, 0.88, 0.93);
uniform vec3 sky_zenith : source_color = vec3(0.24, 0.47, 0.76);
uniform float reflect_gain = 1.0;
// how much of the relief shows (0 = none)
uniform float relief = 1.0;
// 0 = normal, 1 = albedo only, 2 = lightmap only, 3 = UV (debug captures)
uniform int debug_view = 0;

varying flat float v_layer;
varying flat float v_gloss;
varying float v_emit;
varying float v_open;
varying vec3 v_to_eye;
varying vec3 v_normal;

void vertex() {
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	float g = layer_gloss[int(v_layer)];
	v_gloss = g * g;
	v_emit = CUSTOM0.x;
	v_open = clamp(CUSTOM0.y * 2.2, 0.0, 1.0);
	// Map cells sit at the origin unrotated: model space is world space.
	v_to_eye = CAMERA_POSITION_WORLD - VERTEX;
	v_normal = NORMAL;
}

void fragment() {
	vec4 a = texture(albedo_arr, vec3(UV, v_layer));
	vec3 alb = a.rgb * COLOR.rgb * 2.0;
	vec3 lm = texture(lightmap, UV2).rgb;
	lm = lm * lm * lm_max * lm_gain;
	vec3 bare = lm;
	vec3 flat_n = normalize(v_normal);
	vec3 n = flat_n;
	float sunlit = clamp((dot(bare, vec3(0.3333)) - 0.55) * 2.2, 0.0, 1.0);
	vec2 bump = texture(normal_arr, vec3(UV, v_layer)).xy * 2.0 - 1.0;
	{
		vec3 px = dFdx(v_to_eye);
		vec3 py = dFdy(v_to_eye);
		vec2 tx = dFdx(UV);
		vec2 ty = dFdy(UV);
		// across and up the texture, in the world; images run down, normals point up
		vec3 cx = cross(py, flat_n);
		vec3 cy = cross(flat_n, px);
		vec3 t = cx * tx.x + cy * ty.x;
		vec3 b = cx * tx.y + cy * ty.y;
		// v_to_eye runs against the position, and the screen's y may run either way
		float k = relief * (dot(px, cx) < 0.0 ? 1.0 : -1.0) * inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-20));
		n = normalize(flat_n + (t * bump.x - b * bump.y) * k);
		float ndl = max(dot(flat_n, sun_dir), 0.12);
		float turn = clamp(dot(n, sun_dir) / ndl, 0.25, 1.9);
		lm *= mix(1.0 + (n.y - flat_n.y) * 0.9 + (dot(n, flat_n) - 1.0) * 0.8, turn, sunlit * 0.8);
	}
	lm += shadow_lift / (1.0 + 4.0 * lm);
	// unshaded: ALBEDO is the final linear HDR colour (fog + tonemap still run)
	vec3 col = alb * lm + alb * a.a * v_emit * emission_gain;
	if (v_gloss > 0.012) {
		vec3 v = normalize(v_to_eye);
		vec3 r = reflect(-v, n);
		float f = 1.0 - clamp(dot(v, n), 0.0, 1.0);
		float f2 = f * f;
		float fresnel = 0.04 + 0.96 * f2 * f2 * f;
		vec3 sky = mix(sky_horizon, sky_zenith, sqrt(clamp(r.y, 0.0, 1.0)));
		vec3 env = mix(bare * 0.35, sky, v_open);
		float ndh = max(dot(n, normalize(v + sun_dir)), 0.0);
		float tight = pow(ndh, 72.0) * sunlit;
		if (abs(v_layer - brass_layer) < 0.5) {
			col = alb * (0.35 * lm + 1.15 * env) + alb * tight * 3.0;
		} else {
			col += v_gloss * (fresnel * env * reflect_gain + sun_color * tight * 1.6);
		}
	}
	if (debug_view == 1) {
		col = alb;
	} else if (debug_view == 3) {
		col = vec3(fract(UV), 0.0);
	} else if (debug_view == 2) {
		col = lm * 0.5;
	}
	ALBEDO = col;
}
