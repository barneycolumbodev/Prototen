class_name Ravager
extends HunterKiller
## HK Mark 50 "Ravager" (docs/design.md §8.8l). The next generation: no gun, an
## ape's frame, and tiles that shrug off rounds, rails and plasma alike. You
## don't shoot it to pieces. You take it with the RK-8, and then it's the most
## machine you've ever had your hands in.
##
## Its pilot and its own mind press the same buttons (RavagerOrders).
## RavagerMoves turns them into motion and blows, RavagerGrip has whoever is in
## its hands, RavagerKills finishes them. This file is the chassis: what gets
## through the tiles, the link, and how it all steps together.

const RAVAGER_RIG := preload("res://src/ai/hk50/hk50.tscn")
const TREAD: Array[StringName] = [&"hk50_knuckle", &"hk50_knuckle", &"hk50_step", &"hk50_step"]

var ravager: RavagerConfig
var body: HK50
var orders := RavagerOrders.new()
var moves: RavagerMoves
var grip: RavagerGrip
var kills: RavagerKills
var brain: RavagerBrain
## Its link has burned out its head: seconds since.
var burning := -1.0
## On its own its head runs hotter than it can stand: seconds until it burns out.
var alone_left := INF
## Let go early, it fights on alone this much longer.
var loose_left := 0.0

var _tendons: Dictionary[HitboxPart, float] = {}
var _spin := 0.0
var _hands := AugHit.weapon_named("HK-50 Ravager")
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	config = preload("res://data/enemies/hk50.tres")
	ravager = config as RavagerConfig
	hull = Vector2(0.46, 1.72)
	_rng.randomize()


func _assemble() -> void:
	body = RAVAGER_RIG.instantiate() as HK50
	rig = body
	add_child(rig)
	rig.set_physics_process(false)
	kit = RavagerFrame.new(rig._skeleton)
	floor_max_angle = deg_to_rad(52.0)
	_eye = _zone("Scanner", Vector3(0, 0.05, 0.12), Vector3(0.32, 0.26, 0.26))
	chest = _zone("Thorax", Vector3(0, 0.36, 0.0), Vector3(0.66, 0.72, 0.46))
	_zone("Lumbar", Vector3(0, 0.12, 0.0), Vector3(0.36, 0.34, 0.30))
	_zone("Pelvis", Vector3(0, -0.02, 0.0), Vector3(0.42, 0.30, 0.32))
	for side: String in [".L", ".R"]:
		var x := 1.0 if side == ".L" else -1.0
		_zone("Mantle" + side, Vector3(x * 0.20, 0, 0.0), Vector3(0.44, 0.34, 0.36))
		_zone("Biceps" + side, Vector3(x * 0.09, -0.30, -0.02), Vector3(0.24, 0.62, 0.26))
		_zone("Forearm" + side, Vector3(x * 0.03, -0.36, 0.08), Vector3(0.24, 0.66, 0.26))
		_zone("Thigh" + side, Vector3(x * 0.06, -0.20, 0.08), Vector3(0.26, 0.48, 0.30))
		_zone("Shin" + side, Vector3(0, -0.20, -0.08), Vector3(0.20, 0.44, 0.24))
		# The bare cable behind the joint, where the tiles have to open.
		for joint: Array in [["Forearm", Vector3(x * 0.02, 0.0, -0.13), Vector3(0.17, 0.24, 0.12)],
				["Shin", Vector3(x * 0.0, 0.0, -0.14), Vector3(0.17, 0.24, 0.12)]]:
			var bone: String = joint[0]
			var at: Vector3 = joint[1]
			var size: Vector3 = joint[2]
			_tendons[_zone(bone + side, at, size)] = 0.0
	body.tread.connect(_on_tread)
	moves = RavagerMoves.new(self)
	grip = RavagerGrip.new(self)
	kills = RavagerKills.new(self)
	brain = RavagerBrain.new(self)
	for cue: StringName in [&"hk50_step", &"hk50_knuckle", &"hk50_servo", &"hk50_piston", &"hk50_creak", &"hk50_roar", &"hk50_huff",
			&"hk50_swing", &"hk50_blow", &"hk50_slam", &"hk50_grab", &"hk50_leap", &"hk50_burnout", &"hk50_crater", &"hk50_rubble", &"hk09_order"]:
		Sfx.bank(cue)


