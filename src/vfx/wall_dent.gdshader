shader_type spatial;
// What a body leaves in a wall (src/vfx/wall_dents.gd): one quad per MultiMesh
// instance over the baked wall. The maps (raw_assets/gore/build_dents.py) hold
// its shape; the hollow is drawn with parallax, so it has a far side and a rim
// that covers it. The paint stays the wall's own: the hollow only shades it
// (premultiplied alpha), and where it broke the raw plaster or wood shows.
// INSTANCE_CUSTOM: r = atlas cell, g = how hard (0.4..1), b = 0 plaster,
// 1 wood, 2 metal, 3 concrete, 4 brick (wall_craters.gd), a = fade. COLOR.rgb: the map's lamps there (Gore.lamp_light).
render_mode blend_premul_alpha, depth_draw_never, cull_back, diffuse_lambert, specular_disabled, shadows_disabled, fog_disabled;

uniform sampler2D shape : filter_linear_mipmap, repeat_disable;
uniform sampler2D broken : filter_linear_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 2.0);
// What B = 1 in the shape map stands for (m).
uniform float depth_m = 0.075;
// How finely the hollow is searched: a deep one needs more.
uniform float march = 9.0;
uniform vec3 raw_plaster : source_color = vec3(0.80, 0.78, 0.73);
// Where only the face of the board tore off, round the hole.
uniform vec3 raw_paper : source_color = vec3(0.58, 0.51, 0.42);
uniform vec3 raw_wood : source_color = vec3(0.62, 0.45, 0.28);
uniform vec3 raw_stone : source_color = vec3(0.50, 0.46, 0.42);
uniform vec3 raw_brick : source_color = vec3(0.66, 0.26, 0.14);
// Most walls get their light from above and a little from one side.
uniform vec3 light_from = vec3(-0.28, 0.6, 0.75);

varying flat vec2 v_cell;
varying flat vec4 v_what;
varying vec3 v_lamp;
varying flat vec2 v_size;

void vertex() {
	float c = INSTANCE_CUSTOM.r;
	v_cell = vec2(mod(c, cells.x), floor(c / cells.x));
	v_what = INSTANCE_CUSTOM;
	v_lamp = COLOR.rgb;
	v_size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	// In front of the wall it lies on even far off (blood_decal.gdshader).
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz *= 0.997;
	POSITION = PROJECTION_MATRIX * view;
}

vec2 in_atlas(vec2 uv) {
	return (clamp(uv, vec2(0.004), vec2(0.996)) + v_cell) / cells;
}

void fragment() {
	// Down through the hollow until the ray is under its floor.
	vec3 v = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
	vec2 slide = -v.xy / max(v.z, 0.25) * depth_m * v_what.g;
	slide = vec2(slide.x, -slide.y) / v_size;
	vec2 uv = UV;
	float h = 0.0;
	float was = 0.0;
	vec2 dx = dFdx(UV) / cells;
	vec2 dy = dFdy(UV) / cells;
	for (float i = 1.0; i <= march; i += 1.0) {
		float at = i / march;
		vec2 p = UV + slide * at;
		h = textureGrad(shape, in_atlas(p), dx, dy).b;
		if (h < at) {
			float over = at - h;
			float under = was - (at - 1.0 / march);
			uv = UV + slide * (at - over / max(over + under, 0.001) / march);
			break;
		}
		was = h;
		uv = p;
	}
	vec3 s = textureGrad(shape, in_atlas(uv), dx, dy).rgb;
	vec3 b = textureGrad(broken, in_atlas(uv), dx, dy).rgb;
	vec2 tilt = (s.rg * 255.0 - 128.0) / 127.0 * v_what.g;
	vec3 n = normalize(vec3(tilt, sqrt(max(1.0 - dot(tilt, tilt), 0.05))));
	vec3 l = normalize(light_from);
	float lit = max(dot(n, l), 0.0) / l.z;
	float ao = mix(1.0, b.r, v_what.g);
	float shade = clamp(lit, 0.0, 1.5) * ao;

	// Softer blows break less of the skin.
	float opened = v_what.b > 1.5 && v_what.b < 2.5 ? 0.0 : smoothstep(0.75 - 0.55 * v_what.g, 0.9 - 0.45 * v_what.g, b.g);
	float crack = b.b * smoothstep(0.1, 0.6, v_what.g);
	// Broken bricks, each its own red, with the old mortar still on some of them.
	vec2 course = uv * v_size / vec2(0.215, 0.075);
	course.x += 0.5 * mod(floor(course.y), 2.0);
	float of_one = fract(sin(dot(floor(course), vec2(12.7, 71.3))) * 43.7);
	vec2 joint = abs(fract(course) - 0.5);
	float mortar = max(smoothstep(0.44, 0.48, joint.x), smoothstep(0.36, 0.44, joint.y));
	vec3 brick = mix(raw_brick * (0.62 + 0.75 * of_one), raw_stone, clamp(mortar * 0.5 + step(0.84, of_one) * 0.45, 0.0, 1.0));
	vec3 raw = v_what.b > 3.5 ? brick * (0.8 + 0.4 * s.b) : v_what.b > 2.5 ? raw_stone * (0.72 + 0.5 * s.b) : v_what.b > 0.5 ? raw_wood : mix(raw_paper, raw_plaster, smoothstep(0.05, 0.3, s.b));
	// The deepest of it is through the board, into the dark behind.
	shade *= mix(1.0, 0.42, smoothstep(0.62, 0.95, s.b) * v_what.g * step(v_what.b, 0.5));
	float dark = clamp((1.0 - shade) * 1.12 - 0.02, 0.0, 0.93);
	dark = 1.0 - (1.0 - dark) * (1.0 - 0.85 * crack);
	float bright = max(shade - 1.02, 0.0);
	vec3 open_color = raw * min(shade, 1.15) * (1.0 - 0.8 * crack);
	float a = mix(dark, 1.0, opened);
	vec3 c = open_color * opened + (1.0 - opened) * bright * vec3(0.16);
	if (a < 0.004 && bright < 0.01) {
		discard;
	}
	ALBEDO = c * v_what.a;
	EMISSION = c * v_lamp * 1.1 * v_what.a;
	ALPHA = a * v_what.a;
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + NORMAL * n.z);
	ROUGHNESS = 1.0;
}
