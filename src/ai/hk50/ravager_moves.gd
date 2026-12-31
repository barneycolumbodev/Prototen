class_name RavagerMoves
extends RefCounted
## How the Ravager gets about and what it hits with (docs/design.md §8.8l):
## the four-legged run, walls, the great leap, the dash, and every blow it
## lands with its hands free. The buttons are RavagerOrders, the numbers
## data/enemies/hk50.tres. RavagerGrip takes over whatever a man in its hand
## changes.
##
## A blow is one clip with a moment in it. Up to that moment it's committed;
## from then on a jump, a dash or a grab cuts in at once, and the next blow as
## soon as its hand is free. That's what makes half a ton feel quick.

enum Doing { FREE, BLOW, WIND, COIL, LEAP, AIR, SUPER, DIVE, DASH, CLIMB, STAGGER, HANDS }

const FIRE := &"fire"
const HEAVY := &"aim"
const GRAB := &"clinch"
const JUMP := &"jump"
const DODGE := &"slide"
const TAIL := &"reload"
const ROAR := &"switch_weapon"
const KNIFE := &"melee"
const RUN := &"sprint"
const LENS := &"item_next"
const COMBO: Array[StringName] = [&"PunchR", &"PunchL", &"PunchBoth"]
const SOLID := Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS

var r: Ravager
var cfg: RavagerConfig
var rig: HK50
var doing := Doing.FREE
var time := 0.0
var galloping := false
var rage_left := 0.0
var rage_wait := 0.0
var lens_left := 0.0
var lens_wait := 0.0
var dash_wait := 0.0
## Still on the way up, before a chokeslam comes down.
var _rising := 0.0
## How full the blow or the leap being held is, 0..1, and where it would land.
var charge := 0.0
var landing := Vector3.INF

var _blow: RavagerBlow
var _struck := false
var _round := false
var _scale := 1.0
var _combo := 0
var _combo_left := 0.0
var _lunge := Vector3.ZERO
var _mark: Node3D
var _off_ground := 0.0
var _jump_held := false
var _way := Vector3.ZERO
var _hit: Array[Node3D] = []
var _trod: Dictionary[int, float] = {}
var _climb_left := 0.0
## The last place it had ground under it.
var _stood := Vector3.INF
var _wall_n := Vector3.ZERO
var _fall := 0.0
var _leap_v := Vector3.ZERO
var _was_floor := true
var _wind_release: StringName
var _last_wall_ms := -10000


func _init(robot: Ravager) -> void:
	r = robot
	cfg = robot.ravager
	rig = robot.body


func reset() -> void:
	rage_left = 0.0
	rage_wait = 0.0
	lens_left = 0.0
	rig.rage = 0.0
	still()


## Out of whatever it was doing. A rampage goes on.
func still() -> void:
	doing = Doing.FREE
	time = 0.0
	galloping = false
	charge = 0.0
	landing = Vector3.INF
	rig.wall = 0.0
	if rig.acting:
		rig.rest(0.1)


## In something its own mind can't turn it out of.
func committed() -> bool:
	return doing in [Doing.LEAP, Doing.SUPER, Doing.DIVE, Doing.STAGGER, Doing.CLIMB] or (doing == Doing.BLOW and not _struck)


func busy() -> bool:
	return doing != Doing.FREE


func pace() -> float:
	return cfg.rage_rate if rage_left > 0.0 else 1.0


## Where the man a blow is on its way to is, or nowhere.
func reaching_for() -> Vector3:
	if doing in [Doing.BLOW, Doing.SUPER] and not _struck and is_instance_valid(_mark):
		return r.heart(_mark)
	return Vector3.INF


func airborne() -> bool:
	return doing in [Doing.AIR, Doing.LEAP, Doing.SUPER, Doing.DIVE] or _off_ground > cfg.coyote


# ------------------------------------------------------------------ one step

func step(delta: float) -> void:
	time += delta
	dash_wait = maxf(0.0, dash_wait - delta)
	lens_wait = maxf(0.0, lens_wait - delta)
	lens_left = maxf(0.0, lens_left - delta)
	_combo_left -= delta
	if _combo_left <= 0.0:
		_combo = 0
	for id: int in _trod.keys():
		_trod[id] -= delta
		if _trod[id] <= 0.0:
			_trod.erase(id)
	_step_rage(delta)
	_off_ground = 0.0 if r.is_on_floor() else _off_ground + delta
	rig.laden = r.grip.hand != null
	_pick()
	match doing:
		Doing.FREE:
			_drive(delta, _top_speed(), 1.0)
		Doing.BLOW:
			_step_blow(delta)
		Doing.WIND:
			_step_wind(delta)
		Doing.COIL:
			_step_coil(delta)
		Doing.LEAP:
			r.velocity = _leap_v
			_leap_v.y -= cfg.gravity * delta
			if rig.done() and not r.grip.hand:
				rig.act(&"LeapAir", 0.12)
		Doing.AIR:
			_step_air(delta)
		Doing.SUPER:
			_step_super(delta)
		Doing.DIVE:
			if _rising > 0.0:
				_rising -= delta
				r.velocity.y -= cfg.gravity * delta
			else:
				r.velocity = _way * cfg.dive_speed
			if time > 1.4:
				_go(Doing.AIR)
		Doing.DASH:
			_step_dash(delta)
		Doing.CLIMB:
			_step_climb(delta)
		Doing.STAGGER:
			_drive(delta, 0.0, 0.35)
			if rig.done() or (time > 0.1 and rig.at >= HK50.SHEET.at(rig.clip, "free", 0.4)):
				_free()
		Doing.HANDS:
			_drive(delta, _top_speed() * r.grip.legs(), r.grip.legs())
			if r.grip.idle():
				_free()


func _go(next: Doing) -> void:
	doing = next
	time = 0.0


func _free(blend := 0.16) -> void:
	charge = 0.0
	landing = Vector3.INF
	_blow = null
	if not r.is_on_floor():
		_go(Doing.AIR)
		_float(0.18)
		return
	_go(Doing.FREE)
	rig.rest(blend)


