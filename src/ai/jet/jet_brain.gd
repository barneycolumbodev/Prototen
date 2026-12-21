class_name JetBrain
extends RefCounted
## A jet trooper (docs/design.md §8.8g): the Kite and the Hornet.
##
## - Arrival: he comes down from high over his spawn point with the engines
##   cut, burns them hard a few metres up and lands like a dropped safe (the
##   jet_land clip): a shockwave that shoves and hurts the operative close by
##   and staggers other men. He looks up, then lifts off.
## - In the air (most of the time): he holds a height over the ground (under
##   any ceiling) and a flat range from the operative, circling him, changing
##   direction now and then, banking into his turns, and fires from there
##   (the Kite with fire tokens like any rifleman; the Hornet without, a
##   switched Glock in each hand, in turn). The Hornet holds low and close and
##   dives straight in every few seconds.
## - On foot: after `air_time` he comes down to cool the engines and fights as
##   a gunman for `ground_time`, then lifts off again.
## - Knocked out of the air (dropkick, slide, blast): he tumbles like anyone,
##   and relights after `relight_after` s if he's still up. If he hits the
##   ground first, the fall can kill him.
## - Now and then he comes in boots first (the flying dropkick): a wind-up,
##   a flight at the operative that a sidestep or a slide beats, and a hit
##   that hurts (armour and strength decide how much) and knocks him flying
##   into the dive-fire stance, slow beat and all.
## - The pack is his weak point (JetPackHitbox), and the part that fails
##   decides how he goes (owner, 2026-12-04): the fuel bottle catches and he
##   spins out burning until the fuel goes up (Explosion.detonate); an engine
##   dies and the other runs away with him, a loop over his head and then a
##   powered dive into the ground; the control box goes and the engines cut,
##   and he sinks like a rock.
## Tuning: data/enemies/jet/*.tres (JetConfig).

enum Phase { DROP, LAND, LIFT, HOVER, DESCEND, GROUND, KNOCKED, WINDUP, KICK, SPIN, LOOP, DEAD }

const GROUND_MASK: int = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
## His capsule (1.75 m × body scale) and a little: room he needs under a ceiling.
const HEADROOM: float = 2.1
const PROBE_EVERY: float = 0.25

var e: Enemy
var cfg: JetConfig
var hw: JetHardware
var phase: Phase = Phase.GROUND
## Damage each part of the pack can still take (JetConfig): &"tank",
## &"engine_l", &"engine_r", &"control".
var pack: Dictionary[StringName, float] = {}
## The pack has failed (any part): he never flies again.
var pack_dead: bool = false
## How it failed: &"tank" (fireball), &"engine" (the loop), &"control" (the rock).
var failure: StringName = &""
## His flying velocity (m/s, world).
var vel: Vector3 = Vector3.ZERO
var hover_height: float = 8.0

## Counters for tests and demos.
var landings: int = 0
var lifts: int = 0
var relights: int = 0
var blowups: int = 0
var crashes: int = 0
var kicks: int = 0
var kick_hits: int = 0
var shots: int = 0

var _t: float = 0.0
var _air_left: float = 15.0
var _ground_left: float = 5.0
var _orbit_dir: float = 1.0
var _orbit_flip: float = 3.0
var _dive_wait: float = 4.0
var _dive_left: float = 0.0
var _bob_phase: float = 0.0
var _probe: float = 0.0
var _ground_y: float = -INF
var _ceiling_y: float = INF
var _blocked_for: float = 0.0
var _arrived: bool = false
var _spin_yaw: float = 0.0
var _spin_fx: float = 0.0
var _last_hitter: Node
var _last_hit: BallisticHit
var _kick_wait: float = 9.0
var _kick_dir: Vector3 = Vector3.FORWARD
var _loop_theta: float = 0.0
var _loop_side: float = 1.0
var _loop_yaw: float = 0.0
var _loop_speed: float = 12.0
var _gun_turn: int = 0
var _sputter: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(enemy: Enemy) -> void:
	e = enemy
	cfg = enemy.config.jet
	_rng.randomize()
	_orbit_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	_bob_phase = _rng.randf() * TAU


## Fits the pack (JetHardware) and picks how he starts: dropping in, or (no
## drop height, or a passive man) standing with the engines off.
func setup() -> void:
	hw = JetHardware.fit(e, cfg, self)
	pack = {&"tank": cfg.tank_health, &"engine_l": cfg.engine_health, &"engine_r": cfg.engine_health,
			&"control": cfg.control_health}
	_kick_wait = _rng.randf_range(cfg.kick_every.x, cfg.kick_every.y) * 0.6
	hover_height = cfg.hover_height + _rng.randf() * cfg.hover_jitter
	_orbit_flip = _rng.randf_range(cfg.orbit_flip_time.x, cfg.orbit_flip_time.y)
	_dive_wait = _rng.randf_range(cfg.dive_every.x, cfg.dive_every.y)
	if cfg.drop_height > 0.0 and not e.passive:
		phase = Phase.DROP
	else:
		phase = Phase.GROUND
		_ground_left = _rng.randf_range(cfg.ground_time.x, cfg.ground_time.y)
	_show_left_gun()


func flying() -> bool:
	return phase == Phase.DROP or phase == Phase.LIFT or phase == Phase.HOVER or phase == Phase.DESCEND \
			or phase == Phase.SPIN or phase == Phase.LOOP or phase == Phase.WINDUP or phase == Phase.KICK


