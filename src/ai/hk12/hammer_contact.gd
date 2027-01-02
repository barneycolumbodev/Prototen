class_name HammerContact
extends RefCounted
## What a piloted HK-12's hammer meets, and what comes of it (docs/design.md
## §8.8k). A sweep reaches people in the order the head does and sends them the
## way it was going; what they fly into is the map's business. A slam lands in
## one place: whoever is under it goes down with it, whoever is near goes up.
## It looks once the chassis has moved and the arms are where they'll be drawn.

const TRUNK: Array[StringName] = [&"hips", &"spine", &"chest", &"head"]
const LIMBS: Array[StringName] = [&"shin.L", &"shin.R", &"thigh.L", &"thigh.R", &"forearm.L", &"forearm.R"]
## Half a man across, for when the face first touches him.
const HALF_MAN := 0.22
## Lower than this off its floor, a man is under a sweep.
const LOW := 0.55
## Seconds after the blow: what it hit answers, the ground settles, the head
## comes up out of the hole.
const ANSWER := 0.07
const SETTLE := 0.15
const PULL := 0.46
const GRIT := Color(0.40, 0.38, 0.35)
const BRASS := Color(0.62, 0.55, 0.40)

var robot: HeavyDestroyer
var blow: HammerBlow
var cfg: HeavyConfig
var ground: HK12Ground
## Where the face was on the last look, radians round from dead ahead.
var _az := -PI * 0.5
## It came in with a wall alongside: that one only scrapes.
var _alongside := true
var _jammed := false
var _torn := Vector3.INF
var _rest: Array[RID] = []
## Where the slam landed, and in what.
var _at := Vector3.INF
var _n := Vector3.UP
var _surface: SurfaceMaterial
## What a hole in it looks like: WallEmbed's kinds, or &"" for what only gives.
var _mark := &""


func _init(machine: HeavyDestroyer, of: HammerBlow) -> void:
	robot = machine
	blow = of
	cfg = machine.heavy
	ground = machine.ground as HK12Ground


func step() -> void:
	_cues()
	if blow.slam:
		if blow.passed(blow.windup):
			_land()
	elif blow.clock >= cfg.sweep_live.x and not _jammed and blow.clock < cfg.sweep_live.y + 0.02:
		_sweep()
	if blow.struck.is_empty() and blow.passed(blow.windup + 0.2) and blow.once(&"contact"):
		# Air, and the actuators bringing it up short.
		Sfx.play_at(&"hk12_stop", robot.arms.head(), 0.0)
		robot.impulse(0.3)


# ------------------------------------------------------------------ what it feels like

func _cues() -> void:
	if blow.passed(blow.windup * cfg.lunge_commit):
		Sfx.play_ui(&"hk12_catch", -7.0, 0.04)
	if blow.passed(blow.windup * cfg.lunge_plant):
		_plant()
	if blow.passed(blow.windup + SETTLE) and not blow.struck.is_empty():
		Rumble.pulse(cfg.after_rumble, Rumble.Rank.GUN)
	if _at.is_finite():
		if blow.passed(blow.windup + ANSWER):
			Sfx.play_at(StringName("slam_" + _kind()), _at, 3.0, 0.05)
		if blow.passed(blow.windup + PULL) and Fx.enabled:
			# It lifts, and what it broke runs off the face.
			var face := robot.arms.head()
			Fx.debris(face, Vector3.DOWN * 0.8, _surface.particle_color, 0.028, 6, 2.2)
			Fx.puff(&"dust", face, Vector3.DOWN, _surface.particle_color, 6, 0.3)


## The near boot, just ahead of the hammer.
func _plant() -> void:
	var far := clampf(blow.travelled / cfg.lunge_step, 0.0, 1.0)
	var boot := robot.to_global(Vector3(0.28, 0.04, 0.55))
	Sfx.play_at(&"hk12_plant", boot, lerpf(-12.0, -3.0, far), 0.05)
	Rumble.pulse(cfg.plant_rumble * Vector3(0.4 + 0.6 * far, 0.4 + 0.6 * far, 1.0), Rumble.Rank.STEP)
	if far > 0.15:
		Fx.puff(&"dust", boot, Vector3.UP - robot.global_basis.z * 0.6, GRIT, 4 + int(7.0 * far), 0.35 + 0.3 * far)


