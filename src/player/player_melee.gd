class_name PlayerMelee
extends Node
## R3 melee strike (CLAUDE.md §9.4). A short lunge, then a blow to the
## enemy nearest the centre of view within reach. How hard it lands comes
## from the body (docs/design.md §3.6): damage = config × melee_power ×
## usable strength; the shove = config × mass/100 × usable strength × impact
## (a heavy, strong, plated operative sends people flying, and past
## `lethal_push` breaks them); recovery ÷ melee_speed.

signal struck(target: Node, damage: float, push: float)

var player: Player
var cfg: MeleeConfig = preload("res://data/player/melee_default.tres")
## Seconds until the next strike can start.
var cooldown: float = 0.0
## Counting down to the blow landing (-1: no strike in progress).
var windup_left: float = -1.0
var _scripted: bool = false
## Multiplier on the shove from a running part (the fan shield: a shield bash).
var push_bonus: float = 1.0
## The first-person knife that plays the strike (null in bare tests without a camera).
var knife: KnifeViewmodel


func _ready() -> void:
	player = get_parent() as Player
	_make_knife.call_deferred()


func _make_knife() -> void:
	if player and cfg.knife_scene and player.camera() and cfg.knife_times.size() >= 2:
		knife = KnifeViewmodel.make(player, cfg)
		add_child(knife)


func _process(delta: float) -> void:
	if knife:
		knife.tick(delta * TimeControl.player_boost())


## 0..1: how far the gun is lowered out of the knife's way.
func gun_away() -> float:
	return knife.gun_away() if knife else 0.0


## Tests and demos: strike as if R3 was pressed.
func script_strike() -> void:
	_scripted = true


func damage() -> float:
	return cfg.damage * player.body.stat(&"melee_power") * player.body.usable_strength()


func push_speed() -> float:
	var b: BodyModel = player.body
	return cfg.push * (b.mass_kg / 100.0) * b.usable_strength() * b.stat(&"impact") * push_bonus


func recovery() -> float:
	return cfg.recovery / maxf(player.body.stat(&"melee_speed"), 0.1)


func _physics_process(delta: float) -> void:
	if player == null or player.body == null:
		return
	delta *= TimeControl.player_boost()
	cooldown -= delta
	var pressed: bool = _scripted or (player.input_enabled and not player.look_blocked and Input.is_action_just_pressed(&"melee"))
	_scripted = false
	# With a man in the Clinch, R3 is the knife in his neck (PlayerClinch).
	if player.clinch and player.clinch.blocks_moves():
		pressed = false
	if player.melee_weapon and player.melee_weapon.is_active():
		pressed = false
	if pressed and cooldown <= 0.0 and windup_left < 0.0 and not player.dead and not player.is_mantling() and not player.is_dropkicking():
		if BreachDoors.at_hand:
			_kick_door()
		else:
			_start()
	if windup_left >= 0.0:
		windup_left -= delta
		var t: Enemy = target()
		if t and cfg.lunge_speed > 0.0:
			var to: Vector3 = t.global_position - player.global_position
			to.y = 0.0
			if to.length() > 1.0:
				var dir: Vector3 = to.normalized()
				var along: float = Vector3(player.velocity.x, 0.0, player.velocity.z).dot(dir)
				if along < cfg.lunge_speed:
					player.velocity += dir * (cfg.lunge_speed - along)
		if windup_left < 0.0:
			_land()


## A shut door in reach (Deep Water): the boot instead of the knife.
func _kick_door() -> void:
	var doors: BreachDoors = player.get_tree().get_first_node_in_group(&"breach_doors") as BreachDoors
	if doors == null:
		return
	cooldown = doors.cfg.kick_cooldown
	doors.start_kick(player, BreachDoors.at_hand)


func _start() -> void:
	windup_left = cfg.windup / maxf(player.body.stat(&"melee_speed"), 0.1)
	cooldown = windup_left + recovery()
	player.stop_sprint()
	player.kick_view(cfg.windup_kick_deg)
	if knife:
		knife.play(player.body.stat(&"melee_speed"))
	Sfx.play_ui(&"mw7_swish", -7.0, 0.12)


## The living enemy the blow would land on, or null.
func target() -> Enemy:
	var cam: Camera3D = player.camera()
	var eye: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_basis.z
	var best: Enemy = null
	var best_score: float = INF
	for n: Node in Enemy.in_reach(player.get_tree()):
		var e: Enemy = n as Enemy
		if e == null or not e.alive:
			continue
		var at: Vector3 = e.global_position + Vector3.UP * 1.2
		var to: Vector3 = at - eye
		var d: float = to.length()
		if d > cfg.reach + 0.4:
			continue
		var ang: float = rad_to_deg(fwd.angle_to(to))
		if ang > cfg.cone_deg * 0.5 and d > 0.9:
			continue
		var score: float = ang + d * 10.0
		if score < best_score:
			best_score = score
			best = e
	return best


