class_name Tumble
extends RefCounted
## A man off his feet, alive (docs/design.md §5.7f). Thrown, kicked, slid
## into, blown back or bowled over, he's a ragdoll with muscles from the
## moment he leaves the floor: he flails, hits walls and floors with real
## contacts, takes other men down with him, and then
##   gets up (RISE),
##   staggers back off the wall holding his face (REEL),
##   or doesn't (BROKEN: sat against the wall or on all fours, yours to finish).
## His Enemy follows the body around, so everything that asks where he is
## still gets an answer. Tuning: data/enemies/tumble_default.tres.

enum Phase { NONE, FLY, DOWN, RISE, REEL, BROKEN }

const TRUNK: Array[StringName] = [&"hips", &"spine", &"chest"]
## What of him strikes other men.
const STRIKERS: Array[StringName] = [&"chest", &"head", &"hips", &"shin.L", &"shin.R"]
const LYING: Array[StringName] = [&"hips", &"spine", &"chest", &"head"]
const SOLID: int = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
## The clips (raw_assets/characters/triad/build.py): how long they are, and
## how far behind the feet's origin the hips lie on their first frame.
const GETUP_TIME: float = 1.7
const HIPS_BACK: float = 0.36
const HIPS_FRONT: float = 0.12
const REEL_CLIP: float = 1.5
const HIP_HEIGHT: float = 0.95

## Living men on the floor or over it right now.
static var living: int = 0

var e: Enemy
var cfg: TumbleConfig
var phase: Phase = Phase.NONE
## Seconds in this phase, and since he left the floor.
var time: float = 0.0
var flight: float = 0.0
## Set by whoever sent him flying, cleared by the next one:
var by: Node:
	get:
		return by if is_instance_valid(by) else null
var stun: float = 1.0
## The least a wall costs him (the dropkick's and the Clinch's sliders).
var wall_least: float = 0.0
var burst_speed: float = 0.0
## Falling at this speed or more breaks him outright, less costs this per m/s.
var land_crunch: float = 0.0
var land_per_mps: float = 0.0
var land_damage: float = 0.0
var men: DropkickConfig
## Men struck at this speed or more die of it (0: never by speed alone).
var men_lethal: float = 0.0
var hurled: bool = false
## Only swept off his feet (a slide): the floor doesn't hurt him.
var gentle: bool = false
## The floor finishes him however softly he comes down (the mesh arm's grip).
var doomed: bool = false
## Thrown by hand, without the Overcharge: a man still in good shape comes out
## of the first thing he hits broken, not dead.
var spared: bool = false
## The hardest slam so far (what it cost him), and the walls he's hit.
var worst: float = 0.0
var walls_hit: int = 0

var _landed: bool = false
var _slam_left: float = 0.0
var _slam_dented: bool = false
var _slam_cost: float = 0.0
## How fast his whole weight was going into the wall at the start of this slam.
var _slam_weight: float = 0.0
## His speed a tenth of a second ago or so: what he was coming in at, before
## his hands got there.
var _came_in: Vector3 = Vector3.ZERO
var _limp_left: float = 0.0
var _struck: Array[Node] = []
var _brushed: Array[Node] = []
var _thud_left: float = 0.0
var _ghosted: bool = false
## Head first into a wall: he comes off it in `_reel_in` seconds.
var _reel_in: float = -1.0
var _reel_from: Vector3 = Vector3.ZERO
var _wall_n: Vector3 = Vector3.ZERO
var _reeled: bool = false
var _counted: bool = false
var _carried: bool = false


func _init(owner: Enemy) -> void:
	e = owner
	cfg = TumbleConfig.shared()


func active() -> bool:
	return phase != Phase.NONE


## Loose in the world: a ragdoll, not a clip.
func is_loose() -> bool:
	return phase == Phase.FLY or phase == Phase.DOWN


func is_broken() -> bool:
	return phase == Phase.BROKEN


## Whether he can go flying for real: not a jet trooper (his pack has him)
## nor a boss, and not one body too many.
func takes() -> bool:
	return e.jet == null and e.boss == null and (active() or living < cfg.max_living)


# ------------------------------------------------------------------ off his feet

## Sends him off at `v` (m/s, world), turning at `spin` (rad/s, world).
## Whatever hit him sets the rest (stun, wall_least...) after this.
func fly(v: Vector3, spin: Vector3, from: Node, gravity: float) -> void:
	_count(true)
	phase = Phase.FLY
	time = 0.0
	flight = 0.0
	by = from
	stun = 1.0
	wall_least = 0.0
	burst_speed = 0.0
	land_crunch = 0.0
	land_per_mps = 0.0
	land_damage = 0.0
	men = null
	men_lethal = 0.0
	hurled = false
	doomed = false
	gentle = false
	spared = false
	worst = 0.0
	walls_hit = 0
	_landed = false
	_slam_left = 0.0
	_slam_cost = 0.0
	_limp_left = 0.0
	_struck.clear()
	_brushed.clear()
	_ghosted = false
	_reel_in = -1.0
	_reeled = false
	e.launched = true
	e._launch_air = true
	(e.get_node(^"Capsule") as CollisionShape3D).set_deferred(&"disabled", true)
	e._knock = Vector3.ZERO
	var body: EnemyBody = e.body
	body.crater_from = 0.0
	body.begin_tumble(gravity)
	body.tumble_stance(&"air")
	var j: float = cfg.spin_jitter
	spin += Vector3(e._rng.randf_range(-j, j), e._rng.randf_range(-j, j), e._rng.randf_range(-j, j))
	body.fly(v, spin)
	e.velocity = v
	_came_in = v