func air_stance() -> StringName:
	return &"jet_akimbo" if cfg.akimbo else &"jet_hover"


## One physics tick. True while the jet has him (flying, landing, spinning
## out): Enemy._physics_process stops there. False on foot or tumbling, and
## the man's own code runs.
func tick(delta: float) -> bool:
	if not e.alive:
		return false
	if e.launched and phase != Phase.KNOCKED and phase != Phase.SPIN and phase != Phase.LOOP:
		_knocked()
	match phase:
		Phase.DROP:
			_drop(delta)
			return true
		Phase.LAND:
			_land_hold(delta)
			return true
		Phase.LIFT, Phase.HOVER, Phase.DESCEND:
			_fly(delta)
			return true
		Phase.WINDUP:
			_windup(delta)
			return true
		Phase.KICK:
			_kick(delta)
			return true
		Phase.SPIN:
			_spin(delta)
			return true
		Phase.LOOP:
			_loop(delta)
			return true
		Phase.KNOCKED:
			_t += delta
			hw.thrust = 0.0
			if not e.launched:
				_to_ground(0.6)
				return false
			if e.in_air() and _t >= cfg.relight_after and _height() > 1.3 and not pack_dead:
				_relight()
				return true
			return false
		Phase.GROUND:
			hw.thrust = 0.0
			if e.state == Enemy.State.COMBAT or e.state == Enemy.State.ALERT:
				_ground_left -= delta
			if _ground_left <= 0.0 and e.is_on_floor() and not e.passive and _can_fly():
				_take_off()
			return false
	return false


# ------------------------------------------------------------------ phases

func _drop(delta: float) -> void:
	var pos: Vector3 = e.global_position
	if not _arrived:
		_arrived = true
		# Up over the spawn point, under whatever roof is there.
		var up: float = cfg.drop_height
		var r: Dictionary = _ray(pos + Vector3.UP * 0.5, pos + Vector3.UP * (cfg.drop_height + HEADROOM + 0.5))
		if not r.is_empty():
			var roof: Vector3 = r["position"]
			up = roof.y - pos.y - HEADROOM - 0.3
		if up < 2.5:
			# No room to fall: he lifts straight off instead.
			_take_off()
			return
		e.global_position = pos + Vector3.UP * up
		vel = Vector3(0.0, -3.0, 0.0)
		_ground_y = pos.y
		e.body.set_stance(&"jet_hover")
		Sfx.play_at(&"jet_dive", e.global_position, 2.0, 0.08)
		return
	_probe -= delta
	if _probe <= 0.0:
		_probe = PROBE_EVERY * 0.5
		_ground_y = _ground_below(e.global_position)
	var above: float = e.global_position.y - _ground_y
	if above < cfg.drop_brake_at:
		# The burn: flames to the ground, the fall slowed just short of a stop.
		hw.thrust = 1.5
		vel.y = move_toward(vel.y, -cfg.drop_land_speed, 70.0 * delta)
	else:
		hw.thrust = 0.15 if _t < 0.25 else 0.0
		vel.y = maxf(vel.y - cfg.drop_gravity * delta, -cfg.drop_max_speed)
	_t += delta
	vel.x = 0.0
	vel.z = 0.0
	_move()
	_face_player(delta)
	if e.is_on_floor():
		_land()


func _land() -> void:
	phase = Phase.LAND
	_t = 0.0
	landings += 1
	hw.thrust = 0.35
	vel = Vector3.ZERO
	e.velocity = Vector3.ZERO
	e._fall_peak = -INF
	e.body.set_stance(&"idle")
	e.body.play_jet_land()
	var at: Vector3 = e.global_position
	Sfx.play_at(&"jet_land", at + Vector3.UP * 0.3, 6.0, 0.06)
	_shockwave(at)
	e.vocal(&"enemy_pain", -6.0, 0.1)


func _land_hold(delta: float) -> void:
	_t += delta
	hw.thrust = maxf(0.0, hw.thrust - delta * 1.5)
	e.velocity = Vector3(0.0, -0.5, 0.0)
	e.move_and_slide()
	if _t > 0.95:
		_face_player(delta)
	if _t >= cfg.land_hold:
		_take_off()


func _take_off() -> void:
	phase = Phase.LIFT
	_t = 0.0
	lifts += 1
	e._stop()
	e._release_token()
	e.body.cancel_jet_land()
	e.body.set_stance(air_stance())
	vel = Vector3(e.velocity.x, 2.5, e.velocity.z)
	hw.thrust = 1.4
	_probe = 0.0
	_air_left = _rng.randf_range(cfg.air_time.x, cfg.air_time.y)
	e.aim_scale = cfg.air_aim_scale
	_show_left_gun()
	Sfx.play_at(&"jet_ignite", e.body.chest_position(), 2.0, 0.08)


func _to_ground(time_scale: float = 1.0) -> void:
	phase = Phase.GROUND
	_t = 0.0
	hw.thrust = 0.0
	vel = Vector3.ZERO
	e.aim_scale = 1.0
	e.body.transform = Transform3D.IDENTITY if not e.launched else e.body.transform
	_ground_left = _rng.randf_range(cfg.ground_time.x, cfg.ground_time.y) * time_scale
	if e.body.stance == &"jet_hover" or e.body.stance == &"jet_akimbo":
		e.body.set_stance(&"loco")
	_show_left_gun()


