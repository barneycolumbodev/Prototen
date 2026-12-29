shader_type spatial;
// Deep Water's doors (BreachDoor): they move, so they aren't in the lightmap.
// The bake measured the light on each side of every closed door instead
// (`lit_front`, the side its local +Z faces, and `lit_back`); the mouldings
// are shaded in the vertex colours. Same texture array as the walls.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform float layer_gloss[40];
uniform float shadow_lift = 0.17;
uniform vec3 sky : source_color = vec3(0.6, 0.72, 0.85);
instance uniform vec3 lit_front = vec3(0.6);
instance uniform vec3 lit_back = vec3(0.3);

varying flat float v_layer;
varying flat float v_gloss;
varying vec3 v_light;
varying vec3 v_to_eye;
varying vec3 v_normal;

void vertex() {
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	float g = layer_gloss[int(v_layer)];
	v_gloss = g * g;
	vec3 l = mix(lit_back, lit_front, smoothstep(-0.6, 0.6, NORMAL.z));
	v_light = l + shadow_lift / (1.0 + 4.0 * l);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_to_eye = CAMERA_POSITION_WORLD - wp;
	v_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 alb = texture(albedo_arr, vec3(UV, v_layer)).rgb * COLOR.rgb * 2.0;
	vec3 v = normalize(v_to_eye);
	float f = 1.0 - clamp(abs(dot(v, normalize(v_normal))), 0.0, 1.0);
	float f2 = f * f;
	ALBEDO = alb * v_light + v_gloss * (0.04 + 0.96 * f2 * f2 * f) * sky * min(v_light, vec3(1.0));
}