## More speed for one part of him (the boot in his chest, a shin that
## catches another man), carried to its neighbours by the joints.
func strike(bone: StringName, dv: Vector3) -> void:
	var pb: PhysicalBone3D = e.body.ragdoll_body(bone)
	if pb and (is_loose() or _carried):
		pb.linear_velocity += dv


## A shove while he's loose already.
func push(v: Vector3) -> void:
	if is_loose():
		e.body.add_velocity(v)
		if v.length() > 2.5:
			phase = Phase.FLY
			time = 0.0


## One step of it. True while he isn't his own man.
func step(delta: float) -> bool:
	if phase == Phase.NONE:
		return false
	time += delta
	_thud_left -= delta
	match phase:
		Phase.FLY:
			_step_fly(delta)
		Phase.DOWN:
			_step_down(delta)
		Phase.RISE:
			_step_rise()
		Phase.REEL:
			_step_reel(delta)
		Phase.BROKEN:
			_step_broken()
	return phase != Phase.NONE


func _step_fly(delta: float) -> void:
	flight += delta
	var body: EnemyBody = e.body
	var v: Vector3 = body.mass_velocity()
	e.velocity = v
	if body.embedded():
		# Part of the wall for now (docs/design.md §8.8l).
		body.flex(cfg.tone_stunned, cfg.muscle_rate, delta)
		_follow()
		flight = minf(flight, 1.0)
		_came_in = Vector3.ZERO
		return
	_came_in = v if v.length_squared() >= _came_in.length_squared() else _came_in.lerp(v, 1.0 - exp(-delta * 9.0))
	_slam_left -= delta
	_limp_left -= delta
	body.flex(cfg.tone_stunned if _limp_left > 0.0 else cfg.tone_air, cfg.muscle_rate, delta)
	_follow()
	if _reel_in >= 0.0:
		_reel_in -= delta
		if _reel_in < 0.0 and _start_reel():
			return
	_through_glass(v)
	_through_doors(v)
	if not e.alive:
		return
	_strike_men(v)
	if not e.alive or phase != Phase.FLY:
		return
	var lying: bool = flight > 0.1 and body.impacts.touching_floor(LYING)
	if lying and not _landed:
		_landed = true
		e._launch_air = false
		e.alley_by = null
		e.alley_scale = 1.0
		e.launch_landed.emit(e)
		if not e.alive or phase != Phase.FLY:
			return
	if (lying and v.length() < 2.4) or flight > 5.0 or (flight > 0.5 and v.length() < 0.4):
		if flight > 5.0 and v.length() > 8.0:
			e.die(null, &"chest", &"impact", by)  # off the edge of the world
			return
		_go_down()


func _go_down() -> void:
	if not _landed:
		_landed = true
		e.launch_landed.emit(e)
		if not e.alive or not is_loose():
			return
	e._launch_air = false
	hurled = false
	if doomed:
		e.struck(9999.0, by, &"chest")
		return
	phase = Phase.DOWN
	time = 0.0
	e.body.damp_turn(EnemyBody.BONE_DAMP)
	e.body.tumble_stance(&"getup_back" if e.body.chest_facing().y > 0.0 else &"getup_front", 0.0)


func _step_down(delta: float) -> void:
	var body: EnemyBody = e.body
	var v: Vector3 = body.mass_velocity()
	e.velocity = v
	_limp_left -= delta
	body.flex(cfg.tone_stunned if _limp_left > 0.0 else cfg.tone_floor, cfg.muscle_rate, delta)
	_follow()
	if e._pain_cooldown <= 0.0:
		e._pain_cooldown = e._rng.randf_range(1.6, 3.0)
		e.vocal(&"enemy_pain", -5.0, 0.1)
	if not _floor_under(body.bone_position(&"hips"), 1.0).is_finite() and time < cfg.down_max:
		return  # still on his way down something
	var still: bool = v.length() < cfg.settle_speed
	if time < clampf(stun - GETUP_TIME / cfg.rise_speed, cfg.down_min, 8.0) or (not still and time < cfg.down_max):
		return
	if will_stay_down():
		_break_him()
	else:
		_rise()


## What a slam that left him this badly off does: he stays where he is.
func will_stay_down() -> bool:
	return worst >= cfg.broken_damage and e.health <= e.config.health * cfg.broken_share


# ------------------------------------------------------------------ on his feet again