## The stop, the sound and the jolt of the first thing it really hits: once a swing.
func _feel(cue: StringName, at: Vector3, stop: Vector2) -> void:
	if not blow.once(&"contact"):
		return
	Sfx.play_at(cue, at, 5.0)
	robot.impulse(1.0)
	robot.struck()
	TimeControl.hitstop(stop.x, stop.y)


# ------------------------------------------------------------------ round

func _sweep() -> void:
	var head := robot.arms.head()
	var face := robot.to_local(head)
	var now := maxf(_az, atan2(face.x, face.z))
	now = _walls(head, now)
	var found: Array[Node3D] = []
	var round_to: Dictionary[int, float] = {}
	for n: Node in Enemy.in_reach(robot.get_tree()):
		var who := n as Node3D
		if who == null or who == robot or blow.struck.has(who.get_instance_id()):
			continue
		var off := robot.to_local(_place(who))
		var d := Vector2(off.x, off.z).length()
		if d > robot.config.reach or absf(off.y) > 1.35:
			continue
		var az := atan2(off.x, off.z) if d > 0.3 else 0.0
		if absf(az) > deg_to_rad(ground.cfg.saw_arc_deg * 0.5):
			continue
		# Between this look and the last one, touching him with the near side.
		var wide := asin(clampf(HALF_MAN / maxf(d, 0.3), 0.0, 0.9))
		if az - wide > now or az + wide < _az:
			continue
		var i := 0
		while i < found.size() and round_to[found[i].get_instance_id()] < az:
			i += 1
		found.insert(i, who)
		round_to[who.get_instance_id()] = az
	_az = now
	for who: Node3D in found:
		_knock(who, round_to[who.get_instance_id()])


## Where somebody is, for whether the hammer gets to him: his feet, or off
## them his own weight.
func _place(who: Node3D) -> Vector3:
	var man := who as Enemy
	if man and man.tumble.is_loose():
		var at := man.body.mass_centre()
		return Vector3(at.x, man.global_position.y, at.z)
	return who.global_position


func _knock(who: Node3D, az: float) -> void:
	if who is HunterKiller and (who as HunterKiller).hacked:
		return
	var part := ground._chest(who)
	if part == null or not robot.clear_path(robot.chest_position(), part.global_position):
		return
	var man := who as Enemy
	if man and (not man.alive or part.global_position.y - robot.global_position.y < LOW):
		return
	blow.struck[who.get_instance_id()] = true
	var edge := deg_to_rad(ground.cfg.saw_arc_deg * 0.5)
	var clean := 1.0 - smoothstep(deg_to_rad(cfg.sweep_clean_deg), edge, absf(az))
	var basis := robot.global_basis
	var out := basis * Vector3(sin(az), 0, cos(az))
	var along := basis * Vector3(cos(az), 0, -sin(az))
	var way := (out + along * cfg.sweep_drag).normalized()
	var push := way * lerpf(robot.config.shove, cfg.sweep_throw, clean) + Vector3.UP * cfg.sweep_lift * clean
	var damage := robot.config.damage * robot.damage_scale()
	_feel(&"hk12_smash", part.global_position, cfg.sweep_stop if clean > 0.3 else Vector2.ZERO)
	if man == null or man.boss:
		ground._strike(robot, who, part, HK09Ground.Blow.SAW, damage, way * robot.config.shove)
		return
	var at := part.global_position
	_blood_of(at, way)
	_hit(part, at - way * 0.12, way, damage, push.length())
	# The shoulders go first and the legs come after, turning with the head.
	var spin := way.cross(Vector3.UP) * -cfg.sweep_spin.x + Vector3.UP * cfg.sweep_spin.y * clean
	_send(man, push, spin, ground.cfg.wall_damage)


func _hit(part: HitboxPart, at: Vector3, way: Vector3, damage: float, push: float) -> BallisticHit:
	var hit := AugHit.strike(part, ground._blade, robot, at, way, damage, push, damage, DamageInfo.Type.BLUNT, false)
	if blow.once(&"flesh"):
		Sfx.play_at(&"impact_flesh", part.global_position, 3.0)
	return hit


