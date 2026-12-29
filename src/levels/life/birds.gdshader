shader_type spatial;
// A flock that takes off (Wildlife, docs/design.md §7.4). `age` is the time since; every
// bird has its own start, heading and beat, so nothing is moved from code.
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float age = -1.0;
uniform vec3 heading = vec3(0.0, 0.0, 1.0);
uniform vec3 tint : source_color = vec3(0.05, 0.055, 0.06);

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float t = max(age - own.x * 1.1, 0.0);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), heading));
	float speed = 7.0 + 3.5 * own.y;
	float gone = t * t / (t + 0.8);
	vec3 dir = normalize(heading + side * (own.z - 0.5) * 1.1 + vec3(0.0, 0.5 + 0.25 * own.w - 0.03 * t, 0.0));
	vec3 at = dir * speed * gone + side * sin(t * 1.3 + own.w * 6.0) * 0.8;
	vec3 fwd = normalize(dir * vec3(1.0, 0.6, 1.0));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	vec3 up = cross(fwd, right);
	float beat = sin(TIME * (17.0 + 5.0 * own.y) + own.w * 30.0) * (0.9 - 0.35 * smoothstep(2.0, 6.0, t));
	vec3 v = VERTEX;
	v.y += abs(v.x) * beat;
	v.x *= 1.0 - 0.25 * abs(beat);
	// Sitting, or gone: nothing of it.
	v *= step(0.001, t) * (1.0 - smoothstep(8.0, 10.0, t));
	VERTEX = (right * v.x + up * v.y + fwd * v.z) + at;
}

void fragment() {
	ALBEDO = tint;
}
