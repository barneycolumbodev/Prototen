class_name ThrownMelee
extends Node3D
## A thrown melee weapon (Fire Axe or Chinese Cleaver, LT + RT; docs/design.md §5.7d).
## Flies along a ballistic arc while spinning rapidly, sweeps continuous raycasts
## against hitboxes and world geometry each tick (never tunnelling), deals heavy
## strength-and-weight-scaled locational damage (with dismemberment on head/limbs),
## and physically sticks into the struck enemy or wall (re-snatchable from walls!).

const MAX_FLIGHT_TIME: float = 4.0

var data: MeleeWeaponData
var thrower: Player
var velocity: Vector3 = Vector3.ZERO
var _visual: Node3D
var _spin_angle: float = 0.0
var _flight_t: float = 0.0
var _stuck: bool = false
var _stuck_t: float = 0.0
var _wobble_t: float = 0.0
var _stuck_base_basis: Basis = Basis.IDENTITY
var _strength: float = 1.0
var _melee_power: float = 1.0
var _cfg: SnatchConfig


static func launch(p_data: MeleeWeaponData, p_thrower: Player, origin: Vector3, dir: Vector3,
		cfg: SnatchConfig = null) -> ThrownMelee:
	var tm: ThrownMelee = ThrownMelee.new()
	tm.name = "ThrownMelee_%s" % String(p_data.weapon_id)
	tm.data = p_data
	tm.thrower = p_thrower
	tm._cfg = cfg if cfg else preload("res://data/player/snatch_default.tres")
	tm._strength = p_thrower.body.usable_strength() if p_thrower and p_thrower.body else 1.0
	tm._melee_power = p_thrower.body.stat(&"melee_power") if p_thrower and p_thrower.body else 1.0
	var spd: float = p_data.throw_speed * sqrt(clampf(tm._strength, 0.6, 2.2))
	var inherit: Vector3 = p_thrower.velocity * 0.25 if p_thrower else Vector3.ZERO
	tm.velocity = dir.normalized() * spd + Vector3.UP * 1.15 + inherit
	var level: Node = p_thrower.get_parent() if p_thrower and p_thrower.get_parent() else p_thrower.get_tree().root
	level.add_child(tm)
	tm.global_position = origin
	var right: Vector3 = dir.cross(Vector3.UP)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	tm.global_basis = Basis.looking_at(dir.normalized(), Vector3.UP)
	tm._build_visual()
	SmoothMotion.on(tm)
	return tm


func _build_visual() -> void:
	var ps: PackedScene = load(data.world_scene_path) as PackedScene
	if ps == null:
		return
	_visual = ps.instantiate() as Node3D
	# World weapon models face +X edge/barrel, +Y up, +Z right; align +X with flight forward (-Z).
	_visual.basis = Basis(Vector3.UP, PI * 0.5)
	add_child(_visual)


func _physics_process(delta: float) -> void:
	if _stuck:
		_stuck_t += delta
		if _wobble_t > 0.0:
			_wobble_t = maxf(_wobble_t - delta, 0.0)
			var w: float = sin(_wobble_t * 58.0) * (_wobble_t / 0.28) * 0.16
			basis = _stuck_base_basis * Basis(Vector3.RIGHT, w)
		if _stuck_t > 16.0:
			queue_free()
		return

	_flight_t += delta
	if _flight_t >= MAX_FLIGHT_TIME:
		queue_free()
		return

	var prev: Vector3 = global_position
	velocity.y -= data.throw_gravity * delta
	var next: Vector3 = prev + velocity * delta
	var hit: Dictionary = _sweep(prev, next)
	if not hit.is_empty():
		_on_impact(hit)
		return
	global_position = next
	if velocity.length_squared() > 0.1:
		var fwd: Vector3 = velocity.normalized()
		if absf(fwd.dot(Vector3.UP)) < 0.98:
			global_basis = Basis.looking_at(fwd, Vector3.UP)
	_spin_angle += data.throw_spin_speed * delta
	if _visual:
		var ax: Vector3 = data.throw_spin_axis.normalized() if data.throw_spin_axis.length_squared() > 0.001 else Vector3.BACK
		_visual.basis = Basis(Vector3.UP, PI * 0.5) * Basis(ax, _spin_angle)


func _sweep(from: Vector3, to: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var mask: int = Ballistics.LAYER_HITBOX | Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask)
	if thrower and is_instance_valid(thrower):
		q.exclude = [thrower.get_rid()]
	var res: Dictionary = space.intersect_ray(q)
	if not res.is_empty():
		return res
	# Generous 0.14 m blade-width secondary sweep against enemy hitboxes so close throws connect reliably.
	var dir: Vector3 = (to - from).normalized()
	var side: Vector3 = dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.95 else Vector3.RIGHT
	for off: Vector3 in [side * 0.11, -side * 0.11, Vector3.UP * 0.11, Vector3.DOWN * 0.11]:
		var q2: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + off, to + off, Ballistics.LAYER_HITBOX)
		if thrower and is_instance_valid(thrower):
			q2.exclude = [thrower.get_rid()]
		var r2: Dictionary = space.intersect_ray(q2)
		if not r2.is_empty():
			return r2
	return {}