## Off he goes, alive or not. What he runs into does the rest.
func _send(man: Enemy, push: Vector3, spin: Vector3, wall: float) -> void:
	if man.alive:
		man.launch(push, robot, 0.4, ground.cfg.gravity, ground.cfg.tumble_deg, ground.cfg.stun_seconds,
				0.0, push.length(), wall)
		if man.tumble.is_loose():
			man.body.fly(push, spin)
	elif not man.body.gibbed:
		man.throw_corpse(push, robot)
		man.body.fling_spin(push, spin)


# ------------------------------------------------------------------ the room

## What stands in the way of the head on its way round. Glass and thin walls
## give. Anything that doesn't stops it there, and nobody past it is hit.
func _walls(head: Vector3, now: float) -> float:
	var axis := Vector3(robot.global_position.x, head.y, robot.global_position.z)
	var ray := PhysicsRayQueryParameters3D.create(axis, head, HunterKiller.COVER, _rest)
	for i: int in 4:
		ray.exclude = _rest
		var hit := robot.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			_alongside = false
			return now
		var at: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		var what: Node = hit["collider"]
		if _gives(what, at, n):
			_rest.append(hit["rid"])
			continue
		if _alongside:
			if blow.once(&"scrape"):
				Fx.puff(&"sparks", at, n, Color(1, 0.75, 0.45), 12, 0.9)
				Sfx.play_at(&"impact_metal", at, -4.0)
			return now
		_jammed = true
		WallEmbed.crack(what, at, n, 0.9)
		Fx.puff(&"sparks", at, n, Color(1, 0.75, 0.45), 14, 1.0)
		if blow.once(&"contact"):
			Sfx.play_at(&"hk12_smash", at, 3.0)
			robot.struck()
		robot.impulse(0.85)
		(robot.rig as HK12).jam(blow.windup + cfg.recovery - blow.clock)
		var stop := robot.to_local(at)
		return minf(now, atan2(stop.x, stop.z))
	return now


## Glass, board partitions, doors and loose things: broken, kicked in or
## knocked aside, and the hammer comes on.
func _gives(what: Node, at: Vector3, n: Vector3) -> bool:
	if what is GlassPanes.Pane:
		WallEmbed.crack(what, at, n, 1.0)
		return true
	if what is RigidBody3D:
		var loose := what as RigidBody3D
		loose.apply_impulse(-n * 9.0 * minf(loose.mass, 30.0), at - loose.global_position)
		Sfx.play_at(&"impact_metal", at, -2.0)
		return true
	if what.get_parent() is DestructibleWall:
		if _torn.distance_to(at) > 0.3:
			_torn = at
			WallEmbed.crack(what, at, n, 1.0)
		return true
	if what is AnimatableBody3D:
		for g: Node in robot.get_tree().get_nodes_in_group(&"breach_doors"):
			if g.call(&"burst_by_body", at, -n * 12.0, robot):
				return true
	return false


# ------------------------------------------------------------------ down

