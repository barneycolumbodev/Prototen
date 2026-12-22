class_name OperativePose
extends RefCounted
## Live GS-2 skeleton. All targets are in rig space (+X left, +Z forward).
## The controller owns time, distance, collision, camera and stride. Pose
## from rest every frame, before solving the arms against the moved chest.

const PoseConfig = preload("res://src/player/operative_pose_config.gd")
var cfg: PoseConfig = preload("res://data/player/operative_pose_default.tres")


class Leg:
	var side: float
	var thigh: int
	var shin: int
	var boot: int
	var socket: Vector3
	var upper: float
	var lower: float
	var ankle_height: float
	var boot_rest: Quaternion
	var ankle: Vector3
	var angles: Vector3
	var normal: Vector3
	## World-space contact plane shared with the sole shadows.
	var supported: bool = false
	var ground: Vector3
	var ground_normal: Vector3 = Vector3.UP
	var sample_frame: int = -1

	func _init(s: Skeleton3D, suffix: String, sign_x: float, pelvis: Vector3) -> void:
		side = sign_x
		thigh = s.find_bone("thigh." + suffix)
		shin = s.find_bone("shin." + suffix)
		boot = s.find_bone("foot." + suffix)
		socket = s.get_bone_global_rest(thigh).origin - pelvis
		upper = s.get_bone_rest(shin).origin.length()
		lower = s.get_bone_rest(boot).origin.length()
		ankle_height = s.get_bone_global_rest(boot).origin.y
		boot_rest = s.get_bone_global_rest(boot).basis.get_rotation_quaternion()

	## Keep the joint lengths even when a target is out of reach. Both
	## segments share the same hinge, including when the knee opens out.
	func solve(s: Skeleton3D, hip: Vector3, pelvis: Quaternion, knee_yaw: float) -> void:
		var reach: Vector3 = ankle - hip
		var axis: Vector3 = reach.normalized() if reach.length_squared() > 0.00001 else Vector3.DOWN
		var d: float = clampf(reach.length(), absf(upper - lower) + 0.01, upper + lower - 0.001)
		var along: float = (upper * upper - lower * lower + d * d) / (2.0 * d)
		var bend: Vector3 = Vector3.LEFT.rotated(Vector3.UP, knee_yaw).cross(axis)
		if bend.length_squared() < 0.0001:
			bend = Vector3.UP
		var hinge: Vector3 = axis.cross(bend).normalized()
		var knee: Vector3 = axis * along + hinge.cross(axis) * sqrt(maxf(upper * upper - along * along, 0.0))
		var femur: Quaternion = _bone(hinge, knee.normalized())
		var tibia: Quaternion = _bone(hinge, (axis * d - knee).normalized())
		var foot: Quaternion = Quaternion(Vector3.UP, normal) * Quaternion.from_euler(angles) * boot_rest
		s.set_bone_pose_rotation(thigh, pelvis.inverse() * femur)
		s.set_bone_pose_rotation(shin, femur.inverse() * tibia)
		s.set_bone_pose_rotation(boot, tibia.inverse() * foot)

	static func _bone(hinge: Vector3, direction: Vector3) -> Quaternion:
		return Basis(hinge, direction, hinge.cross(direction)).get_rotation_quaternion()


var legs: Array[Leg] = []
var _s: Skeleton3D
var _root: int
var _hips: int
var _spine: int
var _chest: int
var _neck: int
var _head: int
var _rest: Array[Quaternion] = []
var _home: Vector3
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _last_frame: int = -2
var _facing: float = 0.0
var _pivot: float = 0.0
var _pivot_side: float = 0.0
var _breath: float = 0.0
var _travel: Vector3 = Vector3.BACK
var _move: float = 0.0
var _pace: float = 0.0
var _stride: float = 0.0
var _crouch: float = 0.0
var _skid: float = 0.0
var _air: float = 0.0
var _dash: float = 0.0
var _wall: float = 0.0
var _wall_distance: float = 0.4
var _vault: float = 0.0
var _dive: float = 0.0
var _kick: float = 0.0
var _extension: float = 0.0
var _stamp: float = 0.0
var _stamp_height: float = 0.0
var _hip: Vector3
var _pelvis: Quaternion


