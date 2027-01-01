class_name Executioner
extends HunterKiller
## HK-09, the hooded ground machine (docs/design.md §8.8h). A recovery crew
## bolted one of the forty Kunming splinter guns to its left arm. On its own it
## fills the coils and lets off a burst. Under a pilot (§8.8j) it's the fastest
## thing on the map: it holds the trigger down, brings the arm up to its eye,
## throws a punch that empties a doorway and steps out of the way of what comes
## back.

var hood: ExecutionerConfig
var arms: ExecutionerArms
## Blades in the rack. Only a pilot runs out.
var rack := 0.0
var _burst := 0
var _next_round := 0.0
var _idle := 0.0
## Seconds into the punch, or under 0.
var _punch := -1.0
var _lunge := Vector3.ZERO
var _step_left := 0.0
var _step_wait := 0.0
var _step_dir := Vector3.ZERO
var _want_punch := 0.0
var _want_step := 0.0
var _spread := RandomNumberGenerator.new()


func _init() -> void:
	config = preload("res://data/enemies/hk09.tres")
	hood = config as ExecutionerConfig
	ground = ExecutionerGround.new()
	rack = hood.rack_rounds


func _assemble() -> void:
	super()
	for cue: StringName in [&"hk09_splinter_shot", &"hk09_punch", &"hk09_punch_swing", &"hk09_quickstep"]:
		Sfx.bank(cue)


func _fit_arms() -> HK09Armament:
	arms = ExecutionerArms.new(rig._skeleton)
	return arms


func make_pilot() -> HK09Pilot:
	return ExecutionerPilot.new()


func pilot_view() -> PilotView:
	return ExecutionerView.new()


func hack(mark: int, duration: float, transfer: RequisitionTransfer = null) -> bool:
	if not super(mark, duration, transfer):
		return false
	rack = hood.rack_rounds
	_cooldown = 0.0
	_next_round = 0.0
	return true


func end_hack() -> void:
	_punch = -1.0
	_step_left = 0.0
	super()


func _begin() -> void:
	_burst = 0
	if piloted:
		match state:
			State.PURSUIT:
				rig.run()
				Sfx.play_at(&"hk09_drive", global_position + Vector3.UP, 1.0)
				return
			State.STAGGER, State.DEAD, State.DOWN:
				_punch = -1.0
				_step_left = 0.0
	super()


# ------------------------------------------------------------------ at the controls

func driver() -> ExecutionerPilot:
	return pilot as ExecutionerPilot if piloted else null


func punching() -> bool:
	return _punch >= 0.0


func stepping() -> bool:
	return _step_left > 0.0


## 0 as the fist is drawn back, 1 as it lands, 2 when it's over.
func punch_phase() -> float:
	if _punch < 0.0:
		return -1.0
	if _punch < hood.punch_windup:
		return _punch / hood.punch_windup
	return 1.0 + (_punch - hood.punch_windup) / (hood.punch_seconds - hood.punch_windup)


func step_ready() -> float:
	return 1.0 - clampf(_step_wait / hood.step_cooldown, 0.0, 1.0)


func _obey(dir: Vector3) -> void:
	var p := driver()
	if p.punch:
		_want_punch = 0.18
	if p.step:
		_want_step = 0.18
	if _want_step > 0.0 and _step_wait <= 0.0 and _free():
		_quick_step(p)
	if _want_punch > 0.0 and _punch < 0.0 and state in [State.SUPPORT, State.PURSUIT]:
		_throw(p)
	if state not in [State.SUPPORT, State.PURSUIT]:
		return
	if p.saw and _punch < 0.0:
		_enter(State.CUT)
	elif p.secondary and ground.can_stomp(self):
		_enter(State.STOMP)
	elif p.boost and state == State.SUPPORT:
		_enter(State.PURSUIT)
	elif state == State.PURSUIT:
		# The trigger and the sights both bring the gun up out of a run.
		var gun := p.rail or p.sighting
		if gun:
			_next_round = hood.raise_seconds
		if gun or p.boost or p.move.dot(dir) < -0.3 or (_time > 0.3 and p.move.length() < 0.2):
			_enter(State.SUPPORT)


## Whether the legs are his to use. A step gets him out of a saw once it has cut.
func _free() -> bool:
	return is_on_floor() and (state in [State.SUPPORT, State.PURSUIT] or (state == State.CUT and _time > hood.pilot_windup))


func _quick_step(p: ExecutionerPilot) -> void:
	_want_step = 0.0
	if state == State.CUT:
		_enter(State.SUPPORT)
	_step_dir = p.move.normalized() if p.move.length() > 0.25 else p.direction
	_step_left = hood.step_seconds
	_step_wait = hood.step_seconds + hood.step_cooldown
	(ground as ExecutionerGround).fresh()
	rig.puff()
	Sfx.play_ui(&"hk09_quickstep", -1.0, 0.04)
	if Fx.enabled:
		Fx.blade_strike(global_position + Vector3.UP * 0.04, Vector3.UP, -_step_dir)
	p.stepped(_step_dir)


func _throw(p: ExecutionerPilot) -> void:
	_want_punch = 0.0
	_punch = 0.0
	_lunge = Vector3.ZERO
	var mark := (ground as ExecutionerGround).reaching_for(self, p.direction)
	if mark.is_finite():
		_lunge = (mark - global_position).slide(Vector3.UP)
	Sfx.play_ui(&"hk09_punch_swing", -2.0, 0.05)
	p.swung()