func _land() -> void:
	if not robot.is_on_floor():
		return
	var ahead := robot.global_basis.z
	var spot := robot.global_position + ahead * ground.cfg.stomp_ahead
	var wall := _in_front(spot)
	if not wall.is_empty():
		var at: Vector3 = wall["position"]
		var n: Vector3 = wall["normal"]
		var what: Object = wall["collider"]
		WallEmbed.crack(what, at, n, 1.0)
		Fx.puff(&"sparks", at, n, Color(1, 0.75, 0.45), 16, 1.0)
		spot = Vector3(at.x, 0, at.z) - ahead * 0.3
	spot.y = robot.global_position.y
	var under := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * ground.cfg.stomp_height, HunterKiller.COVER)
	var floor_hit := robot.get_world_3d().direct_space_state.intersect_ray(under)
	if floor_hit.is_empty():
		# Nothing there to hit: no ring over open air.
		if not wall.is_empty():
			_feel(&"hk12_smash", robot.arms.head(), Vector2.ZERO)
		return
	_at = floor_hit["position"]
	_n = floor_hit["normal"]
	var under_it: Object = floor_hit["collider"]
	_surface = SurfaceLibrary.shared().for_body(under_it, _at, _n)
	_mark = WallEmbed.kind_of(_surface)
	if _mark == &"stone" and SurfaceLibrary.laid.is_valid():
		var laid: StringName = SurfaceLibrary.laid.call(_at)
		if laid != &"":
			_mark = laid
	ground.landing = _at
	var man := _beneath() if wall.is_empty() else null
	_feel(&"hk12_slam", _at, cfg.slam_stop if man else Vector2.ZERO)
	_break_floor(ahead)
	if man:
		blow.struck[man.get_instance_id()] = true
		_drive_down(man)
	for n: Node in Enemy.in_reach(robot.get_tree()):
		var who := n as Node3D
		if who == null or blow.struck.has(who.get_instance_id()) or (who is HunterKiller and (who as HunterKiller).hacked):
			continue
		if ground._contact(robot, who, HK09Ground.Blow.STOMP):
			blow.struck[who.get_instance_id()] = true
	ground.landing = Vector3.INF
	EventBus.blast_heard.emit(robot, _at, robot.config.command_radius)


## Anything solid between the chassis and where the head comes down.
func _in_front(spot: Vector3) -> Dictionary:
	var nearest := {}
	var least := INF
	for tall: float in [0.6, 1.5]:
		var from := robot.global_position + Vector3.UP * tall
		var ray := PhysicsRayQueryParameters3D.create(from, spot + Vector3.UP * tall, HunterKiller.COVER)
		for i: int in 3:
			ray.exclude = _rest
			var hit := robot.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty():
				break
			var at: Vector3 = hit["position"]
			var n: Vector3 = hit["normal"]
			var what: Node = hit["collider"]
			if _gives(what, at, n):
				_rest.append(hit["rid"])
				continue
			if from.distance_to(at) < least:
				least = from.distance_to(at)
				nearest = hit
			break
	return nearest


## The one man whose chest the head comes down on.
func _beneath() -> Enemy:
	var best: Enemy
	var least := INF
	for n: Node in Enemy.in_reach(robot.get_tree()):
		var man := n as Enemy
		if man == null or not HammerBlow.there(man) or absf(man.global_position.y - _at.y) > ground.cfg.stomp_height:
			continue
		var chest := man.body.chest_position()
		var d := (chest - _at).slide(Vector3.UP).length()
		if d <= cfg.slam_core and d < least and robot.clear_path(robot.chest_position(), chest):
			least = d
			best = man
	return best


## Under it. One hit, and the only way is down.
func _drive_down(man: Enemy) -> void:
	var part: HitboxPart = man.parts.get(&"chest")
	var chest := man.body.chest_position()
	var hit := _hit(part, chest + Vector3.UP * 0.12, Vector3.DOWN, ground.cfg.stomp_damage * robot.damage_scale(), cfg.slam_drive)
	var out := (chest - _at).slide(Vector3.UP)
	out = out.normalized() if out.length() > 0.08 else robot.global_basis.x
	var spill := out * cfg.slam_spill
	if man.alive:
		if man.tumble.takes():
			man.send_flying(Vector3.DOWN * cfg.slam_drive + spill, Vector3.ZERO, robot, 0.5, ground.cfg.gravity, ground.cfg.stun_seconds * 1.6)
			# The hammer has hurt him. The floor it puts him on doesn't charge again.
			man.tumble.gentle = true
		else:
			man.launch(spill + Vector3.UP * 0.4, robot, 0.5, ground.cfg.gravity, ground.cfg.tumble_deg, ground.cfg.stun_seconds * 1.6)
			return
	elif man.body.gibbed:
		return
	elif Gore.is_maximum() and _surface.body_hardness >= 0.8 and _kind() != "plaster":
		_crush(man, hit)
		return
	_flatten(man.body, spill)
	_splash(0.75)


