// Preserve hue in the shadows. Per-channel gain would neutralize the
// restaurant's red spill and the pools of gold under hotel downlights.
uniform vec3 shadow_bounce = vec3(0.0);

vec3 bounced_light(vec3 irradiance) {
	float value = dot(irradiance, vec3(0.2126, 0.7152, 0.0722));
	return irradiance + shadow_bounce / (1.0 + 4.0 * value);
}