func setup(appearance: BodyAppearance) -> void:
	_s = appearance.skeleton
	_root = _s.find_bone("root")
	_hips = _s.find_bone("hips")
	_spine = _s.find_bone("spine")
	_chest = _s.find_bone("chest")
	_neck = _s.find_bone("neck")
	_head = _s.find_bone("head")
	_rest.resize(_s.get_bone_count())
	for i: int in _rest.size():
		_rest[i] = _s.get_bone_global_rest(i).basis.get_rotation_quaternion()
	_home = _s.get_bone_global_rest(_hips).origin
	legs = [Leg.new(_s, "L", 1.0, _home), Leg.new(_s, "R", -1.0, _home)]
	_ray.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	_last_frame = -2


## After a scene had the bones: hips back on the root, everything from rest.
func reset() -> void:
	if not _s:
		return
	for i: int in _s.get_bone_count():
		_s.reset_bone_pose(i)
	_last_frame = -2


func update(player: Player, delta: float, eye_body: Node3D = null) -> void:
	if not _s or not player.gait:
		return
	var dt: float = delta * TimeControl.player_boost()
	# The body can be culled for long stretches. Resume at the current
	# pose, even if the player has since jumped, crouched or stopped.
	var frame: int = Engine.get_process_frames()
	var snap: bool = frame > _last_frame + 1
	_last_frame = frame
	_motion(player, dt, snap)
	_torso(player)
	if eye_body:
		# Lean moves the collar towards the eye. Compensate before probing
		# the ground so the feet and contact shadows still agree on slopes.
		var offset: Vector3 = player.global_basis.transposed() * player.camera_lag
		var drive: float = maxf(0.0, _travel.z) * (_pace * _move + _dash)
		offset.z += player.body_config.eye_setback + player.body_config.lean_clearance * minf(1.5, drive + _vault)
		eye_body.position = offset
	var transform: Transform3D = _s.global_transform
	var floor_contact: bool = player.is_on_floor() and not player.is_mantling()
	var drop: float = 0.0
	for leg: Leg in legs:
		_step(player, leg)
		_actions(player, leg)
		if floor_contact:
			_fit_ground(player, leg, transform)
			var hip: Vector3 = _hip + _pelvis * leg.socket
			var gap: Vector3 = hip - leg.ankle
			var limit: float = leg.upper + leg.lower - 0.004
			var vertical: float = sqrt(maxf(limit * limit - gap.x * gap.x - gap.z * gap.z, 0.0))
			drop = maxf(drop, gap.y - vertical)
	_hip.y -= minf(drop, 0.14)
	_s.set_bone_pose_position(_root, _hip - _home)
	for leg: Leg in legs:
		var yaw: float = leg.angles.y + leg.side * (0.07 + 0.14 * (_crouch + 1.0 - _move))
		leg.solve(_s, _hip + _pelvis * leg.socket, _pelvis, yaw)


