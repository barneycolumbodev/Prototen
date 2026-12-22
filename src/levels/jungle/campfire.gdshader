shader_type spatial;
// In the tripod's fire pit. Layered flame sheets around the logs, with
// individual lifetimes and a common draft. The smoke rises from the pot.
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

varying float life;
varying float phase;

void vertex() {
	phase = float(INSTANCE_ID) * 2.4;
	life = fract(TIME * (1.67 + 0.23 * sin(phase)) + float(INSTANCE_ID) * 0.618);
	float h = 1.0 - UV.y;
	float pulse = sin(life * PI);
	VERTEX.x *= 0.4 + 0.6 * pulse;
	VERTEX.y = (h * (0.43 + 0.44 * pulse) + 0.2 * life) * 0.44;
	// Curled tip, with sides opening towards the camera.
	vec3 centre = MODELVIEW_MATRIX[3].xyz;
	centre.x += VERTEX.x + h * h * (0.07 * sin(phase + life * 5.0) + 0.03);
	centre.y += VERTEX.y;
	POSITION = PROJECTION_MATRIX * vec4(centre, 1.0);
}

void fragment() {
	float h = 1.0 - UV.y;
	float bend = sin(8.0 * h + phase - life * 7.0);
	float x = abs(UV.x * 2.0 - 1.0 + 0.23 * bend * h);
	float core = max(0.0, 1.0 - x - 0.82 * h);
	float alpha = (1.0 - smoothstep(0.1, 1.0, x + h * h * 0.78)) * (1.0 - h * h);
	ALBEDO = mix(vec3(1.1, 0.091, 0.002), vec3(2.4, 1.04, 0.13), core * core);
	ALPHA = alpha * (4.0 * life * (1.0 - life));
}