## Off the ground, and nothing better to do with its arms.
func _float(blend: float) -> void:
	rig.act(&"Hold" if r.grip.hand else &"Fall", blend)


## What it does with the buttons that are waiting. Each only when it can.
func _pick() -> void:
	var o := r.orders
	if doing == Doing.STAGGER or doing == Doing.LEAP and time < 0.12:
		return
	if o.take(LENS) and lens_wait <= 0.0:
		lens_left = cfg.lens_seconds
		lens_wait = cfg.lens_pause
		Sfx.play_ui(&"hk09_order", -4.0, 0.0)
	if o.take(RUN):
		galloping = not galloping or o.move.length() < 0.3
	if o.move.length() < 0.25:
		galloping = false
	var open := doing == Doing.FREE or doing == Doing.AIR or (doing == Doing.BLOW and _struck) \
			or (doing == Doing.LEAP) or (doing == Doing.HANDS and r.grip.may_cut()) or doing == Doing.CLIMB
	if not open:
		if doing == Doing.DASH and time > cfg.dash_seconds * 0.6:
			open = true
		else:
			return
	var ground := not airborne()
	# Out of anything: away, up, or a hand on somebody.
	if o.wants(DODGE) and doing != Doing.CLIMB:
		if ground and r.grip.hand:
			o.take(DODGE)
			_hoist()
			return
		if ground and dash_wait <= 0.0:
			o.take(DODGE)
			_dash()
			return
		if not ground and doing != Doing.DASH:
			o.take(DODGE)
			_dive()
			return
	if o.wants(JUMP) and doing != Doing.LEAP:
		if doing == Doing.CLIMB:
			o.take(JUMP)
			_kick_off()
			return
		if ground:
			o.take(JUMP)
			_go(Doing.COIL)
			_jump_held = false
			return
	if o.wants(JUMP) and not ground and doing in [Doing.AIR, Doing.LEAP]:
		o.take(JUMP)
		_superman()
		return
	if doing == Doing.CLIMB:
		return
	if r.grip.pick(o):
		_go(Doing.HANDS)
		return
	if r.grip.hand:
		return
	var ready := doing in [Doing.FREE, Doing.AIR, Doing.LEAP, Doing.DASH] or rig.at >= HK50.SHEET.at(rig.clip, "free", 0.2)
	if not ready:
		return
	if o.take(ROAR):
		_roar()
	elif o.take(HEAVY):
		if ground:
			_wind(&"SlamWind", HEAVY)
		else:
			_dive()
	elif o.take(FIRE):
		if ground or doing == Doing.AIR:
			_punch()
	elif o.take(KNIFE):
		_swing(&"Backhand", cfg.sweep, 0.6)
	elif o.take(TAIL):
		_swing(&"Lash", cfg.lash, 0.8)


# ------------------------------------------------------------------ legs

func _top_speed() -> float:
	var top := cfg.run_speed if galloping else cfg.walk_speed
	if r.grip.hand:
		top = cfg.hold_run if galloping else cfg.hold_walk
	elif r.grip.tail:
		top *= 0.94
	return top * (cfg.rage_speed if rage_left > 0.0 else 1.0)


## `hold`: how much of its legs it has for it.
func _drive(delta: float, top: float, hold: float) -> void:
	var v := r.velocity
	var flat := v.slide(Vector3.UP)
	var want := r.orders.move.limit_length(1.0) * top
	if r.is_on_floor() or _off_ground < 0.05:
		var speed := flat.length()
		var rate := lerpf(cfg.walk_accel, cfg.run_accel, smoothstep(cfg.walk_speed, cfg.run_speed, speed))
		if want.length() < speed - 0.4 or want.dot(flat) < 0.0:
			rate = maxf(rate, cfg.brake)
			if want.dot(flat) < -4.0 and speed > cfg.walk_speed * 0.9 and doing == Doing.FREE:
				_skid(flat)
		flat = flat.move_toward(want, rate * hold * delta)
	else:
		flat = flat.move_toward(want, cfg.air_accel * delta)
	flat = r.grip.guard(flat)
	r.velocity = Vector3(flat.x, maxf(v.y, -2.0 if r.is_on_floor() else -40.0) - cfg.gravity * delta, flat.z)


## Turned round at a run: half a ton doesn't, not at once.
func _skid(flat: Vector3) -> void:
	if time < 0.5:
		return
	time = 0.0
	var foot := rig.end(2)
	Fx.puff(&"dust", foot, Vector3.UP, Color(0.42, 0.40, 0.37), 10, 0.8)
	Fx.debris(foot + Vector3.UP * 0.05, flat * 0.4 + Vector3.UP * 1.5, Color(0.33, 0.32, 0.30), 0.02, 5, 1.6)
	Sfx.play_at(&"hk50_creak", r.chest_position(), -4.0)
	rig.jolt(r.global_basis.inverse() * flat * 0.02)


## After it has moved: what it ran into, and what it came down on.
## The map's invisible walls are as high as a man jumps. In the air it's higher
## than that: for it they have no top.
func fence(delta: float) -> void:
	var flat := r.velocity.slide(Vector3.UP)
	if r.is_on_floor() or flat.length() < 0.2:
		return
	var tall := BoxShape3D.new()
	tall.size = Vector3(0.3, 16.0, 0.3)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = tall
	q.collision_mask = Ballistics.LAYER_CLIP
	q.transform.origin = r.global_position + Vector3.UP * -5.0
	q.motion = flat.normalized() * (r.hull.x + flat.length() * delta * 1.5)
	var space := r.get_world_3d().direct_space_state
	var free := space.cast_motion(q)
	if free[1] >= 1.0:
		return
	q.transform.origin += q.motion * free[1]
	q.motion = Vector3.ZERO
	q.margin = 0.05
	var met := space.get_rest_info(q)
	if met.is_empty() or not _to_the_sky(met):
		return
	var at: Vector3 = met["normal"]
	var n := at.slide(Vector3.UP).normalized()
	if n.is_zero_approx() or r.velocity.dot(n) >= 0.0:
		return
	r.velocity = r.velocity.slide(n)
	_leap_v = _leap_v.slide(n)
	_way = _way.slide(n)


