class_name ExecutionerPilot
extends HK09Pilot
## The hooded HK-09 in your hands (docs/design.md §8.8j). Its gun and its fist
## are where a shooter's are: RT and LT are the trigger and the sights, R3 is
## the punch. A steps, B stomps, RB saws, L3 runs something down.

var hood: ExecutionerConfig
var punch := false
var step := false
## LT is down. `sights` is how far up the gun has come, 0 to 1.
var sighting := false
var sights := 0.0
var _roll_kick := 0.0
var _wide := 0.0


func _ready() -> void:
	hood = robot.config as ExecutionerConfig
	super()


func make_optics() -> HK09Optics:
	return ExecutionerOptics.new()


func machine() -> Executioner:
	return robot as Executioner


func pitch() -> float:
	return _pitch


func read(delta: float) -> void:
	super(delta)
	var enabled := robot.player.input_enabled
	secondary = enabled and Input.is_action_just_pressed(&"slide")
	saw = enabled and Input.is_action_just_pressed(&"clinch")
	punch = enabled and Input.is_action_just_pressed(&"melee")
	step = enabled and Input.is_action_just_pressed(&"jump")
	sighting = enabled and Input.is_action_pressed(&"aim")
	var up := sighting and robot.state == HunterKiller.State.SUPPORT and not machine().punching()
	sights = move_toward(sights, float(up), delta / hood.sights_seconds)


func _steadied(rate: Vector2, delta: float) -> Vector2:
	rate *= lerpf(1.0, hood.sights_look, sights)
	if _assist:
		_assist.ads = sights
		_assist.angular_scale = lerpf(1.0, hood.sights_zoom, sights)
	return super(rate, delta)


# ------------------------------------------------------------------ what he feels

func swung() -> void:
	(view as ExecutionerView).swung()
	_roll_kick = 0.030 * Settings.motion_scale()
	Rumble.pulse(Vector3(0.18, 0.30, 0.10), Rumble.Rank.GUN)


func punched(landed: bool) -> void:
	if landed:
		impulse(0.85, 1.0)
	_roll_kick = -0.055 * Settings.motion_scale() * (1.0 if landed else 0.5)
	_wide = maxf(_wide, hood.step_fov * 0.5)


func stepped(way: Vector3) -> void:
	_wide = hood.step_fov
	_roll_kick = way.dot(Basis(Vector3.UP, _yaw).x) * -0.05 * Settings.motion_scale()
	Rumble.pulse(Vector3(0.30, 0.42, 0.12), Rumble.Rank.GUN)


func frame(delta: float) -> void:
	_roll_kick *= exp(-delta * 9.0)
	_wide = move_toward(_wide, 0.0, delta * hood.step_fov * 3.4)
	super(delta)


## Into the turn, like anything that corners that hard.
func _lean(speed: Vector3) -> float:
	var across := speed.dot(Basis(Vector3.UP, _yaw).x)
	return clampf(across * -0.0035, -0.035, 0.035) * Settings.motion_scale() * (1.0 - 0.8 * sights) + _roll_kick


func _sway() -> float:
	return 1.0 - 0.8 * sights


func _zoom(speed: float) -> float:
	var open := super(speed) + _wide * Settings.motion_scale()
	return lerpf(open, Settings.vertical_fov * hood.sights_zoom, smoothstep(0.0, 1.0, sights))


func _zoom_rate() -> float:
	return 20.0
