shader_type spatial;
// Streaks aligned to the wind. Drops above a roof (roof_map: the
// highest solid surface per 1 m cell) vanish once they fall below it, so it
// doesn't rain inside the market or the restaurant.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.62, 0.66, 0.75, 0.22);
uniform sampler2D roof_map : filter_nearest, repeat_disable;
uniform vec2 roof_origin = vec2(-60.0, -50.0);
uniform vec2 roof_size = vec2(120.0, 110.0);

uniform vec2 drift = vec2(0.0);
varying float visibility;

void vertex() {
	visibility = 0.0;
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec2 ruv = (centre.xz - roof_origin) / roof_size;
	float roof = -50.0;
	if (ruv.x >= 0.0 && ruv.y >= 0.0 && ruv.x <= 1.0 && ruv.y <= 1.0) {
		roof = texture(roof_map, ruv).r;
	}
	if (centre.y <= roof) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		vec3 delta = CAMERA_POSITION_WORLD - centre;
		float d = length(delta);
		vec3 axis = vec3(-drift.x, 1.0, -drift.y);
		vec3 across = cross(axis, delta);
		vec3 right = across / max(0.001, length(across));
		// Widen subpixel streaks while conserving their energy. Near the
		// face a drop should never become a screen-high stripe.
		float width = max(1.0, d * 0.21);
		float variation = fract(float(INSTANCE_ID) * 0.618034);
		visibility = smoothstep(1.2, 4.0, d) * (0.65 + variation * 0.7) / width;
		vec3 w = centre + right * VERTEX.x * width + axis * VERTEX.y * (0.52 + 0.48 * variation);
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	}
}

void fragment() {
	float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
	float fade = smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.65, 1.0, UV.y));
	ALBEDO = color.rgb;
	ALPHA = color.a * edge * fade * visibility;
}
