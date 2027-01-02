class_name HeavyDestroyer
extends HunterKiller
## HK-12, the heavy destroyer (docs/design.md §8.8k). Rare. The baseline's
## mind on a chassis nearly twice as tough: a 20 mm autocannon on the shoulder
## in place of the rail, an impact hammer in place of the saw.

const HEAVY_RIG := preload("res://src/ai/hk12/hk12.tscn")

var heavy: HeavyConfig
var arms: HK12Armament
## The swing its pilot is in the middle of, or null. Nothing else swings it:
## the machine's own blows are `_cut` and the ground's `stomp`.
var blow: HammerBlow
var _contact: HammerContact
var belt := 0
var _burst := 0
var _next_round := 0.0
var _spread := RandomNumberGenerator.new()


func _init() -> void:
	config = preload("res://data/enemies/hk12.tres")
	heavy = config as HeavyConfig
	ground = HK12Ground.new()
	belt = heavy.belt_rounds
	hull = Vector2(0.41, 2.4)


func _assemble() -> void:
	rig = HEAVY_RIG.instantiate() as HK12
	add_child(rig)
	rig.set_physics_process(false)
	arms = HK12Armament.new(rig._skeleton)
	arms.cfg = heavy
	kit = arms
	_eye = _zone("Scanner", Vector3(0.011, 0.11, 0.09), Vector3(0.36, 0.37, 0.40))
	chest = _zone("Thorax", Vector3(0, 0.36, 0.02), Vector3(0.92, 0.70, 0.66))
	_zone("Thorax", Vector3(0.43, 0.97, 0.03), Vector3(0.24, 0.30, 0.62))
	_zone("Pelvis", Vector3(0, 0.02, 0.03), Vector3(0.70, 0.40, 0.42))
	_zone("Lumbar", Vector3(0, 0.14, 0.01), Vector3(0.44, 0.40, 0.38))
	for side: String in [".L", ".R"]:
		var x := 1.0 if side == ".L" else -1.0
		_zone("Mantle" + side, Vector3(x * 0.07, 0, 0.01), Vector3(0.42, 0.44, 0.46))
		_zone("Biceps" + side, Vector3(x * 0.04, -0.24, 0), Vector3(0.32, 0.56, 0.32))
		_zone("Forearm" + side, Vector3(x * 0.05, -0.20, 0.06), Vector3(0.34, 0.58, 0.34))
		_zone("Thigh" + side, Vector3(x * 0.06, -0.20, 0.05), Vector3(0.32, 0.64, 0.34))
		_zone("Shin" + side, Vector3(x * 0.02, -0.26, -0.03), Vector3(0.32, 0.66, 0.38))
	rig.footfall.connect(_tread)
	for cue: StringName in [&"hk12_cannon_shot", &"hk12_spool", &"hk12_belt", &"hk12_swing", &"hk12_smash",
			&"hk12_slam", &"hk12_catch", &"hk12_plant", &"hk12_stop", &"hk09_order", &"hk09_ripcord"]:
		Sfx.bank(cue)


## You feel it coming before you see it.
func _tread(gait: HK09.Mode, _left: bool, point: Vector3) -> void:
	if piloted or not is_instance_valid(player):
		return
	var near := 1.0 - point.distance_to(player.global_position) / heavy.tread_range
	if near > 0.0:
		player.add_shake(heavy.tread_shake * near * (1.6 if gait == HK09.Mode.SPRINT else 1.0))


func pilot_view() -> PilotView:
	return HK12PilotView.new()


func grappleable() -> bool:
	return false


func contact_range() -> float:
	return 1.4


func hack(mark: int, duration: float, transfer: RequisitionTransfer = null) -> bool:
	if not super(mark, duration, transfer):
		return false
	belt = heavy.belt_rounds
	_cooldown = 0.0
	arms.piloted = mark > 1
	return true


func end_hack() -> void:
	arms.piloted = false
	super()


func _begin() -> void:
	# Whatever it was swinging is over, however this came about.
	blow = HammerBlow.new(self, state == State.STOMP) if piloted and state in [State.CUT, State.STOMP] else null
	_contact = HammerContact.new(self, blow) if blow else null
	_burst = 0
	arms.heat = 0.0
	var body := rig as HK12
	match state:
		State.CUT:
			body.strike(&"SweepDrive" if blow else &"Sweep", config.windup)
			kit.sound(&"hk09_load", config.windup)
		State.STOMP:
			body.strike(&"SlamDrive" if blow else &"Slam", ground.cfg.stomp_windup)
			kit.sound(&"hk09_load", ground.cfg.stomp_windup)
		State.DEAD:
			kit.power_off()
			if body.clip == &"Collapse":
				body.blackout()  # it was already down
			else:
				body.collapse()
		State.RESTART:
			arms.power_on()
		_:
			super()


## The knee, the hammer head and the hands stay where they fell.
func _fall(delta: float) -> void:
	rig.fold(delta)
	rig.rotation.x = 0.0
	if _time >= 1.5:
		set_physics_process(false)
		get_tree().create_timer(9.0).timeout.connect(queue_free)


func _heading(dir: Vector3, delta: float) -> float:
	return blow.steer(dir, delta) if blow else super(dir, delta)


func _maneuver(motion: Vector3, delta: float) -> Vector3:
	return motion + blow.drive(delta) if blow else motion


