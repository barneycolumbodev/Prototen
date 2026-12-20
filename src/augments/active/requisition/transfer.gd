class_name RequisitionTransfer
extends Node3D
## One clock drives the physical switch, the outgoing signal and the
## observer's view. This rig lives outside the suspended player camera.

var arm: ArmRig
var screen := CanvasLayer.new()
var cloud: MultiMeshInstance3D
var _cfg: RequisitionKeyData
var _cam: Camera3D
var _signal := ShaderMaterial.new()
var _skin := ShaderMaterial.new()
var _dust := ShaderMaterial.new()
var _shell := Node3D.new()
var _age := 0.0
var _pressed := false


func setup(player: Player, cfg: RequisitionKeyData) -> void:
	_cfg = cfg
	_cam = player.camera()
	arm = ArmRig.make(null, cfg.scene, cfg.viewmodel, "RequisitionRig")
	add_child(arm)
	arm.repaint(player.colors)
	arm.raise_share = 0.49
	screen.layer = 9
	screen.hide()
	add_child(screen)
	var panel := ColorRect.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_signal.shader = preload("res://src/augments/active/requisition/signal_loss.gdshader")
	panel.material = _signal
	screen.add_child(panel)
	add_child(_shell)
	_skin.shader = preload("res://src/augments/active/requisition/breakup.gdshader")
	_dust.shader = preload("res://src/augments/active/requisition/swarm.gdshader")
	Sfx.bank(&"hk09_transfer")


func begin(player: Player) -> void:
	_age = 0.0
	_pressed = false
	_cam.fov = Settings.vertical_fov
	arm.hide()
	# Hold the last visible pose while the real body leaves play. Borrow its
	# skeleton and surfaces, never overwrite the suit, livery or cloak.
	if player.operative and player.operative.external:
		for mesh: MeshInstance3D in player.operative.appearance.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree() and mesh.mesh:
				_copy(mesh)
		_make_cloud(player.operative.appearance.skeleton)


func _copy(source: MeshInstance3D) -> void:
	var part := MeshInstance3D.new()
	part.layers = OperativeBody.EXTERNAL_LAYER
	part.mesh = source.mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell.add_child(part)
	part.global_transform = source.global_transform
	if source.skin:
		part.skin = source.skin
		part.skeleton = part.get_path_to(source.get_node(source.skeleton))
	for i: int in part.mesh.get_surface_count():
		part.set_surface_override_material(i, source.get_active_material(i))


## Seed each segment of the posed skeleton once. The shader carries all
## fragments to the moving thorax in one draw, including the long-range arc.
func _make_cloud(sk: Skeleton3D) -> void:
	var particles := MultiMesh.new()
	particles.transform_format = MultiMesh.TRANSFORM_3D
	particles.use_custom_data = true
	particles.mesh = BoxMesh.new()
	particles.instance_count = 768
	var rng := RandomNumberGenerator.new()
	var starts := PackedVector3Array()
	var ends := PackedVector3Array()
	var radii := PackedFloat32Array()
	for bone: int in sk.get_bone_count():
		var parent := sk.get_bone_parent(bone)
		var bone_name := sk.get_bone_name(bone)
		if parent >= 0 and bone_name != "hips":
			starts.append(sk.get_bone_global_pose(parent).origin)
			ends.append(sk.get_bone_global_pose(bone).origin)
			radii.append(0.14 if bone_name in ["spine", "chest", "neck"] else 0.065)
	for i: int in particles.instance_count:
		var bone := i % starts.size()
		var at := starts[bone].lerp(ends[bone], rng.randf())
		var offset := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() * radii[bone]
		particles.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + offset))
		particles.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	cloud = MultiMeshInstance3D.new()
	cloud.layers = OperativeBody.EXTERNAL_LAYER
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.material_override = _dust
	cloud.multimesh = particles
	cloud.hide()
	add_child(cloud)
	cloud.global_transform = sk.global_transform
	_dust.set_shader_parameter(&"source_chest", sk.to_global(sk.get_bone_global_pose(sk.find_bone("chest")).origin))


func advance(robot: HunterKiller, real: float) -> bool:
	_age += real
	# A cutaway can start during the flash. Skip building the swarm for
	# ordinary first-person play, where it is entirely outside the mask.
	if not _cam.current and not cloud and robot.player.operative:
		_make_cloud(robot.player.operative.appearance.skeleton)
	if _age < _cfg.press_s:
		var t := _age / _cfg.press_s
		arm.visible = _cam.current
		arm.extra = _cam.global_transform
		arm.seek(t)
		arm.tick(real, t, robot.player)
		return false
	if not _pressed:
		_pressed = true
		arm.hide()
		Sfx.play_ui(&"hk09_transfer", -2.0, 0.0)
		for part: MeshInstance3D in _shell.get_children():
			part.material_override = _skin
	var phase := clampf((_age - _cfg.press_s) / _cfg.transfer_s, 0.0, 1.0)
	screen.visible = _cam.current
	_signal.set_shader_parameter(&"phase", phase)
	_skin.set_shader_parameter(&"phase", phase)
	_shell.visible = phase < 0.42
	if cloud:
		var chest := robot.chest_position()
		cloud.custom_aabb = AABB(Vector3.ZERO, Vector3.ZERO).expand(cloud.to_local(chest)).grow(3.0)
		_dust.set_shader_parameter(&"destination", chest)
		_dust.set_shader_parameter(&"phase", phase)
		cloud.show()
	return phase >= 1.0


func clear() -> void:
	screen.hide()
	arm.hide()
	_shell.show()
	for part: Node in _shell.get_children():
		part.free()
	if is_instance_valid(cloud):
		cloud.free()
		cloud = null