func _motion(p: Player, dt: float, snap: bool) -> void:
	var v: Vector3 = p.global_basis.transposed() * p.velocity
	var flat: Vector3 = Vector3(-v.x, 0.0, -v.z)
	var speed: float = flat.length()
	var footed: bool = p.is_wallrunning() or (p.is_on_floor() and p.move_state == Player.MoveState.NORMAL and not p.is_dashing())
	var f: float = 1.0 if snap else 1.0 - exp(-22.0 * dt)
	if speed > 0.3:
		_travel = _travel.lerp(flat / speed, f)
		_stride = p.gait.stride(speed)
	_move = lerpf(_move, smoothstep(0.3, 1.2, speed) if footed else 0.0, f)
	# Small aim corrections twist the waist over planted feet. Beyond that
	# the leading foot steps round first, then the trailing foot catches up.
	if snap or not footed or _move > 0.1:
		_facing = p.yaw
		_pivot = 0.0
	var facing_error: float = angle_difference(_facing, p.yaw)
	if _pivot == 0.0 and absf(facing_error) > 0.45:
		_pivot_side = signf(facing_error)
		_pivot = 0.001
	if _pivot > 0.0:
		_pivot += dt * 4.6
		if _pivot >= 1.0:
			_facing = p.yaw
			_pivot = 0.0
	_pace = lerpf(_pace, clampf(speed / maxf(p.movement.sprint_speed, 0.1), 0.0, 1.0), f)
	_breath = fmod(_breath + dt * TAU * cfg.breath_hz * (1.0 + _pace), TAU)
	_crouch = smoothstep(0.0, 1.0, p._crouch_blend)
	var phase: Player.DropkickPhase = p.dropkick_phase_now()
	var skid: bool = p.is_sliding() or phase == Player.DropkickPhase.RECOVER
	_skid = lerpf(_skid, 1.0 if skid else 0.0, f)
	_wall = lerpf(_wall, p.wall_side if p.is_wallrunning() else 0.0, f)
	if p.is_wallrunning():
		_ray.from = p.global_position + Vector3.UP
		_ray.to = _ray.from - p._wall_normal * (p._capsule.radius + p.movement.wallrun_detect)
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty():
			var point: Vector3 = hit.position
			_wall_distance = minf(_ray.from.distance_to(point), 0.68)
	_vault = sin(PI * p._mantle_t) if p.is_mantling() else 0.0
	_dash = lerpf(_dash, 1.0 if p.is_dashing() else 0.0, f)
	_air = lerpf(_air, 1.0 if p.move_state == Player.MoveState.NORMAL else 0.0, f) if not p.is_on_floor() else 0.0
	_dive = lerpf(_dive, 1.0 if phase == Player.DropkickPhase.KICK or phase == Player.DropkickPhase.REBOUND else 0.0, f)
	if phase == Player.DropkickPhase.KICK:
		var chamber: float = maxf(p.dropkick_config.chamber_time, 0.01)
		_kick = smoothstep(0.0, chamber, p._dk_phase_time)
		_extension = smoothstep(chamber, chamber + p.dropkick_config.extend_time, p._dk_phase_time)
	else:
		_kick = move_toward(_kick, 0.0, 1.0 if snap else dt * 6.0)
	# Use the actual Clinch kick timing, including its push off the back
	# after the grab ends. The legs rig keeps playing through the launch.
	var beat: DropkickViewmodel = p.dropkick_view
	if beat and beat.in_beat():
		_stamp = smoothstep(0.0, beat._beat_a, beat._t)
		var launch: bool = beat.state == DropkickViewmodel.State.LAUNCH_OFF
		_stamp_height = smoothstep(beat._beat_a, beat._beat_b, beat._t) if launch else 1.0
	else:
		_stamp = move_toward(_stamp, 0.0, 1.0 if snap else 7.0 * dt)


func _orient(bone: int, parent: Quaternion, rotation: Quaternion) -> Quaternion:
	var pose: Quaternion = rotation * _rest[bone]
	_s.set_bone_pose_rotation(bone, parent.inverse() * pose)
	return pose


