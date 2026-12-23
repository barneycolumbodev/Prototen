shader_type spatial;
// Bullet marks on the map, one batch (Fx.bullet_hole): chips, splinters,
// dents and stars from raw_assets/vfx/impact_marks.py. COLOR is the bare
// material in the lamp light where it was hit; the map's own lights are baked,
// so a lit material would come out black.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	float cell = INSTANCE_CUSTOM.x;
	UV = (UV + vec2(mod(cell, 2.0), floor(cell * 0.5))) * 0.5;
}

void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a;
}