## Only what closes off the map: not a rail upstairs.
func _to_the_sky(met: Dictionary) -> bool:
	var id: int = met["collider_id"]
	var body := instance_from_id(id) as CollisionObject3D
	if body == null:
		return false
	var index: int = met["shape"]
	var box := body.shape_owner_get_owner(body.shape_find_owner(index)) as CollisionShape3D
	var solid := box.shape as BoxShape3D if box else null
	return solid != null and solid.size.y > 2.5


## Under everything there's nothing. It comes back to the last ground it stood on.
func _hold_the_ground() -> void:
	if r.is_on_floor():
		_stood = r.global_position
		return
	if not _stood.is_finite() or r.global_position.y > _stood.y - 7.0:
		return
	var from := r.global_position
	if not r.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, SOLID)).is_empty():
		return
	r.global_position = _stood
	r.velocity = Vector3.ZERO
	r.reset_physics_interpolation()
	_free(0.0)


func after(before: Vector3, delta: float) -> void:
	_hold_the_ground()
	var floor_now := r.is_on_floor()
	if not floor_now:
		_fall = maxf(_fall, -r.velocity.y)
	elif not _was_floor or doing in [Doing.LEAP, Doing.DIVE, Doing.AIR]:
		if not (doing == Doing.LEAP and time < 0.1) and not (doing == Doing.AIR and time < 0.05 and before.y > 0.0):
			_land(maxf(_fall, -before.y))
		_fall = 0.0
	_was_floor = floor_now
	if doing == Doing.FREE and not floor_now and _off_ground > cfg.coyote:
		_go(Doing.AIR)
		_float(0.2)
	if r.is_on_wall():
		_meet_wall(before)
	if doing == Doing.CLIMB:
		rig.wall = move_toward(rig.wall, 1.0, delta * 7.0)
	else:
		rig.wall = move_toward(rig.wall, 0.0, delta * 5.0)
	if doing == Doing.FREE or doing == Doing.HANDS:
		_trample(before)


func _meet_wall(before: Vector3) -> void:
	var n := r.get_wall_normal()
	if absf(n.y) > 0.35 or r.get_slide_collision_count() == 0:
		return
	var into := -before.dot(n)
	if doing == Doing.SUPER:
		_punch_wall(n, 1.0)
		return
	if doing == Doing.LEAP and into > 3.0:
		_leap_v = _leap_v.slide(n)
	if into < 2.0 or doing not in [Doing.FREE, Doing.AIR, Doing.LEAP] or r.grip.hand:
		if r.grip.hand and into > cfg.trample_speed and r.grip.ram_wall(n, into):
			rig.jolt(Vector3(0, 0, -0.5))
		return
	# Into it at a run: over it if it's low, up it if it isn't.
	if r.orders.move.dot(-n) < 0.55:
		return
	var here := r.global_position
	var ahead := -n * (r.hull.x + 0.55)
	var space := r.get_world_3d().direct_space_state
	var high := _blocked(space, here + Vector3.UP * 1.45, ahead)
	if not high:
		r.velocity = Vector3(before.x, 0.0, before.z) * 0.92 + Vector3.UP * 8.2
		_go(Doing.AIR)
		rig.act(&"Leap", 0.08)
		Sfx.play_at(&"hk50_knuckle", rig.end(0), -1.0)
		return
	if (galloping or airborne()) and into > 4.0 and _blocked(space, here + Vector3.UP * 2.3, ahead, SOLID) and Time.get_ticks_msec() - _last_wall_ms > 500:
		_wall_n = n
		_climb_left = cfg.climb_seconds
		_go(Doing.CLIMB)
		rig.rest(0.12)
		Sfx.play_at(&"hk50_slam", here + Vector3.UP, -6.0)
		Fx.puff(&"dust", here + Vector3.UP * 1.2 - n * r.hull.x, n, Color(0.5, 0.48, 0.45), 8, 0.6)
		r.impulse(0.35)


func _blocked(space: PhysicsDirectSpaceState3D, from: Vector3, by: Vector3, what := SOLID | Ballistics.LAYER_CLIP) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, from + by, what)
	return not space.intersect_ray(ray).is_empty()


func _step_climb(delta: float) -> void:
	_climb_left -= delta
	var space := r.get_world_3d().direct_space_state
	var on := _blocked(space, r.global_position + Vector3.UP * 0.7, -_wall_n * (r.hull.x + 0.7))
	var more := _blocked(space, r.global_position + Vector3.UP * 1.9, -_wall_n * (r.hull.x + 0.7))
	if not on or r.orders.move.dot(-_wall_n) < 0.1 or _climb_left <= 0.0:
		var over := not on and r.orders.move.dot(-_wall_n) > 0.1
		r.velocity = -_wall_n * 5.5 + Vector3.UP * 4.6 if over else _wall_n * 1.5
		_last_wall_ms = Time.get_ticks_msec()
		_free(0.1)
		return
	var up := cfg.climb_speed * (1.0 if more else 1.15) * clampf(_climb_left / 0.3, 0.45, 1.0)
	var along := r.orders.move.slide(_wall_n) * 2.5
	r.velocity = Vector3(along.x - _wall_n.x * 1.4, up, along.z - _wall_n.z * 1.4)


## Off the wall, back the way it looks.
func _kick_off() -> void:
	var look := r.orders.heading()
	var out := (_wall_n + look * 0.9).normalized() if look.dot(_wall_n) > -0.2 else _wall_n
	r.velocity = out * 11.0 + Vector3.UP * 8.6
	_last_wall_ms = Time.get_ticks_msec()
	_go(Doing.AIR)
	rig.act(&"Leap", 0.06)
	Sfx.play_at(&"hk50_leap", r.chest_position(), 0.0)
	Fx.puff(&"dust", r.global_position + Vector3.UP - _wall_n * r.hull.x, _wall_n, Color(0.5, 0.48, 0.45), 10, 0.8)
	r.impulse(0.4)