# ------------------------------------------------------------------ who's who

func designation() -> String:
	return config.designation


func grappleable() -> bool:
	return false


func contact_range() -> float:
	return 1.5


func gauge() -> float:
	return moves.rage_left / ravager.rage_seconds if moves.rage_left > 0.0 else 1.0 - moves.rage_wait / ravager.rage_pause


func rail_ready() -> float:
	return 1.0


func cycle() -> float:
	return 0.1


func pilot_view() -> PilotView:
	return RavagerView.new()


func make_pilot() -> HK09Pilot:
	return RavagerPilot.new()


func operational() -> bool:
	return super() and burning < 0.0


## Even with its hand round your neck: that's what the key is for.
func hackable() -> bool:
	return operational() and not hacked and not is_queued_for_deletion() \
			and is_instance_valid(player) and not player.dead and not player.piloting


func is_threat() -> bool:
	return not hacked and operational()


## Its pilot looks past whoever it's holding.
func ballistic_exclude() -> Array[RID]:
	var rids := super()
	for man: Enemy in [grip.hand, grip.tail] if grip else []:
		if man:
			for part: HitboxPart in man.body.hitboxes.values():
				rids.append(part.get_rid())
	return rids


## Everyone it's fighting now. Rampaging on its own it isn't careful about the
## triads either (`everyone`).
func foes(everyone := false) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if hacked or everyone:
		for n: Node in Enemy.in_reach(get_tree()):
			if n != self and n is Node3D and not (n is HunterKiller and (n as HunterKiller).hacked == hacked):
				out.append(n as Node3D)
	if not hacked:
		if is_instance_valid(player) and not player.dead and not player.piloting:
			out.append(player)
		for n: Node in get_tree().get_nodes_in_group(&"hacked_hunters"):
			out.append(n as Node3D)
	return out


## The middle of him, or nowhere if he can't be hit any more.
func heart(who: Node3D) -> Vector3:
	var man := who as Enemy
	if man:
		return man.body.chest_position() if man.alive and not man.in_scene else Vector3.INF
	var bot := who as HunterKiller
	if bot:
		return bot.chest_position() if bot.operational() else Vector3.INF
	var dog := who as AttackDog
	if dog:
		return dog.chest_position() if dog.alive else Vector3.INF
	var you := who as Player
	if you:
		return you.camera().global_position - Vector3.UP * 0.35 if not you.dead else Vector3.INF
	var dummy := who as TargetDummy
	return (dummy.parts[&"chest"] as Node3D).global_position if dummy else Vector3.INF


# ------------------------------------------------------------------ the tiles

func _share(part: HitboxPart, hit: BallisticHit) -> float:
	var share := ravager.share_bullet
	match hit.damage.type:
		DamageInfo.Type.EXPLOSIVE:
			return ravager.share_blast
		DamageInfo.Type.FIRE:
			return ravager.share_heat
		DamageInfo.Type.BLUNT, DamageInfo.Type.BLADE, DamageInfo.Type.FALL:
			share = ravager.share_blunt
		DamageInfo.Type.EMP:
			share = ravager.share_eyes
		_:
			if hit.weapon and hit.weapon.plasma:
				share = ravager.share_heat
			elif hit.weapon and (hit.weapon.is_rail() or hit.weapon.beam_trail_time > 0.0):
				share = ravager.share_rail
	if part == _eye:
		return maxf(share, ravager.share_eyes)
	if _tendons.has(part):
		return maxf(share, ravager.share_tendon)
	if part == chest and moves.rage_left > 0.0 and hit.direction.dot(global_basis.z) > 0.25:
		return maxf(share, ravager.share_gills)
	return share