func _rise() -> void:
	var body: EnemyBody = e.body
	var hips: Vector3 = body.bone_position(&"hips")
	var facing: Vector3 = body.chest_facing()
	var up: Vector3 = body.bone_position(&"head") - hips
	up.y = 0.0
	var on_back: bool = facing.y > 0.0
	# On his back he sits up toward his feet; on his front he pushes up toward his head.
	var dir: Vector3 = up.normalized() if up.length() > 0.1 else Vector3(facing.x, 0.0, facing.z).normalized()
	if not dir.is_normalized():
		dir = e.global_basis.z
	if on_back:
		dir = -dir
	if e.state == Enemy.State.CRAWL:
		# His legs are gone: off he crawls.
		_onto_clip(_stand_at(hips, dir, HIPS_FRONT), dir, &"crawl", cfg.rise_blend * 1.6)
		_finish(&"crawl")
		return
	_onto_clip(_stand_at(hips, dir, HIPS_BACK if on_back else HIPS_FRONT), dir, &"getup_back" if on_back else &"getup_front",
			cfg.rise_blend, cfg.rise_speed)
	phase = Phase.RISE
	time = 0.0


func _step_rise() -> void:
	var share: float = time * cfg.rise_speed / GETUP_TIME
	if share >= 0.6 and e.launched:
		e.launched = false  # he can be grabbed or kicked again from here
		(e.get_node(^"Capsule") as CollisionShape3D).disabled = false
	if share >= 0.96:
		_finish(&"")


## Hands him over to the clip `stance` at `at`, facing `dir`, out of the pose
## he was lying in.
func _onto_clip(at: Vector3, dir: Vector3, stance: StringName, blend: float, speed: float = 1.0) -> void:
	var body: EnemyBody = e.body
	var was: Array[Transform3D] = body.shown_bones()
	body.end_tumble()
	e.velocity = Vector3.ZERO
	e.global_position = at
	e.face(atan2(dir.x, dir.z))
	e.reset_physics_interpolation()
	body.set_aim(0.0, 0.0, 0.0)
	body.tumble_stance(stance, speed)
	body.blend_from(was, blend)


func _stand_at(hips: Vector3, dir: Vector3, behind: float) -> Vector3:
	var reach: float = behind * e.config.body_scale
	var from: Vector3 = hips + Vector3.UP * 0.35
	var wall: Dictionary = _ray(from, from + dir * (reach + 0.3), SOLID)
	if not wall.is_empty():
		var stop_at: Vector3 = wall["position"]
		reach = maxf(0.0, from.distance_to(stop_at) - 0.32)
	var at: Vector3 = hips + dir * reach
	var here: Vector3 = _floor_under(hips, 1.4)
	var there: Vector3 = _floor_under(at + Vector3.UP * 0.3, 1.4)
	if there.is_finite() and (not here.is_finite() or absf(there.y - here.y) < 0.45):
		return there
	return here if here.is_finite() else Vector3(at.x, hips.y - 0.12, at.z)


## Back in the fight, or in whatever state he was in.
func _finish(stance: StringName) -> void:
	phase = Phase.NONE
	_count(false)
	e.launched = false
	e._launch_air = false
	e.velocity = Vector3.ZERO
	e._fall_peak = -INF
	e._last_pos = e.global_position
	(e.get_node(^"Capsule") as CollisionShape3D).disabled = false
	if stance == &"":
		match e.state:
			Enemy.State.GUT:
				stance = &"gut"
			Enemy.State.SURRENDER:
				stance = &"surrender"
			Enemy.State.COWER:
				stance = &"cower"
			Enemy.State.FLEE:
				stance = &"flee"
			_:
				stance = &"melee_ready" if e.melee else &"loco"
	e.body.set_stance(stance)


# ------------------------------------------------------------------ off the wall

## Head first into it and still over his feet: back he staggers, holding his face.
func _start_reel() -> bool:
	var body: EnemyBody = e.body
	var hips: Vector3 = body.bone_position(&"hips")
	var under: Vector3 = _floor_under(hips, cfg.reel_height)
	if _reeled or not e.alive or not under.is_finite() or e.limping or e.state == Enemy.State.CRAWL:
		return false
	var spine: Vector3 = (body.bone_position(&"head") - hips).normalized()
	if spine.y < cfg.reel_upright:
		return false
	var n: Vector3 = Vector3(_wall_n.x, 0.0, _wall_n.z).normalized()
	if body.chest_facing().dot(n) > 0.2:
		# His back to it: if that was enough for him he slides down it.
		if will_stay_down():
			_break_him()
			return true
		return false
	_reeled = true
	_landed = true
	e._launch_air = false
	hurled = false
	e.lose_grip()
	var way: Vector3 = n
	var you: Player = by as Player
	if you:
		# Rammed into it by hand: he staggers off to one side of whoever did it,
		# not back into their arms, and leaves the hole in plain sight.
		var from_you: Vector3 = Vector3(under.x - you.global_position.x, 0.0, under.z - you.global_position.z)
		if from_you.length() < cfg.reel_distance + 1.0:
			var side: Vector3 = Vector3.UP.cross(n)
			side *= 1.0 if from_you.dot(side) + e._rng.randf_range(-0.12, 0.12) >= 0.0 else -1.0
			way = (n * 0.35 + side).normalized()
	_onto_clip(under, (-n * 0.8 - way * 0.6).normalized(), &"reel", 0.14, REEL_CLIP / cfg.reel_time)
	_reel_from = way
	phase = Phase.REEL
	time = 0.0
	e.vocal(&"enemy_pain", 1.0, 0.1)
	return true


