class_name MgTeam
extends RefCounted
## Shared coordinator for a two-person MG42 heavy-weapons crew (docs/design.md §8.8f):
## - Gunner carries the bare MG42; Loader carries the Patronenkasten ammo crate.
## - Neither fires while CARRYING, DEPLOYING, PACKING, or RETRIEVING_AMMO.
## - Once set down on the tripod (DEPLOYED), both become stationary targets while
##   the Gunner rips sustained 7.62×51mm bursts across an open ±55° sector and
##   keeps suppressing cover after the operative ducks.
## - Flanking outside the firing arc forces them to pack up and reposition.
## - Killing the Loader before setup denies immediate ammo (Gunner must retrieve
##   the dropped crate for a slow solo setup); killing the Loader after setup
##   triples reload time; killing the Gunner after setup leaves the MG42 mounted
##   on the tripod for the surviving Loader to scramble onto and man solo.

enum Phase { CARRYING, DEPLOYING, DEPLOYED, PACKING, RETRIEVING_AMMO }

const DEFAULT_MG_SCENE: String = "res://assets/weapons/enemy/mg42.gltf"
const DEFAULT_GUNNER_CFG: String = "res://data/enemies/mg42_gunner.tres"
const DEFAULT_LOADER_CFG: String = "res://data/enemies/mg42_loader.tres"
## Left-side feed opening in Godot gun space (+X fwd, +Y up, -Z left).
const GUN_FEED_LOCAL: Vector3 = Vector3(0.12, 0.068, -0.028)
## Forward receiver / barrel-jacket tripod pintle mount in Godot gun space.
const GUN_MOUNT_LOCAL: Vector3 = Vector3(0.34, 0.015, 0.0)

var gunner: Enemy
var loader: Enemy
var emplacement: MgEmplacement
var phase: Phase = Phase.CARRYING

## Where the Gunner kneels and the center yaw of the ±arc firing sector.
var deploy_pos: Vector3 = Vector3.INF
var deploy_yaw: float = 0.0
var aim_yaw: float = 0.0
var aim_pitch: float = 0.0

## True once the ammo crate is planted at the emplacement (or salvaged solo).
var has_ammo_at_gun: bool = false
var dropped_ammo_pos: Vector3 = Vector3.INF
var dropped_ammo_body: RigidBody3D

## Takeover when Gunner dies while DEPLOYED and Loader is still alive.
var takeover_pending: bool = false
var takeover_timer: float = 0.0

## Phase timers & firing state.
var setup_t: float = 0.0
var setup_len: float = 1.65
var setup_stage: int = 0
var pack_t: float = 0.0
var salvage_t: float = 0.0
var acquire_t: float = 0.0
var flanked_for: float = 0.0
var unseen_deployed_for: float = 0.0
var suppress_left: float = 0.0
var burst_left: int = 0
var shot_timer: float = 0.0
var reloading: float = 0.0
var rounds_in_engagement: int = 0
var burst_firing: bool = false
var _reload_stage: int = 0
var _wait_loader_t: float = 0.0
var _cover_seek: Vector3 = Vector3.INF
var _cover_seek_t: float = 0.0
var _cornered_t: float = 0.0
var _last_tick_frame: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Telemetry counters for tests & capture demos.
var deployments: int = 0
var rounds_fired: int = 0
var takeovers: int = 0
var packs: int = 0


func _init() -> void:
	_rng.randomize()


## Links an already-spawned Gunner and Loader into one shared MG42 crew.
static func link(g: Enemy, l: Enemy) -> MgTeam:
	var team: MgTeam = MgTeam.new()
	team.gunner = g
	team.loader = l
	if g and g.mg:
		g.mg.team = team
		g.mg.is_gunner_role = true
	if l and l.mg:
		l.mg.team = team
		l.mg.is_gunner_role = false
	return team


## Finds a wall-free partner spawn offset beside `at` (fits inside hotel lifts too).
static func partner_offset(space: PhysicsDirectSpaceState3D, at: Vector3, yaw: float, sep: float = 0.62) -> Vector3:
	var left: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var back: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var tries: Array[Vector3] = [
		left * sep,
		-left * sep,
		(left * 0.7 + back * 0.7) * sep,
		(-left * 0.7 + back * 0.7) * sep,
		back * sep,
	]
	for off: Vector3 in tries:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				at + Vector3.UP * 0.9, at + off + Vector3.UP * 0.9, Ballistics.LAYER_WORLD)
		if space.intersect_ray(q).is_empty():
			return at + off
	return at + back * 0.35


func cfg() -> EnemyConfig:
	if gunner and is_instance_valid(gunner):
		return gunner.config
	if loader and is_instance_valid(loader):
		return loader.config
	return null


func gunner_alive() -> bool:
	return gunner != null and is_instance_valid(gunner) and gunner.alive and _can_fight(gunner)


func loader_alive() -> bool:
	return loader != null and is_instance_valid(loader) and loader.alive and _can_fight(loader)


func has_active_loader() -> bool:
	if not loader_alive():
		return false
	if phase == Phase.DEPLOYED and deploy_pos != Vector3.INF:
		return _flat(loader.global_position - feed_station()).length() < 2.2
	return true


func is_gun_on_emplacement(e: Enemy) -> bool:
	return e == gunner and emplacement != null and is_instance_valid(emplacement) \
			and (phase == Phase.DEPLOYING or phase == Phase.DEPLOYED or phase == Phase.PACKING)