func _land() -> void:
	var e: Enemy = target()
	var cam: Camera3D = player.camera()
	var w: PlayerWeapon = player.weapon()
	var dog: AttackDog = dog_target() if e == null else null
	player.kick_view(cfg.camera_kick_deg * (1.0 if e or dog else 0.4))
	if dog:
		_land_on_dog(dog)
		return
	if e == null:
		return
	var dmg: float = damage()
	var push: float = push_speed()
	var stealth_takedown: bool = e.is_unaware() or e.is_flanked_by(player.global_position)
	if stealth_takedown:
		var stealth_mult: float = player.body.stat(&"stealth_damage") if player.body else 1.0
		dmg *= 2.5 * stealth_mult
	var dir: Vector3 = (e.global_position - player.global_position)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else -cam.global_basis.z
	var lethal: bool = push >= cfg.lethal_push or dmg >= e.health
	var hit_at: Vector3 = e.global_position + Vector3.UP * 1.3
	e.knock_back(dir * push + Vector3.UP * push * 0.3, player, 9999.0 if lethal else dmg, cfg.morale_loss, stealth_takedown)
	if stealth_takedown:
		# Quiet close-range alert only (4 m): never broadcasts a loud gunfire radius.
		if e.squad:
			for other: Enemy in e.squad.members:
				if is_instance_valid(other) and other.alive and other != e and other.global_position.distance_to(e.global_position) <= 4.0:
					other.last_known = e.global_position
					other.awareness = maxf(other.awareness, 0.8)
					if other.state == Enemy.State.IDLE and not other.passive:
						other._enter(Enemy.State.ALERT)
		Sfx.play_ui(&"headshot", -6.0, 0.04)
	if e.alive and player.snatch_config:
		e.try_pop_weapon(player, player.snatch_config.melee_strike_pop_chance)
	Sfx.play_at(&"impact_flesh", hit_at, -3.0 if stealth_takedown else 2.0, 0.08)
	Sfx.play_at(&"mw7_cut", hit_at, -4.0 if stealth_takedown else 0.0, 0.1)
	if knife:
		knife.cut(lethal)
	# The blood leaves along the slash: right to left across the view, a little down.
	var across: Vector3 = (-cam.global_basis.x - cam.global_basis.y * 0.35 + dir * 0.6).normalized()
	Gore.spray(hit_at, across, clampf(push / 8.0, 0.5, 2.0), 8 if lethal else 5)
	Gore.mist(hit_at, across, 1.0 if lethal else 0.6)
	TimeControl.hitstop(cfg.hitstop_time * (1.6 if lethal else 1.0), cfg.hitstop_scale)
	Rumble.pulse(cfg.rumble, Rumble.Rank.HIT)
	EventBus.slide_impact.emit(e, push)
	struck.emit(e, dmg, push)


## An attack dog in reach of the blow (low: judged on the flat, not by the
## view's pitch, so a dog at your shins is struck while you look ahead), or null.
func dog_target() -> AttackDog:
	var cam: Camera3D = player.camera()
	var fwd: Vector3 = -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var best: AttackDog = null
	var best_score: float = INF
	for n: Node in player.get_tree().get_nodes_in_group(&"dogs"):
		var d: AttackDog = n as AttackDog
		if d == null or not d.alive:
			continue
		var to: Vector3 = d.chest_position() - player.global_position
		to.y = 0.0
		var dist: float = to.length()
		if dist > cfg.reach + 0.5:
			continue
		var ang: float = rad_to_deg(fwd.angle_to(to)) if dist > 0.05 else 0.0
		if ang > cfg.cone_deg * 0.5 and dist > 0.9:
			continue
		var score: float = ang + dist * 10.0
		if score < best_score:
			best_score = score
			best = d
	return best


func _land_on_dog(d: AttackDog) -> void:
	var cam: Camera3D = player.camera()
	var dmg: float = damage()
	var push: float = push_speed()
	var dir: Vector3 = d.global_position - player.global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else -cam.global_basis.z
	var lethal: bool = push >= cfg.lethal_push or dmg >= d.health
	var hit_at: Vector3 = d.chest_position()
	d.strike(9999.0 if lethal else dmg, dir * push * 0.8, player)
	Sfx.play_at(&"impact_flesh", hit_at, 2.0, 0.08)
	Sfx.play_at(&"mw7_cut", hit_at, 0.0, 0.1)
	if knife:
		knife.cut(lethal)
	var across: Vector3 = (-cam.global_basis.x - cam.global_basis.y * 0.35 + dir * 0.6).normalized()
	Gore.spray(hit_at, across, clampf(push / 8.0, 0.5, 2.0), 8 if lethal else 5)
	Gore.mist(hit_at, across, 1.0 if lethal else 0.6)
	TimeControl.hitstop(cfg.hitstop_time * (1.6 if lethal else 1.0), cfg.hitstop_scale)
	Rumble.pulse(cfg.rumble, Rumble.Rank.HIT)
	struck.emit(d, dmg, push)