func _maneuver(motion: Vector3, delta: float) -> Vector3:
	_step_wait = maxf(0.0, _step_wait - delta)
	_want_punch = maxf(0.0, _want_punch - delta)
	_want_step = maxf(0.0, _want_step - delta)
	var p := driver()
	if p == null:
		_punch = -1.0
		_step_left = 0.0
		return motion
	var legs := ground as ExecutionerGround
	if state == State.CUT or state == State.STOMP:
		motion = legs.drive(self, p.move * 0.75, delta)
	if _step_left > 0.0:
		_step_left = maxf(0.0, _step_left - delta)
		# Off like a shot, and out of it at a run.
		var go := smoothstep(0.0, 0.45, _step_left / hood.step_seconds)
		motion = _step_dir * lerpf(legs.cfg.stride_speed, hood.step_speed, go)
		legs.carry(motion)
		legs.barge(self, _step_dir)
	if _punch >= 0.0:
		var before := _punch
		_punch += delta
		if before < hood.punch_windup:
			var gap := _lunge.length() - 1.35
			if gap > 0.0:
				var pace := minf(hood.punch_lunge_speed, gap / maxf(delta, 0.001))
				motion = _lunge.normalized() * maxf(pace, motion.dot(_lunge.normalized()))
				_lunge -= motion * delta
				legs.carry(motion)
			if _punch >= hood.punch_windup:
				legs.punch(self, p)
		if _punch >= hood.punch_seconds:
			_punch = -1.0
	return motion


func _winded() -> bool:
	return false if piloted else super()


func _turn_rate() -> float:
	return super() if not stepping() else maxf(super(), 16.0)


func _saw_times() -> Vector2:
	return Vector2(hood.pilot_windup, hood.pilot_recovery) if piloted else super()


func _physics_process(delta: float) -> void:
	if piloted and operational() and state == State.SUPPORT:
		# It breaks into a run by itself. Two speeds, so it can't flicker between them.
		var pace := get_real_velocity().slide(Vector3.UP).length()
		if pace > 4.6:
			rig.run()
		elif pace < 3.6 and rig.mode == HK09.Mode.SPRINT:
			rig.walk()
	super(delta)
	# It may run a tick over, or 400 a minute comes out as 370.
	_next_round = maxf(-delta, _next_round - delta)
	_feed(delta)
	arms.blades = rack / hood.rack_rounds
	if piloted:
		arms.swing(self)


# ------------------------------------------------------------------ the gun

## Blades come back up into the rack once he lets go.
func _feed(delta: float) -> void:
	_idle += delta
	if not piloted:
		rack = hood.rack_rounds
	elif _cooldown > 0.0:
		rack = hood.rack_rounds * rail_ready()
	elif rack < 1.0:
		rack = hood.rack_rounds
	elif _idle > hood.refill_delay:
		rack = minf(hood.rack_rounds, rack + hood.refill_rate * delta)


func cycle() -> float:
	return hood.rack_seconds if piloted else hood.burst_pause


func gauge() -> float:
	return rack / hood.rack_rounds


func _charge_cannon(delta: float, can_track: bool, at: Vector3) -> bool:
	if piloted:
		if can_track:
			_lock = at
		return can_track and _cooldown <= 0.0 and _next_round <= 0.0 and _punch < 0.0 and rack >= 1.0
	if _burst > 0:
		if can_track and not _committed:
			_lock = _lock.move_toward(at, hood.burst_follow * delta)
		return _next_round <= 0.0
	if not super(delta, can_track, at):
		return false
	_burst = hood.burst_rounds
	return true


func _fire() -> void:
	var weapon := config.cannon
	var real := kit.left.mount_pose() * weapon.muzzle_point
	var from := real
	var seen := real
	var stray := hood.burst_spread_deg
	if piloted:
		# What's under the sight is what gets hit, as with a gun in the hands.
		from = pilot.eye()
		seen = pilot.muzzle(real)
		stray = lerpf(hood.hip_spread_deg, hood.sights_spread_deg, driver().sights)
	var dir := (_lock - from).normalized()
	var around := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var off := deg_to_rad(stray) * sqrt(_spread.randf())
	var turn := _spread.randf() * TAU
	dir = (dir + (around.x * cos(turn) + around.y * sin(turn)) * off).normalized()
	_next_round += weapon.fire_interval
	_idle = 0.0
	if piloted:
		rack -= 1.0
		if rack < 1.0:
			rack = 0.0
			_cooldown = hood.rack_seconds
	else:
		_burst -= 1
		if _burst <= 0:
			_charge = 0.0
			_lock = Vector3.INF
			_committed = false
			_cooldown = hood.burst_pause
		# Don't let a long barrel poke through cover and spawn a round on the far side.
		if not clear_path(chest_position(), real):
			return
	Ballistics.fire(weapon, from, dir, self, seen, 0, 1.0, Color(0, 0, 0, 0), 1.0, damage_scale() * _share())
	Fx.muzzle_flash(Transform3D(Basis(Quaternion(Vector3.RIGHT, dir)), seen), weapon, piloted)
	if piloted:
		pilot.fired()
		Sfx.play_shot(weapon, false)
	else:
		Sfx.play_at(&"hk09_splinter_shot", seen, 4.0, 0.03)
	EventBus.shot_fired.emit(self, seen, dir)
	kit.recoil()


## A burst is five of something that goes through a man like paper. Against the
## operative it's turned down to what one slug of the old rail gun did.
func _share() -> float:
	return 1.0 if hacked or player.piloting else hood.burst_share
