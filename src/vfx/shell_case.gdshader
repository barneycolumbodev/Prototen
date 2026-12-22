shader_type spatial;
// Spent cases (Fx._build_shells). A case beside the gun is drawn at the gun's
// depth, so it flies in front of the receiver it came out of.
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://src/player/first_person.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform float metallic = 0.0;
uniform float roughness = 0.5;
// The MultiMesh carries the hull colour (sRGB).
uniform bool tinted = false;

void vertex() {
	Z_CLIP_SCALE = leaving_hand(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z);
	if (tinted && !OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	ALBEDO = tinted ? COLOR.rgb : albedo;
	METALLIC = metallic;
	ROUGHNESS = roughness;
}