func on_part_hit(part: HitboxPart, hit: BallisticHit) -> void:
	if not operational() or hit.shooter == self or hit.result == BallisticHit.Result.RICOCHET:
		return
	hit.damage.amount *= _share(part, hit)
	if hit.weapon and hit.weapon.shard:
		hit.damage.amount *= hit.weapon.shard.machine_scale
	if hit.damage.amount <= 0.0:
		return
	_since_hit = 0.0
	rig.healing(false)
	_set_health(health - hit.damage.amount)
	impulse(clampf(hit.damage.amount / config.health * 4.0, 0.03, 0.5))
	body.jolt(global_basis.inverse() * hit.direction * clampf(hit.damage.impulse * 0.004, 0.02, 0.5))
	EventBus.damage_applied.emit(hit.damage, self)
	if health <= 0.0:
		_give_out(hit)
		return
	EventBus.target_hit.emit(&"headshot" if part == _eye else &"armor", hit)
	if _tendons.has(part) and moves.rage_left <= 0.0:
		_tendons[part] += hit.damage.amount
		if _tendons[part] >= ravager.tendon_break:
			_tendons[part] = 0.0
			_buckle(part)


## Enough through one bare tendon and that limb is gone for a second: long
## enough to get the key on it.
func _buckle(part: HitboxPart) -> void:
	var bone: String = part.get_meta(&"bone")
	Fx.debris(part.global_position, -global_basis.z * 1.4 + Vector3.UP, Color(0.2, 0.2, 0.21), 0.02, 9, 1.6)
	Fx.vent_steam(part.global_position, Vector3.UP, 0.7)
	Sfx.play_at(&"hk50_creak", part.global_position, 4.0)
	Sfx.play_at(&"impact_metal", part.global_position, 4.0)
	moves.buckle(&"ArmDown" if bone.begins_with("Forearm") else &"LegDown")


func _give_out(hit: BallisticHit) -> void:
	brain.let_you_go()
	kills.cut()
	grip.drop_all()
	if hacked:
		_cut_link()
	_die(hit)


## A dropkick only rocks it, and only a strong one.
func dropkick(away: Vector3, mass: float, strength: float, impact: float) -> bool:
	if not operational() or mass < config.min_mass_kg or strength < config.min_strength or impact < config.min_impact:
		return false
	moves.stagger(away * config.stagger_speed)
	return true


func shield_impact(direction: Vector3, push: float) -> void:
	if operational():
		_shield_push = direction.slide(Vector3.UP) * push * 0.08


func displace() -> void:
	brain.let_you_go()
	_displaced_tick = Engine.get_physics_frames()
	_shield_push = Vector3.ZERO
	grip.drop_all()
	moves.stagger(Vector3.ZERO)


func struggle(_pressure_now: float) -> void:
	pass


func release(_escaped: bool) -> void:
	pass


# ------------------------------------------------------------------ the link

func hack(mark: int, duration: float, transfer: RequisitionTransfer = null) -> bool:
	brain.let_you_go()
	if not super(mark, duration, transfer):
		return false
	orders.clear()
	moves.reset()
	body.lamps = 1.0
	Sfx.play_at(&"hk50_huff", head_position(), 2.0)
	if pilot:
		RadioDirector.queue_line(&"ravager_taken", RadioDirector.Priority.DEBUT)
	return true


func _enter(next: State) -> void:
	state = next
	_time = 0.0


## Let go, or out of time. It never goes back to them: with link left in the
## cell it fights on alone for a moment, then its head burns out.
func end_hack() -> void:
	if not hacked:
		return
	if kills.busy():
		kills.cut()
	if link_left > 0.4 and pilot and is_instance_valid(player) and not player.dead and health > 0.0:
		loose_left = minf(ravager.loose_seconds, link_left)
		grip.drop_all()
		_unseat()
		link_mark = 1
		link_left = loose_left
		link_duration = loose_left
		orders.clear()
		Sfx.play_at(&"hk50_roar", head_position(), 1.0)
		return
	_cut_link()
	_burn_out()


## The fight it was let in for is over.
func spend() -> void:
	kills.cut()
	_cut_link()
	_burn_out()


func _cut_link() -> void:
	grip.drop_all()
	_unseat()
	link_mark = 0
	link_left = 0.0
	remove_from_group(&"hacked_hunters")


## The operative comes off its back at a run, gun up, not back where they left.
func _unseat() -> void:
	if not pilot:
		return
	var out := _landing()
	if out.is_finite():
		player._link_origin = out
	var way := -orders.heading() if orders.move.length() < 0.3 else -orders.move.normalized()
	pilot.release()
	pilot = null
	if out.is_finite():
		player.velocity = way * ravager.eject_speed + Vector3.UP * ravager.eject_up