func _knocked() -> void:
	phase = Phase.KNOCKED
	_t = 0.0
	hw.thrust = 0.0
	e.aim_scale = 1.0
	Sfx.play_at(&"jet_sputter", e.body.chest_position(), 0.0, 0.1)


func _relight() -> void:
	relights += 1
	e.end_launch()
	vel = Vector3(e.velocity.x, maxf(e.velocity.y, -2.0), e.velocity.z)
	phase = Phase.LIFT
	_t = 0.0
	hw.thrust = 1.5
	_air_left = maxf(_air_left, cfg.air_time.x * 0.5)
	e.aim_scale = cfg.air_aim_scale
	e.body.set_stance(air_stance())
	Sfx.play_at(&"jet_ignite", e.body.chest_position(), 3.0, 0.08)


## Taken out of the fight by a hand (the Clinch, the mesh arm, an embedded
## blade): the engines cut and he's a man on the ground again.
func cut_out() -> void:
	if phase == Phase.SPIN or phase == Phase.DEAD:
		return
	_to_ground()
	e.body.transform = Transform3D.IDENTITY
	if hw.left_gun:
		hw.drop_left_gun()


func _fly(delta: float) -> void:
	_t += delta
	var p := e.combat_target()
	var pos: Vector3 = e.global_position
	_probe -= delta
	if _probe <= 0.0:
		_probe = PROBE_EVERY
		_ground_y = _ground_below(pos)
		_ceiling_y = _ceiling_above(pos)
	if not _can_fly() and phase != Phase.DESCEND:
		phase = Phase.DESCEND
	# Height.
	# Over the operative's feet, so the angle he shoots down at holds over
	# roofs, streets and pits; never closer than min_clearance over what's under him.
	var base_y: float = p.global_position.y if p else _ground_y
	var want_y: float = base_y + hover_height
	var unseen: bool = not e.sees_player and e._unseen_for > cfg.lost_sight_close
	if unseen:
		want_y = base_y + hover_height * 0.6
	if p:
		want_y = maxf(want_y, p.global_position.y + cfg.above_target_min)
	want_y = maxf(want_y, _ground_y + cfg.min_clearance)
	want_y += sin(_t * TAU * cfg.bob_hz + _bob_phase) * cfg.bob_m
	want_y = minf(want_y, _ceiling_y - HEADROOM - cfg.ceiling_clearance)
	want_y = maxf(want_y, _ground_y + 0.4)
	# Where to be on the flat.
	var want_flat: Vector3 = Vector3.ZERO
	var top: float = cfg.max_speed
	if phase == Phase.HOVER and p:
		_orbit_flip -= delta
		if _orbit_flip <= 0.0:
			_orbit_flip = _rng.randf_range(cfg.orbit_flip_time.x, cfg.orbit_flip_time.y)
			_orbit_dir = -_orbit_dir
		var centre: Vector3 = p.global_position
		var to_me: Vector3 = _flat(pos - centre)
		if to_me.length() < 0.2:
			to_me = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
		var ang: float = atan2(to_me.x, to_me.z) + _orbit_dir * deg_to_rad(cfg.orbit_deg_per_s) * 1.2
		var rng_want: float = cfg.preferred_range + sin(_t * 0.37 + _bob_phase) * cfg.range_slack
		if cfg.dive:
			_dive_wait -= delta
			if _dive_left > 0.0:
				_dive_left -= delta
				rng_want = cfg.dive_range
				top = cfg.dive_speed
				ang = atan2(to_me.x, to_me.z)
			elif _dive_wait <= 0.0 and e.sees_player:
				_dive_wait = _rng.randf_range(cfg.dive_every.x, cfg.dive_every.y)
				_dive_left = cfg.dive_time
				Sfx.play_at(&"jet_ignite", e.body.chest_position(), 0.0, 0.1)
		if unseen:
			rng_want *= 0.55
		if e.state == Enemy.State.FLEE:
			rng_want = cfg.preferred_range * 2.2
		var target: Vector3 = centre + Vector3(sin(ang), 0.0, cos(ang)) * rng_want
		var off: Vector3 = _flat(target - pos)
		want_flat = off.limit_length(1.0) * minf(off.length() * 1.3, top)
	# Walls and pillars: slide along and climb over.
	var climb: float = 0.0
	if want_flat.length() > 0.5:
		var ahead: Vector3 = want_flat.normalized()
		var chest: Vector3 = e.body.chest_position()
		var r: Dictionary = _ray(chest, chest + ahead * 2.6)
		var r2: Dictionary = _ray(pos + Vector3.UP * 0.25, pos + Vector3.UP * 0.25 + ahead * 2.2) if r.is_empty() else r
		if not r2.is_empty():
			var wall_n: Vector3 = r2["normal"]
			var n: Vector3 = _flat(wall_n).normalized()
			want_flat = (want_flat - n * want_flat.dot(n)) + n * 1.5
			climb = cfg.climb_speed
			_blocked_for += delta
			if _blocked_for > 1.4:
				_blocked_for = 0.0
				_orbit_dir = -_orbit_dir
		else:
			_blocked_for = maxf(0.0, _blocked_for - delta)
	var vy: float = clampf((want_y - pos.y) * 1.8, -cfg.climb_speed, cfg.climb_speed)
	if climb > 0.0 and pos.y + 0.5 < _ceiling_y - HEADROOM:
		vy = maxf(vy, climb)
	match phase:
		Phase.LIFT:
			want_flat *= 0.3
			vy = maxf(vy, cfg.climb_speed * 0.8) if pos.y < want_y - 0.6 else vy
			if pos.y >= want_y - 0.8 or _t > 3.5:
				phase = Phase.HOVER
				_t = 0.0
		Phase.DESCEND:
			want_flat *= 0.2
			vy = -2.6 if pos.y - _ground_y > 1.5 else -1.4
		Phase.HOVER:
			_air_left -= delta
			if _air_left <= 0.0 and not unseen:
				phase = Phase.DESCEND
			elif cfg.kick and _dive_left <= 0.0:
				_kick_wait -= delta
				if _kick_wait <= 0.0 and _kick_ready(p):
					# The wind-up owns him from here (stance, aim, thrust).
					_windup_start()
					return
	var want_v: Vector3 = Vector3(want_flat.x, vy, want_flat.z)
	vel = vel.move_toward(want_v, cfg.accel * delta * (2.0 if _dive_left > 0.0 else 1.0))
	_move()
	# Thrust: hover 1, more climbing or diving, a stutter when the pack is hit hard.
	var th: float = 1.0 + clampf(vel.y / maxf(cfg.climb_speed, 0.1), -0.4, 0.5) + (0.35 if _dive_left > 0.0 else 0.0)
	if phase == Phase.LIFT:
		th = 1.4
	if _pack_worn():
		_sputter -= delta
		if _sputter <= 0.0:
			_sputter = _rng.randf_range(0.3, 1.1)
			if _rng.randf() < 0.45:
				th *= 0.3
				vel.y -= 1.5
				Sfx.play_at(&"jet_sputter", e.body.chest_position(), -4.0, 0.12)
	hw.thrust = th
	_bank(delta)
	e.body.set_stance(air_stance())
	_aim_and_fire(p, delta)
	if phase == Phase.DESCEND and e.is_on_floor():
		Sfx.play_at(&"body_fall", pos + Vector3.UP * 0.2, -4.0, 0.1)
		_to_ground()


