class_name Vanguard
extends BossBrain
## Tracks slowly during spin-up. Once the belt starts he commits to the lane.
## When the barrel vents the plate folds and he can't turn or fire.

var plate: FrontPlate
var helmet: MeshInstance3D


func setup() -> void:
	super.setup()
	plate = FrontPlate.fit(e, true)
	helmet = FieldKit.fit(e.body.hitboxes[&"head"], &"Helmet")
	FieldKit.fit(e.body.bone_attachment(&"chest"), &"Collar", Vector3(0, 0.22, 0))


func status_text() -> String:
	if phase == Phase.VENT:
		return "VENTING   /   PLATE OPEN"
	if phase == Phase.BURST:
		return "SPINNING UP" if _t < cfg.cannon_charge else "LANE LOCKED"
	return "FRONT ARMOURED   /   FLANK"


func decide() -> void:
	var p := e.combat_target()
	if not p or phase != Phase.HUNT:
		return
	if e.sees_player:
		e._stop()
		if e.global_basis.z.dot(_flat(p.global_position - e.global_position).normalized()) > 0.96:
			_enter(Phase.BURST)
			_shots_left = e.config.burst_max if enraged else e.config.burst_min
			e.ammo = _shots_left
			_locked = false
			e._shot_timer = cfg.cannon_charge
			Sfx.play_at(&"boss_charge", e.body.chest_position())
	elif e.last_known.is_finite():
		e._go(e.last_known)


func act(delta: float) -> void:
	_tick_timers(delta)
	var p := e.combat_target()
	e.body.set_stance(&"loco")
	match phase:
		Phase.HUNT:
			_look(p, 0.8, delta, e.sees_player)
		Phase.BURST:
			if not _locked:
				_turn_to(p, cfg.turn_deg, delta)
				_aim_at = _aim_point()
				_locked = _t >= cfg.cannon_charge
			var dir: Vector3 = _aim_at - e.body.muzzle_transform().origin
			e.body.set_aim(0.0, atan2(dir.y, _flat(dir).length()), 1.0)
			if _locked and e._shot_timer <= 0.0:
				# Keep the rounds on the committed bearing even if the player crosses behind.
				var aim: Vector3 = e.body.muzzle_transform().origin + e.global_basis.z * _flat(dir).length()
				aim.y = _aim_at.y
				e._fire_at(aim, e.config.aim_error_deg)
				e._shot_timer = e.config.fire_interval
				shots += 1
				_shots_left -= 1
				if _shots_left <= 0:
					_enter(Phase.VENT)
					plate.set_raised(false)
					Sfx.play_at(&"enemy_reload", e.body.chest_position())
		Phase.STAGGER, Phase.VENT:
			e.body.set_aim(0, 0, 0)
			if _t >= (cfg.vent_seconds if phase == Phase.VENT else cfg.stagger_time):
				plate.set_raised(true)
				_enter(Phase.HUNT)
				e._think = 0.0


func _cancel() -> void:
	super._cancel()
	plate.set_raised(false)


func go_down() -> void:
	super.go_down()
	plate.hide()
	helmet.hide()