func is_stationary(e: Enemy) -> bool:
	if e == gunner:
		return phase == Phase.DEPLOYING or phase == Phase.DEPLOYED or phase == Phase.PACKING
	if e == loader:
		if takeover_pending:
			return false
		if phase == Phase.DEPLOYED or phase == Phase.PACKING:
			return _flat(loader.global_position - feed_station()).length() < 0.75
		if phase == Phase.DEPLOYING:
			return _flat(loader.global_position - feed_station()).length() < 0.65
	return false


func is_deployed() -> bool:
	return phase == Phase.DEPLOYED and gunner_alive() and emplacement != null and is_instance_valid(emplacement)


func is_firing() -> bool:
	return is_deployed() and burst_firing


## Direct local velocity for short precision crew steps (taking over the empty
## tripod or stepping into the left-flank feed station) where navmesh arrival
## thresholds (~0.9 m) would otherwise stop the man short.
func want_velocity_for(e: Enemy, move_speed: float) -> Vector3:
	if is_stationary(e):
		return Vector3.ZERO
	if e == loader and takeover_pending:
		if takeover_timer > 0.0 or deploy_pos == Vector3.INF:
			return Vector3.ZERO
		var to_gun: Vector3 = _flat(deploy_pos - loader.global_position)
		if to_gun.length() <= 0.45:
			return Vector3.ZERO
		return to_gun.normalized() * move_speed
	if e == loader and (phase == Phase.DEPLOYING or phase == Phase.DEPLOYED) and deploy_pos != Vector3.INF:
		var st: Vector3 = feed_station()
		var to_st: Vector3 = _flat(st - loader.global_position)
		if to_st.length() > 0.45 and to_st.length() < 3.0:
			return to_st.normalized() * move_speed
	if e == gunner and phase == Phase.RETRIEVING_AMMO and dropped_ammo_pos != Vector3.INF:
		var to_box: Vector3 = _flat(dropped_ammo_pos - gunner.global_position)
		if to_box.length() <= 1.25:
			return Vector3.ZERO
		if to_box.length() < 3.0:
			return to_box.normalized() * move_speed
	return Vector3.INF


## Left-flank kneeling spot beside the open Patronenkasten ammo crate.
func feed_station() -> Vector3:
	if deploy_pos == Vector3.INF:
		return gunner.global_position if gunner_alive() else Vector3.ZERO
	var fwd: Vector3 = Vector3(sin(deploy_yaw), 0.0, cos(deploy_yaw))
	var left: Vector3 = Vector3(cos(deploy_yaw), 0.0, -sin(deploy_yaw))
	var want: Vector3 = deploy_pos + left * 0.96 + fwd * 0.44
	var ref: Enemy = gunner if gunner_alive() else loader
	if ref and ref.is_inside_tree():
		var space: PhysicsDirectSpaceState3D = ref.get_world_3d().direct_space_state
		var from: Vector3 = deploy_pos + Vector3.UP * 0.85
		var to: Vector3 = want + Vector3.UP * 0.85
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Ballistics.LAYER_WORLD))
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var back_d: Vector3 = (from - to).normalized()
			want = Vector3(hp.x, deploy_pos.y, hp.z) + Vector3(back_d.x, 0.0, back_d.z) * 0.35
	return want


# ------------------------------------------------------------------ shared tick

## Advances shared crew timers, emplacement visuals, and Loader takeover once per physics tick.
func tick(delta: float) -> void:
	var frame: int = Engine.get_physics_frames()
	if frame == _last_tick_frame:
		return
	_last_tick_frame = frame
	# Handle Gunner-down -> Loader takeover onto the abandoned tripod.
	if takeover_pending:
		_tick_takeover(delta)
	# Update emplacement tripod unfolding, pintle height, and live brass feed belt.
	if emplacement != null and is_instance_valid(emplacement):
		if gunner_alive() and (phase == Phase.DEPLOYING or phase == Phase.DEPLOYED or phase == Phase.PACKING):
			var frac: float = 1.0
			if phase == Phase.DEPLOYING:
				frac = clampf(setup_t / maxf(setup_len * 0.48, 0.1), 0.08, 1.0)
			elif phase == Phase.PACKING:
				var plen: float = cfg().mg_pack_time if cfg() else 1.1
				frac = clampf(1.0 - pack_t / maxf(plen, 0.1), 0.08, 1.0)
			var mount_world: Vector3 = _gun_mount_world()
			# Seat the tripod directly beneath the MG42's barrel jacket while crouching down, then lock it to the floor.
			if phase == Phase.DEPLOYING and setup_t < setup_len * 0.42 and mount_world != Vector3.ZERO:
				var seated: Vector3 = _ground_at(gunner, Vector3(mount_world.x, deploy_pos.y, mount_world.z))
				emplacement.global_position = emplacement.global_position.lerp(seated, clampf(delta * 10.0, 0.0, 1.0))
			var feed_world: Vector3 = _gun_feed_world()
			var fwd_world: Vector3 = gunner.body.muzzle_direction() if gunner.body else Vector3(sin(aim_yaw), 0.0, cos(aim_yaw))
			var gun_y: float = mount_world.y if mount_world != Vector3.ZERO else gunner.global_position.y + 1.06
			emplacement.update_visuals(delta, frac, feed_world, fwd_world, gun_y, burst_firing)
		elif emplacement.abandoned:
			pass


# ------------------------------------------------------------------ Gunner decisions & actions

