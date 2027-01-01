// Rest-space marks on both human skins, with or without perforations.
// xyz = centre, w = signed radius (negative for a torn exit; 1 more than the
// radius for a blade's cut, which soaks and runs but leaves no round hole).
uniform vec4 wounds[8];
// xyz = gravity in the bone's rest frame when hit, w = age in game time.
// A stain made on a bent arm stays on that sleeve when the arm swings.
uniform vec4 wound_flow[8];
uniform int wound_count = 0;

void paint_wounds(vec3 p, vec3 n, float soak_scale, inout vec3 col, inout float wet) {
	for (int i = 0; i < 8; i++) {
		if (i >= wound_count) {
			break;
		}
		vec4 w = wounds[i];
		bool cut = w.w > 0.5;
		float r = cut ? w.w - 1.0 : abs(w.w);
		bool torn = w.w < 0.0;
		float age = wound_flow[i].w;
		vec3 down = wound_flow[i].xyz;
		vec3 d = p - w.xyz;
		float below = dot(d, down);
		float spread = clamp(age / 3.0, 0.0, 1.0);
		float soak_r = r * (torn ? 1.7 + 1.6 * spread : 1.5 + 1.4 * spread) * soak_scale;
		float run_len = r * (2.5 + 9.0 * clamp(age / 5.0, 0.0, 1.0));
		// Most fragments only do the distance test. Allow for the
		// difference between the hitbox and folds in a jacket.
		float reach = max(soak_r * 1.25, r * 1.95) + 0.022;
		float gap2 = dot(d, d);
		if (gap2 > reach * reach && (below < 0.0 || below > run_len || gap2 - below * below > 0.0025)) {
			continue;
		}
		float depth = dot(d, n);
		float len = sqrt(max(0.0, gap2 - 0.8 * min(depth * depth, 0.0012)));
		// The wick peaks at 1.20 and the rim lobe at 1.27 (1.07 for
		// entries). Outside those bounds only the thin trail can contribute.
		float pop = 1.0 + 0.45 * (1.0 - smoothstep(0.0, 0.12, age));
		float rim_limit = r * pop * (torn ? 1.28 : 1.08);
		bool near_patch = len <= max(soak_r * 1.21, rim_limit);
		bool trail_possible = below >= 0.0 && below <= run_len;
		if (!near_patch && !trail_possible) {
			continue;
		}
		vec3 side = normalize(cross(n, down) + vec3(0.001, 0.0, 0.0));
		float across = dot(d, side);
		float seed = fract(w.x * 91.7 + w.z * 37.3) * TAU;
		float ang = 0.0;
		float soak = 0.0;
		if (near_patch) {
			ang = atan(dot(d, cross(n, side)), across + 0.00001);
			float wick = 1.0 + 0.13 * sin(4.0 * ang + seed * 1.7) + 0.07 * sin(7.0 * ang + seed * 3.1);
			soak = 1.0 - smoothstep(soak_r * 0.65, soak_r, len / wick);
		}
		float run = 0.0;
		if (trail_possible) {
			float wob = across + 0.0035 * sin(below * 115.0 + seed);
			float trail = 1.0 - smoothstep(r * 0.12, r * 0.36, abs(wob));
			float branch = 1.0 - smoothstep(r * 0.07, r * 0.20, abs(wob - r * 0.61 - 0.025 * below));
			float progress = below / run_len;
			run = max(trail, branch * (1.0 - smoothstep(0.35, 0.64, progress)));
			run *= 1.0 - smoothstep(0.87, 1.0, progress);
			run *= 1.0 - smoothstep(0.025, 0.05, length(d - down * below));
		}
		float stain = max(soak, run * 0.92);
		// Retain a little of the weave under the darker drying edge.
		vec3 soaked = mix(vec3(0.057, 0.002, 0.004), vec3(0.158, 0.005, 0.006), smoothstep(r * 0.8, soak_r, len));
		col = mix(col, soaked * (0.82 + 0.45 * col), stain);
		wet = max(wet, max(run, soak * (1.0 - 0.52 * spread)));
		if (cut || len > rim_limit) {
			continue;
		}
		float lobe = torn ? 1.0 + 0.17 * sin(5.0 * ang + seed) + 0.1 * sin(9.0 * ang + 2.0 * seed)
				: 1.0 + 0.07 * sin(3.0 * ang + seed);
		float dist = len / (r * lobe * pop);
		float rim = 1.0 - smoothstep(0.84, 1.0, dist);
		vec3 raw = torn ? vec3(0.31, 0.021, 0.019) : vec3(0.14, 0.009, 0.011);
		col = mix(col, mix(vec3(0.012, 0.0, 0.002), raw, smoothstep(0.38, 0.76, dist)), rim);
		wet = max(wet, rim);
	}
}
