shader_type spatial;
// Fresh blood over the operative's suit (docs/design.md §5.11): one more pass
// of the body's own mesh while he dies, gone when he's back. Runs and patches
// from two octaves of value noise in the suit's texture space, so it needs no
// map of its own. Lit like the blood on the floor (blood_decal.gdshader).
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, shadows_disabled;

// 0 clean, 1 soaked.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lamp = vec3(0.12);
uniform float seed = 0.0;
uniform float grain = 27.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * grain + seed;
	float n = noise(p) * 0.62 + noise(p * 3.1 + 7.0) * 0.26 + noise(p * 9.7) * 0.12;
	float edge = 1.0 - amount * 0.7;
	float cover = smoothstep(edge, edge + 0.07, n);
	float thick = smoothstep(edge + 0.04, edge + 0.3, n);
	ALBEDO = mix(vec3(0.075, 0.0024, 0.003), vec3(0.024, 0.0006, 0.0012), thick);
	ALPHA = cover * mix(0.8, 0.97, thick);
	ROUGHNESS = mix(0.36, 0.2, thick);
	SPECULAR = 0.35;
	EMISSION = lamp * ALBEDO;
}