func decide_gunner() -> void:
	if not gunner_alive():
		return
	var p: Player = _player()
	if p == null or gunner.passive:
		return
	var c: EnemyConfig = gunner.config
	match phase:
		Phase.DEPLOYING, Phase.DEPLOYED, Phase.PACKING:
			gunner._stop()
			return
		Phase.RETRIEVING_AMMO:
			if has_ammo_at_gun:
				phase = Phase.CARRYING
			elif dropped_ammo_pos != Vector3.INF:
				if dropped_ammo_body and is_instance_valid(dropped_ammo_body):
					dropped_ammo_pos = dropped_ammo_body.global_position
				if _flat(gunner.global_position - dropped_ammo_pos).length() <= 1.25:
					gunner.tactic = Enemy.Tactic.HIDE
					gunner._stop()
				else:
					gunner.tactic = Enemy.Tactic.MOVE
					gunner._go(dropped_ammo_pos)
				return
			else:
				gunner._enter(Enemy.State.FLEE)
				return
		Phase.CARRYING:
			pass
	# CARRYING: advance to an open-lane firing position where we can set down.
	var can_ammo: bool = loader_alive() or has_ammo_at_gun
	if not can_ammo:
		if dropped_ammo_pos != Vector3.INF:
			phase = Phase.RETRIEVING_AMMO
			salvage_t = 0.0
			gunner._go(dropped_ammo_pos)
			return
		# Solo without any ammo crate anywhere: cannot fire.
		if gunner.sees_player:
			gunner._enter(Enemy.State.FLEE)
		return
	var to_p: Vector3 = _flat(p.global_position - gunner.global_position)
	var dist: float = to_p.length()
	var has_los: bool = gunner.state == Enemy.State.COMBAT and gunner.sees_player and _has_crouch_los(gunner.global_position, p)
	# If the Loader is trailing behind while we have a good spot, pause briefly so he catches up.
	var loader_close: bool = has_ammo_at_gun or (loader_alive() and _flat(loader.global_position - gunner.global_position).length() <= 4.8)
	if has_los and dist >= c.mg_min_setup_range and dist <= c.mg_max_setup_range:
		_cornered_t = 0.0
		if not loader_close and _wait_loader_t < 2.2:
			_wait_loader_t += 0.45
			gunner.tactic = Enemy.Tactic.HOLD
			gunner._stop()
			return
		# Opportunistically step to a very close cover point (<= 4.5 m) if it keeps crouched LOS.
		if _cover_seek == Vector3.INF and _cover_seek_t <= 0.0 and gunner.squad:
			var near_c: Vector3 = _find_nearby_lane_cover(p)
			if near_c != Vector3.INF and _flat(near_c - gunner.global_position).length() > 1.0:
				_cover_seek = near_c
				_cover_seek_t = 1.8
		if _cover_seek != Vector3.INF and _cover_seek_t > 0.0:
			if _flat(gunner.global_position - _cover_seek).length() > 0.9:
				_cover_seek_t -= 0.45
				gunner.tactic = Enemy.Tactic.MOVE
				gunner._go(_cover_seek)
				return
			_cover_seek = Vector3.INF
		if loader_close:
			_begin_deploy(gunner.global_position, atan2(to_p.x, to_p.z))
			return
	elif has_los and dist < c.mg_min_setup_range:
		# Too close to set up cleanly: back off to open a lane; if cornered past 2 s, drop defensively.
		_cornered_t += 0.45
		if _cornered_t >= 2.0 and dist >= 5.2 and loader_close:
			_begin_deploy(gunner.global_position, atan2(to_p.x, to_p.z))
			return
		var away: Vector3 = (-to_p / maxf(dist, 0.05))
		var want_back: Vector3 = gunner.global_position + away * (c.mg_min_setup_range - dist + 4.5)
		gunner.tactic = Enemy.Tactic.MOVE
		gunner._go(_nav_point(gunner, want_back))
		return
	# Not in a clear lane yet: hunt toward the operative (or latest squad intel).
	_wait_loader_t = 0.0
	_cover_seek = Vector3.INF
	var goal: Vector3 = p.global_position if gunner.sees_player else gunner.last_known
	if goal == Vector3.INF and gunner.squad and gunner.squad.intel != Vector3.INF:
		goal = gunner.squad.intel
	if goal == Vector3.INF:
		goal = p.global_position
	if gunner._hunting() and not gunner.sees_player and _flat(gunner.global_position - goal).length() < 2.5:
		goal = gunner.squad.search_point(gunner)
		gunner.last_known = goal
	gunner.tactic = Enemy.Tactic.ADVANCE
	gunner._go(goal)


func act_gunner(delta: float) -> void:
	if not gunner_alive():
		return
	var p: Player = _player()
	match phase:
		Phase.CARRYING:
			burst_firing = false
			var moving: bool = gunner._move_target != Vector3.INF and _flat(gunner._move_target - gunner.global_position).length() > 0.7
			gunner.body.set_stance(&"run" if moving and not gunner.limping else &"loco")
			if p and gunner.sees_player:
				var to: Vector3 = _target_point(p) - gunner.body.chest_position()
				var wy: float = atan2(to.x, to.z)
				if not moving:
					gunner._turn_toward(wy, delta)
				gunner.body.set_aim(wrapf(wy - gunner._yaw, -PI, PI), atan2(to.y, Vector2(to.x, to.z).length()), 0.35)
			else:
				gunner.body.set_aim(0.0, 0.0, 0.0)
			return
		Phase.RETRIEVING_AMMO:
			burst_firing = false
			if dropped_ammo_body and is_instance_valid(dropped_ammo_body):
				dropped_ammo_pos = dropped_ammo_body.global_position
			if dropped_ammo_pos != Vector3.INF and _flat(gunner.global_position - dropped_ammo_pos).length() <= 1.25:
				gunner._stop()
				gunner.body.set_stance(&"cover")
				gunner.body.set_aim(0.0, 0.0, 0.0)
				salvage_t += delta
				if salvage_t >= 0.75:
					_salvage_dropped_ammo()
			else:
				salvage_t = 0.0
				gunner.body.set_stance(&"run" if not gunner.limping else &"loco")
				gunner.body.set_aim(0.0, 0.0, 0.0)
			return
		Phase.DEPLOYING:
			_act_deploying(delta)
			return
		Phase.DEPLOYED:
			_act_deployed(p, delta)
			return
		Phase.PACKING:
			_act_packing(delta)
			return


