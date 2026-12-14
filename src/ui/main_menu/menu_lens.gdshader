shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap, repeat_disable;

uniform vec2 ember_uv;

void fragment() {
	vec2 uv = SCREEN_UV;
	// Work in screen heights so the portrait stays in focus on wide displays.
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 p = (uv - 0.5) * aspect;
	p.x -= 0.37;
	float head = length((p + vec2(0.02, 0.24)) * vec2(1.1, 0.82));
	float chest = length((p - vec2(-0.065, 0.235)) * vec2(0.61, 0.56));
	float blur = smoothstep(0.168, 0.335, min(head, chest));
	float tip = length((uv - ember_uv) * aspect);
	blur *= smoothstep(0.055, 0.175, tip);
	vec3 scene = textureLod(frame, uv, blur * 3.85).rgb;
	vec3 spill = textureLod(frame, uv, 5.0).rgb;

	// Diffuse the lanterns into the shadows, with a cooler black point.
	scene = scene * (1.0 - 0.36 * blur) + spill * spill * 0.38;
	scene += vec3(0.008, 0.019, 0.027);
	float edge = smoothstep(0.28, 0.74, length(uv - vec2(0.58, 0.43)));
	scene *= 1.0 - 0.63 * edge;
	float wash = 1.0 - smoothstep(0.20, 0.57, uv.x);
	scene = mix(scene, vec3(0.012, 0.036, 0.046), wash * 0.88);
	COLOR = vec4(scene, 1.0);
}
