class_name ViewmodelMotion
extends RefCounted
## Procedural first-person weapon motion (docs/design.md §5.4): springs for
## recoil, sway, bob, landing and poses (sprint, reload, draw), blended
## between the hip and aimed placements. Pure math so it can be tested; the
## weapon controller feeds it every frame and applies `compose()`.
##
## Rotations are in weapon space, degrees: x = roll about the bore,
## y = yaw, z = muzzle rise. Offsets are in camera space, metres.

const FEEL: ArmsFeel = preload("res://data/player/arms_feel.tres")

var data: WeaponData

## Recoil: position (camera space) and rotation (weapon space).
var recoil_pos: Spring
var recoil_rot: Spring
var sway: Spring
var pose_pos: Spring
var pose_rot: Spring
var land: Spring
## The fall still to be pushed into `land` (m), and the arms giving after a long burst.
var _landing: float = 0.0
var _land_rate: float = 0.0
var settle_pos: Spring = Spring.new(3.2, 0.62)
var settle_rot: Spring = Spring.new(3.2, 0.55)
var _burst: float = 0.0
var _since_shot: float = 99.0
## Breathing: the chest moves a gun at rest. `_spent`: 0 rested .. 1 after a long sprint.
var breath: float = 0.0
var _breath_t: float = 0.0
var _spent: float = 0.0

var bob_phase: float = 0.0
var bob: Vector3 = Vector3.ZERO
## The body's weight on the gun (Gait, 2026-11-17): it trails the body,
## rides the stride and nods with each heel strike. Camera space (m) and
## weapon space (deg).
var gait_pos: Vector3 = Vector3.ZERO
var gait_rot: Vector3 = Vector3.ZERO
## Strength strain (docs/design.md §4.15; set by the weapon each frame): the
## sway is × `weight`, and a slow tremor of `tremor_deg` shakes a gun too
## heavy for the arms (the aim line follows it as it follows the sway).
var weight: float = 1.0
var tremor_deg: float = 0.0
var tremor: Vector3 = Vector3.ZERO
var _tremor_t: float = 0.0
## Settings.motion_scale(): how much of the sway, bob and landing dip shows.
## Recoil and poses stay, and so does a sway the rounds follow (aim_follows_gun).
var motion_scale: float = 1.0
## 0..1, how far the slide is back.
var slide: float = 0.0
var _slide_time: float = 1.0
var _slide_locked: bool = false
var slide_hit_rear: bool = false
var slide_hit_front: bool = false
var _cycle_time: float = 0.0


func _init(p_data: WeaponData) -> void:
	data = p_data
	recoil_pos = Spring.new()
	recoil_rot = Spring.new()
	sway = Spring.new()
	pose_pos = Spring.new()
	pose_rot = Spring.new()
	land = Spring.new(5.0, 0.6)
	apply_tuning()
	start_draw()


## Snaps the gun to the lowered pose so it comes up (spawn, weapon switch).
func start_draw() -> void:
	pose_pos.reset(data.draw_offset)
	pose_rot.reset(data.draw_rotation_deg)
	recoil_pos.reset()
	recoil_rot.reset()
	settle_pos.reset()
	settle_rot.reset()
	_burst = 0.0
	_slide_locked = false
	_slide_time = 1.0
	_flip_t = 99.0


## Re-reads spring tuning from the data (the tuning menu changes it live).
func apply_tuning() -> void:
	recoil_pos.frequency = data.vm_spring_hz
	recoil_pos.damping = data.vm_spring_damping
	recoil_rot.frequency = data.vm_spring_hz
	recoil_rot.damping = data.vm_spring_damping
	sway.frequency = data.sway_spring_hz
	sway.damping = data.sway_spring_damping
	pose_pos.frequency = data.pose_spring_hz
	pose_pos.damping = data.pose_spring_damping
	pose_rot.frequency = data.pose_spring_hz
	pose_rot.damping = data.pose_spring_damping


