// Lamps that were shot out (BreakableLamps): their glass stops glowing.
// xyz: where, w: the fixture's radius squared. Per vertex, and only for the
// few that glow; with none broken it's one comparison.
const int MAX_LAMPS_OUT = 24;
uniform vec4 lamps_out[MAX_LAMPS_OUT];
uniform int lamps_out_count = 0;

float still_lit(float glow, vec3 at) {
	if (lamps_out_count > 0 && glow > 0.0) {
		for (int i = 0; i < lamps_out_count; i++) {
			vec3 d = at - lamps_out[i].xyz;
			if (dot(d, d) < lamps_out[i].w) {
				return 0.0;
			}
		}
	}
	return glow;
}
