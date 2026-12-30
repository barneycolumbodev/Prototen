class_name Wildlife
extends Node3D
## Small life on the maps (docs/design.md §7.4): moths round the lamps at
## night, and birds that burst out of the trees or off the roofs at the first
## shot after a quiet spell. Two draw calls, moved by their shaders. Seen,
## nothing else: they tell nobody where anyone is.

const MOTHS_EACH: int = 5
const BIRDS: int = 18
## Nobody shoots for this long (s) and they come back.
const QUIET: float = 25.0
const FLIGHT: float = 11.0

var map: ChinatownMap
var _birds: MultiMeshInstance3D
var _birds_mat: ShaderMaterial
var _since_shot: float = QUIET
var _age: float = -1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(p_map: ChinatownMap, lamps: PackedVector3Array, daylight: bool) -> void:
	map = p_map
	name = "Wildlife"
	_rng.randomize()
	if not lamps.is_empty():
		_build_moths(lamps)
	_build_birds(daylight)
	EventBus.shot_fired.connect(_on_shot)
	set_process(true)


func flying() -> bool:
	return _age >= 0.0


func _build_moths(lamps: PackedVector3Array) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.05, 0.04)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://src/levels/life/moths.gdshader")
	quad.material = mat
	var mm: MultiMesh = _batch(quad, lamps.size() * MOTHS_EACH)
	for i: int in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, lamps[i / MOTHS_EACH]))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf_range(0.12, 0.34), _rng.randf_range(0.5, 1.0)))
	_show(mm, "Moths")


func _build_birds(daylight: bool) -> void:
	# Two wings and a body, seen from below at 30 m: egrets off the paddies by day,
	# gulls over the harbour at night.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(0, 0, 0.09), Vector3(0, 0, -0.07), Vector3(0.36, 0, -0.03), Vector3(0, 0, 0.09), Vector3(-0.36, 0, -0.03),
			Vector3(0, 0, -0.07), Vector3(-0.045, 0, 0), Vector3(0, 0, 0.2), Vector3(0.045, 0, 0), Vector3(-0.045, 0, 0), Vector3(0.045, 0, 0), Vector3(0, 0, -0.24)]:
		st.add_vertex(v * (1.9 if daylight else 1.6))
	_birds_mat = ShaderMaterial.new()
	_birds_mat.shader = preload("res://src/levels/life/birds.gdshader")
	_birds_mat.set_shader_parameter(&"tint", Color(0.86, 0.87, 0.84) if daylight else Color(0.27, 0.28, 0.32))
	st.set_material(_birds_mat)
	var mm: MultiMesh = _batch(st.commit(), BIRDS)
	for i: int in BIRDS:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(_rng.randf_range(-4, 4), _rng.randf_range(-1.5, 1.5), _rng.randf_range(-4, 4))))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	_birds = _show(mm, "Birds")
	_birds.custom_aabb = AABB(Vector3(-110, -10, -110), Vector3(220, 90, 220))
	_birds.visible = false


func _batch(mesh: Mesh, count: int) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	return mm


func _show(mm: MultiMesh, p_name: String) -> MultiMeshInstance3D:
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = p_name
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _on_shot(_shooter: Node, origin: Vector3, _dir: Vector3) -> void:
	if _since_shot >= QUIET and _age < 0.0:
		_take_off(origin)
	_since_shot = 0.0


## Where you can see it: ahead of you, over the trees or the roofs.
func _take_off(shot: Vector3) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var ahead: Vector3 = -cam.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	var at: Vector3 = cam.global_position + ahead * _rng.randf_range(22.0, 32.0)
	at.y = cam.global_position.y + _rng.randf_range(4.5, 6.5)
	var away: Vector3 = at - shot
	away.y = 0.0
	# Across the view rather than straight off, or they'd be specks.
	away = away.normalized().rotated(Vector3.UP, _rng.randf_range(0.7, 1.2) * (1.0 if _rng.randf() < 0.5 else -1.0))
	_birds.global_position = at
	_birds_mat.set_shader_parameter(&"heading", away)
	_birds.visible = true
	_age = 0.0


func _process(delta: float) -> void:
	_since_shot += delta
	if _age < 0.0:
		return
	_age += delta
	_birds_mat.set_shader_parameter(&"age", _age)
	if _age > FLIGHT:
		_age = -1.0
		_birds.visible = false