## `strength`: 1 = the gun's own recoil; scaled by the load fired (AmmoData.recoil_scale) and,
## for railguns, by the slug's momentum (√ capacitor power).
func fire(ads: float, rng: RandomNumberGenerator, strength: float = 1.0) -> void:
	var s: float = lerpf(1.0, data.ads_vm_scale, ads) * strength
	recoil_pos.kick(Vector3(0.0, data.vm_kick_back * 0.12, data.vm_kick_back) * s)
	recoil_rot.kick(Vector3(rng.randf_range(-1.0, 1.0) * data.vm_kick_roll_deg,
			rng.randf_range(-0.3, 0.3) * data.vm_kick_roll_deg,
			data.vm_kick_rise_deg * rng.randf_range(0.85, 1.1)) * s)
	_burst += data.fire_interval
	_since_shot = 0.0
	_cycle_time = data.slide_cycle_time
	_slide_time = 0.0
	if data.vm_flip_deg > 0.0:
		_flip_from = _flip_curve(_flip_t)
		_flip_amp = s * rng.randf_range(0.92, 1.08)
		_flip_t = 0.0


## Hand-cannon flip (WeaponData.vm_flip_deg): seconds since the last shot,
## its strength, and where the flip was when it fired (so it rises from there).
var _flip_t: float = 99.0
var _flip_amp: float = 0.0
var _flip_from: float = 0.0
## Speedloader reloads: 0..1 from the eject pose (muzzle up) to the load pose
## (muzzle down); set by the weapon each frame.
var reload_turn: float = 0.0


## The flip's height now (× vm_flip_deg): 0 at rest, 1 at the top.
func flip_amount() -> float:
	return _flip_curve(_flip_t)


func _flip_curve(t: float) -> float:
	if _flip_amp <= 0.0:
		return 0.0
	var rise: float = data.vm_flip_rise
	if t < rise:
		# Snaps up (fastest at the start), from wherever the last one had got to.
		return lerpf(_flip_from, _flip_amp, sin(t / rise * PI * 0.5))
	var hold: float = 0.025
	if t < rise + hold:
		return _flip_amp
	var u: float = (t - rise - hold) / maxf(data.vm_flip_fall, 0.01)
	if u >= 2.2:
		return 0.0
	# Hauled back down: crosses the line at 0.71 of the fall, a small dip under it, settles.
	return _flip_amp * exp(-3.2 * u) * cos(2.2 * u)


## Small extra jolts for reload beats (magazine out, slap in, slide release).
func jolt(pos: Vector3, rot_deg: Vector3) -> void:
	recoil_pos.kick(pos)
	recoil_rot.kick(rot_deg)


func landed(fall_speed: float) -> void:
	_landing = fall_speed * data.land_dip
	_land_rate = _landing / FEEL.land_spread