# ------------------------------------------------------------------ Loader decisions & actions

func decide_loader() -> void:
	if not loader_alive() or loader.passive:
		return
	if takeover_pending:
		if takeover_timer <= 0.0 and deploy_pos != Vector3.INF:
			loader.tactic = Enemy.Tactic.ADVANCE
			loader._go(deploy_pos)
		else:
			loader._stop()
		return
	if not gunner_alive():
		# No gunner and no takeover: unarmed ammo bearer panics.
		loader._enter(Enemy.State.FLEE)
		return
	match phase:
		Phase.CARRYING, Phase.RETRIEVING_AMMO:
			var fwd: Vector3 = Vector3(sin(gunner._yaw), 0.0, cos(gunner._yaw))
			var left: Vector3 = Vector3(cos(gunner._yaw), 0.0, -sin(gunner._yaw))
			var follow: Vector3 = gunner.global_position + left * 1.05 - fwd * 0.85
			if _flat(loader.global_position - follow).length() > 0.9:
				loader.tactic = Enemy.Tactic.MOVE
				loader._go(_nav_point(loader, follow))
			else:
				loader.tactic = Enemy.Tactic.HOLD
				loader._stop()
		Phase.DEPLOYING, Phase.DEPLOYED:
			var st: Vector3 = feed_station()
			if _flat(loader.global_position - st).length() > 0.85:
				loader.tactic = Enemy.Tactic.MOVE
				loader._go(st)
			else:
				loader.tactic = Enemy.Tactic.HIDE
				loader._stop()
		Phase.PACKING:
			loader.tactic = Enemy.Tactic.HIDE
			loader._stop()


func act_loader(delta: float) -> void:
	if not loader_alive():
		return
	var p: Player = _player()
	if takeover_pending:
		var moving: bool = takeover_timer <= 0.0 and loader._move_target != Vector3.INF
		loader.body.set_stance(&"run" if moving and not loader.limping else &"cover")
		loader.body.set_aim(0.0, 0.0, 0.0)
		return
	if phase == Phase.DEPLOYING or phase == Phase.DEPLOYED or phase == Phase.PACKING:
		var st: Vector3 = feed_station()
		var d: float = _flat(loader.global_position - st).length()
		var near_gun: bool = deploy_pos != Vector3.INF and _flat(loader.global_position - deploy_pos).length() < 1.65 and loader.nav.is_navigation_finished()
		if d > 1.05 and not near_gun and phase != Phase.PACKING:
			loader.body.set_stance(&"run" if not loader.limping else &"loco")
			loader.body.set_aim(0.0, 0.0, 0.0)
			return
		# Arrived at feed station beside the open ammo crate: kneel and feed the belt
		# once the Gunner finishes unfolding the tripod (45% of setup).
		loader._stop()
		loader.body.set_stance(&"cover")
		var ready_to_feed: bool = phase != Phase.DEPLOYING or setup_t >= setup_len * 0.45
		if ready_to_feed:
			if loader.body.gun and loader.body.gun.visible:
				loader.body.gun.visible = false
			if not has_ammo_at_gun:
				has_ammo_at_gun = true
				if emplacement and is_instance_valid(emplacement):
					emplacement.belt_connected = true
		# Face slightly inward toward the MG42 feed tray / downrange.
		loader._turn_toward(deploy_yaw - 0.55, delta)
		if p and loader.sees_player:
			var to: Vector3 = _target_point(p) - loader.body.chest_position()
			loader.body.set_aim(clampf(wrapf(atan2(to.x, to.z) - loader._yaw, -PI, PI), -0.9, 0.9),
					atan2(to.y, Vector2(to.x, to.z).length()), 0.5)
		else:
			loader.body.set_aim(0.0, 0.0, 0.0)
		return
	# CARRYING: keep the ammo crate visible and march alongside the Gunner.
	if loader.body.gun and not loader.body.gun.visible:
		loader.body.gun.visible = true
	var d_gun: float = _flat(loader.global_position - gunner.global_position).length() if gunner_alive() else 0.0
	var is_moving: bool = loader._move_target != Vector3.INF and _flat(loader._move_target - loader.global_position).length() > 0.65
	var fast: bool = is_moving and (d_gun > 2.2 or (gunner_alive() and gunner.velocity.length() > 2.2))
	loader.body.set_stance(&"run" if fast and not loader.limping else (&"loco" if is_moving else &"idle"))
	if not is_moving and gunner_alive():
		loader._turn_toward(gunner._yaw, delta)
	loader.body.set_aim(0.0, 0.0, 0.0)


# ------------------------------------------------------------------ deploy, fire, pack

