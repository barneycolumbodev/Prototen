class_name ImpactBursts
extends MultiMeshInstance3D
## The burst of blood the moment a round goes into or out of a body (owner,
## 2026-11-13: "that moment of impact just needs more feedback, punch, and
## realism", above all in RX-9 slow motion). Owned by Gore, next to the drops:
## the drops are what flies on, this is the thick sheet thrown out of the
## wound in the first fraction of a second, which a few hundred drops can't
## show. Entry: a small burst all round, back toward the shooter. Exit: a
## fan along the round, longer and heavier with what it carried out.
## Drawn by impact_burst.gdshader from the launch state and the game clock
## (no CPU simulation), one MultiMesh, one draw call, MAX_BURSTS
## instances, the oldest reused.

const MAX_BURSTS: int = 40
const JETS: int = 16
const SHADER: Shader = preload("res://src/gore/impact_burst.gdshader")

## Bursts started (tests, overlay).
var emitted: int = 0

var _mm: MultiMesh
var _mat: ShaderMaterial
var _lamp: Color = Color(0, 0, 0)
var _next: int = 0
var _last_end: float = 0.0
var _ends: PackedFloat32Array = PackedFloat32Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	name = "ImpactBursts"
	_rng.randomize()
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"jets", float(JETS))
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _jet_mesh()
	_mm.instance_count = MAX_BURSTS
	_mm.visible_instance_count = 0
	_ends.resize(MAX_BURSTS)
	multimesh = _mm
	top_level = true
	layers = 1 << 15  # Gore.BLOOD_LAYER: lit by set_lamp, not by the map's lamps
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 200, 800))


## A narrow strip for each jet, with three bends along its path. This keeps
## the fragment work local to each jet, even right in front of the camera.
## Vertex z is the jet index. UV spans the strip from root to tip.
func _jet_mesh() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for j: int in JETS:
		for k: int in 5:
			var s: float = float(k) / 4.0
			var base: int = points.size()
			points.append(Vector3(s, -1.0, j))
			points.append(Vector3(s, 1.0, j))
			uv.append(Vector2(s, -1.0))
			uv.append(Vector2(s, 1.0))
			if k > 0:
				indices.append_array(PackedInt32Array([base - 2, base - 1, base, base, base - 1, base + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _mat)
	return mesh


## Stop submitting every slot once the last jet is gone.
func set_clock(clock: float) -> void:
	if _mm.visible_instance_count == 0:
		return
	if clock >= _last_end:
		_mm.visible_instance_count = 0
		_next = 0
		return
	_mat.set_shader_parameter(&"now", clock)


## Lamp light on what is in the air (Gore.lamp_light where it left).
func set_lamp(lit: Color) -> void:
	if lit != _lamp:
		_lamp = lit
		_mat.set_shader_parameter(&"lamp", Vector3(lit.r, lit.g, lit.b))


func live_count(clock: float) -> int:
	var n: int = 0
	for e: float in _ends:
		if e > clock:
			n += 1
	return n


func clear() -> void:
	_ends.fill(0.0)
	_last_end = 0.0
	_mm.visible_instance_count = 0
	_next = 0


## A burst at `at` thrown along `dir`, `size` metres from the wound to the
## ends of its rays, over `life` seconds of game time (out to full length in
## `rise`). `fan`: thrown one way (an exit), else all round (an entry).
func emit(clock: float, at: Vector3, dir: Vector3, size: float, life: float, rise: float, fan: bool) -> void:
	var d: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	var i: int = _next
	_next = (_next + 1) % MAX_BURSTS
	_mm.set_instance_transform(i, Transform3D(Basis(d, Vector3(clock, life, size),
			Vector3(1.0 if fan else 0.0, _rng.randf(), rise)), at))
	_ends[i] = clock + life
	_last_end = maxf(_last_end, clock + life)
	if _mm.visible_instance_count == 0:
		_mat.set_shader_parameter(&"now", clock)
	_mm.visible_instance_count = maxi(_mm.visible_instance_count, i + 1)
	emitted += 1
