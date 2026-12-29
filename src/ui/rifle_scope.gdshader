shader_type canvas_item;
render_mode unshaded;

// The view through and round a rifle scope, in one pass (docs/design.md §4.10).
// Inside the eyepiece the game's own camera shows through; this adds the
// reticle, the edge of the image and the eye's shadow. Outside it lays the
// unmagnified, out-of-focus world and the scope's own body over the screen.
// Lengths are shares of the screen's height, y down.

uniform sampler2D around : filter_linear, repeat_disable;	// the small wide view
uniform sampler2D art : source_color, filter_linear_mipmap, repeat_disable;	// the scope from the eye
uniform vec4 eye = vec4(0.0, 0.0, 1.0, 1.0);	// drift xy, how far in, growth
uniform vec2 image = vec2(0.385, 1.0);	// image radius, eye box
uniform vec4 around_map = vec4(1.0, 1.0, 0.0, 0.0);	// screen uv -> its uv: scale about the centre, shift
uniform vec4 around_look = vec4(0.0105, 0.78, 1.3, 1.7);	// blur, brightness, the art's height in screens, the housing's light
uniform float mil = 0.0;	// one drawn milliradian
uniform vec3 etched : source_color = vec3(0.012);
uniform vec3 lit : source_color = vec3(1.0, 0.075, 0.035);
uniform float glow = 0.3;

varying flat vec3 ambient;
varying flat float px;

const vec2 TAPS[8] = {
	vec2(0.35, 0.0), vec2(-0.258, 0.236), vec2(0.044, -0.62), vec2(0.43, 0.56),
	vec2(-0.79, -0.13), vec2(0.78, -0.46), vec2(-0.31, 0.89), vec2(-0.44, -0.86) };

void vertex() {
	// The light on the scope: what's round the shooter, mostly from above.
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		float u = 0.1 + 0.2 * float(i);
		sum += textureLod(around, vec2(u, 0.12), 0.0).rgb * 1.5 + textureLod(around, vec2(u, 0.4), 0.0).rgb
				+ textureLod(around, vec2(u, 0.82), 0.0).rgb * 0.5;
	}
	ambient = sum / 15.0;
	ambient = mix(vec3(dot(ambient, vec3(0.3, 0.6, 0.1))), ambient, 0.6);
}

float fill(float d) {	// a signed distance to coverage, one pixel wide
	return clamp(0.5 - d / px, 0.0, 1.0);
}

float bar(vec2 q, vec2 half_size) {	// thin parts never fall under a pixel; they fade instead
	vec2 w = max(half_size, vec2(px * 0.5));
	float thin = min(half_size.x / w.x * half_size.y / w.y * 2.6, 1.0);
	vec2 d = abs(q) - w;
	return fill(max(d.x, d.y)) * thin;
}

// The first focal plane reticle, in milliradians (x right, y down), from the maker's drawing.
// x: etched, y: lit, z: glow.
vec3 reticle(vec2 m, float u) {
	vec2 a = abs(m);
	float along = max(a.x, a.y);
	float across = min(a.x, a.y);
	float ink = 0.0;
	// Fine cross from 1 to 30, heavy posts from 30 to 60.
	ink = max(ink, bar(vec2(across, along - 15.5) * u, vec2(0.065, 14.5) * u));
	ink = max(ink, bar(vec2(across, along - 45.0) * u, vec2(0.45, 15.0) * u));
	if (along < 30.2 && along > 0.8) {
		// Every 5, every 1, and every half out to 15. Crowded ones fade out at low power.
		float k5 = max(round(along / 5.0), 1.0) * 5.0;
		ink = max(ink, bar(vec2(along - k5, across) * u, vec2(0.065, 1.0) * u) * step(k5, 25.5));
		float one = smoothstep(2.6, 4.6, u / px);
		if (one > 0.0) {
			ink = max(ink, one * bar(vec2(along - round(along), across) * u, vec2(0.05, 0.5) * u));
		}
		float half_mil = smoothstep(7.5, 10.0, u / px) * step(along, 15.2);
		if (half_mil > 0.0) {
			ink = max(ink, half_mil * bar(vec2(along * 2.0 - round(along * 2.0), across * 2.0) * u * 0.5, vec2(0.04, 0.25) * u));
		}
	}
	// The tree: dots a milliradian apart at 5, 10, 15, 20 and 25 down, one wider each row.
	float row = round(m.y / 5.0);
	if (row >= 1.0 && row <= 5.0 && a.x > 1.5 && a.x < 4.5 + row) {
		vec2 q = vec2(a.x - round(a.x), m.y - row * 5.0) * u;
		float dots = max(bar(q, vec2(0.125, 0.04) * u), bar(q, vec2(0.04, 0.125) * u));
		ink = max(ink, dots * smoothstep(2.6, 4.6, u / px));
	}
	// Lit: the four arcs, 19.3 across with 8 cut from each side, and the tiny cross and dot.
	float d = max(abs(length(m) - 9.695) - 0.755, 4.0 - across);
	float arcs = d * u;
	float cross_arm = max(abs(across) - 0.075, abs(along - 0.335) - 0.185) * u;
	float dot_d = (length(m) - 0.075) * u;
	float small = smoothstep(4.0, 9.0, u / px);
	// Under that size the centre is one bright point, as it looks through the glass at low power.
	float centre = mix(length(m) * u - px * 1.35, min(cross_arm, dot_d) - px * 0.25, small);
	float light = max(fill(arcs), fill(centre));
	float halo = exp(-max(min(arcs, centre), 0.0) / (px * 3.2));
	return vec3(ink, light, halo);
}

