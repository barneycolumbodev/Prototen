class_name HK09Pilot
extends Node
## The scanner has its own traverse. The hull slews after it, so the pilot
## can look around during a committed run without steering on a dime.

var robot: HunterKiller
var transfer: RequisitionTransfer
var aim := Vector3.INF
var contact: Node
var shock := 0.0
var direction := Vector3.ZERO
var move := Vector3.ZERO
var lift := 0.0
var rail := false
var secondary := false
var saw := false
var boost := false

var _cam: Camera3D
var _home: Transform3D
var _fov: float
var view: PilotView
var _optics: HK09Optics
var _sight := PhysicsRayQueryParameters3D.new()
var _mouse := Vector2.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _bank := 0.0
var _tilt := 0.0
var _clock := 0.0
var _heave := 0.0
var _kick := 0.0
var _trigger := 0.0
var _assist: AimAssist


func _ready() -> void:
	var player := robot.player
	_cam = player.camera()
	_home = _cam.transform
	_fov = _cam.fov
	_yaw = robot.rotation.y + PI
	_pitch = -atan2(maxf(0.0, robot.global_position.y - player.global_position.y) + 0.8, 10.0)
	if player.aim_assist:
		_assist = AimAssist.new(player.aim_assist.config)
	_sight.collision_mask = Ballistics.BULLET_MASK
	_sight.exclude = robot.ballistic_exclude()
	if transfer:
		transfer.begin(player)
	player.enter_hunter(robot)
	SmoothMotion.off(robot)  # its camera moves on the steps, and it has to move with it
	set_process(transfer != null)
	if not transfer:
		_connect_scanner()


func _process(delta: float) -> void:
	if transfer.advance(robot, TimeControl.real_delta(delta)):
		transfer.clear()
		transfer = null
		set_process(false)
		_connect_scanner()


func _connect_scanner() -> void:
	robot.rig.footfall.connect(_step)
	view = robot.pilot_view()
	add_child(view)
	view.setup(robot, _cam)
	frame(0.0)
	_optics = make_optics()
	_optics.robot = robot
	add_child(_optics)
	Sfx.play_ui(&"hk09_order", -2.0, 0.0)


## What its pilot reads. One for each kind of machine.
func make_optics() -> HK09Optics:
	return HK09Optics.new()


func release() -> void:
	SmoothMotion.on(robot)
	set_process_unhandled_input(false)
	set_process(false)
	if transfer:
		transfer.clear()
		transfer = null
	else:
		robot.rig.footfall.disconnect(_step)
	if is_instance_valid(view):
		view.release()
		view.hide()
	if is_instance_valid(_optics) and _optics.is_inside_tree():
		_optics.free()
	if is_instance_valid(_cam):
		_cam.transform = _home
		_cam.fov = _fov
	if is_instance_valid(robot.player) and robot.player.piloting == robot:
		robot.player.leave_hunter()
		Sfx.play_ui(&"hk09_purge", -5.0, 0.0)
	if is_inside_tree():
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if transfer or not robot.player.input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += (event as InputEventMouseMotion).relative
	elif event is InputEventMouseButton and event.is_pressed() and not CaptureDirector.is_capturing():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func read(delta: float) -> void:
	var enabled := robot.player.input_enabled
	var raw := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.0)
	var look := Settings.look_config()
	_tilt = _tilt + delta if look.is_full_tilt(raw) else 0.0
	var rate := look.look_rate(raw, _tilt) * Settings.look_sensitivity
	var turn := _steadied(rate, delta) * delta + _mouse * look.mouse_deg_per_pixel
	_mouse = Vector2.ZERO
	if enabled:
		_yaw -= deg_to_rad(turn.x)
		_pitch = clampf(_pitch - deg_to_rad(turn.y), -1.49, 1.40)
	var basis := Basis(Vector3.UP, _yaw)
	direction = -basis.z
	var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.0)
	var cfg := robot.player.movement
	stick = Stick.shape(stick, cfg.move_inner_deadzone, cfg.move_outer_deadzone, 1.0)
	move = basis * Vector3(stick.x, 0, stick.y) if enabled else Vector3.ZERO
	lift = Input.get_axis(&"slide", &"jump") if enabled else 0.0
	_trigger = maxf(0.0, _trigger - delta)
	if Input.is_action_just_pressed(&"fire"):
		_trigger = robot.config.trigger_buffer
	rail = enabled and (Input.is_action_pressed(&"fire") or _trigger > 0.0)
	secondary = enabled and Input.is_action_just_pressed(&"aim")
	saw = enabled and (Input.is_action_just_pressed(&"clinch") or Input.is_action_just_pressed(&"melee"))
	boost = enabled and Input.is_action_just_pressed(&"sprint")
	# Aim through the scanner, then converge the actual left elbow gun on
	# the first solid surface. The muzzle has a second cover check at fire.
	_sight.from = _cam.global_position
	_sight.to = _sight.from + (direction * cos(_pitch) + Vector3.UP * sin(_pitch)) * robot.config.cannon.max_range
	var hit := robot.get_world_3d().direct_space_state.intersect_ray(_sight)
	aim = hit.get("position", _sight.to)
	var collider: Object = hit.get("collider")
	var part := collider as HitboxPart
	contact = part.target if part else null


