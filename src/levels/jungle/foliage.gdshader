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
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded, shadows_disabled;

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
varying float v_light;
varying float v_fade;
varying vec3 v_view;

void vertex() {
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	v_light = CUSTOM0.x * light_scale * light_gain;
	v_light += shadow_lift / (1.0 + 4.0 * v_light);
	// Map cells sit at the origin unrotated: model space is world space.
	vec3 wp = VERTEX;
	float wgt = UV2.x;
	float ph = UV2.y;
	float t = TIME * wind_speed;
	vec3 sway = vec3(sin(t * 1.3 + ph + wp.x * 0.11) + 0.4 * sin(t * 3.7 + ph * 2.0),
			0.25 * sin(t * 2.1 + ph * 1.7),
			cos(t * 1.1 + ph * 1.3 + wp.z * 0.13) + 0.4 * sin(t * 4.3 + ph));
	wp += sway * wgt * wind_strength;
	VERTEX = wp;
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = distance(cam, wp);
	v_fade = smoothstep(fade_start, fade_end, d);
	v_view = normalize(wp - cam);
}

void fragment() {
	vec4 a = texture(albedo_arr, vec3(UV, v_layer));
	vec3 alb = a.rgb * COLOR.rgb * 2.0;
	float sunlit = clamp(v_light / 3.0, 0.0, 1.0);
	vec3 light = v_light * mix(sky_color, sun_color, sunlit);
	// Looking toward the sun through leaves: they glow yellow-green.
	float through = pow(max(dot(v_view, sun_dir), 0.0), 4.0) * translucency * sunlit;
	// unshaded: ALBEDO is the final colour (EMISSION is ignored)
	ALBEDO = alb * light + alb * vec3(1.0, 0.95, 0.5) * through * 2.0;
	ALPHA = a.a;
	ALPHA_SCISSOR_THRESHOLD = mix(alpha_cut, 1.02, v_fade);
}
