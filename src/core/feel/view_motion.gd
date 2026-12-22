class_name ViewMotion
extends RefCounted
## The one place that turns the view for anything but the stick
## (docs/design.md §5.3b): blast shake, blows given and taken, landings, the
## body's lunges and the gun's recoil add up here under one ceiling. The aim
## itself (Player.yaw, pitch) is never written: everything here returns to it.
##
## Recoil is gameplay. It counts against the ceiling, but it is never cut and
## Settings.motion_scale() leaves it alone. All the rest scales with it.
##
## Degrees, as Player.set_camera_recoil: x = up, y = right, z = roll.

var cfg: ViewMotionConfig
## Blast shake strength (0..shake_max) and its clock (real seconds).
var shake: float = 0.0
var _clock: float = 0.0
## Kicks to the view that aren't a gun's recoil (a knife stroke, a grab, a
## blow). On a spring tuned like the gun's in hand, so one kick alone looks
## the same as when both shared one spring.
var kick: Spring = Spring.new()
## How much of everything but recoil is shown now (1 below the ceiling).
var share: float = 1.0
## Degrees asked for and shown at the last `limit()` (tests, the overlay).
var asked_deg: float = 0.0
var shown_deg: float = 0.0


func _init(p_cfg: ViewMotionConfig) -> void:
	cfg = p_cfg


## `amount` 1 is a grenade at arm's length.
func add_shake(amount: float) -> void:
	if amount <= 0.0:
		return
	var alone: float = minf(amount * (1.0 + cfg.shake_stack_share), cfg.shake_max)
	var top: float = maxf(maxf(cfg.shake_stack_max, alone), shake)
	shake = minf(maxf(shake, amount) + amount * cfg.shake_stack_share, top)


func fade_shake(real_dt: float) -> void:
	if shake > 0.0:
		_clock += real_dt
		shake = maxf(0.0, shake - real_dt * (cfg.shake_fade.x + shake * cfg.shake_fade.y))


func shake_offset() -> Vector3:
	if shake <= 0.001:
		return Vector3.ZERO
	var t: float = _clock
	return Vector3(sin(t * 41.0) + 0.5 * sin(t * 67.0 + 1.3), sin(t * 37.0 + 2.1) + 0.5 * sin(t * 59.0),
			sin(t * 29.0 + 0.7)) * cfg.shake_deg * shake * shake


## Steps the kicks on the tuning of the gun in hand.
func step_kick(delta: float, gun: Spring) -> void:
	kick.frequency = gun.frequency
	kick.damping = gun.damping
	kick.step(delta)


## Works out `share`: how much of the parts can show on top of `recoil`
## without the whole passing the ceiling. If one event alone is above it, that
## event is the ceiling, with a tenth over for what comes with it (a blade
## torn free is a big kick and a little shake).
func limit(recoil: Vector3, parts: Array[Vector3]) -> float:
	var rest := Vector3.ZERO
	var top: float = maxf(cfg.ceiling_deg, recoil.length())
	for p: Vector3 in parts:
		rest += p
		top = maxf(top, p.length() * 1.1)
	asked_deg = (recoil + rest).length()
	share = 1.0
	if asked_deg > top:
		# |recoil + share × rest| = top, the larger root (0..1).
		var a: float = rest.length_squared()
		var b: float = recoil.dot(rest)
		var c: float = recoil.length_squared() - top * top
		share = clampf((-b + sqrt(maxf(b * b - a * c, 0.0))) / maxf(a, 0.0001), 0.0, 1.0)
	shown_deg = (recoil + rest * share).length()
	return share


func reset() -> void:
	shake = 0.0
	kick.reset()
	share = 1.0
