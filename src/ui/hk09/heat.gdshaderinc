// Only the linked scanner reads this band. Encode heat in magenta so that
// the post-tonemap receiver can isolate it from daylight, fires and lamps.
// Keep the normal mesh, depth test, wound map and missing limb mask.
uniform bool hk09_ir = false;

void hk09_signature(float facing, inout vec3 pigment, inout vec3 light) {
	if (hk09_ir) {
		float skin = sqrt(clamp(pigment.r, 0.0, 1.0));
		// Reserve the high end for bare skin facing the sensor. A stronger
		// carrier clips the fabric and joints together under filmic tonemapping.
		float heat = 0.11 + 0.74 * skin + 0.42 * facing * facing;
		light = vec3(1.0, 0.008, 0.77) * heat;
		pigment = vec3(0.0);
	}
}
