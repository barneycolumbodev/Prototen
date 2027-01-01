class_name HK09
extends Node3D
## HK-09 locomotion, local +Z forward. A standalone rig follows a level path.
## HunterKiller advances the same clips in place and owns actual travel.

signal footfall(gait: Mode, left: bool, point: Vector3)

enum Mode { WALK, BRACE, SPRINT, WALL_RUN }

const SPEED: Array[float] = [0.78, 0.0, 10.0, 12.0]
const CLIPS: Array[StringName] = [&"Walk", &"Brace", &"Sprint", &"WallRun"]
# First movement of the unloaded leg, in seconds after each contact.
# Walk has nine frames of double support. The fast clips spring free earlier.
const RELEASE: Array[float] = [9.0 / 60, 0.0, 6.0 / 60, 5.0 / 60]
const LAND: Array[StringName] = [&"hk09_walk", &"", &"hk09_run", &"hk09_wall"]
const HIP_HEIGHT := 1.2

## Optional formation leader. Pause the gait inside the trailing gap.
@export var leader: Node3D
@export_range(0.5, 8.0) var trail_gap := 2.4

var mode := Mode.WALK
var _elapsed := 0.0
var _interval := 0.0
var _step := 0
var _loaded := false
var _toes: Array[int] = []
@onready var _skeleton: Skeleton3D = $Model/Chassis/Skeleton3D
var _vents: Array[CPUParticles3D] = []
var _roll := 0.0
var _side := 0
var _distance := 0.0
var _height := 0.0
var _upright: Array[Transform3D] = []
var _folded: Array[Transform3D] = []
var _shell: MeshInstance3D
var _finish: ShaderMaterial
## The armour's materials, lit by the place it stands in.
var plating := HunterPlating.new()
var _scan: ShaderMaterial
var _shutters: Array[MeshInstance3D] = []
## Per chassis. The heavy (HK12) sets its own before _ready.
var paces: Array[float] = SPEED
var releases: Array[float] = RELEASE
var landings: Array[StringName] = LAND
var _jet_at := Vector3(0.04, -0.15, -0.115)
var _cell_at := Vector3(0.0321, 0.0795, 0.2695)
var _cell_tilt := 0.0
var _shell_name := "HK-09 Baseline"
@onready var _model: Node3D = $Model
@onready var _player: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	plating.dress(_model)
	var chassis := shell()
	if chassis:
		Settings.adaptive.track(chassis, AdaptiveResolution.ACTORS)
	for bank: StringName in [&"hk09_walk", &"hk09_run", &"hk09_wall", &"hk09_swing",
			&"hk09_drive", &"hk09_load", &"hk09_purge"]:
		Sfx.bank(bank)
	_toes.assign([_skeleton.find_bone("Toe.L"), _skeleton.find_bone("Toe.R")])
	for side: int in [-1, 1]:
		var mount := BoneAttachment3D.new()
		_skeleton.add_child(mount)
		mount.bone_name = "Shin.L" if side > 0 else "Shin.R"
		# Align with the row of rear vents, using the actual knee-to-ankle
		# axis on each side. The GLB joints retain Blender's local axes.
		var knee := _skeleton.get_bone_global_rest(mount.bone_idx)
		var ankle := _skeleton.get_bone_global_rest(_skeleton.find_bone(
			"Spring.L" if side > 0 else "Spring.R"))
		var rail := Basis(Quaternion(Vector3.UP, (knee.origin - ankle.origin).normalized()))
		var jet := _steam(side)
		jet.basis = knee.basis.inverse() * rail
		jet.position = jet.basis * (_jet_at * Vector3(side, 1, 1))
		mount.add_child(jet)
		_vents.append(jet)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip: StringName in CLIPS:
		if clip != &"Brace" and _player.has_animation(clip):
			_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_play(Mode.WALK)


func _play(next: Mode, blend := 0.0) -> void:
	mode = next
	_elapsed = 0.0
	_player.play(CLIPS[mode], blend)
	_player.advance(0.0)
	_interval = _player.current_animation_length * 0.5
	# Wall transfers take exactly one step in flight. Do not hit an
	# imaginary plane halfway through a roll or a crossfade.
	_step = 1 if blend > 0.0 else 0
	_loaded = false


func prepare_sprint() -> void:
	if mode == Mode.WALK:
		_play(Mode.BRACE, 0.16)
		Sfx.play_at(&"hk09_load", _model.to_global(Vector3.UP * 1.2), -2.0, 0.01)


## Straight into the run, without loading the springs first. For a pilot, who
## asked for it now.
func run() -> void:
	if mode != Mode.SPRINT:
		_play(Mode.SPRINT, 0.14)


## Steam out of both shins, with none of the noise.
func puff() -> void:
	for jet in _vents:
		jet.restart()
		jet.emitting = true