func _step_reel(delta: float) -> void:
	var u: float = time / cfg.reel_time
	# Three steps back, each shorter than the last (the clip's own).
	var pace: float = maxf(0.0, 1.0 - u * 1.15) * (0.55 + 0.45 * absf(sin(u * PI * 3.0)))
	var to: Vector3 = e.global_position + _reel_from * pace * cfg.reel_distance * 2.6 / cfg.reel_time * delta
	var chest: Vector3 = to + Vector3.UP * 0.9
	var under: Vector3 = _floor_under(chest, 1.35)
	if not under.is_finite():
		_topple(_reel_from * 1.6)  # off a ledge
		return
	# Whoever threw him may be standing right behind him.
	var you: Player = by as Player
	var room: bool = you == null or Vector2(you.global_position.x - to.x, you.global_position.z - to.z).length() > 0.72
	if room and _ray(e.global_position + Vector3.UP * 0.9, chest + _reel_from * 0.35, SOLID).is_empty():
		e.global_position = under
	if u < 0.94:
		return
	if will_stay_down():
		_break_him()
	elif e.health >= e.config.health * cfg.reel_shrug:
		e._aim_off_left = maxf(e._aim_off_left, 0.6)
		_finish(&"")
	else:
		_topple(_reel_from * 0.9)


## His legs go from under him.
func _topple(v: Vector3) -> void:
	var keep: float = worst
	var from: Node = by
	fly(v, Vector3.UP.cross(v) * 0.9, from, 9.8)
	worst = keep
	stun = 1.6
	_reeled = true


# ------------------------------------------------------------------ broken

## He doesn't get up. Against a wall if there's one to slide down, else on
## his hands and knees. His gun's gone, he's out of the fight, and RB
## executes him (PlayerExecution.is_broken).
func _break_him() -> void:
	var body: EnemyBody = e.body
	var loose: bool = is_loose()
	var hips: Vector3 = body.bone_position(&"hips")
	e.drop_out()
	if not e.alive:
		return
	if loose:
		var wall: Dictionary = _wall_beside(hips)
		if not wall.is_empty():
			var n: Vector3 = wall["normal"]
			n = Vector3(n.x, 0.0, n.z).normalized()
			var on_wall: Vector3 = wall["position"]
			var at: Vector3 = on_wall + n * cfg.slump_gap * e.config.body_scale
			var under: Vector3 = _floor_under(Vector3(at.x, hips.y + 0.4, at.z), 1.8)
			_onto_clip(under if under.is_finite() else Vector3(at.x, hips.y - 0.12, at.z), n, &"slump", 0.75)
		else:
			var dir: Vector3 = body.bone_position(&"head") - hips
			dir.y = 0.0
			dir = dir.normalized() if dir.length() > 0.1 else e.global_basis.z
			if body.chest_facing().y > 0.0:
				# On his back: rolled over by the time his hands are under him.
				_onto_clip(_stand_at(hips, -dir, HIPS_BACK), -dir, &"getup_back", cfg.rise_blend, cfg.rise_speed)
				_to_daze_at = 0.62 * GETUP_TIME / cfg.rise_speed
			else:
				_onto_clip(_stand_at(hips, dir, HIPS_FRONT), dir, &"daze", 0.6)
	else:
		body.tumble_stance(&"daze")
	phase = Phase.BROKEN
	time = 0.0
	hurled = false
	e.launched = false
	e._launch_air = false
	(e.get_node(^"Capsule") as CollisionShape3D).disabled = false


## Sitting up first, then the arms give: when the clip changes under him.
var _to_daze_at: float = -1.0


func _step_broken() -> void:
	if _to_daze_at >= 0.0 and time >= _to_daze_at:
		_to_daze_at = -1.0
		e.body.tumble_stance(&"daze")
	if e._pain_cooldown <= 0.0:
		e._pain_cooldown = e._rng.randf_range(2.2, 4.0)
		e.vocal(&"death_groan" if time > cfg.broken_time * 0.5 else &"enemy_pain", -6.0, 0.1)
	if time >= cfg.broken_time:
		e.health = 0.0
		e.die(null, &"chest", &"impact", by)


