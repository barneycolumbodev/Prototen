shader_type canvas_item;

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float rim = smoothstep(0.60, 1.35, length(p));
	COLOR = vec4(mix(vec3(1.0, 0.42, 0.09), vec3(0.82, 0.04, 0.015), rim), COLOR.a * rim * rim * 0.36);
}
