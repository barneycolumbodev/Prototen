shader_type spatial;
render_mode unshaded, shadows_disabled;
varying float along;
void vertex() {
	along = VERTEX.z * length(MODEL_MATRIX[2].xyz);
}
void fragment() {
	// The box runs along local Z. Fixed spacing, even as the span changes.
	if (fract(along * 3.0 - TIME * 1.8) > 0.58) { discard; }
	ALBEDO = vec3(1.0, 0.58, 0.16);
}