## His back meets the floor before his arms and legs know about it.
func _flatten(body: EnemyBody, spill: Vector3) -> void:
	body.fling(Vector3.DOWN * cfg.slam_drive + spill)
	var middle := body.mass_centre()
	for bone: StringName in LIMBS:
		var limb := body.ragdoll_body(bone)
		if limb:
			var out := (limb.global_position - middle).slide(Vector3.UP).normalized()
			limb.linear_velocity = out * 5.5 + Vector3.UP * (1.5 if bone.begins_with("thigh") else 3.2) + spill


## Maximum, and already dead of it, on a floor that doesn't give. He's dead
## once: this is only what's left of him, thrown out low.
func _crush(man: Enemy, hit: BallisticHit) -> void:
	man._bleeders.clear()
	man.body.burst(Vector3.DOWN * 6.0, hit, _at)
	Sfx.play_at(&"gore_sever", _at, 2.0, 0.1)
	Gore.pool_under(_at + Vector3.UP * 0.2, 0.9)
	_splash(1.3)


# ------------------------------------------------------------------ marks

func _kind() -> String:
	return String(_mark) if _mark in [&"wood", &"metal", &"plaster"] else "brick"


## One mark, in what the floor is made of, and one ring of dust.
func _break_floor(ahead: Vector3) -> void:
	if not Fx.enabled:
		return
	var up := _at + _n * 0.035
	var color := _surface.particle_color
	Fx.explosion_fx().shockwave(up, _n, ground.cfg.stomp_radius)
	var lamp := Gore.lamp_light(_at + _n * 0.2)
	match _mark:
		&"stone":
			Fx.craters().ground(_at, _n, cfg.slam_crater, ahead, lamp)
			Fx.debris(up + _n * 0.06, _n * 3.4, color, 0.06, 9, 3.2)
			Fx.debris(up, _n * 2.0, GRIT, 0.03, 9, 4.4)
			Fx.puff(&"dust", up, _n, color, 14, 0.5)
		&"wood":
			Fx.dents().stamp_floor(&"wood", _at, _n, _grain(ahead), 1.7, 1.0, lamp)
			Fx.puff(&"splinters", up, _n, color, 26, 1.1)
			Fx.debris(up + _n * 0.06, _n * 3.8, color, 0.055, 12, 3.2, &"wood")
		&"metal":
			Fx.dents().stamp_floor(&"metal", _at, _n, ahead, 1.7, 1.0, lamp)
			Fx.puff(&"sparks", up, _n, Color(1, 0.75, 0.45), 26, 1.2)
			Fx.debris(up + _n * 0.05, _n * 4.2, BRASS, 0.022, 8, 4.0, &"sheet_metal")
		&"carpet":
			# It holds together. What's been walked into it for years comes out.
			Fx.puff(&"dust", up, _n, GRIT, 34, 1.0)
		_:
			# Earth, cloth, board: it goes in, and what comes up is soft.
			Fx.puff(&"dust", up, _n, color, 30, 0.9)
			Fx.debris(up + _n * 0.06, _n * 3.0, color, 0.05, 12, 3.4, &"earth")


## Boards run one way or the other. Nearest the swing looks right.
func _grain(ahead: Vector3) -> Vector3:
	return Vector3.RIGHT if absf(ahead.x) > absf(ahead.z) else Vector3.BACK


## Under a sweep: a streak the way he went, on the floor he left.
func _blood_of(at: Vector3, way: Vector3) -> void:
	if not Gore.is_on():
		return
	Gore.spray(at, way + Vector3.UP * 0.22, 1.1, 10)
	var ray := PhysicsRayQueryParameters3D.create(at + way * 0.5, at + way * 0.5 + Vector3.DOWN * 2.2, HunterKiller.COVER)
	var hit := robot.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		var on: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		Gore.splat(on, n, 0.85, way)


## Under a slam: short and low, all round it.
func _splash(much: float) -> void:
	if not Gore.is_on():
		return
	Gore.splat(_at, _n, 0.9 * much)
	for i: int in 5:
		var out := robot.global_basis.z.rotated(Vector3.UP, TAU * (i + 0.5) / 5.0)
		Gore.spray(_at + _n * 0.16, out + Vector3.UP * 0.32, 0.8 * much, 4)
