class_name BlobShadows
extends MultiMeshInstance3D
## One batch for all live ground contacts on the baked maps. Get the
## support plane from the last movement step, without extra ray casts.

const CAPACITY: int = 32
const LIFT: float = 0.022
const BOOTS: Vector3 = Vector3(1.2, 1.0, 1.06)
const PAWS: Vector3 = Vector3(0.83, 1.0, 1.46)

var _subjects: Array[CharacterBody3D] = []


func _init() -> void:
	name = "BlobShadows"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://src/levels/blob_shadow.gdshader")
	quad.material = mat
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = CAPACITY
	mm.visible_instance_count = 0
	multimesh = mm
	custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))


func track(subject: CharacterBody3D) -> void:
	if subject not in _subjects:
		_subjects.append(subject)


func count() -> int:
	return multimesh.visible_instance_count


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var n: int = 0
	for i: int in range(_subjects.size() - 1, -1, -1):
		var subject: CharacterBody3D = _subjects[i]
		if not is_instance_valid(subject) or not subject.is_inside_tree():
			_subjects.remove_at(i)
			continue
		var man: Enemy = subject as Enemy
		var dog: AttackDog = subject as AttackDog
		if not ((man and man.alive) or (dog and dog.alive)):
			_subjects.remove_at(i)
			continue
		if n >= CAPACITY or not subject.is_on_floor():
			continue
		# A carried body or a flying rig can retain its last floor contact.
		if (man and (man.held or man.launched or (man.jet and man.jet.flying()))) \
				or (dog and (dog.clinched or dog.thrown)):
			continue
		var up: Vector3 = subject.get_floor_normal()
		var at: Transform3D = SmoothMotion.drawn(subject)
		var right: Vector3 = up.cross(at.basis.z).normalized()
		var size: Vector3 = PAWS if dog else BOOTS
		var basis: Basis = Basis(right * size.x, up, right.cross(up) * size.z)
		multimesh.set_instance_transform(n, Transform3D(basis, at.origin + up * LIFT))
		n += 1
	multimesh.visible_instance_count = n
