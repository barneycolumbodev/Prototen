shader_type canvas_item;

// Trace the alpha of the wheel portrait, preserving a hint of its detailing.
void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * 7.0;
	float inside = min(min(texture(TEXTURE, UV + vec2(d.x, 0.0)).a,
	                       texture(TEXTURE, UV - vec2(d.x, 0.0)).a),
	                   min(texture(TEXTURE, UV + vec2(0.0, d.y)).a,
	                       texture(TEXTURE, UV - vec2(0.0, d.y)).a));
	COLOR.rgb *= mix(1.4, 0.56, inside);
}
