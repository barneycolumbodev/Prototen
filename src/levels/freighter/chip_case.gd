class_name ChipCase
extends StaticBody3D
## A transport rack with six cassettes of processors. A shot breaks the
## rack. Leave the burnt shell as cover, at the same height as the collider.

signal destroyed
var intact := true
var _boards: MeshInstance3D
var _status: MeshInstance3D


func _ready() -> void:
	collision_layer = Ballistics.LAYER_WORLD
	collision_mask = 0
	set_meta(&"surface", &"thin_metal")
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.67, 0.68, 0.95)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.34
	add_child(collider)
	# Assemble the shell as one draw and the removable cargo as another.
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := Color("18252c")
	var edge := Color("9ba8aa")
	_part(frame, Vector3(0,0.33,0), Vector3(1.59,0.64,0.83), black)
	for s: float in [-1.0,1.0]:
		_part(frame, Vector3(s*.773,.34,0), Vector3(.09,.68,.94), edge)
		for h: float in [.06,.60]:
			_part(frame, Vector3(0,h,s*.423), Vector3(1.64,.068,.076), edge)
		for x: float in [-.64,.64]:
			_part(frame, Vector3(x,.31,s*.433), Vector3(.069,.55,.065), Color("f09c22"))
	_mesh(frame)
	var boards := SurfaceTool.new()
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 6:
		var x := (i-2.5)*.228
		_part(boards, Vector3(x,.659,0), Vector3(.2,.017,.68), Color("188870"))
		for j: int in 4:
			var z := (j-1.5)*.16
			_part(boards, Vector3(x,.679,z), Vector3(.13,.022,.127), Color("f3bf51"))
			_part(boards, Vector3(x,.7,z), Vector3(.105,.022,.105), black)
		for s: float in [-1.0,1.0]:
			_part(boards, Vector3(x,.34,s*.422), Vector3(.16,.17,.03), Color("156b64"))
			_part(boards, Vector3(x,.34,s*.439), Vector3(.108,.11,.03), Color("f3bf51"))
	_boards = _mesh(boards)
	var strip := BoxMesh.new()
	strip.size = Vector3(1.15,.038,.896)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color("3fe8ff")
	glow.emission_energy_multiplier = 4.0
	strip.material = glow
	_status = MeshInstance3D.new()
	_status.mesh = strip
	_status.position.y = .503
	add_child(_status)


func _mesh(st: SurfaceTool) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = .28
	mat.roughness = .38
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


static func _part(st: SurfaceTool, at: Vector3, size: Vector3, tint: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	st.set_color(tint.srgb_to_linear())
	for i: int in indices:
		st.set_normal(normals[i])
		st.add_vertex(at + points[i])


func reset() -> void:
	intact = true
	_boards.show()
	_status.show()


func on_ballistic_hit(hit: BallisticHit) -> void:
	if hit.shooter is Player:
		smash()


func on_ragdoll_hit(hit: RagdollImpacts.Hit) -> void:
	if intact and hit.speed >= SurfaceLibrary.shared().for_collider(self).dent_min_speed:
		smash()


func smash() -> void:
	if not intact:
		return
	intact = false
	_boards.hide()
	_status.hide()
	var at := global_position + Vector3.UP*.68
	Sfx.play_at(&"gx4_zap", at, 2.0)
	Fx.blade_strike(at, Vector3.UP, Vector3.RIGHT)
	Fx.debris(at, Vector3.UP*3.0, Color("bd924f"), .064, 15, 1.0, &"sheet_metal")
	Fx.vent_steam(at, Vector3.UP)
	destroyed.emit()