func _torso(p: Player) -> void:
	var stride: float = PI * p.gait.phase
	var sway: float = sin(stride) * _move
	var twist: float = cos(stride) * _move * _travel.z * deg_to_rad(cfg.pelvis_twist_deg)
	var breath: float = sin(_breath) * (1.0 - p.view_steady * 0.7)
	var drive: Vector3 = _travel * _pace * _move
	var lag: Vector3 = p.gait.lean().limit_length(5.0)
	var step_y: float = p.gait.head_offset().y - cos(2.0 * stride) * 0.018 * _pace * _move
	var landing: float = p._land_spring.value.y if p._land_spring else 0.0
	var low: float = _crouch * (1.0 - _skid) * (1.0 - _dive)
	var drop: float = cfg.crouch_drop * low + cfg.slide_drop * _skid
	_hip = _home + Vector3(sway * cfg.weight_shift - _wall * 0.055 + _stamp * 0.075,
			-cfg.ready_drop - drop + step_y + landing + breath * 0.003,
			-0.028 - cfg.crouch_setback * low + 0.10 * _skid)
	_hip.y -= 0.04 * _move * _pace + _vault * 0.10
	_hip.y = lerpf(_hip.y, 0.64, _dive)
	_hip += p.body_motion_pos * Vector3(-0.55, 0.6, -0.55)
	var turn: float = clampf(angle_difference(p.yaw, _facing), -0.64, 0.64) * 0.5 * (1.0 - _pivot)
	var yaw: float = -0.12 - twist + turn + drive.x * 0.36 - _skid * 0.19
	var hips: Quaternion = Quaternion.from_euler(Vector3(0.08 + 0.16 * low - 0.38 * (_skid + _dive), yaw,
			sway * 0.04 - _wall * 0.38 + _skid * 0.12))
	_pelvis = _orient(_hips, _rest[_root], hips)

	# The shoulders counter the pelvis. Split the aim through the spine,
	# neck and head, preserving the player's throw, landing and lean.
	var aim: float = -p.pitch
	var pitch: float = deg_to_rad(cfg.ready_lean_deg) + aim * cfg.aim_share + 0.28 * low + 0.42 * _vault
	pitch += 0.16 * drive.z + 0.016 * lag.z - landing - 0.01 * breath - p.body_motion_rot.x
	pitch += 0.31 * _dash * _travel.z - 0.29 * _skid - 0.42 * _dive - 0.18 * _stamp
	var roll: float = -drive.x * 0.13 - lag.x * 0.018 - _wall * 0.31 - 0.11 * _skid
	roll += _dive * p.dive_roll_sign() * 0.18 - p.body_motion_rot.z
	var shoulders: float = -deg_to_rad(cfg.shoulder_turn_deg) + twist * 0.5 + p.body_motion_rot.y
	var chest: Quaternion = Quaternion.from_euler(Vector3(pitch, shoulders, roll))
	var head: Quaternion = Quaternion.from_euler(Vector3(clampf(aim, pitch - 0.95, pitch + 0.95), p.body_motion_rot.y, roll * 0.48))
	var parent: Quaternion = _orient(_spine, _pelvis, hips.slerp(chest, 0.56))
	parent = _orient(_chest, parent, chest)
	parent = _orient(_neck, parent, chest.slerp(head, 0.50))
	_orient(_head, parent, head)


