shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 source_chest;
uniform vec3 destination;
uniform float phase;
varying vec3 tint;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	// Each instance origin is a sample on the outgoing skeleton.
	vec3 path = destination - MODEL_MATRIX[3].xyz;
	vec3 axis = normalize(path + vec3(0.0001));
	vec3 side = normalize(cross(axis, vec3(0.001, 1.0, 0.0)));
	vec3 up = cross(side, axis);
	float time = clamp((phase - seed.x * 0.40) / 0.60, 0.0, 1.0);
	float f = smoothstep(0.09, 1.0, time);
	float open = sin(PI * time);
	// Collect the silhouette into three twisting currents. Some grains
	// keep their wider orbit until they hit the receiver.
	float gather = smoothstep(0.06, 0.46, time);
	float lane = floor(seed.y * 3.0) / 3.0;
	float a = mix(seed.y, lane, gather * 0.84) * TAU + f * 8.0;
	float radius = (0.19 + seed.z * seed.z * 0.47) * open * (1.0 - f * 0.80);
	vec3 offset = (side * cos(a) + up * sin(a)) * radius;
	offset += (source_chest - MODEL_MATRIX[3].xyz) * gather * (1.0 - f) * 0.88;
	offset.y += sin(PI * f) * min(length(path) * 0.095, 1.4);
	float size = (0.010 + 0.018 * seed.w) * smoothstep(0.0, 0.06, time) * (1.0 - smoothstep(0.9, 1.0, time));
	float streak = 1.0 + min(length(path), 40.0) * 0.64 * open * open;
	vec3 shape = side * VERTEX.x + up * VERTEX.y + axis * VERTEX.z * streak;
	VERTEX = transpose(mat3(MODEL_MATRIX)) * (path * f + offset + size * shape);
	tint = mix(vec3(0.02, 0.06, 0.07), vec3(0.06, 1.6, 1.1), step(0.37, seed.w));
	tint += vec3(1.2, 1.5, 1.4) * step(0.86, seed.z) * open;
}

void fragment() {
	ALBEDO = tint;
}