## The GLB bakes three amber strips into the same emission map as the eye.
## Close a metal shutter over each depleted outer cell. Centre is main power.
func set_reserves(chest: HitboxPart, remaining: int) -> void:
	if _shutters.is_empty():
		var cover := BoxMesh.new()
		cover.size = Vector3(0.014, 0.048, 0.005)
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color("15181b")
		steel.metallic = 0.75
		cover.material = steel
		for side: int in [-1, 1]:
			var shutter := MeshInstance3D.new()
			shutter.mesh = cover
			shutter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shutter.position = _cell_at * Vector3(side, 1, 1)
			shutter.rotation.x = _cell_tilt
			chest.add_child(shutter)
			_shutters.append(shutter)
	for i: int in _shutters.size():
		_shutters[i].visible = i >= remaining


## Everything that surrounds the scanner. A pilot hides it.
func shell() -> MeshInstance3D:
	return _model.find_child(_shell_name, true, false) as MeshInstance3D


## In the middle of something the walk has to take over from.
func busy() -> bool:
	return mode != Mode.WALK


func _prepare_finish() -> void:
	if not _shell:
		_shell = shell()
		# Only this unit's optic and chest cells go dark.
		_finish = plating.dark(_shell.get_active_material(0) as ShaderMaterial)
		_scan = ShaderMaterial.new()
		_scan.shader = preload("res://src/ai/hk09/nanites.gdshader")


func healing(active: bool, progress := 0.0) -> void:
	if active:
		_prepare_finish()
		_shell.material_overlay = _scan
		_scan.set_shader_parameter(&"progress", progress)
	elif _shell:
		_shell.material_overlay = null


func blackout() -> void:
	_prepare_finish()
	_shell.material_override = _finish
	_shell.material_overlay = null


## Compress the springs to the last planted frame of Brace. The powerless
## chassis sinks farther over its knees, with the weapon arms hanging loose.
func collapse() -> void:
	blackout()
	rotation.x = 0.0
	_upright.clear()
	_folded.clear()
	for i: int in _skeleton.get_bone_count():
		_upright.append(_skeleton.get_bone_pose(i))
	_play(Mode.BRACE)
	_player.advance(0.77)
	var drop := 0.32
	var hips := _skeleton.find_bone("Pelvis")
	var pose := _skeleton.get_bone_global_pose(hips)
	pose.origin.y -= drop
	_skeleton.set_bone_global_pose(hips, pose)
	_pitch("Lumbar", 0.47)
	_pitch("Cervical", 1.07)
	for side: String in [".L", ".R"]:
		var spring := _skeleton.find_bone("Spring" + side)
		var ankle := _skeleton.get_bone_global_pose(spring).origin + Vector3.UP * drop
		var outward := 1.0 if side == ".L" else -1.0
		LimbPose.reach(_skeleton, spring, ankle, Vector3(outward * 0.45, 0, 1))
		var shoulder := _skeleton.get_bone_global_pose(_skeleton.find_bone("Biceps" + side))
		var wrist := shoulder.origin + Vector3(outward * 0.22, -0.82, 0.22)
		LimbPose.reach(_skeleton, _skeleton.find_bone("Claw" + side), wrist, Vector3(outward * 0.4, 0, -1))
	for i: int in _skeleton.get_bone_count():
		_folded.append(_skeleton.get_bone_pose(i))
	_blend_fold(0.0)
	_vent()
	Sfx.play_at(&"impact_metal", global_position + Vector3.UP, 3.0)


func _pitch(bone: String, angle: float) -> void:
	var i := _skeleton.find_bone(bone)
	var pose := _skeleton.get_bone_global_pose(i)
	pose.basis = Basis(Vector3.RIGHT, angle) * pose.basis
	_skeleton.set_bone_global_pose(i, pose)


func _blend_fold(weight: float) -> void:
	for i: int in _folded.size():
		_skeleton.set_bone_pose(i, _upright[i].interpolate_with(_folded[i], weight))


func fold(delta: float) -> void:
	if _elapsed < 0.52:
		_elapsed += delta
		_blend_fold(smoothstep(0.0, 0.52, _elapsed))
		if _elapsed >= 0.52:
			Sfx.play_at(&"hk09_run", global_position, 3.0)
			# Rise to a neutral walk, never back into the interrupted attack.
			_player.play(&"Walk", 0.0)
			_player.advance(0.0)
			for i: int in _upright.size():
				_upright[i] = _skeleton.get_bone_pose(i)
			_blend_fold(1.0)


func rise(progress: float) -> void:
	_blend_fold(1.0 - smoothstep(0.0, 1.0, progress))
	if progress >= 0.5 and _shell.material_override:
		_shell.material_override = null
		_vent()


func walk() -> void:
	_side = 0
	_play(Mode.WALK, 0.2)