## Ground near it that a man can stand on and walk away from.
func _landing() -> Vector3:
	var map := nav.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return global_position if is_on_floor() else Vector3.INF
	var near := NavigationServer3D.map_get_closest_point(map, global_position)
	if near.distance_to(global_position) > 4.0:
		return Vector3.INF
	return near + Vector3.UP * 0.05


func _burn_out() -> void:
	if burning >= 0.0 or not alive or not is_inside_tree():
		return
	burning = 0.0
	remove_from_group(&"enemies")
	remove_from_group(&"aim_assist_targets")
	moves.reset()
	body.act(&"Burnout", 0.12)
	Sfx.play_at(&"hk50_burnout", chest_position(), 4.0)


func _step_burnout(delta: float) -> void:
	burning += delta
	var length := HK50.SHEET.length(&"Burnout")
	var dark := HK50.SHEET.at(&"Burnout", "dark")
	velocity = Vector3(move_toward(velocity.x, 0.0, 26.0 * delta), velocity.y - ravager.gravity * delta, move_toward(velocity.z, 0.0, 26.0 * delta))
	move_and_slide()
	if body.at < length - 0.02:
		body.step(delta, Vector3.ZERO, 0.0, true)
	# The wire runs white hot, then nothing.
	body.rage = clampf(burning / dark, 0.0, 1.0) * 1.7 if body.at < dark else move_toward(body.rage, 0.0, delta * 3.0)
	body.lamps = (1.0 if fmod(burning * 13.0, 1.0) > 0.4 else 0.25) if body.at < dark else 0.0
	if fmod(burning, 0.22) < delta and body.at < dark:
		body.vent(1.2)
		Fx.puff(&"sparks", head_position(), Vector3.UP, Color(1, 0.7, 0.4), 6, 0.7)
	if body.passed("down"):
		_thud(global_position, 0.9)
	if burning >= length:
		var last := BallisticHit.new()
		last.shooter = player
		last.weapon = _hands
		last.damage = DamageInfo.new()
		last.damage.source = player
		_wreck(last)


func _die(hit: BallisticHit) -> void:
	Fx.explosion(chest_position(), Vector3.UP, 1.2, false)
	body.act(&"Death", 0.08)
	Sfx.play_at(&"hk50_burnout", chest_position(), 4.0)
	_wreck(hit)


func _wreck(hit: BallisticHit) -> void:
	alive = false
	burning = -1.0
	for group: StringName in [&"enemies", &"aim_assist_targets", &"hunters"]:
		if is_in_group(group):
			remove_from_group(group)
	_enter(State.DEAD)
	collision_layer = 0
	for box: HitboxPart in hitboxes:
		box.collision_layer = 0
	if is_instance_valid(hit.shooter):
		EventBus.target_hit.emit(&"kill", hit)
	EventBus.killed.emit(self, hit.damage)
	died.emit()


func _fall(delta: float) -> void:
	velocity = Vector3(move_toward(velocity.x, 0.0, 22.0 * delta), velocity.y - ravager.gravity * delta, move_toward(velocity.z, 0.0, 22.0 * delta))
	if not is_on_floor():
		move_and_slide()
	body.lamps = maxf(0.0, body.lamps - delta * 1.6)
	body.rage = maxf(0.0, body.rage - delta)
	if body.acting and not body.done():
		body.step(delta, Vector3.ZERO, 0.0, true)
		if body.clip == &"Death" and body.passed("down"):
			_thud(global_position, 1.0)
	elif _time > 1.5 and is_on_floor():
		set_physics_process(false)
		body.blackout()
		get_tree().create_timer(12.0).timeout.connect(queue_free)


func _exit_tree() -> void:
	grip.drop_all()
	brain.let_you_go()
	kills.cut()
	super()


# ------------------------------------------------------------------ its step

