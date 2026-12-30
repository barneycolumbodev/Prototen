// Jackets, robes and open shirts don't stick to a man (docs/design.md §5.6e):
// the hem stirs, and flaps when he runs. Per vertex, outwards only, so nothing
// under it comes through.
/// 0: tight clothes. EnemyFace sets it, up to 1 at a run.
uniform float hem = 0.0;

vec3 flap(vec3 v, vec3 n, vec3 p, int seg) {
	float w = seg == 0 ? smoothstep(1.20, 0.94, p.y) * smoothstep(0.74, 0.82, p.y) * step(abs(p.x), 0.27) : 0.0;
	float wave = sin(TIME * 8.7 + p.x * 15.0 + p.y * 11.0) + sin(TIME * 5.1 - p.x * 8.0 + p.z * 13.0);
	return v + n * w * hem * 0.0065 * (2.0 + wave);
}
