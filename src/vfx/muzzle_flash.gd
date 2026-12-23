extends MeshInstance3D
## Two lateral gas jets and a crown across the bore, in a single draw.
## The crown stays visible looking down the barrel from either direction, and
## a halo round them faces the eye (docs/design.md §6.2).
## Each flash owns its clock so death or a change of weapon can't strand it.

## The halo's width (m) on a flash of size 1.
const HALO: float = 0.52

static var _geometry: ArrayMesh
var _material: ShaderMaterial
var _life: float
var _age: float
var _first_frame: int


func _init() -> void:
	if _geometry == null:
		_geometry = _build_mesh()
	mesh = _geometry
	_material = ShaderMaterial.new()
	_material.shader = preload("res://src/vfx/muzzle_flash.gdshader")
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	stop()


## `held`: the gun is in the player's hands, so the flash is drawn at the gun's depth.
func fire(at: Transform3D, tint: Color, size: float, roll: float, lifetime: float, held: bool = false) -> void:
	if size <= 0.0:
		stop()
		return
	var basis_at: Basis = at.basis.orthonormalized() * Basis(Vector3.RIGHT, roll)
	global_transform = Transform3D(basis_at.scaled(Vector3.ONE * size), at.origin)
	set_instance_shader_parameter(FirstPersonDepth.PARAM, FirstPersonDepth.SCALE if held else 1.0)
	_material.set_shader_parameter(&"tint", tint)
	_material.set_shader_parameter(&"phase", 0.0)
	_material.set_shader_parameter(&"seed", roll)
	_age = 0.0
	_life = lifetime
	_first_frame = Engine.get_process_frames()
	visible = true
	set_process(true)


func stop() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	if Engine.get_process_frames() == _first_frame:
		return
	_age += delta
	if _age >= _life:
		stop()
	else:
		_material.set_shader_parameter(&"phase", _age / _life)


static func _build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# UV.x is 0..1 along the lateral jets, 2..3 on the crown, 4..5 on the halo.
	for i: int in 3:
		var side: Vector3 = Vector3.UP if i == 0 else Vector3.BACK
		for uv: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.RIGHT]:
			if i == 2:
				st.set_uv(uv + 2.0 * Vector2.RIGHT)
				st.add_vertex(Vector3(0.034, (uv.x - 0.5) * 0.21, (uv.y - 0.5) * 0.21))
			else:
				st.set_uv(uv)
				st.add_vertex(Vector3.RIGHT * uv.x * 0.21 + side * (uv.y - 0.5) * 0.148)
	for uv: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.RIGHT]:
		st.set_uv(uv + 4.0 * Vector2.RIGHT)
		st.add_vertex(Vector3(0.05, (uv.x - 0.5) * HALO, (uv.y - 0.5) * HALO))
	return st.commit()
