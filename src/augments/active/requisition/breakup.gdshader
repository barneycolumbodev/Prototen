shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float phase;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = fract(floor(pos * 34.0) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	float cell = fract((p.x + p.y) * p.z);
	float life = cell - phase * 2.65;
	if (life < 0.0) { discard; }
	float rim = 1.0 - abs(dot(VIEW, NORMAL));
	vec3 cold = vec3(0.022, 0.045, 0.058) * (0.6 + cell * 1.7);
	float heat = 1.0 - smoothstep(0.04, 0.3, life);
	ALBEDO = cold + vec3(0.16, 1.4, 1.1) * (heat + 0.43 * rim * rim);
}