## The same help on the stick as a gun in the hands gets (owner, 2027-01-01:
## "so hard to aim").
func _steadied(rate: Vector2, delta: float) -> Vector2:
	return _assist.apply(robot.player, rate, delta) if _assist else rate


func _step(gait: HK09.Mode, _left: bool, _point: Vector3) -> void:
	_heave = 1.0 if gait == HK09.Mode.SPRINT else 0.52
	Rumble.pulse(Vector3(0.06, 0.22 * _heave, 0.07), Rumble.Rank.STEP)


## The view jumps less than the pad does. At three rounds a second a full jolt
## for each would keep the sight off what it's shooting at.
func fired() -> void:
	_trigger = 0.0
	view.recoil()
	var cfg := robot.config
	impulse(cfg.pilot_shot_shock, cfg.pilot_shot_rumble)


func impulse(amount: float, rumble := -1.0) -> void:
	shock = maxf(shock, amount)
	_kick = maxf(_kick, amount)
	var strength := amount if rumble < 0.0 else rumble
	Rumble.pulse(Vector3(strength * 0.64, strength, 0.16), Rumble.Rank.GUN)


func eye() -> Vector3:
	return _cam.global_position


## A cutaway camera sees the round leave the real gun.
func muzzle(real: Vector3) -> Vector3:
	return view.muzzle(robot.config.cannon.muzzle_point) if view.live() else real


func frame(delta: float) -> void:
	var cfg := robot.config
	_clock += delta
	shock = move_toward(shock, 0.0, delta * 3.0)
	_heave = move_toward(_heave, 0.0, delta * 5.0)
	_kick *= exp(-delta * 12.0)
	var speed := robot.get_real_velocity()
	var air := robot.state == HunterKiller.State.FLIGHT
	var cant := clampf(speed.dot(Basis(Vector3.UP, _yaw).x) * -0.009, -0.09, 0.09) if air else _lean(speed)
	_bank = lerpf(_bank, cant, 1.0 - exp(-7.0 * delta))
	var y := cfg.scanner_height - cfg.step_dip * _heave * _sway()
	if robot.rig.mode == HK09.Mode.BRACE:
		y -= 0.20 * sin(PI * clampf(robot.rig._elapsed, 0.0, 1.0))
	var shake := sin(_clock * 84.0) * shock * 0.014 * Settings.motion_scale()
	var angle := Vector3(_pitch + view.nod(_pitch) + _kick * cfg.impact_pitch + shake, _yaw, _bank + shake * 0.6)
	robot.player.global_position = robot.global_position
	_cam.global_transform = Transform3D(Basis.from_euler(angle), robot.global_position + Vector3.UP * y)
	_cam.fov = lerpf(_cam.fov, _zoom(speed.length()), 1.0 if delta == 0 else 1.0 - exp(-_zoom_rate() * delta))
	view.frame(delta, Vector2(_yaw, _pitch), aim)


## The scanner's lean on the ground, radians.
func _lean(_speed: Vector3) -> float:
	return 0.0


## How much of each step reaches the view.
func _sway() -> float:
	return 1.0


func _zoom(speed: float) -> float:
	return Settings.vertical_fov + clampf(speed - 3.0, 0.0, 9.0)


func _zoom_rate() -> float:
	return 8.0