## `look_rate`: degrees per second, x = turning right, y = looking up.
## `pose`: 0 = none, 1 = sprint, 2 = reload, 3 = holstering (going down to
## the draw pose; the draw itself starts from there via `start_draw`).
## `gait`: the player's stride and weight (null: the old free-running bob).
func update(delta: float, ads: float, look_rate: Vector2, move_fraction: float,
		on_floor: bool, pose: int, gait: Gait = null) -> void:
	var still: float = 1.0 - 0.75 * ads
	var sway_target: Vector3 = Vector3(
			-look_rate.x * data.sway_per_turn * 0.4,
			look_rate.x * data.sway_per_turn,
			-look_rate.y * data.sway_per_turn) * still
	var reach: float = data.sway_max_deg * weight
	sway.target = (sway_target * weight).clamp(-Vector3.ONE * reach, Vector3.ONE * reach)
	sway.step(delta)
	_tremor_t += delta
	if tremor_deg > 0.0:
		# Muscle shake: slow wander plus a faster tremble, never repeating.
		var t: float = _tremor_t
		tremor = Vector3(
				sin(t * 2.1 + 0.7) * 0.25 + sin(t * 7.3) * 0.08,
				sin(t * 1.3) * 0.55 + sin(t * 3.7 + 1.9) * 0.3 + sin(t * 9.1) * 0.12,
				sin(t * 1.7 + 2.3) * 0.6 + sin(t * 4.3) * 0.28 + sin(t * 10.7 + 0.4) * 0.12) * tremor_deg
	else:
		tremor = tremor.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))

	match pose:
		1:
			pose_pos.target = data.sprint_offset
			pose_rot.target = data.sprint_rotation_deg
		2:
			var k: float = reload_turn if data.speedloader else 0.0
			pose_pos.target = data.reload_offset.lerp(data.reload_load_offset, k) * (1.0 - ads)
			pose_rot.target = data.reload_rotation_deg.lerp(data.reload_load_rotation_deg, k) * (1.0 - ads)
		3:
			pose_pos.target = data.draw_offset
			pose_rot.target = data.draw_rotation_deg
		_:
			pose_pos.target = Vector3.ZERO
			pose_rot.target = Vector3.ZERO
	pose_pos.step(delta)
	pose_rot.step(delta)
	recoil_pos.step(delta)
	recoil_rot.step(delta)
	if _landing > 0.0:
		var push: float = minf(_landing, _land_rate * delta)
		land.kick(Vector3(0.0, -push, 0.0))
		_landing -= push
	land.step(delta)
	_settle(delta, ads, move_fraction, pose == 1)
	_flip_t += delta

	var steady: float = 1.0 - 0.85 * ads
	if gait != null:
		# Locked to the feet: across once per two steps, down at each heel
		# strike (shaped like the head's), a beat behind the head so it trails.
		var p: float = gait.phase - 0.08
		var amp_g: float = data.bob_amount * gait.bob_amount() * steady
		var down: float = lerpf(0.5 - 0.5 * cos(TAU * p), absf(sin(PI * p)), gait.cfg.bob_cusp) - 0.5
		# The sprint carry swings wider across the body.
		var across: float = (1.6 if pose == 1 else 1.0)
		bob = Vector3(-sin(PI * p) * amp_g * across, down * amp_g * 0.9, 0.0)
		var k: float = data.move_inertia * lerpf(1.0, 0.35, ads)
		gait_pos = gait.gun_offset(k)
		gait_rot = gait.gun_rotation_deg(k)
	else:
		# Figure-eight bob, faster and bigger when sprinting, nearly gone when aimed.
		var rate: float = data.bob_rate * (1.45 if pose == 1 else 1.0)
		if on_floor and move_fraction > 0.05:
			bob_phase = fmod(bob_phase + TAU * rate * move_fraction * delta, TAU * 2.0)
		var amp: float = data.bob_amount * clampf(move_fraction, 0.0, 1.6) * steady * (1.0 if on_floor else 0.3)
		bob = bob.lerp(Vector3(sin(bob_phase) * amp, sin(bob_phase * 2.0) * amp * 0.5, 0.0), clampf(delta * 12.0, 0.0, 1.0))
		gait_pos = Vector3.ZERO
		gait_rot = Vector3.ZERO

	var old: float = _slide_time
	_slide_time += delta
	var cycle: float = _cycle_time if _cycle_time > 0.0 else data.slide_cycle_time
	if data.slide_slam:
		# Fast recoil, a visible stop, then accelerate into battery.
		var back: float = cycle * 0.27
		slide_hit_rear = old < back and _slide_time >= back
		slide_hit_front = not _slide_locked and old < cycle and _slide_time >= cycle
		if _slide_time < back:
			slide = _slide_time / back
		elif _slide_locked:
			slide = 1.0
		else:
			var t: float = clampf((_slide_time / cycle - 0.40) / 0.60, 0.0, 1.0)
			slide = 1.0 - t * t
		return
	# Slide slams back fast (25 % of the cycle) and returns on its spring.
	if _slide_locked and _slide_time >= cycle * 0.25:
		slide = 1.0
	elif _slide_time < cycle * 0.25:
		slide = _slide_time / (cycle * 0.25)
	elif _slide_time < cycle:
		slide = 1.0 - (_slide_time - cycle * 0.25) / (cycle * 0.75)
	else:
		slide = 0.0


