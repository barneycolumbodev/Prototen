class_name KestrelRig
extends RefCounted
## Flight pose on the original HK-09 skeleton. The wing pivots, gimbals and
## launchers are rigid children of the banking chassis. Local +Z is forward.

const WINGS := preload("res://assets/characters/hk09/kestrel.glb")
const ALLOY := preload("res://src/ai/hk09/kestrel_alloy.gdshader")
const PLUME := preload("res://src/ai/jet/jet_flame.gdshader")
const HIP := Vector3(0, 1.43, 0)
const MOUTH := Vector3(0, 0.083, 0.46)

var robot: HunterKiller
var sk: Skeleton3D
var wings: Array[Node3D] = []
var engines: Array[Node3D] = []
var pods: Array[MeshInstance3D] = []
var flames: Array[MeshInstance3D] = []
var motor := AudioStreamPlayer3D.new()
var _metal := ShaderMaterial.new()
var _clock := 0.0
var _kick: Array[float] = [0.0, 0.0]
var _fold := 0.0


func _init(hunter: HunterKiller) -> void:
	robot = hunter
	sk = robot.rig._skeleton
	sk.reset_bone_poses()
	for body: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		var base := body.get_active_material(0) as StandardMaterial3D
		var hull := ShaderMaterial.new()
		hull.shader = ALLOY
		hull.set_shader_parameter(&"chassis", true)
		hull.set_shader_parameter(&"base_tex", base.albedo_texture)
		hull.set_shader_parameter(&"orm_tex", base.metallic_texture)
		hull.set_shader_parameter(&"normal_tex", base.normal_texture)
		hull.set_shader_parameter(&"emit_tex", base.emission_texture)
		body.material_override = hull
	# Follow the thorax through the shutdown and restart poses. The kit
	# was modelled around the whole skeleton in its rest pose.
	var mount := BoneAttachment3D.new()
	sk.add_child(mount)
	mount.bone_name = "Thorax"
	var kit := WINGS.instantiate() as Node3D
	mount.add_child(kit)
	kit.transform = sk.get_bone_global_rest(mount.bone_idx).affine_inverse() * kit.transform
	_metal.shader = ALLOY
	for piece: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		piece.material_override = _metal
	for side: String in ["L", "R"]:
		var sign_x := 1.0 if side == "L" else -1.0
		var wing := kit.get_node("Wing" + side) as Node3D
		var engine := wing.get_node("Engine" + side) as Node3D
		var pod := wing.get_node("Pod" + side) as MeshInstance3D
		pod.material_override = _metal.duplicate()
		wings.append(wing)
		engines.append(engine)
		pods.append(pod)
		flames.append(exhaust(engine, 0.46, 0.158))
		robot.attach_box(engine, "Engine." + side, Vector3.DOWN * 0.05, Vector3(0.42, 0.83, 0.42))
		robot.attach_box(pod, "Pod." + side, Vector3.ZERO, Vector3(0.36, 0.35, 0.8))
		var spar := robot.attach_box(wing, "Wing." + side, Vector3(sign_x * 0.9, 0.32, -0.16),
				Vector3(1.85, 0.14, 0.53))
		spar.rotation = Vector3(0, sign_x * 0.35, sign_x * 0.29)
	motor.bus = &"SFX"
	motor.unit_size = 10.0
	motor.max_distance = 72.0
	motor.position = Vector3.UP * 2.1
	motor.volume_db = -9.0
	kit.add_child(motor)
	var bank := Sfx.bank(&"jet_thrust")
	if not bank.is_empty():
		motor.stream = bank[0]
	for cue: StringName in [&"hk09_lock", &"hk09_salvo", &"hk09_incoming", &"hk09_burst", &"jet_ignite", &"jet_sputter"]:
		Sfx.bank(cue)


static func exhaust(parent: Node3D, offset: float, radius: float) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = radius
	cone.bottom_radius = radius * 0.2
	cone.height = 1.0
	cone.radial_segments = 12
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = PLUME
	mat.set_shader_parameter(&"seed", randf() * 10.0)
	var plume := MeshInstance3D.new()
	plume.mesh = cone
	plume.material_override = mat
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.position.y = -offset - 0.5
	parent.add_child(plume)
	return plume


func recoil(index: int) -> void:
	_kick[index] = 1.0


