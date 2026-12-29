// Both human skins use the same four rest-space channels. A cold track
// encodes minus half the measured path length instead of ember intensity.
// Ignore distant fragments before evaluating noise on a small area of skin.
uniform vec4 holes[4];
uniform vec4 hole_dirs[4];
uniform int hole_count = 0;

void wound_channels(vec3 p, out float scorch, out float ember, out float edge, out float lip) {
	scorch = 0.0;
	ember = 0.0;
	edge = 0.0;
	lip = 0.0;
	for (int i = 0; i < 4; i++) {
		if (i >= hole_count) {
			break;
		}
		vec3 offset = p - holes[i].xyz;
		vec3 axis = hole_dirs[i].xyz;
		float along = dot(offset, axis);
		float radius = holes[i].w;
		float half_path = -hole_dirs[i].w;
		if (abs(along) > (half_path > 0.0 ? half_path + 0.045 : 0.4)) {
			continue;
		}
		vec3 radial = offset - axis * along;
		float r2 = dot(radial, radial);
		if (r2 > 12.25 * radius * radius) {
			continue;
		}
		float r = sqrt(r2);
		if (radius < 0.0) {
			// The far face opens wider. The rim goes from a dark concave
			// inner edge to a thin wet lip, then into the surrounding stain.
			float t = half_path > 0.0 ? smoothstep(-half_path, half_path, along) : 0.5;
			// Grain is at most 1. Once d reaches 1 both the dark edge and
			// the lip are zero. Include the 5 mm floor in d's denominator.
			float widest = -radius * mix(0.78, 1.32, t) * 1.27;
			if (r > widest + max(widest, 0.005)) {
				continue;
			}
			float grain = vnoise(p * 86.0);
			float torn = -radius * mix(0.78, 1.32, t) * (0.74 + grain * 0.52);
			if (r < torn) {
				discard;
			}
			float d = (r - torn) / max(torn, 0.005);
			edge = max(edge, 1.0 - smoothstep(0.12, 1.0, d));
			lip = max(lip, smoothstep(0.0, 0.26, d) * (1.0 - smoothstep(0.26, 0.65, d)) * (0.45 + grain));
		} else {
			if (r < radius) {
				discard;
			}
			scorch = max(scorch, 1.0 - smoothstep(radius, radius * 1.9, r));
			ember = max(ember, (1.0 - smoothstep(radius, radius * 1.35, r)) * hole_dirs[i].w);
		}
	}
}

vec3 channel_colour(vec3 col, float scorch, float edge, float lip) {
	col = mix(col, vec3(0.025, 0.018, 0.012), scorch);
	vec3 tissue = mix(vec3(0.034, 0.001, 0.003), vec3(0.41, 0.038, 0.023), lip);
	return mix(col, tissue, edge);
}
