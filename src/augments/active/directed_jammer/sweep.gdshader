shader_type canvas_item;
uniform float progress;

void fragment() {
	vec2 p = UV - 0.5;
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float ring = abs(length(p) - progress * 0.92);
	float lines = 0.55 + 0.45 * sin(FRAGCOORD.y * 1.6);
	float intensity = (0.5 - smoothstep(0.0, 0.12, ring) * 0.5) * (1.0 - progress);
	COLOR = vec4(0.42, 0.87, 1.0, intensity * lines);
}