func _on_impact(hit: Dictionary) -> void:
	var pos: Vector3 = hit["position"]
	var norm: Vector3 = hit["normal"]
	var col: Object = hit["collider"]
	var dir: Vector3 = velocity.normalized() if velocity.length_squared() > 0.01 else -global_basis.z

	# 1. Hit an enemy hitbox or armor plate or aerosol can or attack dog.
	var node: Node = col as Node
	if node:
		if node is AerosolCan:
			var can_hit: BallisticHit = BallisticHit.new()
			can_hit.point = pos
			can_hit.normal = norm
			can_hit.direction = dir
			can_hit.shooter = thrower
			(node as AerosolCan).on_ballistic_hit(can_hit)
			_stick_in_world(pos, dir, norm, null)
			return
		var target_node: Node = _resolve_target(node)
		var enemy: Enemy = target_node as Enemy
		var dog: AttackDog = target_node as AttackDog
		if enemy:
			_hit_enemy(enemy, node, pos, dir, norm)
			return
		if dog:
			_hit_dog(dog, pos, dir)
			return

	# 2. World / prop surface: stick cleanly as a retrievable SnatchableWeapon!
	_stick_in_world(pos, dir, norm, node)


func _resolve_target(node: Node) -> Node:
	if node is HitboxPart:
		return (node as HitboxPart).target
	var maybe_target: Variant = node.get(&"target")
	if maybe_target is Node:
		return maybe_target
	var cur: Node = node
	for _i: int in 8:
		if cur == null:
			break
		if cur is Enemy or cur is AttackDog:
			return cur
		cur = cur.get_parent()
	return null


func _hit_enemy(enemy: Enemy, col_node: Node, pos: Vector3, dir: Vector3, norm: Vector3) -> void:
	var zone: StringName = col_node.get_meta(&"zone", &"chest") if col_node.has_meta(&"zone") else &"chest"
	var is_plate: bool = col_node.get_meta(&"armor", false)
	var head: bool = zone == &"head" or zone == &"neck"
	var weight_k: float = pow(maxf(data.weight_kg, 0.3), 0.45)
	var dmg: float = data.throw_damage * _strength * _melee_power * weight_k * (data.throw_head_mult if head else 1.0)
	if is_plate and _strength < 1.35:
		# Deflects off steel chest plate with sparks unless high strength punches through!
		dmg *= 0.38
		Fx._emit(&"sparks", pos, norm, Color(1.0, 0.82, 0.45, 1.0), 16, 1.4)
		Sfx.play_at(&"impact_metal", pos, 1.0, 0.08)
		enemy.knock_back(dir * 5.0 + Vector3.UP * 1.2, thrower, dmg, 0.25)
		_bounce_as_snatchable(pos, (-dir * 0.4 + Vector3.UP * 0.8).normalized() * 4.0)
		return

	var lethal: bool = enemy.alive and (dmg >= enemy.health or (head and enemy.boss == null))
	var b_hit: BallisticHit = BallisticHit.new()
	b_hit.point = pos
	b_hit.normal = norm
	b_hit.direction = dir
	b_hit.shooter = thrower
	var dinfo: DamageInfo = DamageInfo.new()
	dinfo.amount = dmg
	dinfo.type = DamageInfo.Type.BLADE
	dinfo.impulse = 18.0 * weight_k
	dinfo.zone = zone
	dinfo.point = pos
	dinfo.normal = norm
	dinfo.source = thrower
	if head:
		dinfo.flags |= DamageInfo.Flags.HEADSHOT
	b_hit.damage = dinfo

	Sfx.play_at(&"melee_stick_flesh", pos, 3.0, 0.08)
	Gore.spurt(pos, -dir * 0.5 + Vector3.UP * 0.6, 5.5 if lethal else 3.5, 22 if lethal else 12, 4)
	Gore.spray(pos, dir, 1.8 if lethal else 1.1, 14 if lethal else 7)
	Gore.mist(pos, dir, 1.2 if lethal else 0.7)
	if enemy.body:
		enemy.body.add_wound(zone, pos, 0.045, true)
	if enemy.alive:
		if lethal:
			# Cleaver head/arm throw can sever on maximum gore!
			var did_sever: bool = false
			if Gore.is_maximum() and enemy.boss == null and data.power_sever_bonus > 0.6 and (head or zone in [&"r_upper_arm", &"l_upper_arm", &"r_forearm", &"l_forearm"]):
				var seg: StringName = &"head" if head else (&"upper_arm_R" if zone == &"r_upper_arm" else (&"upper_arm_L" if zone == &"l_upper_arm" else (&"forearm_R" if zone == &"r_forearm" else &"forearm_L")))
				did_sever = enemy.sever(seg, dir * 5.0 + Vector3.UP * 2.5, false, b_hit, zone)
			if enemy.alive:
				enemy.health = 0.0
				enemy.velocity += dir * (5.5 * weight_k) + Vector3.UP * 1.4
				enemy.die(b_hit, zone, &"melee_throw")
			if did_sever:
				_bounce_as_snatchable(pos, dir * 2.0 + Vector3.UP * 3.0)
				EventBus.target_hit.emit(&"kill", b_hit)
				EventBus.melee_weapon_hit.emit(enemy, &"throw", true)
				TimeControl.hitstop(0.065, 0.08)
				return
		else:
			enemy.bleed_dps = maxf(enemy.bleed_dps, 14.0)
			enemy.knock_back(dir * (5.5 * weight_k) + Vector3.UP * 1.0, thrower, dmg, 0.35)
		EventBus.target_hit.emit(&"kill" if not enemy.alive else (&"headshot" if head else &"hit"), b_hit)
		EventBus.melee_weapon_hit.emit(enemy, &"throw", not enemy.alive)
	else:
		if enemy.body:
			enemy.body.push_bone(zone, dir * 18.0, pos)

	TimeControl.hitstop(0.065 if lethal else 0.04, 0.08)
	# Stick physically into the struck bone attachment (follows the falling ragdoll or living enemy!).
	var parent_attach: Node3D = col_node.get_parent() as Node3D
	if parent_attach and is_instance_valid(parent_attach) and not (enemy.body and enemy.body.gibbed):
		_attach_to_node(parent_attach, pos, dir)
	else:
		queue_free()