func _settle(delta: float) -> void:
	if blow:
		var gone := blow.travelled
		blow.settle(delta)
		(rig as HK12).tread(blow.travelled - gone, blow.share(), blow.clock / blow.windup, delta)
		_contact.step()


## The haft comes back into the pilot's hands.
func struck() -> void:
	if piloted and pilot.view is HK12PilotView:
		(pilot.view as HK12PilotView).jolt()


func _exit_tree() -> void:
	blow = null
	_contact = null
	super()


func _turn_rate() -> float:
	if blow:
		return blow.turn_rate()
	var windup := config.windup if state == State.CUT else ground.cfg.stomp_windup
	if state in [State.CUT, State.STOMP] and _time > windup * heavy.commit:
		return 0.0
	return super()


func _pick_blow(sight: bool, in_reach: bool, distance: float, rise: float, facing: float) -> void:
	if state not in [State.SUPPORT, State.PURSUIT] or piloted or not sight or ground.charging(self):
		return
	var slam := facing > 0.86 and rise < ground.cfg.stomp_height and ground.can_stomp(self) \
			and distance <= ground.cfg.stomp_ahead + ground.cfg.stomp_radius * 0.5
	if in_reach and facing > 0.6:
		_enter(State.STOMP if slam and _spread.randf() < heavy.slam_chance else State.CUT)
	elif slam and _burst <= 0 and _charge <= 0.0:
		_enter(State.STOMP)


func _cut(delta: float) -> Vector3:
	_ignite(config.windup, delta)
	if not blow and _time >= config.windup and _time - delta < config.windup:
		ground.cleave(self)
	if _time >= config.windup + config.recovery:
		_enter(State.SUPPORT)
	return Vector3.INF


## The thrusters behind the head are the last warning.
func _ignite(windup: float, delta: float) -> void:
	var at := windup - heavy.ignition
	if _time >= at and _time - delta < at:
		Sfx.play_at(&"hk12_swing", arms.head(), 4.0)
	arms.heat = 1.0 if _time >= at and _time < windup + 0.12 else 0.0


func _physics_process(delta: float) -> void:
	if alive and state == State.STOMP:
		_ignite(ground.cfg.stomp_windup, delta)
	super(delta)


## Bursts under its own control, with half a second of motor first. A pilot
## holds the trigger down until the belt runs out.
func _charge_cannon(delta: float, can_track: bool, at: Vector3) -> bool:
	_next_round = maxf(0.0, _next_round - delta)
	if can_track and not _committed:
		_lock = at
	if _cooldown > 0.0:
		return false
	if piloted:
		if belt <= 0:
			belt = heavy.belt_rounds
		return can_track and _next_round <= 0.0
	if _burst <= 0:
		if not can_track and not _committed:
			if _charge > 0.0:
				kit.motor.stop()
			_charge = 0.0
			_lock = Vector3.INF
			return false
		if _charge == 0.0:
			kit.sound(&"hk12_spool", config.cannon.charge_time)
		_charge += delta
		if _charge < config.cannon.charge_time:
			return false
		_burst = heavy.burst_rounds
	# Once it's firing it walks the burst over where you were.
	return _next_round <= 0.0


func cycle() -> float:
	return heavy.belt_seconds


func rail_ready() -> float:
	return 1.0 - _cooldown / cycle() if piloted else 1.0


func gauge() -> float:
	return float(belt) / heavy.belt_rounds if _cooldown <= 0.0 else rail_ready()


func _fire() -> void:
	var weapon := config.cannon
	var barrel := arms.muzzle(weapon.muzzle_point)
	_next_round += weapon.fire_interval
	if piloted:
		belt -= 1
		if belt <= 0:
			_cooldown = heavy.belt_seconds
			Sfx.play_ui(&"hk12_belt", -4.0, 0.0)
	else:
		_burst -= 1
		if _burst <= 0:
			_charge = 0.0
			_lock = Vector3.INF
			_committed = false
			_cooldown = heavy.burst_pause
	# The turret has to be on you: rounds go where the barrel points.
	var dir := barrel.basis.z.normalized()
	var stray := deg_to_rad(heavy.spread_deg) * sqrt(_spread.randf())
	dir = dir.rotated(barrel.basis.y.normalized(), stray * cos(_spread.randf() * TAU))
	dir = dir.rotated(barrel.basis.x.normalized(), stray * sin(_spread.randf() * TAU)).normalized()
	arms.recoil()
	if not clear_path(chest_position(), barrel.origin):
		return
	var seen := pilot.muzzle(barrel.origin) if piloted else barrel.origin
	Ballistics.fire(weapon, barrel.origin, dir, self, seen, 0, 1.0, Color(0, 0, 0, 0), 1.0, damage_scale())
	Fx.muzzle_flash(Transform3D(Basis(Quaternion(Vector3.RIGHT, dir)), seen), weapon, piloted)
	var port := seen - barrel.basis.z * 0.9
	Fx.eject_shell(port, -barrel.basis.x * 2.6 + Vector3.UP * 1.4, barrel.basis)
	if piloted:
		pilot.fired()
		Sfx.play_shot(weapon, false)
	else:
		Sfx.play_at(&"hk12_cannon_shot", barrel.origin, 4.0, 0.03)
	EventBus.shot_fired.emit(self, barrel.origin, dir)