func _begin_deploy(at: Vector3, yaw: float) -> void:
	phase = Phase.DEPLOYING
	gunner._callout(&"mg42_deploy", false, 0)
	deploy_pos = at
	deploy_yaw = yaw
	aim_yaw = yaw
	aim_pitch = 0.0
	setup_t = 0.0
	setup_stage = 0
	var c: EnemyConfig = gunner.config
	setup_len = c.mg_setup_time if loader_alive() else c.mg_solo_setup_time
	burst_firing = false
	burst_left = 0
	acquire_t = 0.0
	flanked_for = 0.0
	unseen_deployed_for = 0.0
	_cover_seek = Vector3.INF
	_wait_loader_t = 0.0
	gunner._stop()
	gunner.tactic = Enemy.Tactic.HOLD
	gunner.body.set_stance(&"crouch_aim")
	# Spawn the grounded tripod emplacement right under the MG42 barrel jacket.
	_spawn_emplacement()
	if emplacement:
		emplacement.belt_connected = has_ammo_at_gun
		emplacement.play_mech(&"mg42_reload_start", emplacement.global_position + Vector3.UP, 0.0, 0.06)
	# Send Loader straight to his left-flank feed station!
	if loader_alive():
		loader._go(feed_station())


func _spawn_emplacement() -> void:
	if emplacement != null and is_instance_valid(emplacement):
		emplacement.queue_free()
	var c: EnemyConfig = gunner.config
	var emp: MgEmplacement = MgEmplacement.new()
	emp.name = "MgEmplacement"
	var parent: Node = gunner.get_parent() if gunner.get_parent() else gunner.get_tree().root
	parent.add_child(emp)
	emp.setup(c.mg_tripod_scene, c.gun_scene)
	var fwd: Vector3 = Vector3(sin(deploy_yaw), 0.0, cos(deploy_yaw))
	var right: Vector3 = Vector3(-cos(deploy_yaw), 0.0, sin(deploy_yaw))
	var raw_pos: Vector3 = deploy_pos + fwd * 0.86 + right * 0.04
	emp.global_position = _ground_at(gunner, raw_pos)
	emp.rotation = Vector3(0.0, deploy_yaw, 0.0)
	emplacement = emp


func _act_deploying(delta: float) -> void:
	gunner._stop()
	gunner.body.set_stance(&"crouch_aim")
	gunner._turn_toward(deploy_yaw, delta)
	gunner.body.set_aim(0.0, 0.0, 0.6)
	burst_firing = false
	# If Loader died mid-setup before delivering the ammo box, fall back to retrieving it!
	if not has_ammo_at_gun and not loader_alive():
		_abort_deploy_for_ammo()
		return
	# Advance setup progress; wait near 60% if Loader is still sprinting the final metre with the crate.
	var limit: float = setup_len if has_ammo_at_gun else setup_len * 0.58
	setup_t = minf(setup_t + delta, limit)
	if setup_stage == 0 and has_ammo_at_gun and setup_t >= setup_len * 0.52:
		setup_stage = 1
		if emplacement and is_instance_valid(emplacement):
			emplacement.belt_connected = true
			emplacement.play_mech(&"mg42_mag_in", emplacement.global_position + Vector3.UP, 0.5, 0.05)
	if setup_stage <= 1 and has_ammo_at_gun and setup_t >= setup_len * 0.86:
		setup_stage = 2
		if emplacement and is_instance_valid(emplacement):
			emplacement.play_mech(&"mg42_slide_release", emplacement.global_position + Vector3.UP, 1.5, 0.04)
	if has_ammo_at_gun and setup_t >= setup_len:
		phase = Phase.DEPLOYED
		deployments += 1
		acquire_t = 0.0
		flanked_for = 0.0
		unseen_deployed_for = 0.0
		suppress_left = 0.0
		shot_timer = 0.0
		burst_left = 0
		if emplacement and is_instance_valid(emplacement):
			emplacement.belt_connected = true
		gunner._callout(&"mg42_deploy", false, _rng.randi_range(1, 2))


func _abort_deploy_for_ammo() -> void:
	if emplacement and is_instance_valid(emplacement):
		emplacement.queue_free()
		emplacement = null
	if dropped_ammo_pos != Vector3.INF:
		phase = Phase.RETRIEVING_AMMO
		salvage_t = 0.0
		gunner._go(dropped_ammo_pos)
	else:
		phase = Phase.CARRYING
		gunner._enter(Enemy.State.FLEE)


