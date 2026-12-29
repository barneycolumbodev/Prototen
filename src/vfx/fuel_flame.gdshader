shader_type spatial;
// Burning fuel (FuelFx): every flame, smoke puff and gob of fuel in the air in
// one MultiMesh of quads, flown on the GPU. The instance transform is data, not
// a transform: column 0 = velocity (m/s), column 1 = (half size at birth, at the
// end, stretch along the flight), column 2 = (fall m/s², drag 1/s, spin rad/s),
// origin = where it starts. INSTANCE_CUSTOM = (birth, seed, kind, life), birth
// and `now` in game seconds, so slow motion slows it.
// Kinds: 0 the lit fuel rod, 1 a gout that rolls and burns out, 2 smoke,
// 3 fire standing on a pool (loops, dies down over its last second and a half),
// 4 unlit fuel.
// The flames are simulated (raw_assets/vfx/flame_flipbook): R = heat, G = cover,
// B = soot. Premultiplied: hot parts add light, sooty parts cover what is behind.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;

uniform float now = 0.0;
uniform sampler2D burst : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D pool : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float brightness = 1.0;
// 1 where the picture goes through AgX, which bleaches bright orange to peach.
uniform float agx = 1.0;

varying flat vec4 v_cell;
varying flat vec4 v_info;   // kind, blend between frames, opacity, heat scale
varying flat float v_seed;
varying vec2 v_uv;
varying flat float v_side;   // 0 seen end on, 1 from the side

vec4 cell(float a) {
	float f = floor(a);
	return vec4(mod(f, 8.0), floor(f / 8.0), 0.0, 0.0) / 8.0;
}

void vertex() {
	float t = now - INSTANCE_CUSTOM.r;
	float seed = INSTANCE_CUSTOM.g;
	float kind = INSTANCE_CUSTOM.b;
	float life = max(INSTANCE_CUSTOM.a, 0.001);
	v_uv = UV;
	v_seed = seed;
	v_side = 0.0;
	if (t < 0.0 || t > life) {
		// Keep the slot for reuse but skip the trajectory, billboarding
		// and flipbook calculations outside its original lifetime.
		VERTEX = vec3(0.0, 0.0, 10.0);
		v_cell = vec4(0.0);
		v_info = vec4(0.0);
	} else {
		float u = clamp(t / life, 0.0, 1.0);
		vec3 vel = MODEL_MATRIX[0].xyz;
		vec3 dim = MODEL_MATRIX[1].xyz;
		vec3 mov = MODEL_MATRIX[2].xyz;
		float k = max(mov.y, 0.001);
		float e = exp(-k * max(t, 0.0));
		vec3 p = MODEL_MATRIX[3].xyz + vel * (1.0 - e) / k + vec3(0.0, -0.5 * mov.x * t * t, 0.0);
		vec3 v = vel * e + vec3(0.0, -mov.x * t, 0.0);
		vec3 to_cam = CAMERA_POSITION_WORLD - p;
		float dist = length(to_cam);
		to_cam /= max(dist, 0.001);
		vec2 q = VERTEX.xy;
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		float size = mix(dim.x, dim.y, 1.0 - exp(-u * 2.6));
		float opacity = 1.0;
		float heat = 1.0;
		float frame = 0.0;
		if (kind < 0.5 || kind > 3.5) {
			// The rod: a quad laid along the flight, growing with the distance flown.
			size = mix(dim.x, dim.y, clamp(t / 0.9, 0.0, 1.0));
			vec3 ax = normalize(v + vec3(0.0, 1e-4, 0.0));
			vec3 side = cross(ax, to_cam);
			float sl = length(side);
			right = side / max(sl, 0.05);
			// Seen end on, the streak shortens to a ball. Unlit fuel keeps its length
			// nearly to the end: only so do its pieces join into one rope.
			bool wet = kind > 3.5;
			float turn = wet ? 0.05 : 0.3;
			v_side = smoothstep(turn * 0.35, turn * 1.6, sl);
			up = ax * (wet ? dim.z : mix(1.0, dim.z, clamp(sl * 1.4, 0.0, 1.0)));
			if (sl < turn) {
				up = mix(INV_VIEW_MATRIX[1].xyz, up, sl / turn);
				right = mix(INV_VIEW_MATRIX[0].xyz, right, sl / turn);
			}
			// The early frames are a small lump: look at its middle only.
			v_uv = vec2(0.5) + (UV - 0.5) * vec2(fract(seed * 9.0) > 0.5 ? -0.52 : 0.52, 0.5);
			frame = 10.0 + mod(seed * 7.0 + t * 26.0, 12.0);
			opacity = smoothstep(0.0, 0.03, t);
			heat = mix(1.5, 1.15, clamp(t, 0.0, 1.0));
		} else if (kind < 1.5) {
			float a = seed * 6.2831 + mov.z * t;
			vec3 r2 = right * cos(a) + up * sin(a);
			up = up * cos(a) - right * sin(a);
			right = r2;
			frame = 4.0 + u * 58.0;
			heat = 1.25;
			opacity = smoothstep(0.0, 0.06, u);
		} else if (kind < 2.5) {
			float a = seed * 6.2831 + mov.z * t;
			vec3 r2 = right * cos(a) + up * sin(a);
			up = up * cos(a) - right * sin(a);
			right = r2;
			frame = 18.0 + u * 44.0;
			opacity = smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.35, 1.0, u));
		} else {
			// Standing fire: upright, turned to the camera, its foot on the pool.
			float grow = smoothstep(0.0, 0.4, t) * smoothstep(0.0, 1.6, life - t);
			right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam) + vec3(1e-4, 0.0, 0.0));
			up = vec3(0.0, 1.0, 0.0);
			size = dim.x * mix(0.35, 1.0, grow);
			p.y += size * dim.z * 0.94;
			up *= dim.z * mix(0.6, 1.0, grow);
			if (fract(seed * 13.0) > 0.5) {
				right = -right;
			}
			frame = mod(t * (24.0 + 6.0 * fract(seed * 5.0)) + seed * 64.0, 64.0);
			heat = mix(0.8, 1.2, grow);
			opacity = smoothstep(0.0, 0.12, grow);
		}
		// Close to the eye it thins out: no wall of fire on the lens.
		opacity *= smoothstep(0.35, 0.95 + size * 0.5, dist);
		// All three paths premultiply by opacity. At zero the entire
		// card would contribute nothing, even when it fills the screen.
		if (opacity == 0.0) {
			size = 0.0;
		}
		vec3 world = p + (right * q.x + up * q.y) * size;
		VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
		v_cell = vec4(cell(frame).xy, cell(min(frame + 1.0, 63.0)).xy);
		if (kind > 2.5 && kind < 3.5) {
			v_cell.zw = cell(mod(frame + 1.0, 64.0)).xy;
		}
		v_info = vec4(kind, fract(frame), opacity, heat);
	}
}