func _wall_beside(hips: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var near: float = cfg.slump_reach
	var from: Vector3 = hips + Vector3.UP * 0.3
	for k: int in 12:
		var d: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * float(k) / 12.0)
		var hit: Dictionary = _ray(from, from + d * cfg.slump_reach, Ballistics.LAYER_WORLD)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		var on: Vector3 = hit["position"]
		var away: float = from.distance_to(on)
		if absf(n.y) > 0.3 or away >= near:
			continue
		# High enough to hold his back up, and flat across his shoulders.
		var high: Vector3 = on + n * 0.25 + Vector3.UP * 0.45
		if _ray(high, high - n * 0.5, Ballistics.LAYER_WORLD).is_empty():
			continue
		near = away
		best = hit
	return best


# ------------------------------------------------------------------ slams

## What he ran into on the last step (EnemyBody, hardest first).
func on_slam(hits: Array[RagdollImpacts.Hit]) -> void:
	if not is_loose() or not e.alive:
		return
	if _slam_left <= 0.0:
		_slam_cost = 0.0
		_slam_weight = 0.0
		_slam_dented = false
	var hole: RagdollImpacts.Hit = WallEmbed.worth(e.body, hits, _came_in)
	if hole and WallEmbed.take(e.body, hole, _came_in):
		_slam_dented = true
		_reeled = true
		_reel_in = -1.0
	var cost: float = 0.0
	var lead: RagdollImpacts.Hit = null
	var lead_surface: SurfaceMaterial = null
	for h: RagdollImpacts.Hit in hits:
		if h.collider is PhysicalBone3D:
			_thud(h)
			continue
		var solid: CollisionObject3D = h.collider as CollisionObject3D
		if solid and solid.collision_layer & SOLID == 0:
			continue
		# A shoulder or a boot in a window he isn't going through whole.
		var glass: GlassPanes.Pane = h.collider as GlassPanes.Pane
		if glass and h.speed > 3.0:
			# His hands are there first: the rest of him still goes through it.
			if glass.panes.pane_ahead(e.body.mass_centre(), _came_in, 1.4) == glass.index:
				_through_pane(glass.panes, glass.index, _came_in)
			else:
				glass.panes.shatter(glass.index, h.velocity, h.at)
			continue
		var surface: SurfaceMaterial = SurfaceLibrary.shared().for_body(h.collider, h.at, h.normal)
		var share: float = cfg.head_share if h.bone == &"head" else (cfg.trunk_share if h.bone in TRUNK else cfg.limb_share)
		var over: float = h.speed - (cfg.floor_safe if h.is_floor() else cfg.wall_safe)
		var c: float = 0.0
		if over > 0.0 and not (gentle and h.is_floor()):
			c = (cfg.floor_damage if h.is_floor() else cfg.wall_damage) * over * over * share * surface.body_hardness
			if not h.is_floor() and share >= 1.0 and wall_least > 0.0:
				c = maxf(c, wall_least)
		if not h.is_floor():
			_slam_weight = maxf(_slam_weight, -_came_in.dot(h.normal))
			if share >= 1.0 and _slam_weight > cfg.wall_safe:
				c = maxf(c, cfg.wall_damage * (_slam_weight - cfg.wall_safe) * (_slam_weight - cfg.wall_safe) * cfg.weight_share * surface.body_hardness)
		if lead == null or c > cost:
			lead = h
			lead_surface = surface
		cost = maxf(cost, c)
	if cost < 1.0:
		cost = 0.0
	if lead == null:
		return
	if doomed and lead.speed > 4.0:
		cost = 9999.0
	if lead.is_floor() and not _landed:
		var fall: float = -lead.velocity.y
		if land_crunch > 0.0 and fall >= land_crunch:
			cost = maxf(cost, 9999.0)
		elif land_per_mps > 0.0 and fall > 4.0:
			cost = maxf(cost, fall * land_per_mps)
		if land_damage > 0.0:
			cost += land_damage
			land_damage = 0.0
	var extra: float = cost - _slam_cost
	var first: bool = _slam_left <= 0.0
	if extra > 0.0:
		_slam_cost = cost
	_slam_left = cfg.slam_window
	if cost > 0.0:
		_limp_left = maxf(_limp_left, cfg.stunned_for)
	var wall: bool = absf(lead.normal.y) < 0.5
	if wall and first:
		walls_hit += 1
	# The head and trunk can reach the wall on successive physics ticks.
	var marked: BodySlam.Mark = BodySlam.land(e.body, lead, lead_surface, hits, not _slam_dented)
	if marked == BodySlam.Mark.DENT_HEAD or marked == BodySlam.Mark.DENT_BODY:
		_slam_dented = true
	if marked == BodySlam.Mark.DENT_HEAD:
		for h: RagdollImpacts.Hit in hits:
			if h.bone == &"head" and not h.is_floor():
				e.body.stick_head(h.normal, cfg.stick_time, cfg.stick_depth)
				break
	if wall and burst_speed > 0.0 and lead.speed >= burst_speed and lead_surface.body_hardness > 0.7:
		_kill_fx(lead)
		e.burst(lead.normal * 3.0 + Vector3.UP * 1.5)
		return
	if extra > 0.0:
		worst = maxf(worst, cost)
		if spared and e.health > e.config.health * cfg.spared_over:
			extra = minf(extra, e.health - e.config.health * cfg.spared_left)
		if e.struck(extra, by, &"head" if lead.bone == &"head" else &"chest"):
			_kill_fx(lead)
			return
	if wall and lead.speed > cfg.wall_safe:
		_wall_n = lead.normal
		if _reel_in < 0.0:
			_reel_in = cfg.stick_time + 0.02 if marked == BodySlam.Mark.DENT_HEAD else 0.1
		if not _landed and hurled:
			e.launch_landed.emit(e)
			hurled = false