func _physics_process(delta: float) -> void:
	if _displaced_tick == Engine.get_physics_frames():
		return
	_time += delta
	if not alive:
		_fall(delta)
		return
	if burning >= 0.0:
		_step_burnout(delta)
		return
	if hacked:
		if (not pilot or piloted) and not kills.busy():
			link_left -= delta
		var let_go := pilot and not pilot.transfer and Input.is_action_just_pressed(&"active_use") and not kills.busy()
		if link_left <= 0.0 or not is_instance_valid(player) or player.dead:
			link_left = minf(link_left, 0.0)
			end_hack()
			return
		if let_go:
			end_hack()
			return
		if pilot and pilot.transfer:
			return
	else:
		alone_left -= delta
		if alone_left <= 0.0 and not brain.has_you():
			_burn_out()
			return
	_regenerate(delta)
	for part: HitboxPart in _tendons:
		_tendons[part] = maxf(0.0, _tendons[part] - ravager.tendon_heal * delta)
	orders.pass_time(TimeControl.real_delta(delta), ravager.buffer)
	if piloted:
		pilot.read(TimeControl.real_delta(delta))
	else:
		brain.think(delta)
	if kills.busy():
		kills.step(delta)
	else:
		_turn(delta)
		moves.step(delta)
		velocity += _shield_push
		_shield_push = _shield_push.move_toward(Vector3.ZERO, 13.0 * delta)
		moves.fence(delta)
		var before := velocity
		move_and_slide()
		moves.after(before, delta)
		body.gaze = orders.aim if not piloted else Vector3.INF
		body.step(delta, get_real_velocity(), _spin, is_on_floor())
		moves.strike()
		kills.answer()
	grip.step(delta)
	if pilot:
		pilot.frame(delta)


## A pilot's hull goes where the pilot looks. Its own mind turns it like the
## half ton it is.
func _turn(delta: float) -> void:
	var goal := orders.yaw + PI
	var was := rotation.y
	if piloted:
		rotation.y = goal
	elif not moves.committed():
		var speed := velocity.slide(Vector3.UP).length()
		rotation.y = rotate_toward(rotation.y, goal, delta * lerpf(config.turn_rate, config.sprint_turn_rate, clampf(speed / ravager.run_speed, 0.0, 1.0)))
	_spin = lerpf(_spin, wrapf(rotation.y - was, -PI, PI) / maxf(delta, 0.0001), 0.35)


# ------------------------------------------------------------------ what it does to people

## Lands one of its blows on somebody: `push` is where he goes (m/s, world).
func smash(who: Node3D, blow: RavagerBlow, push: Vector3, scale := 1.0) -> void:
	var at := heart(who)
	if not at.is_finite():
		return
	var way := push.normalized() if push.length() > 0.1 else global_basis.z
	var hurt := blow.damage * scale * (damage_scale() if not hacked else 1.0)
	var you := who as Player
	if you:
		if brain.has_you() or you.on_melee_hit(self, hurt * ravager.share_player, way.slide(Vector3.UP), minf(push.length(), 13.0)) > 0.0 and not you.dead:
			you.velocity.y = maxf(you.velocity.y, clampf(blow.lift, 0.0, 5.5))
			you.add_shake(0.6)
		return
	var dog := who as AttackDog
	if dog:
		dog.strike(hurt * 2.0, push, self)
		return
	var bot := who as HunterKiller
	if bot:
		AugHit.strike(bot.chest, _hands, self, at - way * 0.2, way, hurt * 1.4, push.length(), hurt, DamageInfo.Type.BLUNT, false)
		bot.shield_impact(way, push.length() * 4.0)
		Fx.puff(&"sparks", at - way * 0.3, -way, Color(1, 0.75, 0.45), 12, 1.0)
		Sfx.play_at(&"impact_metal", at, 5.0)
		return
	var man := who as Enemy
	if man:
		_smash_man(man, blow, push, hurt, at, way)
		return
	var dummy := who as TargetDummy
	if dummy:
		AugHit.strike(dummy.parts[&"chest"], _hands, self, at - way * 0.12, way, hurt, push.length(), hurt, DamageInfo.Type.BLUNT, false)


