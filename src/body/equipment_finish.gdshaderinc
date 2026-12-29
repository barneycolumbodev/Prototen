// The single shared mask is baked at 96 mm per tile. Keep the grain in
// part space so the slide and hand can move independently of the stock.
uniform sampler2D service_tile : filter_linear_mipmap, repeat_enable;
// How much of it shows: brushed scoring suits bare and blued steel, not paint.
uniform float service_wear = 1.0;
varying vec2 service_uv;

vec2 finish_projection(vec3 position) {
	// Oblique projection avoids a seam across the rounded receiver shoulders.
	return vec2(position.x + 0.54 * position.z, position.y - 0.83 * position.z) / 0.096;
}

vec3 equipment_finish(inout vec3 paint, inout float rough, float metal, float ao,
		float weave, vec3 normal, vec3 view, vec2 coord) {
	vec3 detail = texture(service_tile, coord).rgb;
	float grain = (detail.r - 0.5) * service_wear;
	float thread = (detail.b - 0.5) * weave;
	float polished = 1.0 - rough;
	float rub = detail.g * service_wear * ao * (0.3 + 0.7 * metal);
	// Fine scoring exposes the lighter layer under the coating. Rubber
	// and composite show handling in the sheen, with much less abrasion.
	paint *= 1.0 + grain * 0.72 + thread * 0.61;
	paint = mix(paint, vec3(0.42, 0.43, 0.44), rub * 0.24);
	rough = clamp(rough + grain * 0.27 - thread * 0.26 - rub * 0.17, 0.13, 1.0);

	// A soft cool bounce along exposed bevels, even under a dark sky.
	// Cavity attenuation protects the shape of grooves and screw heads.
	float grazing = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	float sheen = grazing * grazing * polished;
	return (vec3(0.029, 0.044, 0.059) * sheen + 0.088 * paint) * ao * ao;
}
