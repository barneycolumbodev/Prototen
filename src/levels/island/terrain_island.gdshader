shader_type spatial;
// Deep Water's ground (raw_assets/levels/island/build.py): sand, lawn, leaf
// litter and stony earth from the map's texture array, blended by painted
// weights (COLOR.rgb; earth is what's left) with a height blend, lit by its
// own top-down lightmap (UV2; alpha roughens the borders). As Red Teak's
// terrain.gdshader without the puddles, and with a shore: the sand darkens
// where the sea has been, and a thin sheet of water runs up it and back,
// lace at its edge.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lightmap : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// texture-array layer of each ground layer, and its tile size (m)
uniform vec4 layers = vec4(0.0, 1.0, 2.0, 3.0);
uniform vec4 tiles = vec4(3.0, 4.0, 2.5, 3.0);
uniform float lm_max = 8.0;
uniform float lm_gain = 1.0;
uniform float shadow_lift = 0.0;
uniform float blend_sharp = 0.5;
uniform int debug_view = 0;
uniform vec3 sun_dir = vec3(0.41, 0.69, 0.59);
uniform vec3 sky_horizon : source_color = vec3(0.79, 0.88, 0.93);
uniform vec3 sky_zenith : source_color = vec3(0.24, 0.47, 0.76);
uniform float puddle_reflect = 0.75;

varying vec3 to_eye;
varying float height;

void vertex() {
	// All map cells share world coordinates.
	to_eye = CAMERA_POSITION_WORLD - VERTEX;
	height = VERTEX.y;
}

void fragment() {
	vec4 w = vec4(COLOR.rgb, max(0.0, 1.0 - COLOR.r - COLOR.g - COLOR.b));
	vec4 bake = texture(lightmap, UV2);
	float soil = min(bake.a, 0.36) - 0.18;
	w *= 1.0 + soil * vec4(2.0, -2.6, -1.6, 2.4);
	vec2 p = UV;
	// Explicit gradients keep mip selection clean across layer boundaries and branches.
	vec2 dpx = dFdx(p);
	vec2 dpy = dFdy(p);
	// Pick the two strongest layers (nearly every ground spot is one or two).
	float w0 = w.x; float l0 = layers.x; float t0 = tiles.x;
	float w1 = w.y; float l1 = layers.y; float t1 = tiles.y;
	if (w1 > w0) {
		float tw = w0; w0 = w1; w1 = tw;
		float tl = l0; l0 = l1; l1 = tl;
		float tt = t0; t0 = t1; t1 = tt;
	}
	if (w.z > w0) {
		w1 = w0; l1 = l0; t1 = t0;
		w0 = w.z; l0 = layers.z; t0 = tiles.z;
	} else if (w.z > w1) {
		w1 = w.z; l1 = layers.z; t1 = tiles.z;
	}
	if (w.w > w0) {
		w1 = w0; l1 = l0; t1 = t0;
		w0 = w.w; l0 = layers.w; t0 = tiles.w;
	} else if (w.w > w1) {
		w1 = w.w; l1 = layers.w; t1 = tiles.w;
	}
	float inv_t0 = 1.0 / t0;
	vec3 a0 = textureGrad(albedo_arr, vec3(p * inv_t0, l0), dpx * inv_t0, dpy * inv_t0).rgb;
	vec3 alb = a0;
	if (w1 > 0.03) {
		float inv_t1 = 1.0 / t1;
		vec3 a1 = textureGrad(albedo_arr, vec3(p * inv_t1, l1), dpx * inv_t1, dpy * inv_t1).rgb;
		float h0 = w0 + sqrt(dot(a0, vec3(0.33))) * blend_sharp;
		float h1 = w1 + sqrt(dot(a1, vec3(0.33))) * blend_sharp;
		float m = max(h0, h1) - 0.24;
		float b0 = max(h0 - m, 0.0);
		float b1 = max(h1 - m, 0.0);
		alb = (a0 * b0 + a1 * b1) / max(b0 + b1, 1e-4);
	}
	vec3 lm = bake.rgb;
	lm = lm * lm * lm_max * lm_gain;
	lm += shadow_lift / (1.0 + 4.0 * lm);
	// unshaded: ALBEDO is the final linear HDR colour
	vec3 col = alb * lm;
	if (height < 0.42) {
		float wet = 1.0 - smoothstep(0.10, 0.38, height);
		vec3 eye = normalize(to_eye);
		float up = clamp(eye.y, 0.0, 1.0);
		float f = 1.0 - up;
		float fresnel = 0.05 + 0.95 * f * f * f * f * f;
		vec3 sky = mix(sky_horizon, sky_zenith, sqrt(up));
		col = col * (1.0 - 0.5 * wet) + sky * (wet * 0.35 * fresnel * puddle_reflect);
		// The swash: each stretch of beach has its own time.
		float beat = TIME * 0.62 + dot(p, vec2(0.13, -0.09));
		float run = 0.055 + 0.115 * (0.5 + 0.5 * sin(beat)) * (0.7 + 0.3 * sin(beat * 0.37 + p.x * 0.05));
		vec2 n = textureGrad(wave_normal, p * 0.31 + vec2(0.0, TIME * 0.015), dpx * 0.31, dpy * 0.31).xy;
		run += (n.x - 0.5) * 0.05;
		float depth = run - height;
		if (depth > -0.012) {
			float film = clamp(depth / 0.07, 0.0, 1.0);
			vec3 water = vec3(0.20, 0.56, 0.54) * lm.g * 0.42 + sky * fresnel * 0.8;
			col = mix(col, water, film * 0.55);
			float lace = smoothstep(0.42, 0.62, textureGrad(wave_normal, p * 0.83 - vec2(TIME * 0.02), dpx * 0.83, dpy * 0.83).y + 0.35 * (1.0 - film));
			float edge = 1.0 - smoothstep(0.0, 0.045, abs(depth - 0.006));
			col = mix(col, vec3(0.92, 0.96, 0.96) * min(lm.g, 1.3) * 0.72, clamp(edge * 0.85 + lace * 0.35 * (1.0 - film), 0.0, 0.9));
		}
	}
	if (debug_view == 1) {
		col = alb;
	} else if (debug_view == 2) {
		col = lm * 0.5;
	}
	ALBEDO = col;
}
