shader_type spatial;
// Red Teak static world geometry (buildings, props, tree trunks, logs):
// unshaded baked daylight variant of world_dry.gdshader. All direct and sky
// bounce light is in the baked lightmap (UV2, sqrt-encoded) and micro-AO
// comes from orm_arr.r, so skipping normal maps and Godot's Mobile PBR
// lighting/IBL loop eliminates both fragment cost and ~25 MB of normal VRAM.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray orm_arr : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D lightmap : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float lm_max = 8.0;
uniform float lm_gain = 1.0;
uniform float emission_gain = 1.0;
uniform float ambient_mix = 0.0;
uniform float shadow_lift = 0.0;
// 0 = normal, 1 = albedo only, 2 = lightmap only, 3 = UV (debug captures)
uniform int debug_view = 0;

varying flat float v_layer;
varying float v_emit;
varying float v_clearance;

void vertex() {
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	v_emit = CUSTOM0.x;
	v_clearance = CUSTOM0.y;
}

void fragment() {
	vec3 uvw = vec3(UV, v_layer);
	vec4 a = texture(albedo_arr, uvw);
	vec2 orm = texture(orm_arr, uvw).rg;
	float ao = orm.r;
	vec3 alb = a.rgb * COLOR.rgb * 2.0;

	// The same clay washes onto the bottom of every stilt, tyre, rock and
	// trunk. Use the existing roughness and cavities to break the tide line.
	float grime = 1.0 - smoothstep(0.035, 0.43, v_clearance + 0.32 * (ao - orm.g));
	alb = mix(alb, alb * vec3(0.56, 0.44, 0.32) + vec3(0.022, 0.009, 0.004), grime);

	vec3 lm = texture(lightmap, UV2).rgb;
	lm = lm * lm * lm_max * lm_gain;
	lm += shadow_lift / (1.0 + 4.0 * lm);
	float micro_ao = mix(1.0, ao, 0.85);

	// unshaded: ALBEDO is the final linear HDR colour (fog + tonemap still run)
	vec3 col = alb * lm * micro_ao + alb * a.a * v_emit * emission_gain;
	if (debug_view == 1) {
		col = alb;
	} else if (debug_view == 3) {
		col = vec3(fract(UV), 0.0);
	} else if (debug_view == 2) {
		col = lm * 0.5;
	}
	ALBEDO = col;
}
