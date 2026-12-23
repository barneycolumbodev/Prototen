class_name Halo
extends MeshInstance3D
## A tight glow round something hot, for plasma and heated coils only
## (docs/design.md §6.2). One quad and one material shared by all of them.

const PARAM: StringName = &"halo"

static var _quad: QuadMesh


## `across`: its width in metres.
static func on(parent: Node3D, across: float, color: Color, at: Vector3 = Vector3.ZERO) -> Halo:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
		_quad.custom_aabb = AABB(-Vector3.ONE * 0.5, Vector3.ONE)
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = preload("res://src/vfx/halo.gdshader")
		_quad.material = mat
	var h: Halo = Halo.new()
	h.mesh = _quad
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(h)
	h.position = at
	h.burn(across, color, 0.0)
	return h


## Nothing is drawn at no strength.
func burn(across: float, color: Color, strength: float) -> void:
	visible = strength > 0.01 and across > 0.001
	if visible:
		scale = Vector3.ONE * across
		set_instance_shader_parameter(PARAM, Color(color.srgb_to_linear(), strength))
