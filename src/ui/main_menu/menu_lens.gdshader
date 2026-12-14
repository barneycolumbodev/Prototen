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

	// Diffuse the lanterns into the shadows. The grade keeps the street's own
	// warm red and orange, the tone of the wide menu before the close-up: no
	// colour lift in the blacks, a light vignette, and a neutral dark wash on
	// the left so the type reads.
	scene = scene * (1.0 - 0.08 * blur) + spill * spill * 0.38;
	float edge = smoothstep(0.28, 0.74, length(uv - vec2(0.58, 0.43)));
	scene *= 1.0 - 0.22 * edge;
	float wash = 1.0 - smoothstep(0.20, 0.57, uv.x);
	scene = mix(scene, vec3(0.01, 0.012, 0.016), wash * 0.82);
	COLOR = vec4(scene, 1.0);
}