func _fireball_start() -> void:
	phase = Phase.SPIN
	_t = 0.0
	_spin_yaw = e.rotation.y
	hw.thrust = 1.3
	e.aim_scale = 1.0
	e._release_token()
	if e.is_on_floor():
		vel = Vector3(_rng.randf_range(-2, 2), 4.5, _rng.randf_range(-2, 2))
	else:
		vel += Vector3(_rng.randf_range(-3, 3), 1.5, _rng.randf_range(-3, 3))
	e.body.set_stance(&"jet_hover")
	# The bottle has caught: he's on fire as he goes round.
	e.burn_left = maxf(e.burn_left, cfg.spin_time + 1.0)
	e.burn_dps = maxf(e.burn_dps, 6.0)
	var chest: HitboxPart = e.parts.get(&"chest")
	if chest:
		Fx.burn_at(chest, hw.tank_position(), Vector3.BACK, cfg.spin_time + 1.0, true)
	Sfx.play_at(&"jet_spinout", e.body.chest_position(), 4.0, 0.05)
	if Sfx.claim_death_voice():
		e.vocal(&"death_scream", 0.0)
	e.suppression = 1.0


func _spin(delta: float) -> void:
	_t += delta
	var k: float = clampf(_t / maxf(cfg.spin_time, 0.1), 0.0, 1.0)
	_spin_yaw += deg_to_rad(cfg.spin_deg_per_s) * (0.5 + k) * delta
	e.face(_spin_yaw)
	# One engine pushing him round a widening, sinking spiral.
	var side: Vector3 = Vector3(cos(_spin_yaw), 0.0, -sin(_spin_yaw))
	vel += side * 9.0 * delta
	vel.y = move_toward(vel.y, lerpf(1.0, -5.0, k), 9.0 * delta)
	vel = vel.limit_length(11.0)
	_move()
	hw.thrust = 1.1 + 0.4 * sin(_t * 37.0)
	var tilt: Basis = Basis(Vector3.RIGHT, deg_to_rad(28.0 + 20.0 * k)) * Basis(Vector3.FORWARD, deg_to_rad(18.0 * sin(_t * 9.0)))
	var pivot: Vector3 = Vector3.UP * 1.1
	e.body.transform = Transform3D(tilt, pivot - tilt * pivot)
	_spin_fx -= delta
	if _spin_fx <= 0.0 and Fx.enabled:
		_spin_fx = 0.05
		var at: Vector3 = hw.tank_position()
		Fx._emit(&"smoke", at, Vector3.UP, Color(0.12, 0.11, 0.1, 0.7), 6, 1.0)
		Fx._emit(&"sparks", at, -vel.normalized() if vel.length() > 0.5 else Vector3.UP, Color(1.0, 0.6, 0.2), 6, 1.2)
	if _t >= cfg.spin_time or (_t > 0.35 and (e.is_on_floor() or e.is_on_wall() or e.is_on_ceiling())):
		_blow()


func _blow() -> void:
	phase = Phase.DEAD
	blowups += 1
	var at: Vector3 = hw.tank_position()
	hw.thrust = 0.0
	hw.disable_hitboxes()
	var world: Node3D = e.get_parent() as Node3D
	if world == null:
		world = e
	var dir: Vector3 = vel
	e.body.transform = Transform3D.IDENTITY
	Sfx.play_at(&"flamer_can_boom", at, 6.0, 0.08)
	Explosion.detonate(world, at, cfg.blast_radius, cfg.blast_damage, _last_hitter, cfg.blast_weapon, cfg.blast_player_scale, true)
	if e.alive:
		e.velocity = dir + Vector3.UP * 4.0
		e.health = 0.0
		e.die(_last_hit, &"chest", &"impact")
		if _last_hit:
			EventBus.target_hit.emit(&"kill", _last_hit)
	e.charred = maxf(e.charred, 0.7)
	e.body.set_char(e.charred)