## The arms give when a long burst ends, and the chest never quite stops.
func _settle(delta: float, ads: float, move_fraction: float, sprinting: bool) -> void:
	_since_shot += delta
	if _burst > 0.0 and _since_shot > maxf(data.fire_interval * 1.7, 0.1):
		var k: float = clampf(inverse_lerp(FEEL.burst_from, FEEL.burst_full, _burst), 0.0, 1.0) * (1.0 - 0.7 * ads)
		if k > 0.0:
			settle_pos.kick(FEEL.burst_offset * k)
			settle_rot.kick(FEEL.burst_turn_deg * k)
		_burst = 0.0
	settle_pos.step(delta)
	settle_rot.step(delta)
	_spent = move_toward(_spent, 1.0 if sprinting else 0.0, delta / (FEEL.spent_after if sprinting else FEEL.rested_after))
	_breath_t = fmod(_breath_t + delta * lerpf(FEEL.breath.y, FEEL.breath_spent.y, _spent), 1.0)
	var rest: float = (1.0 - ads) * (1.0 - clampf(move_fraction * 1.5, 0.0, 1.0))
	breath = sin(TAU * _breath_t) * lerpf(FEEL.breath.x, FEEL.breath_spent.x, _spent) * rest


## First part of the carrier stroke, then a separate return before the
## carrier starts forward. Releasing a locked slide starts after this window.
func barrel_back() -> float:
	var t: float = _slide_time / data.slide_cycle_time
	return minf(data.barrel_travel, slide * data.slide_travel) * (1.0 - smoothstep(0.14, 0.39, t))


## Holds the slide locked back (empty gun).
func lock_slide() -> void:
	_slide_locked = true


func slide_locked() -> bool:
	return _slide_locked


func release_slide() -> void:
	_slide_locked = false
	_cycle_time = data.slide_cycle_time
	_slide_time = _cycle_time * (0.4 if data.slide_slam else 0.25)


## The gun's turn away from its rest placement that the aim line follows
## (sway and poses, degrees, weapon space). Not the recoil kick: that is the
## viewmodel's exaggerated flip, the real recoil is the camera kick.
func aim_rotation_deg() -> Vector3:
	return sway.value + pose_rot.value + tremor


## The sway on screen.
func sway_shown() -> Vector3:
	return sway.value * (motion_scale if data.aim_follows_gun <= 0.0 else 1.0)


func compose(hip: Transform3D, ads_xform: Transform3D, ads: float) -> Transform3D:
	var base: Transform3D = hip.interpolate_with(ads_xform, ads)
	var f: float = _flip_curve(_flip_t)
	var flip: Vector3 = Vector3(data.vm_flip_roll_deg, 0.0, data.vm_flip_deg) * f
	var rot: Vector3 = (recoil_rot.value + sway_shown() + pose_rot.value + gait_rot + flip + tremor
			+ settle_rot.value + Vector3(0.0, 0.0, breath * FEEL.breath_turn * motion_scale)) * (PI / 180.0)
	var pivot: Vector3 = data.grip_pivot
	var local: Transform3D = Transform3D(Basis(), pivot) * Transform3D(Basis.from_euler(rot), Vector3.ZERO) * Transform3D(Basis(), -pivot)
	var offset: Vector3 = recoil_pos.value + pose_pos.value + land.value * motion_scale + bob + gait_pos \
			+ settle_pos.value + Vector3(0.0, breath * motion_scale, 0.0) + data.vm_flip_offset * maxf(f, 0.0)
	return Transform3D(Basis(), offset) * base * local
