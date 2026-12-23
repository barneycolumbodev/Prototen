// Shared by intact and wounded skins, coats, and the jet rig. Shape the
// existing fill in camera space. No outline pass, depth read or extra light.
// `body_light`: the map's own light where a dead man lies (Gore.lamp_light),
// faded in as the fill goes, so the wounds on him still show.
uniform vec3 body_light = vec3(0.0);
// The map's own light where he stands (PeopleLight, from the baked LightGrid):
// mean + slopes along the world's x, y and z. All zero: no grid on this map.
uniform vec3 place_mean = vec3(0.0);
uniform vec3 place_x = vec3(0.0);
uniform vec3 place_y = vec3(0.0);
uniform vec3 place_z = vec3(0.0);
// How far the fill and the rim take the colour of the place, and how much of its
// light he gets like the walls do (the lamps near him also light him live).
const float PLACE_HUE = 0.8;
const float PLACE_GAIN = 0.55;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

// What falls on a surface facing `wn` (world). For vertex(): it changes slowly
// over a body, so the pixels take it interpolated.
vec3 place_light(vec3 wn) {
	return max(place_mean + place_x * wn.x + place_y * wn.y + place_z * wn.z, vec3(0.0));
}

// Work from the geometric normal so cloth and hair detail don't sparkle.
// `place`: place_light on this side of him.
vec3 character_light(vec3 col, vec3 n, vec3 place, float facing, float distance_m, float ao) {
	float far_mix = smoothstep(2.0, 19.0, distance_m);
	float edge = 1.0 - facing;
	// Its colour at full brightness.
	float lit = dot(place, LUMA);
	vec3 hue = mix(vec3(1.0), min(place / (lit + 0.002), vec3(2.6)), PLACE_HUE * clamp(lit * 50.0, 0.0, 1.0));
	// A broad source above the right shoulder. Widen the glancing band
	// at range, when a cubic Fresnel highlight gets thinner than a pixel.
	float wrap = clamp(0.72 + dot(n.xy, vec2(0.34, 0.55)), 0.25, 1.22);
	float rim = edge * edge * mix(edge, 1.0, 0.48 + 0.52 * far_mix);
	rim *= wrap * rim_strength * rim_alive * mix(0.39, 1.32, far_mix);

	// Warm bounce from high camera left separates facial planes from the
	// cool edge. Lift dark cloth more than pale skin, retaining local AO.
	// The fill keeps its brightness everywhere, so he's as easy to find in a
	// dark corner as under a lamp. Its colour is the place's.
	float key = clamp(0.26 + dot(n, vec3(-0.34, 0.44, 0.68)), 0.12, 1.0);
	float fill = fill_light * mix(0.63, 1.12, far_mix) * (0.35 + 0.65 * rim_alive);
	vec3 bounce = col * (0.36 + 0.70 * key) * vec3(1.05, 1.0, 0.92);
	bounce += (min(col * 1.4, vec3(0.068)) + vec3(0.043, 0.049, 0.056)) * key * rim_alive;
	vec3 lying = col * body_light * (1.0 - rim_alive) * (0.22 + 0.48 * key);
	vec3 there = col * place * PLACE_GAIN * mix(0.35, 1.0, rim_alive);
	return (rim_color * hue * rim + bounce * hue * fill + lying + there) * mix(0.52, 1.0, ao);
}