## The pack's hitboxes (JetPackHitbox): steel and fuel between him and the
## round. The part hit takes the damage; the first to fail decides how he goes.
func on_pack_hit(hb: JetPackHitbox, hit: BallisticHit) -> void:
	if pack_dead or phase == Phase.DEAD or not e.alive:
		return
	var dmg: float = hit.damage.amount if hit.damage else 10.0
	pack[hb.piece] = (pack[hb.piece] if pack.has(hb.piece) else 0.0) - dmg
	_last_hitter = hit.shooter
	_last_hit = hit
	if Fx.enabled:
		Fx._emit(&"sparks", hit.point, hit.normal, Color(1.0, 0.7, 0.3), 10, 1.0)
		if hb.piece == &"tank":
			Fx._emit(&"smoke", hit.point, hit.normal, Color(0.75, 0.75, 0.75, 0.5), 5, 0.6)
	Sfx.play_at(&"jet_pack_hit", hit.point, 0.0, 0.1)
	e.body.flinch(hit.direction, 0.8, false)
	e.suppression = minf(e.suppression + 0.25, 1.0)
	e._alerted_by(hit.shooter)
	EventBus.target_hit.emit(&"hit", hit)
	if pack[hb.piece] <= 0.0:
		fail(hb.piece)


## The pack gives out at `piece` (also for tests and demos).
func fail(piece: StringName) -> void:
	if pack_dead or not e.alive:
		return
	pack_dead = true
	pack[piece] = minf(pack[piece] if pack.has(piece) else 0.0, 0.0)
	match piece:
		&"tank":
			failure = &"tank"
			_fireball_start()
		&"engine_l", &"engine_r":
			failure = &"engine"
			_loop_start(1.0 if piece == &"engine_l" else -1.0)
		_:
			failure = &"control"
			_rock_start()


## The control box: everything cuts out at once and he drops.
func _rock_start() -> void:
	hw.thrust = 0.0
	e.aim_scale = 1.0
	e.body.transform = Transform3D.IDENTITY
	var at: Vector3 = hw.piece_position(&"control")
	if Fx.enabled:
		Fx._emit(&"sparks", at, Vector3.DOWN, Color(0.7, 0.85, 1.0), 18, 1.4)
		Fx._emit(&"smoke", at, Vector3.UP, Color(0.2, 0.2, 0.2, 0.6), 6, 0.6)
	Sfx.play_at(&"jet_short", at, 3.0, 0.08)
	Sfx.play_at(&"jet_sputter", at, 0.0, 0.1)
	if flying():
		phase = Phase.KNOCKED
		_t = 0.0
		var v: Vector3 = Vector3(vel.x * 0.4, minf(vel.y, 0.0) - 1.0, vel.z * 0.4)
		e.launch(v, _last_hitter, 0.3, 20.0, 60.0, 1.6)
		# The fall does the rest.
		e._launch_land_crunch = cfg.rock_crunch_speed
		e._launch_land_per_mps = cfg.rock_land_per_mps
		e.vocal(&"enemy_pain", 2.0, 0.08)
	else:
		_to_ground()


## An engine: the other one runs away with him. Up and back over his own head,
## round, and then straight down at the ground with everything it has.
func _loop_start(side: float) -> void:
	phase = Phase.LOOP
	_t = 0.0
	_loop_side = side
	_loop_theta = PI * 0.5
	_loop_yaw = e.rotation.y
	_loop_speed = cfg.loop_speed
	hw.kill_flame(0 if side > 0.0 else 1)
	hw.thrust = 1.5
	e.aim_scale = 1.0
	e._release_token()
	e.body.set_stance(&"jet_hover")
	Sfx.play_at(&"jet_spinout", e.body.chest_position(), 4.0, 0.05)
	if Sfx.claim_death_voice():
		e.vocal(&"death_scream", 0.0)
	e.suppression = 1.0


const LOOP_END: float = PI * 0.5 + TAU + PI + 0.5


func _loop(delta: float) -> void:
	_t += delta
	if _loop_theta < LOOP_END:
		_loop_theta = minf(_loop_theta + _loop_speed / cfg.loop_radius * delta, LOOP_END)
	else:
		# The dive: the runaway engine at full, nose down.
		_loop_speed = move_toward(_loop_speed, cfg.crash_speed, 22.0 * delta)
	e.face(_loop_yaw)
	# Flight along his own pitch: theta 0 is forward, PI/2 straight up.
	var local: Vector3 = Vector3(0.0, sin(_loop_theta), cos(_loop_theta))
	vel = e.global_basis * local * _loop_speed
	_move()
	hw.thrust = 1.4 + 0.2 * sin(_t * 41.0)
	# Head first along the flight, rolling on the dead engine's side.
	var b: Basis = Basis(Vector3.RIGHT, PI * 0.5 - _loop_theta) * Basis(Vector3.UP, _loop_side * _t * 3.0)
	var pivot: Vector3 = Vector3.UP * 1.1
	e.body.transform = Transform3D(b, pivot - b * pivot)
	_spin_fx -= delta
	if _spin_fx <= 0.0 and Fx.enabled:
		_spin_fx = 0.06
		Fx._emit(&"smoke", hw.piece_position(&"engine_l" if _loop_side > 0.0 else &"engine_r"), -vel.normalized(),
				Color(0.1, 0.09, 0.08, 0.75), 5, 0.8)
	if _t > 0.3 and (e.get_slide_collision_count() > 0 or _t > 8.0):
		_crash()


