shader_type spatial;
// Moving leaves aren't present in the bake. A brushed panel catches the
// real lights over a broad reflection of the warm ceiling, with aged edges.
render_mode diffuse_lambert, specular_schlick_ggx;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xy;
	vec2 margin = vec2(0.495, 1.295) - abs(p);
	float edge = min(margin.x, margin.y);
	float grooves = 1.0 - smoothstep(0.004, 0.014, abs(edge - 0.073));
	float lip = 1.0 - smoothstep(0.003, 0.012, abs(edge - 0.085));
	float inset = smoothstep(0.078, 0.092, edge);
	float line = 1.0 - smoothstep(0.003, 0.009, abs(abs(p.y) - 0.73));
	float crest = abs(length(vec2(p.x, p.y - 0.09)) - 0.19);
	float ring = 1.0 - smoothstep(0.004, 0.011, min(crest, abs(crest - 0.026)));
	float fret = 1.0 - smoothstep(0.005, 0.011, abs(abs(p.x) + abs(p.y - 0.09) - 0.125));
	float etch = max(max(ring, fret), line * inset);
	float grain = fract((floor(p.y * 440.0) + floor(p.x * 6.0) * 0.06) * 0.618);
	float streak = 1.0 - smoothstep(0.0, 0.24, abs(p.x + 0.15 - VIEW.x * 0.48));
	vec3 brass = vec3(0.48, 0.258, 0.087) * (0.84 + grain * 0.15 + 0.17 * inset);
	ALBEDO = brass * (1.0 - 0.68 * grooves - 0.32 * etch);
	ROUGHNESS = 0.36 + grain * 0.09 - 0.17 * lip;
	METALLIC = 0.72;
	float pool = 0.12 + smoothstep(-1.3, 1.45, p.y) * (0.32 + 0.23 * streak);
	EMISSION = ALBEDO * (pool + lip * 0.63 + etch * 0.48) * smoothstep(0.0, 0.024, edge);
}