func cut_power() -> void:
	motor.stop()
	_metal.set_shader_parameter(&"heat", 0.0)
	for i: int in pods.size():
		(pods[i].material_override as ShaderMaterial).set_shader_parameter(&"heat", 0.0)
		flames[i].hide()


func update(delta: float, aim: Vector3, armed: int, charge: float, tight: bool) -> void:
	_clock += delta
	var tuning := robot.flight.config
	var v := robot.global_basis.inverse() * robot.get_real_velocity()
	var speed := clampf(v.length() / tuning.strafe_speed, 0.0, 1.0)
	var turn := clampf(v.x / tuning.strafe_speed, -1.0, 1.0)
	var offline := robot.state == HunterKiller.State.STAGGER
	var lean := Vector3(0.13 + 0.37 * v.z / tuning.strafe_speed, 0.0,
			-deg_to_rad(tuning.bank_degrees) * turn)
	if offline:
		lean = Vector3(0.48, 0.0, 0.66)
	var body := robot.rig
	body.rotation = body.rotation.lerp(lean, 1.0 - exp(-delta * 8.0))
	body.position = HIP - body.basis * HIP
	var local := body.to_local(aim)
	var pitch := atan2(2.47 - local.y, maxf(0.1, local.z))
	_pose("Scanner", clampf(pitch, -0.36, 0.72), -body.rotation.z * 0.72)
	_fold = move_toward(_fold, 1.0 if tight else 0.0, delta * 4.0)
	for i: int in 2:
		var s := 1.0 if i == 0 else -1.0
		var side := ".L" if i == 0 else ".R"
		var sway := s * (sin(_clock * 3.2) * 0.05 + 0.16 + turn * 0.26)
		_pose("Thigh" + side, -0.38 + sway + speed * 0.4, s * 0.09 + turn * 0.18)
		_pose("Shin" + side, 0.49 + sway + speed * 0.69, s * 0.11)
		_pose("Biceps" + side, 0.25 + speed * 0.51, s * 0.23 + turn * 0.18)
		_pose("Forearm" + side, -0.62 + speed * 0.82 + sway, s * 0.11)
		wings[i].rotation.y = s * (speed * 0.19 + _fold * 0.91)
		engines[i].rotation = Vector3(v.z * 0.025, 0, -turn * 0.23 + s * 0.08)
		_kick[i] = move_toward(_kick[i], 0.0, delta * 4.2)
		var pod := pods[i]
		var target := aim - pod.global_position
		if armed == i and robot.flight.has_headroom():
			# Initial tangent of the lofted launch, before the diving turn.
			target.y += 4.0 * tuning.loft * smoothstep(0.0, 0.72, charge)
		if target.slide(Vector3.UP).length_squared() > 0.01:
			var to := Basis.looking_at(target, Vector3.UP, true)
			pod.global_basis = pod.global_basis.slerp(to, 1.0 - exp(-delta * 17.0))
		pod.rotate_object_local(Vector3.RIGHT, -_kick[i] * delta * 2.6)
		var heat := 0.0 if offline else (0.5 + charge if armed == i else 0.22)
		(pod.material_override as ShaderMaterial).set_shader_parameter(&"heat", heat)
		flames[i].visible = not offline
		if not offline:
			var thrust := 0.76 + 0.6 * speed + sin(_clock * 23.0 + s) * 0.07
			flames[i].scale.y = thrust * 1.55
			flames[i].position.y = -0.46 - flames[i].scale.y * 0.5
			(flames[i].material_override as ShaderMaterial).set_shader_parameter(&"thrust", thrust)
	if not offline:
		_metal.set_shader_parameter(&"heat", 0.75 + speed * 0.7)
		motor.pitch_scale = (0.72 + speed * 0.49) * maxf(0.25, Engine.time_scale)
		motor.volume_db = -7.0 + speed * 8.0
		if motor.stream and not motor.playing:
			motor.play()


# Turn the rigid link about its joint without changing the parent's translation.
func _pose(bone: String, pitch: float, roll: float) -> void:
	var id := sk.find_bone(bone)
	var pose := sk.get_bone_global_pose(id)
	pose.basis = Basis.from_euler(Vector3(pitch, 0, roll)) * sk.get_bone_global_rest(id).basis
	sk.set_bone_global_pose(id, pose)