func _hit_dog(dog: AttackDog, pos: Vector3, dir: Vector3) -> void:
	var dmg: float = data.throw_damage * _strength * _melee_power
	dog.strike(dmg, dir * 8.0 + Vector3.UP * 2.0, thrower)
	Sfx.play_at(&"melee_stick_flesh", pos, 2.0, 0.08)
	Gore.spray(pos, dir, 1.4, 10)
	var b_hit: BallisticHit = BallisticHit.new()
	b_hit.shooter = thrower
	EventBus.target_hit.emit(&"kill" if not dog.alive else &"hit", b_hit)
	EventBus.melee_weapon_hit.emit(dog, &"throw", not dog.alive)
	_bounce_as_snatchable(pos, dir * 2.0 + Vector3.UP * 3.2)


func _attach_to_node(parent_node: Node3D, world_pos: Vector3, dir: Vector3) -> void:
	_stuck = true
	_wobble_t = 0.28
	var embed_pos: Vector3 = world_pos - dir * 0.06
	var up_v: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	var embed_basis: Basis = Basis.looking_at(dir, up_v)
	if _visual:
		_visual.basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, -0.35)
	get_parent().remove_child(self)
	parent_node.add_child(self)
	global_position = embed_pos
	global_basis = embed_basis
	_stuck_base_basis = basis


func _stick_in_world(pos: Vector3, dir: Vector3, norm: Vector3, _col: Node) -> void:
	Sfx.play_at(&"melee_stick_world", pos, 1.0, 0.08)
	Fx._emit(&"sparks", pos, norm, Color(1.0, 0.85, 0.55, 1.0), 8, 0.8)
	# Replace with a pinned SnatchableWeapon so the player can pull it back out of the wall with RB!
	var ps: PackedScene = load(data.world_scene_path) as PackedScene
	if ps:
		var sw: SnatchableWeapon = SnatchableWeapon.new()
		sw.collision_layer = Ballistics.LAYER_DEBRIS
		sw.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(0.36, 0.12, 0.04)
		cs.shape = box
		sw.add_child(cs)
		var mesh_root: Node3D = ps.instantiate() as Node3D
		mesh_root.basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, -0.35)
		sw.add_child(mesh_root)
		var level: Node = get_parent() if get_parent() else get_tree().root
		level.add_child(sw)
		sw.global_position = pos - dir * 0.08
		var up_w: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
		sw.global_basis = Basis.looking_at(dir, up_w)
		sw.configure(data.weapon_id, _cfg, false, true)
	queue_free()


func _bounce_as_snatchable(pos: Vector3, vel: Vector3) -> void:
	var ps: PackedScene = load(data.world_scene_path) as PackedScene
	if ps:
		var sw: SnatchableWeapon = SnatchableWeapon.new()
		sw.collision_layer = Ballistics.LAYER_DEBRIS
		sw.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
		sw.mass = data.weight_kg
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(0.36, 0.12, 0.04)
		cs.shape = box
		sw.add_child(cs)
		var mesh_root: Node3D = ps.instantiate() as Node3D
		sw.add_child(mesh_root)
		var level: Node = get_parent() if get_parent() else get_tree().root
		level.add_child(sw)
		sw.global_position = pos + Vector3.UP * 0.1
		sw.linear_velocity = vel
		sw.angular_velocity = Vector3(randf_range(-10, 10), randf_range(-6, 6), randf_range(-10, 10))
		sw.configure(data.weapon_id, _cfg, true, false)
	queue_free()