func _act_deployed(p: Player, delta: float) -> void:
	var c: EnemyConfig = gunner.config
	gunner._stop()
	gunner.body.set_stance(&"crouch_aim")
	if reloading > 0.0:
		reloading -= delta
		burst_firing = false
		if _reload_stage == 0 and reloading < (c.reload_time if has_active_loader() else c.mg_solo_reload_time) * 0.52:
			_reload_stage = 1
			if emplacement and is_instance_valid(emplacement):
				emplacement.play_mech(&"mg42_mag_in", emplacement.global_position + Vector3.UP, 0.0, 0.05)
		if reloading <= 0.0:
			gunner.ammo = c.magazine
			if emplacement and is_instance_valid(emplacement):
				emplacement.play_mech(&"mg42_slide_release", emplacement.global_position + Vector3.UP, 1.0, 0.04)
	shot_timer = maxf(0.0, shot_timer - delta)
	if p == null or p.dead:
		_stop_burst()
		gunner.body.set_aim(0.0, 0.0, 0.5)
		return
	var target_pos: Vector3 = Vector3.INF
	var direct: bool = false
	var decoy: bool = gunner.squad != null and gunner.squad.has_active_decoy()
	if decoy:
		direct = true
		unseen_deployed_for = 0.0
		target_pos = gunner.squad.decoy_pos + Vector3.UP * 0.45
	elif gunner.sees_player:
		direct = true
		unseen_deployed_for = 0.0
		suppress_left = c.mg_suppress_time
		target_pos = _target_point(p)
	else:
		unseen_deployed_for += delta
		suppress_left = maxf(0.0, suppress_left - delta)
		if suppress_left > 0.0 and gunner.last_known != Vector3.INF and rounds_in_engagement > 0:
			target_pos = gunner.last_known + Vector3.UP * 1.15
	# Check whether target lies inside the tripod's frontal ±mg_arc_half_deg firing arc.
	var in_arc: bool = false
	var target_yaw: float = aim_yaw
	var target_pitch: float = 0.0
	var ref_pos: Vector3 = p.global_position if gunner.sees_player else (gunner.last_known if gunner.last_known != Vector3.INF else p.global_position)
	if decoy:
		ref_pos = target_pos
	var to_ref: Vector3 = _flat(ref_pos - gunner.global_position)
	var dist_ref: float = to_ref.length()
	var arc_rad: float = deg_to_rad(c.mg_arc_half_deg)
	var ref_yaw: float = atan2(to_ref.x, to_ref.z) if dist_ref > 0.05 else deploy_yaw
	var sector_off: float = wrapf(ref_yaw - deploy_yaw, -PI, PI)
	if absf(sector_off) <= arc_rad and dist_ref > 2.2:
		in_arc = true
		flanked_for = 0.0
	else:
		# Player flanked behind or right beside the bipod sector!
		flanked_for += delta
	if target_pos != Vector3.INF and in_arc:
		var m_origin: Vector3 = gunner.body.muzzle_transform().origin
		var to_t: Vector3 = target_pos - m_origin
		target_yaw = atan2(to_t.x, to_t.z)
		target_pitch = clampf(atan2(to_t.y, maxf(Vector2(to_t.x, to_t.z).length(), 0.1)), -0.65, 0.65)
		var track_rate: float = deg_to_rad(c.mg_traverse_deg_s) * (1.0 if burst_firing else 1.45)
		aim_yaw = rotate_toward(aim_yaw, target_yaw, track_rate * delta)
		aim_pitch = move_toward(aim_pitch, target_pitch, delta * 2.4)
		# Keep aim strictly clamped to the tripod's mechanical traverse stops!
		var clamped_off: float = clampf(wrapf(aim_yaw - deploy_yaw, -PI, PI), -arc_rad, arc_rad)
		aim_yaw = deploy_yaw + clamped_off
		if direct:
			acquire_t += delta
	else:
		acquire_t = maxf(0.0, acquire_t - delta * 2.0)
	# Apply aiming smoothly: slight knee-pivot body yaw (±25 deg) + EnemyPose upper-body aim.
	var body_off: float = clampf(wrapf(aim_yaw - deploy_yaw, -PI, PI), -deg_to_rad(25.0), deg_to_rad(25.0))
	gunner._yaw = rotate_toward(gunner._yaw, deploy_yaw + body_off, deg_to_rad(180.0) * delta)
	gunner.rotation.y = gunner._yaw
	gunner.body.set_aim(wrapf(aim_yaw - gunner._yaw, -PI, PI), aim_pitch, 1.0)
	# Pack up if flanked outside our firing arc or if the operative moved completely out of sight.
	if flanked_for >= c.mg_flank_pack_after or unseen_deployed_for >= c.mg_reposition_after:
		_begin_pack()
		return
	# Fire sustained ripping bursts once locked on!
	var can_shoot: bool = in_arc and target_pos != Vector3.INF and reloading <= 0.0 \
			and gunner._aim_off_left <= 0.0 and gunner.has_gun \
			and not (p.clinch and p.clinch.squad_holds_fire())
	if can_shoot and ((direct and acquire_t >= c.mg_acquire_time) or (not direct and suppress_left > 0.0 and rounds_in_engagement > 0)):
		var yaw_err: float = absf(wrapf(aim_yaw - target_yaw, -PI, PI))
		if yaw_err < deg_to_rad(16.0):
			_try_mg_fire(p, direct)
			return
	_stop_burst()


func _try_mg_fire(p: Player, direct: bool) -> void:
	var c: EnemyConfig = gunner.config
	if gunner.ammo <= 0:
		_start_mg_reload()
		return
	if shot_timer > 0.0:
		return
	if burst_left <= 0:
		burst_left = _rng.randi_range(c.burst_min, c.burst_max)
	burst_firing = true
	var m: Transform3D = gunner.body.muzzle_transform()
	# Shoot along our tracked traverse direction (so fast flanking/sliding outruns the stream!).
	var base_dir: Vector3 = Vector3(sin(aim_yaw) * cos(aim_pitch), sin(aim_pitch), cos(aim_yaw) * cos(aim_pitch)).normalized()
	var err: float = _mg_aim_error(p, direct)
	var d: Vector3 = Ballistics.random_in_cone(base_dir, err, _rng)
	var w: WeaponData = c.weapon
	var tracer_every: int = maxi(w.tracer_every, 3)
	var tracer_pos: Vector3 = m.origin if (rounds_fired % tracer_every == 0) else Vector3.INF
	Ballistics.fire(w, m.origin, d, gunner, tracer_pos, 0)
	gunner.ammo -= 1
	rounds_in_engagement += 1
	rounds_fired += 1
	if emplacement and is_instance_valid(emplacement):
		emplacement.play_shot(m.origin, 1.5)
	else:
		Sfx.play_at(&"mg42_shot", m.origin, 1.0, 0.05)
	gunner._show_flash(m)
	if Fx.enabled and rounds_fired % 5 == 0:
		Fx._emit(&"smoke", m.origin + d * 0.12, d * 0.4 + Vector3.UP * 0.6, Color(0.75, 0.75, 0.72, 0.28), 1, 0.35)
	gunner.body.flinch(-base_dir, 0.14, false)
	EventBus.shot_fired.emit(gunner, m.origin, d)
	burst_left -= 1
	shot_timer = c.fire_interval
	if burst_left <= 0:
		_stop_burst()
		shot_timer = c.burst_pause * _rng.randf_range(0.75, 1.35) * (1.0 + gunner.suppression * 0.5)


