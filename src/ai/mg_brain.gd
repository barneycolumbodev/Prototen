class_name MgBrain
extends RefCounted
## Per-enemy brain wrapper for a two-person MG42 heavy-weapons crew
## (docs/design.md §8.8f). Both the Gunner (mg_role = GUNNER) and the Ammo
## Bearer / Loader (mg_role = LOADER) attach an MgBrain pointing at one shared
## MgTeam coordinator.

var e: Enemy
var cfg: EnemyConfig
var team: MgTeam
var is_gunner_role: bool = false


func _init(enemy: Enemy) -> void:
	e = enemy
	cfg = enemy.config
	is_gunner_role = cfg.mg_role == EnemyConfig.MgRole.GUNNER


func setup() -> void:
	if team == null:
		team = MgTeam.new()
		if is_gunner_role:
			team.gunner = e
		else:
			team.loader = e


func is_deployed() -> bool:
	return team != null and team.is_deployed()


func is_firing() -> bool:
	return team != null and team.is_firing()


func is_stationary() -> bool:
	return team != null and team.is_stationary(e)


func is_gun_on_emplacement() -> bool:
	return team != null and team.is_gun_on_emplacement(e)


func tick(delta: float) -> void:
	if team:
		team.tick(delta)


func decide() -> void:
	if team == null:
		return
	if is_gunner_role and team.gunner == e:
		team.decide_gunner()
	elif team.loader == e:
		team.decide_loader()


func act(delta: float) -> void:
	if team == null:
		return
	if is_gunner_role and team.gunner == e:
		team.act_gunner(delta)
	elif team.loader == e:
		team.act_loader(delta)


func want_velocity() -> Vector3:
	if team:
		return team.want_velocity_for(e, speed())
	return Vector3.INF


func speed() -> float:
	var spd: float = cfg.run_speed
	# Loader hustles slightly faster when catching up or taking over the emplacement.
	if not is_gunner_role and team and (team.phase == MgTeam.Phase.DEPLOYING or team.takeover_pending):
		spd *= 1.15
	return spd * (0.5 if e.limping else 1.0)


func on_hurt(_damage: float) -> void:
	pass


## Knocked out of his stance (launched, clinched, seized, engulfed, embedded, or broke morale).
func on_disrupted() -> void:
	if team:
		team.on_member_lost(e, false)


func on_death() -> void:
	if team:
		team.on_member_lost(e, true)


func on_sever(group: Array[StringName]) -> void:
	if (&"hand_R" in group) or (&"forearm_R" in group) or (&"upper_arm_R" in group):
		if team and e == team.gunner:
			team.on_member_lost(e, false)