func _smash_man(man: Enemy, blow: RavagerBlow, push: Vector3, hurt: float, at: Vector3, way: Vector3) -> void:
	if grip.has(man):
		return
	if man.body.embedded():
		# Still in the wall: further in.
		man.body.drive_deeper(0.7)
		grip.hurt(man, hurt * 0.6, &"chest")
		WallEmbed.crack(null, at, -way, 1.0)
		Fx.puff(&"dust", at, -way, WallEmbed.DUST, 10, 0.7)
		Sfx.play_at(&"hk50_crater", at, -1.0)
		return
	var part: HitboxPart = man.parts.get(&"chest")
	man.disorient(0.2)
	AugHit.strike(part, _hands, self, at - way * 0.14, way, hurt, 14.0, 900.0, DamageInfo.Type.BLUNT, false)
	var over := way.cross(Vector3.UP).normalized() * -blow.spin
	if man.boss:
		man.body.flinch(way, 1.4, false)
		if man.alive:
			man.knock_back(push.slide(Vector3.UP) * 0.3, self, 0.0, 0.0)
		return
	if man.alive:
		if man.jet:
			man.jet.cut_out()
		if man.tumble.takes() or blow.crater > 0.0:
			man.send_flying(push, over, self, 0.4, 9.8, 1.7)
			man.tumble.hurled = blow.crater > 0.0
			man.tumble.spared = true
			man.tumble.men_lethal = 15.0
		else:
			man.launch(push, self, 0.4, 14.0, 90.0, 1.4, 0.0, push.length(), 40.0)
	else:
		man.throw_corpse(push, self)
		man.body.fling_spin(push, over)
		if _rng.randf() < blow.tear:
			_tear(man, push)
	man.body.crater_from = blow.crater
	Sfx.play_at(&"impact_flesh", at, 4.0)


## What was already dead doesn't all arrive together.
func _tear(man: Enemy, push: Vector3) -> void:
	if not Gore.is_maximum():
		return
	var loose: Array[StringName] = [&"upper_arm_L", &"upper_arm_R", &"head", &"shin_L", &"shin_R"]
	var seg := loose[_rng.randi() % loose.size()]
	man.sever(seg, push * 0.7 + Vector3.UP * 2.5, seg == &"head")


# ------------------------------------------------------------------ weight you can hear

func _on_tread(limb: int, load: float, at: Vector3) -> void:
	var running := load > 0.8 and limb < 2
	Sfx.play_at(TREAD[limb], at, lerpf(-11.0, 1.5, load) + (1.0 if not piloted else -2.0), 0.07)
	if limb < 2 and load > 0.5:
		Sfx.play_at(&"hk50_servo", chest_position(), lerpf(-15.0, -6.0, load), 0.08)
	if load > 0.5:
		var normal := get_floor_normal() if is_on_floor() else Vector3.UP
		Fx.puff(&"dust", at, normal, Color(0.42, 0.40, 0.37), 3 + int(5.0 * load), 0.3 + 0.3 * load)
		if running and _rng.randf() < 0.4:
			Fx.debris(at + Vector3.UP * 0.05, -velocity * 0.12 + Vector3.UP * 1.8, Color(0.33, 0.32, 0.30), 0.018, 3, 1.4)
	body.sink(0.16 * load * (1.0 if limb < 2 else 0.6))
	if pilot and pilot is RavagerPilot:
		(pilot as RavagerPilot).tread(limb, load)
	else:
		_shake(at, ravager.tread_shake * load, ravager.tread_range)


## Something heavy came down here.
func _thud(at: Vector3, load: float) -> void:
	Sfx.play_at(&"hk50_slam", at, lerpf(-6.0, 4.0, load), 0.05)
	Fx.puff(&"dust", at + Vector3.UP * 0.1, Vector3.UP, Color(0.42, 0.40, 0.37), 8 + int(14.0 * load), 0.7)
	body.sink(1.2 * load)
	impulse(0.35 + 0.65 * load)
	_shake(at, 0.5 * load, 20.0)


## A ring of broken ground.
func quake(at: Vector3, radius: float, load: float) -> void:
	var normal := get_floor_normal() if is_on_floor() else Vector3.UP
	if Fx.enabled:
		if kills.busy():
			# Its own camera is right behind this: no cloud to look through.
			Fx.explosion_fx().wall_ring(at + normal * 0.035, normal, radius * 0.7)
		else:
			Fx.explosion_fx().shockwave(at + normal * 0.035, normal, radius)
		Fx.debris(at + normal * 0.1, normal * 4.2, Color(0.36, 0.35, 0.33), 0.035, 10 + int(10.0 * load), 3.4)
	_thud(at, load)
	EventBus.blast_heard.emit(self, at, config.command_radius)


func _shake(at: Vector3, most: float, reach: float) -> void:
	if piloted or not is_instance_valid(player):
		return
	var near := 1.0 - at.distance_to(player.global_position) / reach
	if near > 0.0:
		player.add_shake(most * near)