func _stop_burst() -> void:
	if burst_firing:
		burst_firing = false
		if emplacement and is_instance_valid(emplacement):
			emplacement.play_tail(gunner.body.muzzle_transform().origin if gunner_alive() else emplacement.global_position)


func _start_mg_reload() -> void:
	if reloading > 0.0:
		return
	_stop_burst()
	var c: EnemyConfig = gunner.config
	var assisted: bool = has_active_loader()
	reloading = c.reload_time if assisted else c.mg_solo_reload_time
	_reload_stage = 0
	burst_left = 0
	gunner.body.play_reload()
	if emplacement and is_instance_valid(emplacement):
		emplacement.play_mech(&"mg42_reload_start", emplacement.global_position + Vector3.UP, 0.0, 0.05)
	gunner._callout(&"mg42_reload", false, 0)


func _mg_aim_error(p: Player, direct: bool) -> float:
	var c: EnemyConfig = gunner.config
	# Loader takeover or solo operation is slightly looser than a full 2-man assisted team.
	var base: float = c.aim_error_deg * (1.0 if has_active_loader() else 1.25)
	# Opening rounds walk in so the operative gets a readable warning before the stream locks on.
	var walk_in: float = lerpf(2.1, 1.0, clampf(float(rounds_in_engagement) / 5.0, 0.0, 1.0))
	var e: float = base * walk_in * (1.0 + 1.1 * gunner.suppression) * (1.0 + p.velocity.length() / 7.5)
	e /= maxf(p.body.stat(&"profile"), 0.3)
	if not direct:
		e *= 1.55  # wider sweep across cover edges when suppressing
	if gunner.arm_hurt:
		e *= 1.8
	return e


func _begin_pack() -> void:
	_stop_burst()
	phase = Phase.PACKING
	pack_t = 0.0
	burst_left = 0
	reloading = 0.0
	if emplacement and is_instance_valid(emplacement):
		emplacement.belt_connected = false
		emplacement.play_mech(&"mg42_reload_start", emplacement.global_position + Vector3.UP, -1.0, 0.06)


func _act_packing(delta: float) -> void:
	gunner._stop()
	gunner.body.set_stance(&"crouch_aim")
	gunner.body.set_aim(0.0, 0.0, 0.0)
	pack_t += delta
	var plen: float = gunner.config.mg_pack_time
	if pack_t >= plen:
		if emplacement and is_instance_valid(emplacement):
			emplacement.queue_free()
			emplacement = null
		# Loader picks the ammo box back up; if solo, Gunner carries the salvaged belt with him.
		if loader_alive():
			has_ammo_at_gun = false
			if loader.body.gun:
				loader.body.gun.visible = true
		packs += 1
		phase = Phase.CARRYING
		deploy_pos = Vector3.INF
		flanked_for = 0.0
		unseen_deployed_for = 0.0
		gunner._think = 0.0


# ------------------------------------------------------------------ crew disruption & takeover

## Called when either member dies, is launched, clinched, seized, engulfed, or breaks morale.
func on_member_lost(e: Enemy, died_now: bool) -> void:
	if e == gunner:
		_on_gunner_lost(died_now)
	elif e == loader:
		_on_loader_lost(died_now)


func _on_gunner_lost(died_now: bool) -> void:
	_stop_burst()
	var was_emplaced: bool = emplacement != null and is_instance_valid(emplacement) \
			and (phase == Phase.DEPLOYED or (phase == Phase.DEPLOYING and has_ammo_at_gun))
	if was_emplaced:
		# Leave the MG42 sitting on the tripod instead of flinging a duplicate gun.
		emplacement.set_abandoned(true, aim_yaw, aim_pitch)
		if gunner and is_instance_valid(gunner) and gunner.body and gunner.body.gun:
			gunner.body.gun.visible = false
			gunner.body.gun.queue_free()
			gunner.body.gun = null
		gunner.has_gun = false
	elif emplacement != null and is_instance_valid(emplacement):
		emplacement.set_abandoned(true, aim_yaw, aim_pitch)
	gunner = null
	if not loader_alive():
		return
	var p: Player = _player()
	var p_dist: float = _flat(loader.global_position - p.global_position).length() if p else 99.0
	if was_emplaced and p_dist > 4.2 and loader.morale > 0.25:
		# Surviving Loader scrambles over to take over the mounted MG42!
		takeover_pending = true
		takeover_timer = 0.65
		loader.morale -= 0.14
		loader._callout(&"mg42_reload", true, 2)
	else:
		# Gunner dropped before setup (or operative is right on top of them): Loader panics!
		loader.morale -= 0.35 if died_now else 0.22
		if loader.body.gun and not loader.body.gun.visible:
			loader.body.gun.visible = true
		if p_dist < 10.0 and loader.morale < 0.32:
			loader._enter(Enemy.State.SURRENDER)
		else:
			loader._enter(Enemy.State.FLEE)


func _on_loader_lost(died_now: bool) -> void:
	var old_loader: Enemy = loader
	loader = null
	takeover_pending = false
	if not gunner_alive():
		return
	gunner.morale -= 0.18 if died_now else 0.10
	gunner._callout(&"mg42_reload", true, 1)
	if phase == Phase.CARRYING and not has_ammo_at_gun and old_loader and is_instance_valid(old_loader):
		# Loader dropped the ammo crate before reaching setup: Gunner must retrieve it!
		dropped_ammo_pos = old_loader.global_position
		phase = Phase.RETRIEVING_AMMO
		salvage_t = 0.0
		gunner._think = 0.0
	elif phase == Phase.DEPLOYING and not has_ammo_at_gun and old_loader and is_instance_valid(old_loader):
		dropped_ammo_pos = old_loader.global_position
		_abort_deploy_for_ammo()