## Driven into the ground (or a wall): it breaks him, and what's left of the fuel goes.
func _crash() -> void:
	phase = Phase.DEAD
	crashes += 1
	var at: Vector3 = e.body.chest_position()
	var n: Vector3 = Vector3.UP
	if e.get_slide_collision_count() > 0:
		n = e.get_slide_collision(0).get_normal()
	hw.thrust = 0.0
	hw.disable_hitboxes()
	e.body.transform = Transform3D.IDENTITY
	var world: Node3D = e.get_parent() as Node3D
	if world == null:
		world = e
	Sfx.play_at(&"impact_concrete", at, 4.0, 0.08)
	Sfx.play_at(&"impact_flesh", at, 4.0, 0.1)
	Gore.spray(at, n, 1.5, 12)
	Gore.splat(at - n * 0.3 + n * 0.02, n, 0.9)
	Fx.debris(at, n * 4.0, Color(0.35, 0.33, 0.3), 0.05, 10, 2.0)
	Explosion.detonate(world, at, cfg.blast_radius * cfg.crash_blast_scale, cfg.blast_damage * cfg.crash_blast_scale,
			_last_hitter, cfg.blast_weapon, cfg.blast_player_scale, true)
	if e.alive:
		if Gore.is_maximum() and _loop_speed >= cfg.crash_speed * 0.7:
			e.burst(n * 3.0 + Vector3.UP * 2.0, _last_hit)
		else:
			e.velocity = vel * 0.3
			e.health = 0.0
			e.die(_last_hit, &"head", &"impact")
			if _last_hit:
				EventBus.target_hit.emit(&"kill", _last_hit)


func _pack_worn() -> bool:
	for k: StringName in pack:
		var full: float = cfg.control_health if k == &"control" else (cfg.tank_health if k == &"tank" else cfg.engine_health)
		if pack[k] < full * 0.45:
			return true
	return false


# ------------------------------------------------------------------ the flying dropkick

func _kick_ready(p: CharacterBody3D) -> bool:
	if not Enemy.target_alive(p) or not e.sees_player or e.state != Enemy.State.COMBAT or e.passive:
		return false
	var player := p as Player
	if player and player.clinch and (player.clinch.is_holding() or player.clinch.phase == PlayerClinch.Phase.STRUGGLE):
		return false
	var d: float = e.body.chest_position().distance_to(p.global_position + Vector3.UP)
	if d < cfg.kick_range.x or d > cfg.kick_range.y:
		return false
	return _ray(e.body.chest_position(), p.global_position + Vector3.UP).is_empty()


func _windup_start() -> void:
	phase = Phase.WINDUP
	_t = 0.0
	kicks += 1
	e._release_token()
	e.body.set_stance(&"jet_kick")
	Sfx.play_at(&"jet_ignite", e.body.chest_position(), 4.0, 0.05)
	e.speak(&"advance")


func _windup(delta: float) -> void:
	_t += delta
	vel = vel.move_toward(Vector3(0.0, 0.6, 0.0), 14.0 * delta)
	_move()
	_face_player(delta * 2.0)
	hw.thrust = 1.2 + 0.3 * _t / maxf(cfg.kick_windup, 0.05)
	e.body.set_aim(0.0, 0.0, 0.0)
	_pitch_body(0.25, delta)
	if _t >= cfg.kick_windup:
		var p := e.combat_target()
		if not Enemy.target_alive(p):
			_kick_end()
			return
		phase = Phase.KICK
		_t = 0.0
		_kick_dir = (p.global_position + Vector3.UP * 1.0 - _boots()).normalized()
		Sfx.play_at(&"jet_ignite", e.body.chest_position(), 5.0, 0.05)


func _kick(delta: float) -> void:
	_t += delta
	var p := e.combat_target()
	if not Enemy.target_alive(p):
		_kick_end()
		return
	var target: Vector3 = p.global_position + Vector3.UP * 1.0
	var want: Vector3 = (target - _boots()).normalized()
	# He can only turn so fast: a sidestep at the right moment and he's past.
	var ang: float = _kick_dir.angle_to(want)
	var step: float = deg_to_rad(cfg.kick_track_deg) * delta
	if ang > 0.0001:
		_kick_dir = _kick_dir.slerp(want, minf(step / ang, 1.0)).normalized()
	vel = _kick_dir * cfg.kick_speed
	_move()
	var flat: Vector3 = _flat(_kick_dir)
	if flat.length() > 0.1:
		e.face(atan2(flat.x, flat.z))
	_pitch_body(clampf(asin(clampf(-_kick_dir.y, -1.0, 1.0)), -0.3, 1.0) + 0.15, delta * 3.0)
	hw.thrust = 1.5
	e.body.set_aim(0.0, 0.0, 0.0)
	var boots: Vector3 = _boots()
	if boots.distance_to(target) <= cfg.kick_reach or e.body.chest_position().distance_to(target) <= cfg.kick_reach * 0.8:
		_kick_hit(p)
		return
	var past: bool = (target - boots).dot(_kick_dir) < -0.5
	if _t > cfg.kick_time or past or (_t > 0.2 and e.get_slide_collision_count() > 0):
		_kick_end()


