shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Fills the depth buffer outside the eyepiece before the world is drawn, so
// the magnified view costs nothing where RifleScope covers it.
// The mesh is a ring: x, y a direction on the circle, z 0 inside edge, 1 out.
uniform vec4 hole = vec4(0.0, 0.0, 0.73, 1.0);	// centre, radius (clip units of height), width / height

void vertex() {
	vec2 at = hole.xy + VERTEX.xy * mix(hole.z, 6.0, VERTEX.z);
	POSITION = vec4(at.x / hole.w, at.y, 0.99999, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.0);
}