func _tick_takeover(delta: float) -> void:
	if not loader_alive() or emplacement == null or not is_instance_valid(emplacement):
		takeover_pending = false
		return
	if takeover_timer > 0.0:
		takeover_timer -= delta
		if takeover_timer <= 0.0:
			loader._go(deploy_pos)
		return
	if _flat(loader.global_position - deploy_pos).length() <= 0.72:
		_complete_takeover()


func _complete_takeover() -> void:
	takeover_pending = false
	var new_g: Enemy = loader
	loader = null
	gunner = new_g
	if gunner.mg:
		gunner.mg.is_gunner_role = true
	# Equip the MG42 into the Loader's hands and hide the static abandoned copy on the tripod.
	var mg_scene: PackedScene = load(DEFAULT_MG_SCENE) as PackedScene
	gunner.body.swap_gun(mg_scene)
	gunner.has_gun = true
	gunner.ammo = maxi(gunner.ammo, 35)
	if emplacement and is_instance_valid(emplacement):
		emplacement.set_abandoned(false)
		emplacement.belt_connected = true
		emplacement.play_mech(&"mg42_slide_release", emplacement.global_position + Vector3.UP, 1.0, 0.05)
	gunner.global_position = Vector3(deploy_pos.x, gunner.global_position.y, deploy_pos.z)
	gunner._stop()
	gunner.body.set_stance(&"crouch_aim")
	phase = Phase.DEPLOYED
	has_ammo_at_gun = true
	acquire_t = 0.0
	flanked_for = 0.0
	unseen_deployed_for = 0.0
	takeovers += 1
	gunner._callout(&"suppress", true)


func _salvage_dropped_ammo() -> void:
	has_ammo_at_gun = true
	dropped_ammo_pos = Vector3.INF
	if dropped_ammo_body and is_instance_valid(dropped_ammo_body):
		dropped_ammo_body.queue_free()
		dropped_ammo_body = null
	Sfx.play_at(&"mg42_mag_in", gunner.body.chest_position(), -1.0, 0.06)
	phase = Phase.CARRYING
	gunner._think = 0.0


# ------------------------------------------------------------------ spatial helpers

func _gun_feed_world() -> Vector3:
	if gunner_alive() and gunner.body and gunner.body.gun and is_instance_valid(gunner.body.gun):
		return gunner.body.gun.global_transform * GUN_FEED_LOCAL
	if emplacement and is_instance_valid(emplacement):
		return emplacement.global_position + Vector3(0.0, 1.18, 0.0)
	return Vector3.ZERO


func _gun_mount_world() -> Vector3:
	if gunner_alive() and gunner.body and gunner.body.gun and is_instance_valid(gunner.body.gun):
		return gunner.body.gun.global_transform * GUN_MOUNT_LOCAL
	return Vector3.ZERO


func _has_crouch_los(from_feet: Vector3, p: Player) -> bool:
	if p == null or not gunner.is_inside_tree():
		return false
	var from: Vector3 = from_feet + Vector3.UP * 1.18
	var to: Vector3 = _target_point(p)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Ballistics.LAYER_WORLD)
	return gunner.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _find_nearby_lane_cover(p: Player) -> Vector3:
	if gunner.squad == null:
		return Vector3.INF
	var c: EnemyConfig = gunner.config
	var best: Vector3 = Vector3.INF
	var best_d: float = 4.6
	for cp: Vector3 in gunner.squad.cover_points:
		var run_d: float = _flat(cp - gunner.global_position).length()
		if run_d >= best_d:
			continue
		var to_p: float = _flat(cp - p.global_position).length()
		if to_p < c.mg_min_setup_range or to_p > c.mg_max_setup_range:
			continue
		if not _has_crouch_los(cp, p):
			continue
		best_d = run_d
		best = cp
	return best


func _ground_at(ref: Enemy, at: Vector3) -> Vector3:
	if ref == null or not ref.is_inside_tree():
		return at
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.8, at + Vector3.DOWN * 1.6, Ballistics.LAYER_WORLD)
	var hit: Dictionary = ref.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var pos: Vector3 = hit["position"]
		return Vector3(at.x, pos.y, at.z)
	return at


func _nav_point(ref: Enemy, want: Vector3) -> Vector3:
	if ref == null or not ref.is_inside_tree():
		return want
	var map: RID = ref.get_world_3d().navigation_map
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0 and not NavigationServer3D.map_get_regions(map).is_empty():
		return NavigationServer3D.map_get_closest_point(map, want)
	return want


func _can_fight(e: Enemy) -> bool:
	return not e.clinched and not e.held and not e.engulfed and not e.melee_embedded \
			and not e.launched and e.state != Enemy.State.SURRENDER \
			and e.state != Enemy.State.CRAWL and e.state != Enemy.State.FLEE \
			and e.state != Enemy.State.COWER and e.state != Enemy.State.GUT


func _target_point(p: Player) -> Vector3:
	return p.camera().global_position - Vector3.UP * 0.32


func _player() -> Player:
	var ref: Enemy = gunner if (gunner and is_instance_valid(gunner)) else loader
	if ref and ref.squad:
		return ref.squad.player()
	if ref and ref.is_inside_tree():
		return ref.get_tree().get_first_node_in_group(&"player") as Player
	return null


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
