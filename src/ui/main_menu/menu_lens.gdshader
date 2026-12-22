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

	// Retain the warm sign spill on the suit while lifting the knit and straps.
	// Hold the text wash at the same canvas width on a wider phone.
	scene = scene * (1.0 - 0.08 * blur) + spill * spill * 0.38;
	float edge = smoothstep(0.28, 0.74, length(uv - vec2(0.58, 0.43)));
	scene *= 1.0 - 0.22 * edge;
	float shadow = 1.0 - smoothstep(0.02, 0.46, dot(scene, vec3(0.25, 0.65, 0.1)));
	scene += shadow * vec3(0.019, 0.028, 0.035);
	float wash = 1.0 - smoothstep(0.36, 0.97, uv.x * aspect.x);
	scene = mix(scene, vec3(0.024, 0.041, 0.055), wash * 0.86);
	COLOR = vec4(scene, 1.0);
}