func _kill_fx(h: RagdollImpacts.Hit) -> void:
	Enemy.crunches += 1
	Sfx.play_at(&"clinch_crunch", h.at, 4.0, 0.06)
	var p: Player = e.get_tree().get_first_node_in_group(&"player") as Player
	if p and p.global_position.distance_to(h.at) < 9.0:
		p.add_shake(0.35 * (1.0 - p.global_position.distance_to(h.at) / 9.0))


## Bone on bone: men landing on each other.
func _thud(h: RagdollImpacts.Hit) -> void:
	if _thud_left > 0.0 or h.speed < 3.0:
		return
	_thud_left = 0.2
	Sfx.play_at(&"body_fall", h.at, lerpf(-8.0, 0.0, clampf(h.speed / 9.0, 0.0, 1.0)), 0.12)


# ------------------------------------------------------------------ other men

## Whoever stands in his way. Two bodies meet: how fast they close, what
## they weigh, how high on him it is and how far off his middle decide what
## happens to both. Below the knees his legs go; high up he goes over
## backwards; off to one side he spins; slow, he only staggers.
func _strike_men(v: Vector3) -> void:
	if v.length() < cfg.men_stagger or flight < 0.03:
		return
	var body: EnemyBody = e.body
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	for node: Node in e.get_tree().get_nodes_in_group(&"enemies"):
		if node == e or node in _struck:
			continue
		var o: Enemy = node as Enemy
		var dog: AttackDog = node as AttackDog
		if (o == null and dog == null) or (o and (not o.alive or o.in_scene or o.tumble.is_loose())) or (dog and not dog.alive):
			continue
		var there: Node3D = node as Node3D
		if there.global_position.distance_squared_to(body.mass_centre()) > 9.0:
			continue
		var tall: float = 1.7 * o.config.body_scale if o else 0.75
		var bone: StringName = &""
		var square: float = cfg.men_reach * (o.config.body_scale if o else 1.1)
		var gap: float = square + cfg.men_brush
		var off: Vector3 = Vector3.ZERO
		var height: float = 0.0
		for b: StringName in STRIKERS:
			var pb: PhysicalBone3D = body.ragdoll_body(b)
			if pb == null or pb.collision_layer == 0:
				continue
			var at: Vector3 = pb.global_position + pb.linear_velocity * dt
			var h: float = at.y - there.global_position.y
			if h < -0.1 or h > tall + cfg.men_over:
				continue
			var flat: Vector3 = Vector3(at.x - there.global_position.x, 0.0, at.z - there.global_position.z)
			if flat.length() < gap:
				gap = flat.length()
				bone = b
				off = flat
				height = clampf(h / tall, 0.0, 1.0)
		if bone == &"":
			continue
		if gap > square:
			# Past his shoulder: an arm or a boot catches him, and he's shoved aside.
			# (Only once he's level with him: until then he may still hit him square.)
			var past: float = off.dot(Vector3(v.x, 0.0, v.z).normalized())
			if o and past > -0.12 and node not in _brushed and v.length() > cfg.men_topple:
				_brushed.append(node)
				_brush(o, v, off)
			continue
		_struck.append(node)
		_meet(node, o, dog, v, bone, off, height)
		if not _carried and (not e.alive or phase != Phase.FLY):
			return
		v = body.mass_velocity()


## `v` turned a little and flattened so that it drives him into the nearest man
## standing in his way, chest to chest, rather than over his head.
func into_the_pack(v: Vector3, gravity: float) -> Vector3:
	var flat: Vector3 = Vector3(v.x, 0.0, v.z)
	var speed: float = flat.length()
	if speed < cfg.men_topple:
		return v
	var dir: Vector3 = flat / speed
	var near: float = cfg.pack_range
	var ahead: Array[Vector3] = []
	for node: Node in e.get_tree().get_nodes_in_group(&"enemies"):
		var o: Enemy = node as Enemy
		if o == null or o == e or not o.can_topple() or o.tumble.is_loose():
			continue
		var to: Vector3 = o.global_position - e.global_position
		if absf(to.y) > 1.2:
			continue
		to.y = 0.0
		var d: float = to.length()
		if d < 0.3 or d >= cfg.pack_range or rad_to_deg(dir.angle_to(to / d)) > cfg.pack_cone_deg:
			continue
		near = minf(near, d)
		ahead.append(to)
	if ahead.is_empty():
		return v
	# Between the first two, if they stand side by side: he takes both.
	var mid: Vector3 = Vector3.ZERO
	for to: Vector3 in ahead:
		if to.length() < near + 0.8:
			mid += to.normalized()
	var off: float = dir.signed_angle_to(mid.normalized(), Vector3.UP)
	var most: float = deg_to_rad(cfg.pack_steer_deg)
	var t: float = maxf(near - 0.4, 0.2) / speed
	var up: float = (0.5 * gravity * t * t - 0.05) / t
	return dir.rotated(Vector3.UP, clampf(off, -most, most)) * speed + Vector3.UP * clampf(up, 0.8, maxf(v.y, 0.8))


