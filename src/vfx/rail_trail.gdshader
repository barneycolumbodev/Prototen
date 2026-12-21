shader_type spatial;
// Railgun ionized-air trail (src/weapons/ballistics.gd). Each segment is a
// 1x1 quad stretched along its local Y (MODEL_MATRIX[1] = the segment, its
// X column length = half width). The vertex stage turns it to face the
// camera around that axis, so it keeps its width even when you look straight
// down the shot (first person). A flash along the path collapses into a torn vapour wake.
// The heavier HK-09 retains its travelling filaments. Alpha-blended so it
// reads against bright skies too.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform vec4 color : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float fade = 1.0;
uniform float age = 0.0;
uniform bool slug = false;
uniform vec3 muzzle;

varying vec3 world_pos;

void vertex() {
	vec3 axis = MODEL_MATRIX[1].xyz;
	float half_width = length(MODEL_MATRIX[0].xyz);
	vec3 p = MODEL_MATRIX[3].xyz + axis * VERTEX.y;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 side = cross(normalize(axis), normalize(cam - p));
	side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	world_pos = p + side * VERTEX.x * 2.0 * half_width;
	VERTEX = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float d = abs(UV.x - 0.5) * 2.0;
	float halo = exp(-d * d * 3.5) - 0.03;
	float metres = distance(world_pos, muzzle);
	if (slug) {
		// The ion sheath breaks into two rippling filaments as it cools.
		float wave = sin(metres * 11.0 - age * 28.0);
		float beads = 0.75 + 0.25 * sin(dot(world_pos, vec3(23.0, 29.0, 31.0)) - age * 25.0);
		float thread = 1.0 - smoothstep(0.0, 0.11, abs(d - 0.57 - wave * 0.16));
		float spine = 1.0 - smoothstep(0.04, 0.25, d);
		ALBEDO = color.rgb * (1.35 + thread * 0.65) + vec3(0.21, 1.6, 1.8) * spine;
		ALPHA = clamp(halo * 0.72 + spine + 0.65 * thread * beads, 0.0, 1.0) * fade;
	} else {
		// A straight, hot thread lasts a few frames. The cooler air breaks
		// up at two different scales as the ribbon widens.
		float hot = 1.0 - smoothstep(0.018, 0.095, age);
		float core = 1.0 - smoothstep(0.04, 0.31, d);
		float eddy = sin(metres * 5.7 - age * 9.0) * sin(metres * 17.3 + age * 13.0);
		float vapour = max(halo, 0.0) * (0.34 + 0.26 * eddy);
		ALBEDO = mix(color.rgb, vec3(1.65, 1.59, 1.46), core * hot);
		ALPHA = min(1.0, vapour + hot * core) * fade;
	}
}
