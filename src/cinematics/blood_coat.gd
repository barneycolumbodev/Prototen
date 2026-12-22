class_name BloodCoat
extends RefCounted
## The operative soaked in his own blood (docs/design.md §5.11).

const SHADER: Shader = preload("res://src/cinematics/blood_coat.gdshader")
const PARTS: Array[String] = ["operative", "operative_head", "operative_helmet"]

var amount: float = 0.0
var _mat: ShaderMaterial
var _on: Array[MeshInstance3D] = []


func _init(look: BodyAppearance) -> void:
	if not Gore.is_on():
		return
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"seed", randf() * 40.0)
	for n: String in PARTS:
		var m: MeshInstance3D = look.part_mesh(n)
		if m and m.visible:
			_on.append(m)


func soak(to: float, at: Vector3) -> void:
	if _mat == null:
		return
	if amount <= 0.0 and to > 0.0:
		var c: Color = Gore.lamp_light(at)
		_mat.set_shader_parameter(&"lamp", Vector3(c.r, c.g, c.b))
		for m: MeshInstance3D in _on:
			m.material_overlay = _mat
	amount = clampf(to, 0.0, 1.0)
	_mat.set_shader_parameter(&"amount", amount)


func clear() -> void:
	for m: MeshInstance3D in _on:
		if is_instance_valid(m) and m.material_overlay == _mat:
			m.material_overlay = null
	amount = 0.0
