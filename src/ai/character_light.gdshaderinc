// Shared by intact and wounded skins, coats, and the jet rig. Shape the
// existing fill in camera space. No outline pass, depth read or extra light.
// `body_light`: the map's own light where a dead man lies (Gore.lamp_light),
// faded in as the fill goes, so the wounds on him still show.
uniform vec3 body_light = vec3(0.0);
// Work from the geometric normal so cloth and hair detail don't sparkle.
vec3 character_light(vec3 col, vec3 n, float facing, float distance_m, float ao) {
	float far_mix = smoothstep(2.0, 19.0, distance_m);
	float edge = 1.0 - facing;
	// A broad source above the right shoulder. Widen the glancing band
	// at range, when a cubic Fresnel highlight gets thinner than a pixel.
	float wrap = clamp(0.72 + dot(n.xy, vec2(0.34, 0.55)), 0.25, 1.22);
	float rim = edge * edge * mix(edge, 1.0, 0.48 + 0.52 * far_mix);
	rim *= wrap * rim_strength * rim_alive * mix(0.39, 1.32, far_mix);

	// Warm bounce from high camera left separates facial planes from the
	// cool edge. Lift dark cloth more than pale skin, retaining local AO.
	float key = clamp(0.26 + dot(n, vec3(-0.34, 0.44, 0.68)), 0.12, 1.0);
	float fill = fill_light * mix(0.63, 1.12, far_mix) * (0.35 + 0.65 * rim_alive);
	vec3 bounce = col * (0.36 + 0.70 * key) * vec3(1.05, 1.0, 0.92);
	bounce += (min(col * 1.4, vec3(0.068)) + vec3(0.043, 0.049, 0.056)) * key * rim_alive;
	vec3 lying = col * body_light * (1.0 - rim_alive) * (0.22 + 0.48 * key);
	return (rim_color * rim + bounce * fill + lying) * mix(0.52, 1.0, ao);
}