func _brush(o: Enemy, v: Vector3, off: Vector3) -> void:
	var aside: Vector3 = (Vector3(v.x, 0.0, v.z).normalized() * 0.6 - off.normalized()).normalized()
	o.knock_back(aside * minf(v.length() * 0.4, 3.0), by, 0.0, cfg.men_morale * 0.5)
	Sfx.play_at(&"body_fall", o.global_position + Vector3.UP, -9.0, 0.15)


func _meet(node: Node, o: Enemy, dog: AttackDog, v: Vector3, bone: StringName, off: Vector3, height: float) -> void:
	var body: EnemyBody = e.body
	var flat: Vector3 = Vector3(v.x, 0.0, v.z)
	var dir: Vector3 = flat.normalized() if flat.length() > 0.5 else (-off).normalized()
	# Mostly the way he was going, some of it square off the contact.
	var out: Vector3 = (dir * 0.75 - off.normalized() * 0.35).normalized()
	var closing: float = maxf((v - (o.velocity if o else Vector3.ZERO)).dot(out), -v.y * 0.7)
	var at: Vector3 = (body.bone_position(bone) + (node as Node3D).global_position + Vector3.UP * height * 1.7) * 0.5
	if closing < cfg.men_stagger:
		return
	var mine: float = e.config.clinch_mass_kg
	var his: float = o.config.clinch_mass_kg if o else 34.0
	var weight: float = 2.0 * mine / (mine + his)
	var given: float = closing * (men.domino_transfer if men else cfg.men_transfer) * weight
	var over: float = maxf(0.0, closing - cfg.men_topple)
	var dmg: float = cfg.men_damage * over * over + (men.domino_damage if men else 0.0)
	var lethal: float = men.domino_lethal_speed if men else men_lethal
	if lethal > 0.0 and closing >= lethal:
		dmg = 9999.0
	Sfx.play_at(&"impact_flesh", at, 1.0, 0.1)
	Sfx.play_at(&"body_fall", at, lerpf(-4.0, 2.0, clampf(closing / 9.0, 0.0, 1.0)), 0.1)
	EventBus.slide_impact.emit(node, closing)
	if dog:
		dog.strike(dmg if dmg > 0.0 else closing * 6.0, out * given + Vector3.UP * 2.5, by)
	elif o.boss or o.jet or not o.tumble.takes() or closing < cfg.men_topple or not o.can_topple():
		if o.boss or closing < cfg.men_topple or not o.can_topple():
			o.knock_back(out * minf(given, 4.5) + Vector3.UP * 0.8, by, minf(dmg, 150.0) if o.boss else dmg, cfg.men_morale)
		else:
			o.launch(out * given + Vector3.UP * cfg.men_up, by, cfg.men_morale, 11.2, 60.0, 1.1, dmg, 12.0)
	else:
		var tip: float = (0.52 - height) * 2.0  # +1 at his ankles, -1 at his head
		var up: float = cfg.men_up * clampf(closing / 7.0, 0.5, 1.4) * lerpf(1.0, 0.7, absf(tip))
		var spin: Vector3 = dir.cross(Vector3.UP) * tip * given * cfg.men_tip + Vector3.UP * off.cross(dir).y * given * cfg.men_twist
		o.send_flying(out * given * 0.9 + Vector3.UP * up, spin, by, cfg.men_morale, 11.2, 1.15)
		var hit_on: StringName = &"head" if height > 0.86 else (&"chest" if height > 0.6 else (&"hips" if height > 0.42 else &"shin.L"))
		o.tumble.strike(hit_on, out * given * 0.45)
		if hit_on == &"shin.L":
			o.tumble.strike(&"shin.R", out * given * 0.45)
		o.tumble.men = men
		o.tumble.men_lethal = 0.0
		o.tumble.wall_least = wall_least * 0.5
		if dmg > 0.0:
			o.struck(dmg, by, &"chest")
	if closing > 6.0:
		Gore.spray(at, out + Vector3.UP * 0.2, 0.8, 4)
	# What it takes out of him: the part that hit stops, the rest folds round it.
	var keep: float = 1.0 - (1.0 - (men.domino_keep if men else cfg.men_keep)) * (2.0 - weight)
	body.add_velocity(-flat * (1.0 - keep))
	strike(bone, -out * closing * 0.25)
	if e.struck(cfg.men_damage * over * over * cfg.men_damage_back, by, &"chest"):
		return