# ------------------------------------------------------------------ up, over and down

## A pressed: it goes down on its springs. Let go soon and it hops; hold it and
## the springs load for the long one.
func _step_coil(delta: float) -> void:
	var held := r.orders.held(JUMP)
	var long := held >= cfg.leap_after
	if held >= 0.0 and time > 0.045 and not _jump_held:
		_jump_held = true
		if not r.grip.hand:
			rig.act(&"Coil", 0.12)
		Sfx.play_at(&"hk50_piston", r.chest_position(), -6.0)
	_drive(delta, cfg.walk_speed * (0.35 if long else 0.9), 0.55)
	if long:
		charge = clampf((held - cfg.leap_after) / (cfg.leap_full - cfg.leap_after), 0.0, 1.0)
		landing = _where()
	if held >= 0.0:
		return
	if charge > 0.0 or landing.is_finite():
		_leap()
		return
	var jump := cfg.jump_speed
	r.velocity.y = jump
	_go(Doing.AIR)
	_off_ground = cfg.coyote + 0.01
	if r.grip.hand:
		_float(0.1)
	else:
		rig.act(&"Jump", 0.05, 1.3, 0.06)
	rig.jolt(Vector3(0, 0, 0.12))
	Sfx.play_at(&"hk50_leap", r.chest_position(), -5.0)


## Where a leap from here comes down: under the sight, as far as it's wound up.
func _where() -> Vector3:
	var here := r.global_position
	var line := r.orders.line()
	var reach := lerpf(cfg.leap_range.x, cfg.leap_range.y, charge)
	var flat := line.slide(Vector3.UP).normalized()
	var to := r.orders.aim if r.orders.aim.is_finite() else here + flat * reach
	var way := (to - here).slide(Vector3.UP)
	if way.length() > reach or way.dot(flat) < 0.0:
		way = flat * reach
	elif way.length() < 2.5:
		way = flat * 2.5
	var space := r.get_world_3d().direct_space_state
	# Not through a wall: up to it, or on to whatever it's got on top.
	var eye := here + Vector3.UP * 1.6
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + way, SOLID | Ballistics.LAYER_CLIP))
	if not wall.is_empty():
		var on: Vector3 = wall["position"]
		way = way.normalized() * maxf(0.5, (on - eye).slide(Vector3.UP).length() - r.hull.x - 0.2)
	var top := minf(here.y + 4.6, maxf(here.y + 2.6, to.y + 0.8 if way.distance_to((to - here).slide(Vector3.UP)) < 0.6 else 0.0))
	var over := Vector3(here.x + way.x, top, here.z + way.z)
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 14.0, SOLID))
	# Nothing there to come down on: as far as there is.
	while ground.is_empty() and way.length() > 1.5:
		way -= way.normalized()
		over = Vector3(here.x + way.x, top, here.z + way.z)
		ground = space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 14.0, SOLID))
	if ground.is_empty():
		return here
	var down: Vector3 = ground["position"]
	return down


func _leap() -> void:
	var to := landing
	var from := r.global_position
	var rise := maxf(cfg.leap_apex * lerpf(0.55, 1.0, charge), to.y - from.y + 1.3)
	var up := sqrt(2.0 * cfg.gravity * rise)
	var air := up / cfg.gravity + sqrt(2.0 * maxf(0.0, rise - (to.y - from.y)) / cfg.gravity)
	var flat := (to - from).slide(Vector3.UP) / maxf(air, 0.1)
	_leap_v = flat + Vector3.UP * up
	r.velocity = _leap_v
	_go(Doing.LEAP)
	_off_ground = cfg.coyote + 0.01
	_was_floor = false
	if r.grip.hand:
		_float(0.1)
	else:
		rig.act(&"Leap", 0.05)
	Sfx.play_at(&"hk50_leap", r.chest_position(), 3.0)
	Sfx.play_at(&"hk50_slam", from, -7.0)
	Fx.puff(&"dust", from + Vector3.UP * 0.1, Vector3.UP, Color(0.42, 0.40, 0.37), 14, 0.9)
	r.impulse(0.5)
	charge = 0.0
	landing = Vector3.INF


func _step_air(delta: float) -> void:
	_drive(delta, maxf(_top_speed(), r.velocity.slide(Vector3.UP).length()), 1.0)
	if rig.acting and rig.done():
		_float(0.2)


func _land(fell: float) -> void:
	var at := r.global_position
	match doing:
		Doing.LEAP:
			_quake(cfg.leap_blow, at, 0.75)
			r.velocity = Vector3(_leap_v.x, 0.0, _leap_v.z) * 0.55
			_recover(&"LandHard")
		Doing.DIVE:
			if r.grip.hand:
				r.grip.choke_land()
				_go(Doing.HANDS)
			else:
				rig.act(&"Slam", 0.04, 1.0, HK50.SHEET.at(&"Slam", "hit") - 0.02)
				_blow = cfg.dive_blow
				_go(Doing.BLOW)
				_struck = true
			_quake(cfg.dive_blow, at, 1.0)
			r.velocity = Vector3(_way.x, 0.0, _way.z) * 4.0
		Doing.SUPER:
			pass
		Doing.CLIMB, Doing.HANDS:
			pass
		Doing.BLOW, Doing.WIND, Doing.COIL, Doing.DASH, Doing.STAGGER:
			if fell > 6.0:
				r._thud(at, 0.4)
		_:
			var hard := clampf((fell - 6.0) / 14.0, 0.0, 1.0)
			r._thud(at, 0.3 + 0.6 * hard)
			if fell > 13.0:
				_recover(&"LandHard")
			elif r.velocity.slide(Vector3.UP).length() < 7.0:
				_recover(&"Land")
			else:
				_free(0.1)