## One gait unit per heel strike. During contact the ankle travels back by
## exactly the ground covered. Shorten contact as speed rises, leaving time
## for toe-off, heel lift and the forward swing without stretching the leg.
func _step(p: Player, leg: Leg) -> void:
	var side: float = leg.side
	var phase: float = fposmod(p.gait.phase + (1.0 if side < 0.0 else 0.0), 2.0)
	var strafe: float = absf(_travel.x)
	var stride: float = maxf(_stride, 0.5)
	var reach: float = lerpf(cfg.forward_reach, cfg.lateral_reach, strafe)
	var span: float = clampf(reach * (1.0 - _crouch * 0.38), 0.01, stride * 0.48)
	var plant: float = 2.0 * span / stride
	var stance: float = minf(phase / plant, 1.0)
	var u: float = maxf(phase - plant, 0.0) / (2.0 - plant)
	var sweep: float = span - stance * 2.0 * span
	if u > 0.0:
		# The swing joins the plant at matching speed at both ends.
		var arc: float = u * (1.0 - u)
		var ease: float = 1.0 + (10.0 + strafe * 12.0 + _crouch * 16.0) * arc
		sweep += 2.0 * span * smoothstep(0.0, 1.0, u) + stride * (2.0 - plant) * (2.0 * u - 1.0) * arc / (ease * ease)
		# Draw the heel up behind the hip before driving the knee through.
		sweep -= 2.35 * arc * arc * _pace * _travel.z * (1.0 - _crouch)
	var lift: float = lerpf(cfg.walk_lift, cfg.sprint_lift, _pace * _pace) * sin(PI * u)
	lift *= (1.0 - 0.62 * _crouch) * (1.0 + 0.34 * cos(PI * u) * _travel.z)
	var toe: float = (0.16 + 0.50 * _pace) * smoothstep(0.45, 1.0, stance)
	var heel: float = 0.14 * (1.0 - smoothstep(0.0, 0.32, stance))
	var pitch: float = lerpf(toe - heel, -0.14, smoothstep(0.31, 0.93, u)) * _travel.z * _move * (1.0 - 0.65 * _crouch)
	var idle: Vector3 = Vector3(side * cfg.stance_width * 0.5, 0.0, side * cfg.stance_stagger * 0.5)
	var step: Vector3 = Vector3(side * (0.125 + 0.15 * strafe), lift, side * strafe * 0.09) + _travel * sweep
	leg.ankle = idle.lerp(step, _move)
	leg.ankle.x += 0.06 * side * _crouch
	leg.ankle.z += (0.08 + _move * 0.08) * _crouch
	leg.angles = Vector3(pitch, side * (0.13 + 0.18 * _crouch) + _move * _travel.x * 0.25, 0.0)
	leg.normal = Vector3.UP
	# Pivot on the sole rather than cutting through the floor at toe-off.
	leg.ankle.y += _sole(leg, pitch)
	if _facing != p.yaw:
		var t: float = clampf(2.0 * _pivot - (0.0 if side == _pivot_side else 1.0), 0.0, 1.0)
		var pivot: float = clampf(angle_difference(p.yaw, _facing), -0.72, 0.72) * (1.0 - smoothstep(0.0, 1.0, t))
		leg.ankle = leg.ankle.rotated(Vector3.UP, pivot) + Vector3.UP * (sin(PI * t) * 0.046)
		leg.angles.y += pivot
	if absf(_wall) > 0.001:
		var w: float = absf(_wall)
		var into: Vector3 = p.global_basis.transposed() * p._wall_normal
		if into.is_zero_approx():
			into = Vector3.LEFT * signf(_wall)
		var tangent: Vector3 = into.cross(Vector3.DOWN) * signf(_wall)
		var target: Vector3 = into * (_wall_distance - leg.ankle.y) + tangent * sweep + Vector3.UP * (0.47 - side * _wall * 0.14)
		leg.ankle = leg.ankle.lerp(target, w)
		leg.angles.y = lerpf(leg.angles.y, atan2(tangent.x, tangent.z), w)
		leg.normal = (Vector3.UP - into * (2.8 * w)).normalized()


## Ankle to heel and toe of the GS-2 boot.
static func _sole(leg: Leg, pitch: float) -> float:
	return leg.ankle_height * cos(pitch) + sin(pitch) * (0.212 if pitch > 0.0 else -0.083)


