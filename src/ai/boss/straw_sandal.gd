class_name StrawSandal
extends BossBrain
## The courier alternates the side of his approach after every throw.
## The raised arm is a tell. The knife commits to that line before release.

var cloaked: bool = false
var _reveal: float = 0.0
var _side: float = 1.0
var _flank: Vector3 = Vector3.INF
var _shroud := ShaderMaterial.new()
var _skin: MeshInstance3D
var _blade: MeshInstance3D
var _rain: bool = false


func setup() -> void:
	super.setup()
	_cool_cannon = cfg.cannon_charge
	_skin = e.body._meshes[&"triad"]
	_shroud.shader = preload("res://src/ai/boss/shroud.gdshader")
	_blade = FieldKit.fit(e.body.bone_attachment(&"hand.L"), &"Blade")
	_rain = e.get_tree().has_group(&"rain")


func status_text() -> String:
	if phase == Phase.THROW:
		return "KNIFE   /   SIDESTEP"
	return "SHROUDED" if cloaked else "EXPOSED"


func _cloak(on: bool) -> void:
	if on != cloaked:
		cloaked = on
		_skin.material_override = _shroud if on else e.body.material
		_blade.material_override = _shroud if on else null
		if e.body.gun:
			e.body.gun.visible = not on
	if on:
		var strength: float = 0.22 + (0.23 if _rain else 0.0) + minf(e.velocity.length() * 0.05, 0.38)
		_shroud.set_shader_parameter(&"shimmer", strength + sin(_t * 24.0) * 0.1)


func reveal(seconds: float) -> void:
	_reveal = maxf(seconds, _reveal)
	_cloak(false)


func on_hurt(damage: float, hit: BallisticHit) -> void:
	super.on_hurt(damage, hit)
	reveal(cfg.reveal_seconds)


func _cancel() -> void:
	super._cancel()
	e.body.cancel_chop()
	reveal(cfg.reveal_seconds)


func decide() -> void:
	var p := e.combat_target()
	if not p or phase != Phase.HUNT:
		return
	var target: Vector3 = p.global_position if e.sees_player else e.last_known
	if not target.is_finite():
		return
	var d: float = e.global_position.distance_to(target)
	if e.sees_player and d >= cfg.cannon_min and d <= cfg.cannon_max and _cool_cannon <= 0:
		_enter(Phase.THROW)
		_locked = false
		_struck = false
		_aim_at = _aim_point()
		e._stop()
		reveal(cfg.cannon_charge + 0.35)
		e.body.play_chop(cfg.cannon_charge)
		Sfx.play_at(&"boss_swing", e.body.head_position())
		return
	if _flank.is_finite() and d > cfg.swing_commit and _t < 1.65 \
			and e.global_position.distance_to(_flank) > 1.8:
		e._go(_flank)
	else:
		e._go(target)


func act(delta: float) -> void:
	_tick_timers(delta)
	var p := e.combat_target()
	if p == null:
		return
	_reveal -= delta
	_cloak(phase == Phase.HUNT and _reveal <= 0.0 and not e.is_burning()
			and not _player().body.loadout.has_part(&"ir3_thermographic_retinas"))
	match phase:
		Phase.HUNT:
			e.body.set_stance(&"loco")
			_look(p, 0.45, delta, e.velocity.length() < 0.5)
			if _cool_swing <= 0.0 and e.global_position.distance_to(p.global_position) <= cfg.swing_commit and _clear_to(p):
				reveal(cfg.swing_windup + 0.6)
				swings += 1
				_struck = false
				_swished = false
				_enter(Phase.SWING)
				e._stop()
				e.body.play_chop(cfg.swing_windup)
		Phase.SWING:
			_swing_frame(p, delta)
		Phase.THROW:
			if not _locked:
				_turn_to(p, cfg.turn_deg, delta)
				_aim_at = _aim_point()
				_locked = _t >= cfg.cannon_charge - cfg.cannon_lock
			if not _struck and _t >= cfg.cannon_charge:
				_struck = true
				shots += 1
				var knife := Knife.new()
				knife.thrower = e
				knife.victim = p
				e.get_parent().add_child(knife)
				knife.global_position = e.body.bone_position(&"hand.R")
				knife.velocity = knife.global_position.direction_to(_aim_at) * cfg.knife_speed
				knife.damage = cfg.knife_damage
				SmoothMotion.on(knife)
			if _t >= cfg.cannon_charge + 0.32:
				_side *= -1.0
				var axis: Vector3 = _flat(e.global_position - e.last_known).normalized()
				_flank = e.squad.flank_point(e.last_known, axis, _side)
				_cool_cannon = cfg.cannon_cooldown * (cfg.rage_cooldown_scale if enraged else 1.0)
				_enter(Phase.HUNT)
				e._think = 0.0
		Phase.STAGGER:
			if _t >= cfg.stagger_time:
				_enter(Phase.HUNT)
				e._think = 0.0


class Knife extends Node3D:
	var thrower: Enemy
	var victim: CharacterBody3D
	var velocity: Vector3
	var damage: float
	var age: float = 0.0
	var blade: MeshInstance3D

	func _ready() -> void:
		blade = FieldKit.fit(self, &"Blade", Vector3(0, -0.25, 0))

	func _physics_process(delta: float) -> void:
		age += delta
		if age > 2.0 or not is_instance_valid(thrower) or not thrower.alive or thrower.boss.is_down():
			queue_free()
			return
		rotate_x(delta * 25.0)
		var end: Vector3 = global_position + velocity * delta
		var q := PhysicsRayQueryParameters3D.create(global_position, end,
				Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_PLAYER)
		if victim is HunterKiller:
			q.collision_mask |= Ballistics.LAYER_HITBOX
			q.exclude = thrower.ballistic_exclude()
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var collider: Object = hit["collider"]
			var part := collider as HitboxPart
			if victim is HunterKiller and part and part.target == victim and (victim as HunterKiller).hacked:
				Enemy.hit_hunter(victim as HunterKiller, thrower, damage, velocity.normalized(), DamageInfo.Type.BLADE)
			elif victim is Player and hit["collider"] == victim:
				(victim as Player).on_melee_hit(thrower, damage, velocity.normalized())
			Sfx.play_at(&"impact_steel", global_position)
			queue_free()
		else:
			global_position = end
