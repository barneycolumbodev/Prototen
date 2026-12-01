shader_type spatial;
// Red Teak's vista (raw_assets/levels/jungle/vista.py): the hills, the
// valley, the karst towers out to 1.5 km. Not lightmapped: lit here by the
// sun and a sky hemisphere, coloured by the vertex tint over a large-scale
// sample of the texture array; the fog does the aerial perspective.
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, shadows_disabled;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform vec3 sky_color : source_color = vec3(0.6, 0.72, 0.9);
uniform vec3 ground_color : source_color = vec3(0.25, 0.24, 0.18);
uniform vec3 sun_dir = vec3(0.6, 0.74, 0.22);
uniform float sun_energy = 1.0;
uniform float sky_energy = 0.38;

varying flat float v_layer;
varying vec3 v_wnrm;

void vertex() {
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 tex = texture(albedo_arr, vec3(UV, v_layer)).rgb;
	float lum = dot(tex, vec3(0.33));
	vec3 alb = COLOR.rgb * mix(0.75, 1.25, lum / max(lum + 0.2, 0.01));
	vec3 n = normalize(v_wnrm);
	float ndl = max(dot(n, sun_dir), 0.0);
	vec3 sky = mix(ground_color, sky_color, n.y * 0.5 + 0.5) * sky_energy;
	// unshaded: ALBEDO is the final colour
	ALBEDO = alb * (sun_color * ndl * sun_energy + sky);
}