func _recover(clip: StringName) -> void:
	if r.grip.hand:
		_free(0.12)
		return
	rig.act(clip, 0.05)
	_blow = null
	_go(Doing.BLOW)
	_struck = true
	_lunge = Vector3.ZERO


func _dash() -> void:
	var way := r.orders.move.normalized() if r.orders.move.length() > 0.3 else -r.orders.heading()
	_way = way
	dash_wait = cfg.dash_seconds + cfg.dash_pause * (0.6 if rage_left > 0.0 else 1.0)
	_go(Doing.DASH)
	if not r.grip.hand:
		rig.act(&"Dash", 0.04)
	rig.jolt(r.global_basis.inverse() * way * 0.35)
	Sfx.play_at(&"hk50_leap", r.chest_position(), -2.0)
	Fx.puff(&"dust", r.global_position + Vector3.UP * 0.1, -way + Vector3.UP * 0.5, Color(0.42, 0.40, 0.37), 9, 0.9)
	if r.pilot:
		Rumble.pulse(Vector3(0.3, 0.35, 0.1), Rumble.Rank.GEAR)


func _step_dash(delta: float) -> void:
	var share := time / cfg.dash_seconds
	var flat := _way * cfg.dash_speed * (1.0 - 0.35 * share * share)
	r.velocity = Vector3(flat.x, minf(r.velocity.y, 0.0) - cfg.gravity * delta, flat.z)
	if share >= 1.0:
		r.velocity = Vector3(_way.x, 0.0, _way.z) * maxf(_top_speed(), 7.0) + Vector3.UP * r.velocity.y
		_free(0.14)


## Up off the ground with him over its head, and straight back down on him.
func _hoist() -> void:
	var flat := r.orders.move * cfg.hoist_run if r.orders.move.length() > 0.3 else r.orders.heading() * 1.5
	_dive()
	_way = (r.orders.heading() * 0.35 + Vector3.DOWN).normalized()
	_rising = cfg.hoist_seconds
	r.velocity = flat + Vector3.UP * cfg.hoist_up
	Sfx.play_at(&"hk50_leap", r.chest_position(), 0.0)
	rig.jolt(Vector3.UP * 0.4)


## Down on them out of the air.
func _dive() -> void:
	_rising = 0.0
	var line := r.orders.line()
	var flat := line.slide(Vector3.UP)
	var down := clampf(-line.y, 0.55, 0.94)
	_way = (flat.normalized() * sqrt(1.0 - down * down) + Vector3.DOWN * down).normalized()
	_go(Doing.DIVE)
	_fall = 0.0
	if r.grip.hand:
		r.grip.choke_air()
	else:
		rig.act(&"Dive", 0.06)
	Sfx.play_at(&"hk50_swing", r.chest_position(), 2.0)


# ------------------------------------------------------------------ hands free

func _punch() -> void:
	var clip := COMBO[_combo]
	var blow := cfg.jab if _combo < 2 else cfg.both
	_combo = (_combo + 1) % COMBO.size()
	_combo_left = 0.9
	_swing(clip, blow, 0.5 if _combo else 0.85)


## Throws a blow with one of its clips, and steps into whoever it's for.
func _swing(clip: StringName, blow: RavagerBlow, weight: float, size := 1.0) -> void:
	_blow = blow
	_struck = false
	_scale = size
	_hit.clear()
	_go(Doing.BLOW)
	rig.act(clip, 0.045 if clip != &"Lash" else 0.08, pace())
	# The tail looks after its back. With nobody there and somebody in front, it
	# spins right round on the spot and the tail comes through the front.
	_round = clip == &"Lash" and _reached(blow, true).is_empty() and not _reached(blow).is_empty()
	_mark = _nearest(blow.reach + cfg.assist_range - 2.0, cfg.assist_deg)
	_lunge = Vector3.ZERO
	var t := maxf(rig.until("hit"), 0.02)
	var flat := r.velocity.slide(Vector3.UP)
	if _mark and clip != &"Lash":
		var to := (r.heart(_mark) - r.global_position).slide(Vector3.UP)
		var gap := to.length() - 1.35
		_lunge = to.normalized() * clampf(gap / t, -1.0, maxf(blow.step * 2.2, flat.dot(to.normalized())))
	elif clip != &"Lash":
		_lunge = r.orders.heading() * maxf(blow.step * 0.55, flat.dot(r.orders.heading()))
	else:
		_lunge = flat
	Sfx.play_at(&"hk50_swing", r.chest_position(), lerpf(-7.0, 1.0, weight))
	Sfx.play_at(&"hk50_piston", r.chest_position(), lerpf(-9.0, -1.0, weight))


func _step_blow(delta: float) -> void:
	if _round:
		var hit := HK50.SHEET.at(&"Lash", "hit")
		var free := HK50.SHEET.at(&"Lash", "free")
		rig.spin_round(0.5 * smoothstep(0.0, 1.0, rig.at / hit) if rig.at < hit else 0.5 + 0.5 * smoothstep(0.0, 1.0, (rig.at - hit) / (free - hit)))
	if not _struck:
		var v := _lunge
		r.velocity = Vector3(v.x, (minf(r.velocity.y, 0.0) - cfg.gravity * delta) if r.is_on_floor() else r.velocity.y - cfg.gravity * 0.4 * delta, v.z)
	else:
		_drive(delta, _top_speed() * 0.85, 0.8)
	# RT kept down through a jab: the big one winds up behind it.
	if _struck and _blow == cfg.jab and r.orders.held(FIRE) > 0.16 and rig.at > HK50.SHEET.at(rig.clip, "hit") + 0.05:
		_wind(&"HaymakerWind", FIRE)
		return
	if rig.done() or (_struck and rig.at >= HK50.SHEET.at(rig.clip, "free", 0.3) and (r.orders.move.length() > 0.2 or rig.at > HK50.SHEET.length(rig.clip) * 0.8)):
		_free(0.2)


