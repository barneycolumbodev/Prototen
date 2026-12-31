class_name RavagerPilot
extends HK09Pilot
## In the Ravager's head (docs/design.md §8.8l). The older machines carry a
## steadied scanner on a post. This one's eyes are in an ape's skull, down
## between its shoulders at a run and right up when it rears, so the view goes
## where the head goes: smoothed, with half its bob, and never out past the
## hull, so it can't end up in a wall. Every hand and foot that lands is felt.

const BUTTONS: Array[StringName] = [RavagerMoves.FIRE, RavagerMoves.HEAVY, RavagerMoves.GRAB, RavagerMoves.JUMP, RavagerMoves.DODGE,
	RavagerMoves.TAIL, RavagerMoves.ROAR, RavagerMoves.KNIFE, RavagerMoves.RUN, RavagerMoves.LENS,
	&"active_select_1", &"active_select_2", &"active_select_3"]
const HOLD_PITCH := Vector2(-0.96, 1.10)

var beast: Ravager
## Its real head, in the world, this step.
var head := Vector3.ZERO

var _slow := Vector3(0, 1.55, 0.3)
## Looking at what it has pinned to the ground: 0 to 1.
var _bow := 0.0
var _nod := Vector3.ZERO
var _nod_v := Vector3.ZERO
var _roll := 0.0
var _wide := 0.0


func _ready() -> void:
	beast = robot as Ravager
	super()


func make_optics() -> HK09Optics:
	return RavagerOptics.new()


## Its hands and feet have their own signal (tread), with the weight in it.
func _step(_gait: HK09.Mode, _left: bool, _point: Vector3) -> void:
	pass


## Looking somewhere else after a cutaway.
func face(yaw: float) -> void:
	_yaw = yaw


func tread(limb: int, load: float) -> void:
	var side := 1.0 if limb % 2 == 0 else -1.0
	var hard := load * Settings.motion_scale()
	_nod_v += Vector3(-0.30 * hard, 0.17 * side * hard, -0.50 * hard)
	Rumble.pulse(Vector3(0.10 * load, 0.42 * load, 0.09), Rumble.Rank.STEP)


func read(delta: float) -> void:
	_sight.exclude = robot.ballistic_exclude()
	super(delta)
	if beast.grip.hand:
		_pitch = clampf(_pitch, HOLD_PITCH.x, HOLD_PITCH.y)
	_lean_in(delta)
	var o := beast.orders
	o.move = move
	o.yaw = _yaw
	o.pitch = _pitch
	o.aim = aim
	var enabled := robot.player.input_enabled
	for button: StringName in BUTTONS:
		if enabled and Input.is_action_just_pressed(button):
			o.press(button)
		elif o.held(button) >= 0.0 and not Input.is_action_pressed(button):
			o.let_go(button)


## A blow already on its way brings the view a little on to whoever it's for.
func _lean_in(delta: float) -> void:
	var to := beast.moves.reaching_for()
	if not to.is_finite():
		return
	var way := to - robot.global_position
	var off := wrapf(atan2(-way.x, -way.z) - _yaw, -PI, PI)
	_yaw += clampf(off, -0.35, 0.35) * minf(1.0, delta * 9.0)


func impulse(amount: float, rumble := -1.0) -> void:
	super(amount, rumble)
	_nod_v.y += randf_range(-0.5, 0.5) * amount * Settings.motion_scale()


func frame(delta: float) -> void:
	var cfg := beast.ravager
	_clock += delta
	shock = move_toward(shock, 0.0, delta * 3.4)
	_kick *= exp(-delta * 13.0)
	head = beast.body.bone(&"Scanner").origin
	# When it whirls on the spot, its pilot's eyes don't.
	var spot := (robot.global_basis.inverse() * (head - robot.global_position)).rotated(Vector3.UP, -beast.body.whirl)
	_slow = spot if delta == 0.0 else _slow.lerp(spot, 1.0 - exp(-cfg.eye_follow * delta))
	var seat := _slow.lerp(spot, cfg.eye_bob * Settings.motion_scale())
	seat.x *= 0.5
	seat.y = clampf(seat.y + cfg.eye_up, 0.7, 2.35)
	# With a man in its hand the arms are drawn where they really are, so the eye
	# has to be where it really is too, or it looks at its own shoulders.
	var hold := (view as RavagerView).real() if view is RavagerView else 0.0
	seat.z = clampf(seat.z, -0.1, lerpf(cfg.eye_forward, 1.05, hold))
	for axis: int in 3:
		var hz := 4.2 if axis < 2 else 3.4
		var s := HK50._spring(_nod[axis], _nod_v[axis], 0.0, hz, 0.42, minf(delta, 0.033))
		_nod[axis] = clampf(s.x, -0.12, 0.12)
		_nod_v[axis] = s.y
	seat.y += _nod.z
	var v := robot.get_real_velocity()
	var side := v.dot(Basis(Vector3.UP, _yaw).x)
	_roll = lerpf(_roll, clampf(side * -0.007 - beast._spin * v.slide(Vector3.UP).length() * 0.0016, -0.10, 0.10) * Settings.motion_scale(), 1.0 - exp(-7.0 * delta))
	var shake := sin(_clock * 84.0) * shock * 0.013 * Settings.motion_scale()
	# Its head goes down after its hand, and comes back up to where you look.
	var under := beast.grip.phase == RavagerGrip.Phase.CHOKE_LAND and beast.body.at < HK50.SHEET.at(beast.body.clip, "free")
	_bow = lerpf(_bow, 1.0 if under else 0.0, 1.0 - exp(-(26.0 if under else 7.0) * delta))
	var pitch := lerpf(_pitch, minf(_pitch, cfg.eye_bow), _bow)
	var angle := Vector3(pitch + _kick * cfg.impact_pitch + shake + _nod.x, _yaw, _roll + shake * 0.6 + _nod.y)
	robot.player.global_position = robot.global_position
	_cam.global_transform = Transform3D(Basis.from_euler(angle), _clear(robot.global_position + robot.global_basis * seat))
	var rush := clampf((v.length() - 5.0) * 0.9, 0.0, 9.0)
	if beast.moves.doing == RavagerMoves.Doing.SUPER:
		rush = 15.0
	_wide = lerpf(_wide, rush * Settings.motion_scale(), 1.0 if delta == 0.0 else 1.0 - exp(-7.0 * delta))
	_cam.fov = Settings.vertical_fov + _wide
	view.frame(delta, Vector2(_yaw, pitch), aim)


## Never through a wall or a ceiling, whatever the neck is doing.
func _clear(at: Vector3) -> Vector3:
	var from := robot.global_position + Vector3.UP * minf(1.1, at.y - robot.global_position.y)
	var out := at - from
	var ray := PhysicsRayQueryParameters3D.create(from, at + out.normalized() * 0.14, RavagerMoves.SOLID)
	var hit := robot.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return at
	var on: Vector3 = hit["position"]
	return on - out.normalized() * 0.14