## A dead man thrown (docs/design.md §5.7c): he still takes down whoever he hits.
func carry(from: Node) -> void:
	by = from
	e.body.crater_from = 0.0
	flight = 0.0
	men = null
	men_lethal = 13.0
	wall_least = 0.0
	_struck.clear()
	_brushed.clear()
	_ghosted = false
	_carried = true
	e.body.damp_turn(0.15)


func carried() -> bool:
	return _carried


func step_corpse(delta: float) -> void:
	flight += delta
	var v: Vector3 = e.body.mass_velocity() if e.body.is_simulating() and not e.body.gibbed else Vector3.ZERO
	if v.length() < cfg.men_topple and flight > 0.2:
		_carried = false
		e.body.damp_turn(EnemyBody.BONE_DAMP)
		return
	_through_glass(v)
	_through_doors(v)
	_strike_men(v)


# ------------------------------------------------------------------ the world around him

## The hotel's glass bursts in his way; a balustrade's handrail doesn't stop him.
func _through_glass(v: Vector3) -> void:
	var sp: float = v.length()
	if sp < 3.0:
		return
	var at: Vector3 = e.body.mass_centre()
	for g: Node in e.get_tree().get_nodes_in_group(&"glass_panes"):
		var gp: GlassPanes = g as GlassPanes
		if gp == null:
			continue
		var pane: int = gp.pane_ahead(at, v)
		if pane >= 0:
			_through_pane(gp, pane, v)


## Out through it in a burst of glass, past the frame or over the handrail,
## and no further.
func _through_pane(gp: GlassPanes, pane: int, v: Vector3) -> void:
	var at: Vector3 = e.body.mass_centre()
	var off: float = absf((gp.bodies[pane].global_position - at).dot(gp.bodies[pane].global_basis.z))
	gp.shatter(pane, v.normalized(), at)
	if _ghosted:
		return
	_ghosted = true
	e.body.ghost_world(clampf((off + 0.9) / maxf(v.length(), 1.0), 0.1, 0.3))
	# What his hands lost on the glass, the rest of him hasn't.
	var lost: float = maxf(v.length() * 0.9 - e.body.mass_velocity().dot(v.normalized()), 0.0)
	e.body.add_velocity(v.normalized() * lost + Vector3.UP * 1.4)


## A shut door in his way flies open, and whoever is behind it gets it too
## (docs/design.md §7.4).
func _through_doors(v: Vector3) -> void:
	if v.length() < cfg.door_speed or _ghosted:
		return
	for g: Node in e.get_tree().get_nodes_in_group(&"breach_doors"):
		if g.call(&"burst_by_body", e.body.mass_centre(), v, by):
			_ghosted = true
			e.body.ghost_world(0.25)
			if e.alive:
				worst = maxf(worst, cfg.door_damage)
				e.struck(cfg.door_damage, by, &"chest")
			return


## His Enemy goes where the body goes: under the hips, on the floor or as
## far over it as they are.
func _follow() -> void:
	var hips: Vector3 = e.body.bone_position(&"hips")
	var pb: PhysicalBone3D = e.body.ragdoll_body(&"hips")
	if pb:
		hips = pb.global_position
	var y: float = hips.y - HIP_HEIGHT * e.config.body_scale
	var under: Vector3 = _floor_under(hips, 3.0)
	if under.is_finite():
		y = maxf(y, under.y)
	e.global_position = Vector3(hips.x, y, hips.z)


func _floor_under(p: Vector3, reach: float) -> Vector3:
	var hit: Dictionary = _ray(p + Vector3.UP * 0.15, p + Vector3.DOWN * reach, SOLID)
	if hit.is_empty():
		return Vector3.INF
	var n: Vector3 = hit["normal"]
	var at: Vector3 = hit["position"]
	return at if n.y > 0.5 else Vector3.INF


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return e.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


# ------------------------------------------------------------------ handing him over

func _count(on: bool) -> void:
	if on != _counted:
		_counted = on
		living = maxi(0, living + (1 if on else -1))


## Dead: the body keeps moving as it was, a corpse.
func on_death() -> void:
	if phase == Phase.NONE:
		return
	var loose: bool = is_loose()
	phase = Phase.NONE
	_count(false)
	e.launched = false
	e._launch_air = false
	if loose:
		e.body.let_tumble_go()


## Somebody has him (the Clinch's catch, a scene, the swarm): out of it at
## once, standing where he is, carried over from the pose he was in.
func stop(blend: float = 0.28) -> void:
	if phase == Phase.NONE:
		return
	var body: EnemyBody = e.body
	if is_loose():
		var was: Array[Transform3D] = body.shown_bones()
		body.end_tumble()
		body.blend_from(was, blend)
	phase = Phase.NONE
	_count(false)
	_to_daze_at = -1.0
	e.launched = false
	e._launch_air = false


## Somebody takes the limp body as it is (the mesh arm).
func give_up_body() -> void:
	if phase == Phase.NONE:
		return
	var loose: bool = is_loose()
	phase = Phase.NONE
	_count(false)
	e.launched = false
	e._launch_air = false
	if loose:
		e.body.tumbling = false


func left_tree() -> void:
	_count(false)
