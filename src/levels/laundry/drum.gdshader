shader_type spatial;
// The washing going round in every running machine (Drums): one mesh, one draw
// call, turned here so nothing has to be moved each frame.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform float cloth_layer = 31.0;
// The corner of the atlas each load is cut from: x, y, width, height.
uniform vec4 rects[4];
// What light gets in through the door.
uniform vec3 light = vec3(0.34, 0.30, 0.25);

varying vec2 v_uv;
varying float v_shade;

void vertex() {
	// x: turns a second, y: where it starts, z: which load.
	float turn = TIME * INSTANCE_CUSTOM.x * TAU + INSTANCE_CUSTOM.y;
	// A full drum lifts its load and drops it: round, but not evenly.
	turn += 0.35 * sin(turn);
	float c = cos(turn);
	float s = sin(turn);
	VERTEX.xy = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy + vec2(0.0, -0.10);
	NORMAL.xy = mat2(vec2(c, s), vec2(-s, c)) * NORMAL.xy;
	vec4 r = rects[int(INSTANCE_CUSTOM.z + 0.5)];
	v_uv = r.xy + UV * r.zw;
	v_shade = mix(0.35, 1.0, smoothstep(-0.9, 0.5, VERTEX.z * 2.0 + VERTEX.y * 0.4));
}

void fragment() {
	vec3 alb = texture(albedo_arr, vec3(v_uv, cloth_layer)).rgb;
	ALBEDO = alb * 0.6;
	ROUGHNESS = 1.0;
	EMISSION = alb * light * v_shade;
}
