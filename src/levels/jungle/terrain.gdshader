shader_type spatial;
// Red Teak's ground (raw_assets/levels/jungle/build.py): four photo-scanned
// layers from the map's texture array (laterite, grass, leaf litter, mud)
// blended by per-vertex weights (COLOR.rgb; mud is what's left), sharpened by
// a height blend so dirt shows between grass tufts instead of a smear. Lit by
// its own baked lightmap (terrain_lightmap.png, a top-down mapping in UV2),
// the same sqrt encoding as the world shader. Alpha holds soil variation and water,
// so shallow pools need no extra surfaces, textures or transparency pass.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lightmap : hint_default_black, filter_linear_mipmap, repeat_disable;
// texture-array layer of each ground layer, and its tile size (m)
uniform vec4 layers = vec4(0.0, 1.0, 2.0, 3.0);
uniform vec4 tiles = vec4(3.0, 4.0, 2.5, 3.0);
uniform float lm_max = 8.0;
uniform float lm_gain = 1.0;
// Raises deep shade (under the canopy) for playability: lm + lift / (1 + 4 lm).
uniform float shadow_lift = 0.0;
uniform float blend_sharp = 0.76;
uniform int debug_view = 0;
uniform vec3 sun_dir = vec3(0.6, 0.74, 0.22);
uniform vec3 sky_horizon : source_color = vec3(0.62, 0.7, 0.76);
uniform vec3 sky_zenith : source_color = vec3(0.2, 0.36, 0.66);
uniform float puddle_reflect = 0.75;

varying vec3 to_eye;

void vertex() {
	// All map cells share world coordinates.
	to_eye = CAMERA_POSITION_WORLD - VERTEX;
}

void fragment() {
	vec4 w = vec4(COLOR.rgb, max(0.0, 1.0 - COLOR.r - COLOR.g - COLOR.b));
	vec4 bake = texture(lightmap, UV2);
	// The dry range of the mask roughens the borders before picking
	// layers. Leave pure materials at full coverage and keep wet banks bare.
	float soil = min(bake.a, 0.36) - 0.18;
	w *= 1.0 + soil * vec4(2.8, -3.4, -1.6, 1.7);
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
		// Work in perceptual brightness here. Linear soil values (~0.05)
		// barely perturb the edge, leaving the metre grid visible.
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
	if (bake.a > 0.4) {
		// Mud breaks through at the shoreline. Only the water catches sky,
		// strongest at grazing angles and dimmed under the canopy.
		float pool = smoothstep(0.4, 0.93, bake.a - alb.r * 0.42);
		vec3 eye = normalize(to_eye);
		float up = clamp(eye.y, 0.0, 1.0);
		float f = 1.0 - up;
		float fresnel = 0.06 + 0.94 * f * f * f * f * f;
		vec3 sky = mix(sky_horizon, sky_zenith, sqrt(up));
		float sky_light = clamp(lm.g * 1.4, 0.24, 1.0);
		float spec = max(dot(eye, sun_dir * vec3(-1.0, 1.0, -1.0)), 0.0);
		vec3 reflected = sky * fresnel + vec3(1.0, 0.89, 0.64) * pow(spec, 96.0);
		col = mix(col, col * 0.38 + reflected * puddle_reflect * sky_light, pool);
	}
	if (debug_view == 1) {
		col = alb;
	} else if (debug_view == 2) {
		col = lm * 0.5;
	}
	ALBEDO = col;
}