## Supply a point on a parallel wall at the desired running height.
## The visual rotates about the hips, then seats both blades on the plane.
func wall_run(contact: Vector3) -> bool:
	var local := to_local(contact)
	if mode != Mode.SPRINT or not is_zero_approx(_roll) or absf(local.x) < 0.6 or local.y < 0.55:
		return false
	_distance = absf(local.x)
	_side = int(signf(local.x))
	_height = local.y
	_play(Mode.WALL_RUN, 0.12)
	return true


func leave_wall() -> void:
	if mode == Mode.WALL_RUN:
		_side = 0
		_play(Mode.SPRINT, 0.12)


func _physics_process(delta: float) -> void:
	if mode == Mode.WALK and is_instance_valid(leader):
		var offset := leader.global_position - global_position
		offset.y = 0.0
		var gap := offset.length() - trail_gap
		if gap <= 0.001:
			return
		var target_yaw := atan2(offset.x, offset.z)
		var facing := global_rotation
		facing.y = rotate_toward(facing.y, target_yaw, 2.2 * delta)
		global_rotation = facing
		var alignment := maxf(0.0, global_basis.z.dot(offset.normalized()))
		delta = minf(delta * alignment, gap / paces[Mode.WALK])
	advance_gait(delta, true)


func advance_gait(delta: float, travel: bool = false) -> void:
	if delta <= 0.0:
		return
	if mode == Mode.BRACE:
		if _elapsed < 0.53 and _elapsed + delta >= 0.53:
			_vent()
		if _elapsed + delta >= 1.0:
			delta -= 1.0 - _elapsed
			_play(Mode.SPRINT)
	_elapsed += delta
	_player.advance(delta)
	if travel:
		translate(Vector3.BACK * paces[mode] * delta)
	_roll = move_toward(_roll, float(_side), delta / _interval)
	var weight := smoothstep(0.0, 1.0, absf(_roll))
	var angle := signf(_roll) * weight * PI * 0.5
	_model.rotation.z = angle
	var hip := Vector3(signf(_roll) * (_distance - HIP_HEIGHT), _height, 0.0)
	_model.position = (Vector3.UP * HIP_HEIGHT).lerp(hip, weight) - _model.basis.y * HIP_HEIGHT

	if mode != Mode.BRACE:
		_footwork()


func _footwork() -> void:
	# Run off the same clock as AnimationPlayer. Only consume each cue once,
	# even if a slow frame crosses both the contact and the motor start.
	while _elapsed + 0.000001 >= _step * _interval:
		var age := _elapsed - _step * _interval
		var index := _step % 2
		var walking := mode == Mode.WALK
		if not _loaded:
			var toe := _skeleton.get_bone_global_pose(_toes[index]).origin
			var point := _skeleton.to_global(toe)
			Sfx.play_at(landings[mode], point, -6.0 if walking else -1.6, 0.035)
			if not walking:
				Fx.blade_strike(point, _model.global_basis.y, _model.global_basis.z)
			_loaded = true
			footfall.emit(mode, index == 0, point)
		if age + 0.000001 < releases[mode]:
			break
		var motor := _model.to_global(Vector3.UP * 0.94)
		Sfx.play_at(&"hk09_swing" if walking else &"hk09_drive", motor,
				-6.0 if walking else -3.5, 0.045)
		_step += 1
		_loaded = false


func _vent() -> void:
	Sfx.play_at(&"hk09_purge", _model.to_global(Vector3.UP * 0.65), -1.5, 0.01)
	for jet in _vents:
		jet.restart()
		jet.emitting = true


func _steam(side: int) -> CPUParticles3D:
	var jet := CPUParticles3D.new()
	jet.emitting = false
	jet.one_shot = true
	jet.amount = 38
	jet.lifetime = 0.52
	jet.explosiveness = 0.68
	jet.local_coords = false
	jet.direction = Vector3(side * 0.7, 0.06, -1.0)
	jet.spread = 14.0
	jet.initial_velocity_min = 2.2
	jet.initial_velocity_max = 3.8
	jet.gravity = Vector3.UP * 2.2
	jet.damping_min = 2.1
	jet.damping_max = 3.0
	jet.scale_amount_curve = Curve.new()
	jet.scale_amount_curve.add_point(Vector2(0, 0.13))
	jet.scale_amount_curve.add_point(Vector2(1, 1))
	jet.color_ramp = Gradient.new()
	jet.color_ramp.colors = PackedColorArray([Color(0.85, 0.93, 1, 0.56), Color(1, 1, 1, 0)])
	var mist := GradientTexture2D.new()
	mist.width = 64
	mist.height = 64
	mist.fill = GradientTexture2D.FILL_RADIAL
	mist.fill_from = Vector2(0.5, 0.5)
	mist.fill_to = Vector2(1.0, 0.5)
	mist.gradient = Gradient.new()
	mist.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = mist
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.66
	quad.material = material
	jet.mesh = quad
	return jet