## Drawn back and kept there until the button's let go.
func _wind(clip: StringName, button: StringName) -> void:
	_go(Doing.WIND)
	_wind_release = button
	charge = 0.0
	rig.act(clip, 0.08, pace())
	Sfx.play_at(&"hk50_creak", r.chest_position(), -5.0)


func _step_wind(delta: float) -> void:
	_drive(delta, cfg.walk_speed * 0.62, 0.7)
	var heavy := _wind_release == HEAVY
	var hold := HK50.SHEET.at(&"SlamWind" if heavy else &"HaymakerWind", "hold")
	var loop: StringName = &"SlamHold" if heavy else &"HaymakerHold"
	if time * pace() < hold:
		return
	charge = clampf((time - hold / pace()) / (cfg.slam_full if heavy else cfg.haymaker_full), 0.0, 1.0)
	if r.orders.held(_wind_release) >= 0.0:
		if rig.clip != loop:
			rig.act(loop, 0.1)
		if charge < 1.0 and r.pilot:
			Rumble.pulse(Vector3(0.05 + 0.16 * charge, 0.0, 0.05), Rumble.Rank.STEP)
		return
	var full := charge
	if heavy:
		_swing(&"Slam", cfg.slam, 0.9, lerpf(1.0, 1.7, full))
		_lunge = r.velocity.slide(Vector3.UP).limit_length(cfg.slam.step)
		landing = Vector3.INF
	else:
		_swing(&"Haymaker", cfg.haymaker, 1.0, lerpf(0.72, 1.12, full))
	charge = full


## The rig has moved: has anything it's swinging got anywhere?
func strike() -> void:
	if doing == Doing.SUPER:
		_super_contact()
		return
	if doing != Doing.BLOW or _struck or _blow == null or not rig.passed("hit"):
		return
	_struck = true
	if rig.clip == &"Slam":
		_quake(cfg.slam, rig.end(0).lerp(rig.end(1), 0.5), 0.7 + 0.3 * charge, lerpf(cfg.slam_radius.x, cfg.slam_radius.y, charge))
		charge = 0.0
		return
	charge = 0.0
	var behind := rig.clip == &"Lash" and not _round
	var lash := rig.clip == &"Lash"
	var hits := _reached(_blow, behind)
	var got := false
	for who: Node3D in hits:
		got = true
		var man := who as Enemy
		if lash and man and r.grip.tail_takes(man):
			r.grip.hurt(man, _blow.damage * 0.4, &"chest")
			continue
		_land_on(who, _blow, behind)
		if not _blow.wide:
			break
	if got:
		_feel_it(_blow)
	elif not lash:
		_hit_the_world(_blow)


func _land_on(who: Node3D, blow: RavagerBlow, behind := false) -> void:
	var from := r.global_position
	var out := (r.heart(who) - from).slide(Vector3.UP)
	out = out.normalized() if out.length() > 0.1 else r.global_basis.z
	var line := -r.global_basis.z if behind else r.global_basis.z
	# Straight blows drive him where they're aimed, round ones off to the side.
	var way := line.lerp(out, 0.35).normalized()
	match rig.clip:
		&"Backhand":
			way = (line * 0.55 + r.global_basis.x * -0.75).normalized()
		&"Lash":
			way = (line * 0.8 + out * 0.4).normalized()
	var push := way * blow.push * _scale + Vector3.UP * blow.lift
	if blow == cfg.jab or blow == cfg.haymaker:
		push.y += maxf(0.0, r.orders.line().y) * blow.push * 0.6
	r.smash(who, blow, push, _scale)
	_blood(who, way, blow)


func _blood(who: Node3D, way: Vector3, blow: RavagerBlow) -> void:
	if not (who is Enemy or who is AttackDog):
		return
	var at := r.heart(who)
	if not at.is_finite():
		at = who.global_position + Vector3.UP * 1.2
	Gore.spray(at + Vector3.UP * 0.25, way + Vector3.UP * 0.25, clampf(blow.damage / 90.0, 0.5, 1.7), 4 + int(blow.damage / 18.0))
	Fx.puff(&"dust", at - way * 0.2, -way, Color(0.5, 0.45, 0.42), 5, 0.4)


func _feel_it(blow: RavagerBlow) -> void:
	var at := rig.grasp(rig.clip != &"PunchR" and rig.clip != &"Haymaker")
	Sfx.play_at(&"hk50_blow", at, lerpf(-2.0, 6.0, blow.shock), 0.06)
	r.impulse(blow.shock)
	rig.jolt(Vector3(0, 0, -0.22 * blow.shock))
	stop(blow)


## The world holds its breath on contact, for its pilot only.
func stop(blow: RavagerBlow) -> void:
	if r.piloted and blow.stop.x > 0.0:
		TimeControl.hitstop(blow.stop.x, blow.stop.y)


## Nobody there. A wall will do.
func _hit_the_world(blow: RavagerBlow) -> void:
	var from := r.chest_position()
	var line := r.orders.line() if r.piloted else r.global_basis.z
	var ray := PhysicsRayQueryParameters3D.create(from, from + line * (blow.reach * 0.86), SOLID | Ballistics.LAYER_HITBOX)
	ray.exclude = r.ballistic_exclude()
	var hit := r.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	var n: Vector3 = hit["normal"]
	if absf(n.y) < 0.6:
		_punch_wall(n, blow.shock * _scale, hit)


## Knuckles into masonry.
func _punch_wall(n: Vector3, hard: float, hit := {}) -> void:
	if hit.is_empty():
		var from := r.global_position + Vector3.UP * 1.5
		hit = r.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - n * 2.4, SOLID))
	if doing == Doing.SUPER:
		r.velocity = n * 2.0 + Vector3.UP * 1.0
		_go(Doing.AIR)
		rig.act(&"SupermanHit", 0.05)
	if hit.is_empty():
		return
	var at: Vector3 = hit["position"]
	var on: Object = hit["collider"]
	WallEmbed.crack(on, at, n, hard)
	r.impulse(0.5 + 0.4 * hard)
	rig.jolt(Vector3(0, 0, -0.3 * hard))