void fragment() {
	px = SCREEN_PIXEL_SIZE.y;
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 p = (UV - 0.5) * aspect;
	vec2 h = (p - eye.xy) / eye.w;	// on the scope
	float opened = smoothstep(0.35, 1.0, eye.z);
	float shown = smoothstep(0.0, 0.42, eye.z);
	// The image keeps to the eye a little more than the metal does, and is a
	// small bright disc until the eye is in the right place behind it.
	float r = image.x * mix(0.46, 1.0, opened);
	float d = length(h);
	vec3 color;
	float alpha;
	float edge = fill(r - d);	// 0 in the image, 1 outside it
	if (edge < 1.0) {
		vec2 n = h / r;
		// Coated glass: a breath of blue, thicker toward the edge.
		float rim = smoothstep(0.55, 1.0, length(n));
		color = mix(vec3(0.10, 0.17, 0.20), vec3(0.03, 0.05, 0.06), rim) * min(ambient * 1.6, vec3(1.0));
		alpha = 0.030 + 0.13 * rim * rim;
		// The last hair's breadth splits into colours, then the field stop.
		float fringe = smoothstep(0.965, 0.988, length(n)) * (1.0 - smoothstep(0.988, 1.0, length(n)));
		color = mix(color, vec3(0.10, 0.22, 0.46) * ambient * 1.7, fringe * 0.7);
		alpha = max(alpha, fringe * 0.42);
		float stop = smoothstep(0.972, 1.0, length(n));
		color = mix(color, vec3(0.0), stop);
		alpha = max(alpha, stop * 0.85);
		if (mil > 0.0) {
			vec3 mark = reticle(p / mil, mil);
			color = mix(color, etched, mark.x);
			alpha = max(alpha, mark.x * 0.93);
			// Light: a red haze over the glass, then the marks themselves, hot in the middle.
			float haze = mark.z * glow;
			color = mix(color, lit, haze / max(alpha + haze * (1.0 - alpha), 0.001));
			alpha += haze * (1.0 - alpha);
			color = mix(color, mix(lit, vec3(1.0, 0.62, 0.50), 0.22), mark.y);
			alpha = max(alpha, mark.y);
		}
		// The eye off the axis: the image goes black from the side it left.
		float pupil = length(n + eye.xy / r * image.y);
		float black = max(smoothstep(0.90, 1.16, pupil), 1.0 - smoothstep(0.5, 0.95, eye.z));
		color *= 1.0 - black;
		alpha = mix(alpha, 1.0, black);
	} else {
		color = vec3(0.0);
		alpha = 1.0;
	}
	if (edge > 0.0) {
		vec4 metal = texture(art, h / around_look.z / vec2(2.0, 1.0) + 0.5);
		vec3 outside = metal.rgb * (ambient * around_look.w + 0.012);
		// The housing covers part of the wide view completely. Keep all
		// nine samples of that view wherever any of it shows through.
		if (metal.a < 1.0) {
			vec2 at = (UV - 0.5) * around_map.xy + 0.5 + around_map.zw;
			vec2 wide = around_look.x * (0.7 + 0.6 * smoothstep(0.3, 1.0, length(p))) / aspect * around_map.xy;
			vec3 far = textureLod(around, at, 0.0).rgb * 0.8;
			for (int i = 0; i < 8; i++) {
				far += textureLod(around, at + TAPS[i] * wide, 0.0).rgb;
			}
			far *= around_look.y / 8.8;
			far *= 1.0 - 0.30 * smoothstep(0.45, 1.25, length(p));
			outside = mix(far, outside, metal.a);
		}
		color = mix(color * alpha, outside, edge);
		alpha = mix(alpha, 1.0, edge);
		color /= max(alpha, 0.001);
	}
	COLOR = vec4(color, alpha * shown);
}
