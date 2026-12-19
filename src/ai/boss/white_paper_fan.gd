class_name WhitePaperFan
extends BossBrain

var drone: OverwatchDrone
var _cover: Vector3 = Vector3.INF


func setup() -> void:
	super.setup()
	drone = OverwatchDrone.new()
	drone.escort = e
	drone.destroyed.connect(_blackout)
	e.add_child(drone)


func linked() -> bool:
	return drone.health > 0.0


func status_text() -> String:
	if not linked():
		return "UPLINK LOST   /   EXPOSED"
	return "OVERWATCH   %d%%" % ceili(100.0 * drone.health / cfg.drone_health)


func damage_scale() -> float:
	return cfg.linked_damage_scale if linked() else 1.0


func _blackout() -> void:
	stagger()
	if e.squad:
		for ally: Enemy in e.squad.members:
			if is_instance_valid(ally) and ally != e and ally.alive and not ally.boss:
				ally.disorient(cfg.blackout_seconds)
				ally.set_squad_role(Squad.Role.NONE)
	EventBus.callout.emit(e.config.callsign, "Lost the feed! Cover me!", e.global_position)


func interrupt_hardware() -> void:
	if linked():
		drone.hurt(drone.health)
	else:
		super.interrupt_hardware()


func _cancel() -> void:
	super._cancel()
	drone.reset_lock()


func go_down() -> void:
	super.go_down()
	if linked():
		drone.disable()


func decide() -> void:
	var p := e.combat_target()
	if not p or phase != Phase.HUNT:
		return
	if not e.sees_player:
		if e.last_known.is_finite():
			e._go(e.last_known)
	elif linked() and e.global_position.distance_to(p.global_position) < e.config.preferred_range * 0.65:
		if not _cover.is_finite() or e.global_position.distance_to(_cover) < 1.0:
			_cover = e.squad.find_cover(e, p.global_position)
		var away: Vector3 = _flat(e.global_position - p.global_position).normalized()
		e._go(_cover if _cover.is_finite() else e.global_position + away * 5.0)
	else:
		e._stop()


func act(delta: float) -> void:
	_tick_timers(delta)
	var p := e.combat_target()
	if not p:
		return
	e.body.set_stance(&"loco")
	if phase == Phase.STAGGER:
		if _t >= cfg.stagger_time:
			_enter(Phase.HUNT)
			e._think = 0.0
		return
	_look(p, 1.0, delta, e.velocity.length() < 0.5)
	if linked():
		drone.track(p, delta)
	elif e.sees_player and e._shot_timer <= 0.0 and e._reloading <= 0.0:
		if e.ammo <= 0:
			e._start_reload()
			return
		e._fire_at(_aim_point(), e.config.aim_error_deg)
		e._shot_timer = e.config.burst_pause * 0.45
		shots += 1