## Everyone the blow reaches, nearest to its line first.
func _reached(blow: RavagerBlow, behind := false) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var score: Array[float] = []
	var front := -r.global_basis.z if behind else r.global_basis.z
	var from := r.global_position
	var least := cos(deg_to_rad(minf(blow.arc_deg, 360.0) * 0.5))
	for who: Node3D in r.foes(not r.hacked):
		var at := r.heart(who)
		if not at.is_finite() or r.grip.has(who):
			continue
		var off := at - from
		var flat := off.slide(Vector3.UP)
		var d := flat.length()
		if d > blow.reach or absf(off.y - 1.2) > blow.height:
			continue
		var facing := front.dot(flat / maxf(d, 0.01)) if d > 0.6 else 1.0
		if facing < least:
			continue
		if not r.clear_path(r.chest_position(), at):
			continue
		var cost := d * 0.4 - facing
		var i := 0
		while i < score.size() and score[i] < cost:
			i += 1
		out.insert(i, who)
		score.insert(i, cost)
	return out


## Whoever it means to hit: nearest the way it looks.
func _nearest(reach: float, half_deg: float, tall := 1.8) -> Node3D:
	var best: Node3D
	var least := INF
	var look := r.orders.heading() if r.piloted else r.global_basis.z
	for who: Node3D in r.foes(not r.hacked):
		var at := r.heart(who)
		if not at.is_finite() or r.grip.has(who):
			continue
		var off := (at - r.global_position).slide(Vector3.UP)
		var d := off.length()
		if d > reach or d < 0.05 or absf(at.y - r.chest_position().y) > tall:
			continue
		var turn := rad_to_deg(look.angle_to(off / d))
		# Close up, a step to the side is a big angle: he's still in front of it.
		var beside := d * sin(deg_to_rad(minf(turn, 90.0)))
		if turn > half_deg and d > 1.4 and (turn > 55.0 or beside > 0.95):
			continue
		var cost := d + turn * 0.06
		if cost < least and r.clear_path(r.chest_position(), at):
			least = cost
			best = who
	return best


## Both fists, or all of it, into the ground.
func _quake(blow: RavagerBlow, at: Vector3, load: float, radius := 0.0) -> void:
	radius = radius if radius > 0.0 else blow.reach
	var under := r.global_position.y + 0.04
	at = Vector3(at.x, under, at.z)
	r.quake(at, radius, load)
	WallEmbed.crack_floor(at, r.get_floor_normal() if r.is_on_floor() else Vector3.UP, radius * 0.42)
	var got := false
	for who: Node3D in r.foes(not r.hacked):
		var c := r.heart(who)
		if not c.is_finite() or r.grip.has(who):
			continue
		var off := (c - at).slide(Vector3.UP)
		var d := off.length()
		if d > radius + 0.3 or absf(who.global_position.y - under) > blow.height or not r.clear_path(at + Vector3.UP * 0.4, c):
			continue
		var near := 1.0 - 0.6 * clampf(d / radius, 0.0, 1.0)
		var out := off.normalized() if d > 0.1 else r.global_basis.z
		r.smash(who, blow, out * blow.push * near + Vector3.UP * blow.lift * lerpf(0.72, 1.0, near), near)
		got = true
	if got:
		stop(blow)


## Straight through whoever's in the way.
func _trample(before: Vector3) -> void:
	var flat := before.slide(Vector3.UP)
	var speed := flat.length()
	if speed < cfg.trample_speed:
		return
	var way := flat / speed
	var blow := cfg.ram if r.grip.hand else cfg.trample
	var hit_one := false
	for who: Node3D in r.foes(not r.hacked):
		var id := who.get_instance_id()
		if _trod.has(id) or r.grip.has(who):
			continue
		var at := r.heart(who)
		if not at.is_finite():
			continue
		var off := (at - r.global_position).slide(Vector3.UP)
		if off.length() > blow.reach or absf(at.y - r.global_position.y - 1.1) > blow.height or way.dot(off.normalized()) < cos(deg_to_rad(blow.arc_deg * 0.5)):
			continue
		_trod[id] = 0.9
		var aside := off - way * off.dot(way)
		var out := (way + aside.normalized() * 0.42).normalized()
		r.smash(who, blow, out * blow.push * clampf(speed / cfg.run_speed, 0.7, 1.25) + Vector3.UP * blow.lift)
		_blood(who, out, blow)
		Sfx.play_at(&"hk50_blow", at, 0.0)
		hit_one = true
		if who is Player or who is HunterKiller:
			r.velocity *= 0.3
	if hit_one:
		r.velocity = r.velocity * 0.93
		rig.jolt(Vector3(0, 0, -0.12))
		r.impulse(blow.shock)
		stop(blow)
		if r.grip.hand:
			r.grip.battered()


# ------------------------------------------------------------------ the Superman punch

func _superman() -> void:
	var line := r.orders.line()
	var pitch := clampf(asin(clampf(line.y, -1.0, 1.0)), deg_to_rad(cfg.super_pitch_deg.x), deg_to_rad(cfg.super_pitch_deg.y))
	var flat := r.orders.heading()
	# From the top of a jump the man it's for is well below, or up on a balcony.
	_mark = _nearest(cfg.super_speed * cfg.super_seconds + 1.5, cfg.super_assist_deg, 4.2)
	if _mark:
		var to := (r.heart(_mark) + Vector3.UP * 0.15) - (r.global_position + Vector3.UP * 1.35)
		flat = to.slide(Vector3.UP).normalized()
		pitch = clampf(atan2(to.y, to.slide(Vector3.UP).length()), deg_to_rad(cfg.super_pitch_deg.x), deg_to_rad(cfg.super_pitch_deg.y))
	_way = flat * cos(pitch) + Vector3.UP * sin(pitch)
	_go(Doing.SUPER)
	_hit.clear()
	_struck = false
	_blow = cfg.super_blow
	_fall = 0.0
	if r.grip.hand:
		_leap_with_him()
		return
	rig.act(&"Superman", 0.05, 1.15)
	Sfx.play_at(&"hk50_leap", r.chest_position(), 4.0)
	Sfx.play_at(&"hk50_swing", r.chest_position(), 3.0)
	Fx.puff(&"dust", r.global_position, -_way, Color(0.42, 0.40, 0.37), 8, 0.8)
	r.impulse(0.45)


