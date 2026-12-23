shader_type spatial;
// Red Teak's leaves, fronds, rice and grass: alpha-cut cards from the
// foliage atlases in the map's texture array. Lit per vertex by the bake
// (CUSTOM0.x = the light at that corner, both faces, shadowed by the
// canopy), coloured between sky and sun by how much light there is, with a
// little extra where the sun shines through a leaf from behind. Unshaded:
// no real-time lights, so one card costs a texture read and a discard.
// Wind: UV2.x is how much a vertex sways (0 at a stem), UV2.y its phase.
// Far away the cut-off rises so cards thin out instead of popping
// (fade_start/fade_end; grass sets them short).
// With 4x MSAA the cut-out edge is spread over the samples (alpha to
// coverage), so leaves get the same smooth edges as walls.
// The edge is worked out here, not with ALPHA_ANTIALIASING_EDGE: the engine
// does that in 16 bits, and a 16-bit derivative isn't valid on the phone's GPU.
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded, shadows_disabled, alpha_to_coverage;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform vec3 sky_color : source_color = vec3(0.62, 0.74, 0.92);
uniform vec3 sun_dir = vec3(0.6, 0.74, 0.22);
uniform float light_scale = 4.0;
uniform float light_gain = 1.0;
uniform float shadow_lift = 0.0;
uniform float translucency = 0.6;
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.0;
uniform float fade_start = 400.0;
uniform float fade_end = 500.0;
uniform float alpha_cut = 0.5;

varying flat float v_layer;
varying vec3 v_tint;
varying float v_thresh;

void vertex() {
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	float v_light = CUSTOM0.x * light_scale * light_gain;
	v_light += shadow_lift / (1.0 + 4.0 * v_light);
	// Map cells sit at the origin unrotated: model space is world space.
	vec3 wp = VERTEX;
	float wgt = UV2.x;
	if (wgt > 0.001) {
		float ph = UV2.y;
		float t = TIME * wind_speed;
		float s1 = sin(t * 1.3 + ph + wp.x * 0.11);
		float s2 = sin(t * 2.7 + ph * 1.7 + wp.z * 0.13);
		// Long gusts cross nearby trees together. Flutter rides that
		// shared wind and the stems stay pinned to the baked ground.
		float gust = sin(dot(wp.xz, vec2(0.23, 0.11)) - t * 1.12);
		vec3 sway = vec3(s1 + 0.32 * s2, 0.14 * s2, s2 * 0.67 - 0.28 * s1);
		sway = sway * (0.74 + 0.26 * gust) + vec3(0.39, -0.09, 0.23) * gust;
		wp += sway * (wgt * wind_strength);
		VERTEX = wp;
	}
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to_v = wp - cam;
	float d = length(to_v);
	vec3 view_dir = to_v / max(d, 0.001);
	float sunlit = clamp(v_light * (1.0 / 3.0), 0.0, 1.0);
	vec3 light = v_light * mix(sky_color, sun_color, sunlit);
	// Looking toward the sun through leaves: they glow yellow-green.
	float nd = max(dot(view_dir, sun_dir), 0.0);
	float nd2 = nd * nd;
	float through = (nd2 * nd2) * translucency * sunlit;
	v_tint = (COLOR.rgb * 2.0) * (light + vec3(1.0, 0.95, 0.5) * (through * 2.0));
	v_thresh = mix(alpha_cut, 1.02, smoothstep(fade_start, fade_end, d));
}

void fragment() {
	vec4 a = texture(albedo_arr, vec3(UV, v_layer));
	// unshaded: ALBEDO is the final colour (EMISSION is ignored)
	ALBEDO = a.rgb * v_tint;
	// The edge sits at v_thresh: drop what is well outside it, fade across it.
	vec2 texel = UV * vec2(textureSize(albedo_arr, 0).xy);
	vec2 dx = dFdx(texel);
	vec2 dy = dFdy(texel);
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	float edge = a.a * (1.0 + mip * 0.25);
	edge = clamp((edge - clamp(v_thresh, 0.0, 1.0)) / max(fwidth(edge), 0.0001) + 0.5, 0.0, 1.0);
	if (a.a < v_thresh - 0.25 || edge < 0.02) {
		discard;
	}
	ALPHA = edge;
}