func _actions(p: Player, leg: Leg) -> void:
	var side: float = leg.side
	if _air > 0.001:
		var lead: float = side * (1.0 if cos(PI * p.gait.phase) >= 0.0 else -1.0)
		var tuck: float = smoothstep(-7.0, 3.0, p.velocity.y)
		var jump: Vector3 = Vector3(0.17 * side, 0.15 + tuck * (0.24 + lead * 0.06), lead * (0.12 + 0.15 * tuck) - 0.08)
		leg.ankle = leg.ankle.lerp(jump, _air)
		leg.angles.x = lerpf(leg.angles.x, 0.26 - 0.32 * lead, _air)
	if _vault > 0.0:
		var climb: Vector3 = Vector3(0.23, 0.61, 0.23) if side > 0.0 else Vector3(-0.14, 0.22, -0.36)
		leg.ankle = leg.ankle.lerp(climb, _vault)
		leg.angles.x = lerpf(leg.angles.x, 0.38 - 0.34 * side, _vault)
	if _dash > 0.001:
		var trail: Vector3 = Vector3(side * 0.15, 0.27, 0.12 * side) - _travel * 0.32
		leg.ankle = leg.ankle.lerp(trail, _dash)
		leg.angles.x = lerpf(leg.angles.x, 0.56 * _travel.z, _dash)
	if _skid > 0.001:
		var angle: float = -0.87 + 0.29 * side
		var turn: float = _travel.x * 0.68
		var slide: Vector3 = Vector3(0.21 * side, _sole(leg, angle), 0.75 - side * 0.15)
		leg.ankle = leg.ankle.lerp(slide.rotated(Vector3.UP, turn), _skid)
		leg.angles = leg.angles.lerp(Vector3(angle, turn + 0.20 * side, 0.0), _skid)
	if _dive > 0.001:
		var dive: Vector3 = Vector3(0.19 * side, 0.18 + 0.08 * side, 0.44 - side * 0.16)
		leg.ankle = leg.ankle.lerp(dive, _dive)
		leg.angles.x = lerpf(leg.angles.x, -0.48, _dive)
	if _kick > 0.001:
		var dir: Vector3 = p.global_basis.transposed() * p._dk_dir
		var yaw: float = clampf(atan2(-dir.x, -dir.z), -0.73, 0.73)
		var kick: Vector3 = Vector3(0.14 * side, -0.31, 0.32).lerp(Vector3(0.16 * side, -0.04, 0.85 - side * 0.03), _extension)
		leg.ankle = leg.ankle.lerp(_hip + kick.rotated(Vector3.UP, yaw), _kick)
		leg.angles = leg.angles.lerp(Vector3(-0.35 - _extension * 1.04, yaw + side * 0.07, 0.0), _kick)
	if _stamp > 0.0 and side < 0.0:
		var boot: Vector3 = Vector3(-0.16, -0.42 + _stamp_height * 0.40, 0.68 + _stamp_height * 0.18)
		leg.ankle = leg.ankle.lerp(_hip + boot, _stamp)
		leg.angles.x = lerpf(leg.angles.x, -0.66 - _stamp_height * 0.62, _stamp)


## Reuse a world/props query. One sample per boot per physics tick at most,
## while the body is visible and grounded. Use the hit plane between ticks.
func _fit_ground(p: Player, leg: Leg, transform: Transform3D) -> void:
	var at: Vector3 = transform * Vector3(leg.ankle.x, 0.0, leg.ankle.z)
	var frame: int = Engine.get_physics_frames()
	if leg.sample_frame != frame:
		leg.sample_frame = frame
		var probe: Vector3 = Vector3.UP * (p.movement.step_height + 0.04)
		_ray.from = at + probe
		_ray.to = at - probe
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(_ray)
		leg.ground = hit.get("position", at)
		leg.ground_normal = hit.get("normal", Vector3.UP)
		leg.supported = not hit.is_empty() and leg.ground_normal.y >= 0.65
		if not leg.supported:
			leg.ground_normal = Vector3.UP
			leg.ground = at
	var height: float = leg.ground_normal.dot(leg.ground - at) / leg.ground_normal.y
	var align: float = 1.0 - smoothstep(0.14, 0.45, leg.ankle.y)
	leg.normal = leg.normal.lerp(transform.basis.transposed() * leg.ground_normal, align).normalized()
	# Height above the slope is measured perpendicular to the sole.
	height += leg.ankle_height * (1.0 / leg.ground_normal.y - 1.0)
	leg.ankle.y += clampf(height, -p.movement.step_height, p.movement.step_height) * align