## In the air with a man in its hand: on through the air with him in front.
func _leap_with_him() -> void:
	_blow = cfg.ram
	Sfx.play_at(&"hk50_leap", r.chest_position(), 2.0)


func _step_super(delta: float) -> void:
	var share := time / cfg.super_seconds
	if share >= 1.0:
		r.velocity = _way * cfg.super_speed * 0.42
		_end_super()
		return
	r.velocity = _way * cfg.super_speed * (0.45 if _struck else 1.0) + Vector3.DOWN * 3.0 * delta
	if r.is_on_floor() and _way.y < -0.05:
		_way = _way.slide(r.get_floor_normal()).normalized()


func _end_super() -> void:
	if r.is_on_floor():
		_recover(&"Land")
	else:
		_go(Doing.AIR)
		if not r.grip.hand:
			rig.act(&"SupermanHit" if _struck else &"Fall", 0.16)


func _super_contact() -> void:
	var fist := r.global_position + Vector3.UP * 1.45 + _way * 0.7
	var swept := _way * cfg.super_speed / Engine.physics_ticks_per_second
	for who: Node3D in r.foes(not r.hacked):
		if who in _hit or r.grip.has(who):
			continue
		var at := r.heart(who)
		if not at.is_finite():
			continue
		var near := Geometry3D.get_closest_point_to_segment(at, fist - swept, fist + swept)
		if near.distance_to(at) > cfg.super_width or not r.clear_path(r.chest_position(), at):
			continue
		_hit.append(who)
		var first := not _struck
		_struck = true
		var out := (_way.slide(Vector3.UP).normalized() + (at - r.global_position).slide(Vector3.UP).normalized() * 0.3).normalized()
		var blow := _blow if first else cfg.trample
		r.smash(who, blow, out * blow.push + Vector3.UP * (blow.lift + maxf(0.0, _way.y) * 9.0))
		_blood(who, out, blow)
		var man := who as Enemy
		if man and man.tumble.active():
			man.tumble.men_lethal = 13.0
		if first:
			if not r.grip.hand:
				rig.act(&"SupermanHit", 0.04)
			Sfx.play_at(&"hk50_blow", at, 7.0, 0.04)
			Fx.explosion_fx().wall_ring(at, -_way, 1.5)
			r.impulse(1.0)
			stop(blow)
			time = maxf(time, cfg.super_seconds - 0.12)


# ------------------------------------------------------------------ rage

func _roar() -> void:
	_blow = null
	_struck = true
	_lunge = Vector3.ZERO
	_go(Doing.BLOW)
	rig.act(&"RoarQuick", 0.07)
	Sfx.play_at(&"hk50_roar", r.head_position(), 6.0, 0.03)
	_scare = 0.24


var _scare := -1.0


## Every man who hears that up close has something better to do.
func scare(radius: float, much := 1.0) -> void:
	Fx.explosion_fx().shockwave(r.global_position + Vector3.UP * 0.1, Vector3.UP, 4.5)
	r.impulse(0.8)
	if rage_wait <= 0.0:
		rage_left = cfg.rage_seconds
		rage_wait = cfg.rage_pause + cfg.rage_seconds
		rig.vent(2.0)
	for n: Node in r.get_tree().get_nodes_in_group(&"enemies"):
		var man := n as Enemy
		if man == null or not man.alive or man.boss or man.in_scene or not r.hacked:
			continue
		var d := man.global_position.distance_to(r.global_position)
		if d > radius:
			continue
		frighten(man, much * (1.0 - 0.45 * d / radius))


func frighten(man: Enemy, much: float) -> void:
	man.suppression = 1.0
	man.morale -= 0.75 * much
	man.disorient(0.35 + 0.7 * much)
	man.body.flinch((man.global_position - r.global_position).normalized(), 1.2 * much, false)
	var roll := r._rng.randf()
	if man.tumble.active() or man.jet or man.mg:
		return
	if roll < 0.34 * much:
		man.try_pop_weapon(r.player, 1.0)
	elif roll < 0.62 * much:
		man._enter(Enemy.State.FLEE)
	elif roll < 0.86 * much:
		man._enter(Enemy.State.COWER)


func _step_rage(delta: float) -> void:
	if _scare >= 0.0:
		_scare -= delta
		if _scare < 0.0:
			scare(cfg.roar_radius)
	rage_wait = maxf(0.0, rage_wait - delta)
	if rage_left > 0.0:
		rage_left -= delta
		rig.rage = move_toward(rig.rage, 1.0 if rage_left > 1.2 else maxf(0.0, rage_left / 1.2), delta * 4.0)
		if r._rng.randf() < delta * 5.0:
			rig.vent(0.55)
		if rage_left <= 0.0:
			rage_left = 0.0
	else:
		rig.rage = move_toward(rig.rage, 0.0, delta * 2.0)


# ------------------------------------------------------------------ hurt

func stagger(push: Vector3) -> void:
	if rage_left > 0.0:
		return
	r.velocity = push
	_go(Doing.STAGGER)
	rig.act(&"Stagger", 0.06)
	Sfx.play_at(&"hk50_creak", r.chest_position(), 2.0)


func buckle(clip: StringName) -> void:
	r.grip.drop_all()
	r.velocity = r.velocity.slide(Vector3.UP) * 0.25
	_go(Doing.STAGGER)
	rig.act(clip, 0.08, HK50.SHEET.length(clip) / maxf(cfg.limp_seconds, 0.2))
	r._thud(r.global_position, 0.5)
