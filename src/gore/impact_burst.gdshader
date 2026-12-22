shader_type spatial;
// Sixteen narrow strips per impact (ImpactBursts). The instance transform
// carries launch data. X = direction, Y = (birth, lifetime, reach),
// Z = (exit, seed, rise time), origin = world-space contact.
render_mode skip_vertex_transform, cull_disabled, diffuse_lambert, shadows_disabled;

uniform float now = 0.0;
uniform float jets = 16.0;
uniform vec3 tint : source_color = vec3(0.40, 0.012, 0.012);

// Light from the map's lamps at the wound (Gore.lamp_light).
uniform vec3 lamp = vec3(0.0);

varying float age_fraction;
varying float variation;
varying vec2 across;

void vertex() {
	vec3 path = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;
	vec3 opt = MODEL_MATRIX[2].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float age = now - prm.x;
	float t = age / max(prm.y, 0.001);
	age_fraction = t;
	variation = 0.0;
	across = vec2(1.0, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	if (age < 0.0 || t >= 1.0 || prm.z <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		// Vary the length, velocity and spread of each strand. The cone is
		// fixed in world space, so the far side stays behind the target.
		float index = VERTEX.z;
		vec3 h = fract((opt.y + index * vec3(0.61803, 0.3879, 0.7236)) * vec3(7.17, 3.31, 5.71));
		variation = h.x;
		vec3 up = abs(path.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 tangent = normalize(cross(path, up));
		vec3 bitangent = cross(tangent, path);
		float angle = opt.y * TAU + (index + h.z * 0.95) * (TAU / jets);
		vec3 radial = tangent * cos(angle) + bitangent * sin(angle);
		float spread = mix(1.72, 0.55, opt.x) * (0.45 + 0.98 * h.y);
		vec3 jet = normalize(path + radial * spread);
		float rise = clamp(age / max(opt.z * (0.74 + 0.6 * h.z), 0.001), 0.0, 1.0);
		// Immediate contact, then a fast sheet that separates from its
		// root. Each detached tip coasts and drops under gravity.
		float reach = prm.z * (0.38 + 0.94 * h.x * h.x + 0.1 * h.z);
		float flight = 0.21 + 0.59 * rise * (2.0 - rise) + 0.39 * t;
		float release = smoothstep(0.10 + 0.27 * h.y, 0.81, t);
		float u = mix(0.85 * release, 1.0, UV.x);
		vec3 offset = jet * (flight * reach * u);
		offset.y -= 4.9 * age * age * u * u;
		offset += radial * (reach * 0.25 * (h.z - 0.5) * u * (1.0 - u));
		vec3 center = (VIEW_MATRIX * vec4(origin + offset, 1.0)).xyz;
		vec2 axis = (VIEW_MATRIX * vec4(jet, 0.0)).xy;
		across = dot(axis, axis) > 0.0001 ? normalize(vec2(-axis.y, axis.x)) : vec2(1.0, 0.0);
		// Hold a narrow silhouette at phone resolution. Clamp the boost
		// so a long shot never turns into a screen-sized spray in a scope.
		// A longer burst has longer strands, not fatter ones.
		float w = sqrt(prm.z) * mix(0.034, 0.029, opt.x) * (0.42 + 0.95 * h.z);
		w = max(w, min(1.6 * w, -center.z * 0.0016));
		w *= 1.0 - smoothstep(0.49 + 0.18 * h.x, 1.0, t);
		center.xy += across * (UV.y * w);
		VERTEX = center;
	}
}

void fragment() {
	float s = UV.x;
	// Taper the root into a neck and a round leading bead. Break the
	// strand from the trailing end, with different timing for each jet.
	float cap = 1.0 - min(1.0, abs(s - 0.90) * 10.0);
	float bulb = (0.33 + 0.34 * variation) * sqrt(cap * (2.0 - cap));
	float shaft = (1.0 - 0.82 * s) * (1.0 - smoothstep(0.84, 0.94, s));
	float breakup = smoothstep(0.08 + 0.21 * variation, 0.61, age_fraction);
	float phase = fract(s * (3.0 + 2.0 * variation) + 2.0 * variation);
	float ripple = 4.0 * phase * (1.0 - phase);
	float thickness = max(bulb, shaft * (0.75 + 0.25 * ripple) - breakup * (1.45 - 1.2 * ripple));
	if (abs(UV.y) >= thickness) {
		discard;
	}
	float side = UV.y / max(thickness, 0.001);
	NORMAL = normalize(vec3(across * side, 1.0 - 0.45 * side * side));
	ALBEDO = tint * (0.72 + 0.42 * s + 0.17 * variation);
	ROUGHNESS = 0.23;
	SPECULAR = 0.62;
	float facing = clamp(0.35 + dot(NORMAL, vec3(0.16, 0.52, 0.42)), 0.0, 1.0);
	EMISSION = lamp * (ALBEDO * facing + 0.12 * smoothstep(0.80, 0.97, dot(NORMAL, vec3(0.22, 0.62, 0.75))));
}