func _kick_hit(p: CharacterBody3D) -> void:
	kick_hits += 1
	var flat: Vector3 = _flat(_kick_dir).normalized()
	if flat.length_squared() < 0.01:
		flat = _flat(p.global_position - e.global_position).normalized()
	if p is HunterKiller:
		Enemy.hit_hunter(p as HunterKiller, e, cfg.kick_damage, flat)
		Sfx.play_at(&"impact_steel", p.global_position + Vector3.UP)
	else:
		_kick_player(p as Player, flat)
	# He rebounds off the boots, back up into the air.
	vel = -flat * 6.0 + Vector3.UP * 4.0
	_kick_end()


func _kick_player(p: Player, flat: Vector3) -> void:
	# A stronger frame takes it better; the armour is in on_melee_hit.
	var strength: float = p.body.usable_strength() if p.body else 1.0
	var f: float = clampf(cfg.kick_strength_ref / maxf(strength, 0.2), 0.55, 1.5)
	var dmg: float = p.on_melee_hit(e, cfg.kick_damage * f, flat, 0.0)
	var at: Vector3 = p.global_position + Vector3.UP * 1.1
	Sfx.play_at(&"jet_kick_hit", at, 6.0, 0.06)
	p.add_shake(1.3)
	for pad: int in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, 0.8, 1.0, 0.4)
	if dmg > 0.0 and not p.dead and (not p.clinch or p.clinch.phase != PlayerClinch.Phase.STRUGGLE):
		# Kicked off his feet into the air stance: a slow beat, a chance to shoot back.
		var side: Vector3 = flat.cross(Vector3.UP)
		var roll: float = 1.0 if side.dot(p.global_basis.x) >= 0.0 else -1.0
		var v: Vector3 = flat * cfg.kick_push * clampf(f, 0.7, 1.3) + Vector3.UP * cfg.kick_up
		p.enter_dive_stance(&"jet_kick", roll, v, cfg.kick_beat, cfg.kick_air)


func _kick_end() -> void:
	_kick_wait = _rng.randf_range(cfg.kick_every.x, cfg.kick_every.y)
	phase = Phase.LIFT
	_t = 0.0
	e.body.set_stance(air_stance())


## Where his boots are (between the feet).
func _boots() -> Vector3:
	return (e.body.bone_position(&"foot.L") + e.body.bone_position(&"foot.R")) * 0.5


## Leans the whole body forward by `pitch` (rad) about his hips.
func _pitch_body(pitch: float, delta: float) -> void:
	var b: Basis = Basis(Vector3.RIGHT, pitch)
	var cur: Basis = e.body.transform.basis
	b = cur.slerp(b, clampf(delta * 6.0, 0.0, 1.0)).orthonormalized()
	var pivot: Vector3 = Vector3.UP * 1.0
	e.body.transform = Transform3D(b, pivot - b * pivot)


func on_death() -> void:
	if phase != Phase.DEAD:
		phase = Phase.DEAD
	hw.thrust = 0.0
	hw.disable_hitboxes()
	hw.drop_left_gun()
	e.aim_scale = 1.0


# ------------------------------------------------------------------ helpers

func _can_fly() -> bool:
	if pack_dead or e.arm_lost or e.held or e.clinched or e.engulfed or e.melee_embedded or e.launched:
		return false
	return e.state == Enemy.State.COMBAT or e.state == Enemy.State.ALERT or e.state == Enemy.State.FLEE or e.state == Enemy.State.IDLE


func _aim_and_fire(p: CharacterBody3D, delta: float) -> void:
	e._reloading = maxf(0.0, e._reloading - delta)
	e._shot_timer -= delta
	if p == null:
		e.body.set_aim(0.0, 0.0, 0.0)
		return
	_face_player(delta)
	var look: Vector3 = Enemy.aim_point(p, 0.3) if e.sees_player else (
			e.last_known + Vector3.UP * 1.3 if e.last_known != Vector3.INF else p.global_position)
	var to: Vector3 = look - e.body.chest_position()
	var rel: float = wrapf(atan2(to.x, to.z) - e.rotation.y, -PI, PI)
	var pitch: float = atan2(to.y, Vector2(to.x, to.z).length())
	e.body.set_aim(rel, pitch, 1.0)
	if e.state != Enemy.State.COMBAT or e.passive or not e.has_gun or phase == Phase.LIFT or phase == Phase.DESCEND:
		return
	if absf(rel) > 0.6:
		return
	if cfg.akimbo:
		_akimbo_fire(p)
	else:
		var before: int = e.ammo
		e._try_fire(p, delta)
		if e.ammo < before:
			shots += 1


