// The faces are painted into the men's textures. These lids and this mouth
// are drawn over them (EnemyFace, docs/design.md §5.6e): `p` is the rest pose,
// so they sit where the painted ones are on any body in any pose.
/// Left and right eye (x, y of the rest pose, m); y 0: none to be seen.
uniform vec4 eyes = vec4(0.0);
/// The line between the lips (x, y) and half its width.
uniform vec3 mouth = vec3(0.0);
uniform vec3 lid_color : source_color = vec3(0.7, 0.5, 0.4);
/// 0 open, 1 shut.
uniform float lids = 0.0;
/// 0 shut, 1 wide open.
uniform float jaw = 0.0;

void eyelid(vec2 p, vec2 at, inout vec3 col) {
	vec2 d = (p - at) / vec2(0.0165, 0.0062);
	float r = d.x * d.x + d.y * d.y * 0.8;
	if (at.y > 0.0 && r < 1.4) {
		// The upper lid comes down over the ball of the eye, its lashes in front.
		float edge = 1.0 - 1.75 * lids - 0.25 * d.x * d.x;
		float over = smoothstep(edge - 0.1, edge + 0.1, d.y) * (1.0 - smoothstep(0.9, 1.4, r));
		col = mix(col, lid_color * (0.86 - 0.12 * d.y), over);
		col *= 1.0 - 0.75 * (1.0 - smoothstep(0.08, 0.26, abs(d.y - edge))) * (1.0 - smoothstep(0.7, 1.1, r));
	}
}

void face(vec3 p, inout vec3 col, inout float rough) {
	if (lids + jaw <= 0.0 || p.y < 1.55 || p.z < 0.07) {
		return;
	}
	eyelid(p.xy, eyes.xy, col);
	eyelid(p.xy, eyes.zw, col);
	if (mouth.y > 0.0 && jaw > 0.0) {
		float h = 0.0085 * jaw;
		vec2 d = (p.xy - mouth.xy + vec2(0.0, h * 0.8)) / vec2(mouth.z * (0.86 - 0.16 * jaw), h);
		float r = dot(d, d);
		if (r < 1.3) {
			float in_mouth = 1.0 - smoothstep(0.75, 1.2, r);
			// The upper teeth, half in shadow.
			float teeth = smoothstep(0.25, 0.5, d.y) * (1.0 - smoothstep(0.35, 0.8, abs(d.x)));
			col = mix(col, mix(vec3(0.035, 0.008, 0.008), vec3(0.34, 0.29, 0.23), teeth * 0.7), in_mouth);
			rough = mix(rough, 0.4, in_mouth);
		}
	}
}