// Colour of burning fuel by how much light it gives: red-black edges, deep
// orange body, yellow core. Never white: thick fuel burns sooty.
vec3 flame(float h) {
	vec3 c = vec3(0.42, 0.035, 0.004) * smoothstep(0.0, 0.18, h);
	c = mix(c, vec3(1.05, 0.23, 0.022), smoothstep(0.10, 0.42, h));
	c = mix(c, vec3(1.5, 0.62, 0.11), smoothstep(0.38, 0.85, h));
	return mix(c, vec3(1.9, 1.2, 0.42), smoothstep(0.85, 1.35, h));
}

void fragment() {
	vec2 uv = clamp(v_uv, 0.004, 0.996) / 8.0;
	float kind = v_info.x;
	if (kind > 3.5) {
		// Unlit: a rope of brown, glistening fuel breaking into drops.
		vec2 p = UV * 2.0 - 1.0;
		float lump = 0.5 + 0.5 * sin(p.y * 3.1 + v_seed * 40.0) * sin(p.y * 7.0 + v_seed * 17.0);
		float w = mix(0.85, 0.34 + 0.22 * lump, v_side);
		float body = smoothstep(w, w * 0.55, abs(p.x)) * smoothstep(1.0, mix(0.4, 0.8, v_side), abs(p.y));
		float glint = smoothstep(w * 0.35, 0.0, abs(p.x + w * 0.35)) * (0.3 + 0.7 * lump);
		float al = body * 0.85 * v_info.z;
		ALBEDO = (vec3(0.055, 0.034, 0.014) + vec3(0.17, 0.15, 0.115) * glint) * al;
		ALPHA = al;
	} else {
		vec3 a;
		if (kind > 2.5) {
			a = mix(texture(pool, uv + v_cell.xy).rgb, texture(pool, uv + v_cell.zw).rgb, v_info.y);
		} else {
			a = mix(texture(burst, uv + v_cell.xy).rgb, texture(burst, uv + v_cell.zw).rgb, v_info.y);
		}
		float o = v_info.z;
		if (kind > 1.5 && kind < 2.5) {
			float s = clamp(a.g, 0.0, 1.0) * 0.5 * o;
			ALBEDO = vec3(0.016, 0.014, 0.013) * s;
			ALPHA = s;
		} else {
			float h = a.r * v_info.w;
			vec3 f = flame(h) * (0.7 + 1.1 * h);
			f = mix(f, vec3(f.r * 0.80, pow(f.g, 1.35) * 0.60, pow(f.b, 1.4) * 0.22), agx);
			float cover = clamp(a.g * 1.1, 0.0, 1.0);
			// The flame's own body hides what is behind it less than its soot does.
			float al = max(cover * 0.62, clamp(a.b, 0.0, 1.0) * 0.85) * o;
			ALBEDO = (f * brightness + vec3(0.012, 0.010, 0.009) * a.b) * o;
			ALPHA = al;
		}
	}
}