## Two switched Glocks, right then left: no waiting for a fire token.
func _akimbo_fire(p: CharacterBody3D) -> void:
	if e._reloading > 0.0 or not e.sees_player or e._seen_for < e.config.reaction_time:
		return
	if Enemy.hold_fire(p):
		return
	if e.ammo <= 0:
		e._reloading = e.config.reload_time
		e.ammo = e.config.magazine
		e._burst_left = 0
		Sfx.play_at(&"enemy_reload", e.body.chest_position(), -4.0)
		return
	if e._shot_timer > 0.0:
		return
	if e._burst_left <= 0:
		e._burst_left = _rng.randi_range(e.config.burst_min, e.config.burst_max)
	var right: bool = _gun_turn % 2 == 0 or hw.left_gun == null
	_gun_turn += 1
	var m: Transform3D = e.body.muzzle_transform() if right else hw.left_muzzle_transform()
	var target: Vector3 = Enemy.aim_point(p, _rng.randf_range(0.15, 0.7))
	e._fire_from(m, target, e._aim_error(p), _gun_turn % 2 == 1)
	shots += 1
	e._burst_left -= 1
	e._shot_timer = e.config.fire_interval
	if e._burst_left <= 0:
		e._shot_timer = e.config.burst_pause * _rng.randf_range(0.7, 1.3) * (1.0 + e.suppression * 0.5)


func _face_player(delta: float) -> void:
	var p := e.combat_target()
	if p == null:
		return
	var to: Vector3 = p.global_position - e.global_position
	if Vector2(to.x, to.z).length() > 0.3:
		e._turn_toward(atan2(to.x, to.z), delta)


## Leaning into the way he's flying (the pivot at his hips).
func _bank(delta: float) -> void:
	var local: Vector3 = e.global_basis.inverse() * Vector3(vel.x, 0.0, vel.z)
	var k: float = deg_to_rad(cfg.bank_deg) / maxf(cfg.max_speed, 0.1)
	var pitch: float = clampf(local.z * k, -0.6, 0.6)
	var roll: float = clampf(-local.x * k, -0.6, 0.6)
	var b: Basis = Basis.from_euler(Vector3(pitch, 0.0, roll))
	var cur: Basis = e.body.transform.basis
	b = cur.slerp(b, clampf(delta * 4.0, 0.0, 1.0)).orthonormalized()
	var pivot: Vector3 = Vector3.UP * 1.0
	e.body.transform = Transform3D(b, pivot - b * pivot)


func _move() -> void:
	e.velocity = vel
	e.move_and_slide()
	vel = e.velocity
	e.body.set_motion(Vector3.ZERO)


func _shockwave(at: Vector3) -> void:
	if Fx.enabled:
		Fx.explosion_fx().shockwave(at + Vector3.UP * 0.05, Vector3.UP, cfg.land_radius)
		Fx.debris(at + Vector3.UP * 0.1, Vector3.UP * 4.0, Color(0.35, 0.33, 0.3), 0.05, 12, 2.0)
	var p: Player = _player()
	if p and not p.dead and not p.piloting:
		var d: float = _flat(p.global_position - at).length()
		var shake: float = clampf(1.4 - d / (cfg.land_radius * 3.0), 0.2, 1.4)
		p.add_shake(shake)
		for pad: int in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, clampf(0.6 * shake, 0.0, 1.0), clampf(shake, 0.0, 1.0), 0.35)
		if d <= cfg.land_radius and absf(p.global_position.y - at.y) < 1.2:
			var f: float = clampf(d / cfg.land_radius, 0.0, 1.0)
			var out: Vector3 = _flat(p.global_position - at).normalized()
			if out.length_squared() < 0.01:
				out = _flat(e.global_basis.z).normalized()
			p.on_melee_hit(e, lerpf(cfg.land_near_damage, cfg.land_far_damage, f), out, cfg.land_push * (1.0 - f * 0.6))
			p.velocity.y = maxf(p.velocity.y, cfg.land_lift * (1.0 - f * 0.5))
	for node: Node in e.get_tree().get_nodes_in_group(&"hacked_hunters"):
		var bot := node as HunterKiller
		var offset := bot.global_position - at
		var d := _flat(offset).length()
		if d <= cfg.land_radius and absf(offset.y) < 1.2:
			var damage := lerpf(cfg.land_near_damage, cfg.land_far_damage, d / cfg.land_radius)
			Enemy.hit_hunter(bot, e, damage, offset.normalized())
	for node: Node in e.get_tree().get_nodes_in_group(&"enemies"):
		var o: Enemy = node as Enemy
		if o == null or o == e or not o.alive or o.boss:
			continue
		var od: float = _flat(o.global_position - at).length()
		if od < cfg.land_radius * 0.7 and absf(o.global_position.y - at.y) < 1.2:
			var k: float = 1.0 - od / (cfg.land_radius * 0.7)
			o.launch(_flat(o.global_position - at).normalized() * cfg.land_push * k * 0.6 + Vector3.UP * 2.5 * k, e, 0.1, 20.0, 50.0, 0.6)


func _show_left_gun() -> void:
	if hw and hw.left_gun:
		hw.left_gun.visible = phase != Phase.GROUND


func _player() -> Player:
	if e.squad:
		return e.squad.player()
	return e.get_tree().get_first_node_in_group(&"player") as Player


func _height() -> float:
	return e.global_position.y - _ground_below(e.global_position)


func _ground_below(pos: Vector3) -> float:
	var r: Dictionary = _ray(pos + Vector3.UP * 0.6, pos + Vector3.DOWN * 60.0)
	if r.is_empty():
		return pos.y - hover_height
	var hp: Vector3 = r["position"]
	return hp.y


func _ceiling_above(pos: Vector3) -> float:
	var r: Dictionary = _ray(pos + Vector3.UP * 1.0, pos + Vector3.UP * 40.0)
	if r.is_empty():
		return INF
	var hp: Vector3 = r["position"]
	return hp.y


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, GROUND_MASK)
	return e.get_world_3d().direct_space_state.intersect_ray(q)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
