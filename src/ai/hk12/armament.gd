class_name HK12Armament
extends HK09Armament
## Hammer in both hands, 20 mm on the left shoulder. The clips own the arms;
## only the turret is aimed, against whatever the chest is doing under it.

const HAMMER := preload("res://assets/characters/hk12/impact_hammer.glb")
const CANNON := preload("res://assets/characters/hk12/autocannon.glb")
## The slew ring, from the Thorax joint (armament.py MOUNT, in Godot's axes).
const MOUNT := Vector3(0.430, 0.785, -0.1605)
## Haft to the middle of the striking face, from the left hand (armament.py).
const FACE := Vector3(0, 1.306, 0.43)
const RECOIL := 0.085

var cfg: HeavyConfig
var hammer: Node3D
var turret: Node3D
var cradle: Node3D
var barrel: Node3D
var core := ShaderMaterial.new()
## Set by the robot: the thrusters and the neon run up for a blow.
var heat := 0.0
var piloted := false
var _glow := 0.0
## Where the barrel is pointed, in the world.
var _line := Vector3.ZERO
var _lens: StandardMaterial3D
var _live := true
var _thorax: int
var _hand: int
var _seat: Transform3D
var _grip: Basis
var _bore: Vector3


func _fit() -> void:
	_thorax = skeleton.find_bone("Thorax")
	_hand = skeleton.find_bone("Hammer")
	_seat = _mount(_thorax, CANNON, MOUNT)
	_grip = _mount(_hand, HAMMER, Vector3.ZERO).basis
	core.shader = preload("res://src/ai/hk12/core.gdshader")
	(hammer.find_child("Core", true, false) as MeshInstance3D).material_override = core
	_bore = barrel.position


func _mount(bone: int, scene: PackedScene, at: Vector3) -> Transform3D:
	var kit := scene.instantiate() as Node3D
	for mesh: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.get_active_material(0) as StandardMaterial3D
		if mesh.name == &"Lens":
			_lens = mat.duplicate() as StandardMaterial3D
			mesh.material_override = _lens
		elif mesh.name != &"Core":
			mat.vertex_color_use_as_albedo = true
	var socket := BoneAttachment3D.new()
	skeleton.add_child(socket)
	socket.bone_idx = bone
	socket.add_child(kit)
	# The joints keep Blender's local axes; the weapons were converted.
	var basis := skeleton.get_bone_global_rest(bone).basis.inverse()
	kit.transform = Transform3D(basis, basis * at)
	if scene == HAMMER:
		hammer = kit
	else:
		turret = kit.find_child("Turret", true, false) as Node3D
		cradle = turret.find_child("Cradle", true, false) as Node3D
		barrel = cradle.find_child("Barrel", true, false) as Node3D
	return kit.transform


## From this tick's pose, not the attachments' (they update at the end of the frame).
func _ring() -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(_thorax) * _seat


func muzzle(point: Vector3) -> Transform3D:
	return _ring() * turret.transform * cradle.transform * Transform3D(Basis.IDENTITY, point)


## Where the barrel is pointed, in the world.
func line() -> Vector3:
	return _line


## The hammer in his hands, from this tick's pose.
func hammer_pose() -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(_hand) * Transform3D(_grip)


## Middle of the striking face.
func head() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(_hand) * (_grip * FACE)


func update(delta: float, target: Vector3, charge: float, _blade: Vector3) -> void:
	var ring := _ring()
	var hinge := Vector3.UP * cradle.position.y
	# Stabilised: the line it holds is in the world, so the walk doesn't throw it
	# off. Only how fast that line can swing is limited.
	var rest := ring.basis.orthonormalized() * Vector3(0, -0.05, 1).normalized()
	var wish := (ring * hinge).direction_to(target) if target.is_finite() else rest
	if _line == Vector3.ZERO:
		_line = rest
	var slew := deg_to_rad(cfg.pilot_slew_deg if piloted else cfg.slew_deg) * delta
	var angle := _line.angle_to(wish)
	if angle > slew and angle < PI - 0.01:
		_line = _line.slerp(wish, slew / angle).normalized()
	else:
		_line = wish
	var to := ring.basis.inverse() * _line
	turret.rotation.y = clampf(atan2(to.x, to.z), -deg_to_rad(cfg.traverse_in_deg), deg_to_rad(cfg.traverse_out_deg))
	cradle.rotation.x = -clampf(atan2(to.y, Vector2(to.x, to.z).length()), -deg_to_rad(cfg.depress_deg), deg_to_rad(cfg.elevate_deg))
	_kick = move_toward(_kick, 0.0, delta * 9.0)
	barrel.position = _bore + Vector3.FORWARD * RECOIL * _kick
	_glow = move_toward(_glow, heat, delta * (6.0 if heat > _glow else 1.6))
	core.set_shader_parameter(&"heat", _glow if _live else -1.0)
	if _lens and _live:
		_lens.emission_energy_multiplier = 1.5 + 5.0 * charge


func power_off() -> void:
	_live = false
	heat = 0.0
	_kick = 0.0
	core.set_shader_parameter(&"heat", -1.0)
	_lens.emission_enabled = false


func power_on() -> void:
	_live = true
	_lens.emission_enabled = true
