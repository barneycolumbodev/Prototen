class_name RequisitionKey
extends PulsePart
## The RK-8 tracks a single chassis from the LB press until it answers.
## The Hunter owns the link clock, including any early release by its pilot.

var cfg: RequisitionKeyData
var target: HunterKiller
var _linked := false
var _warned := false
var _view: RequisitionSight
var _failure := ""
var _transfer: RequisitionTransfer


func _ready() -> void:
	super._ready()
	cfg = data as RequisitionKeyData
	# Removing the radio and fitting it again must not give it a fresh cell.
	charge = player.get_meta(&"rk8_charge", charge)
	_view = RequisitionSight.new()
	_view.part = self
	add_child(_view)
	if cfg.mark > 1:
		_transfer = RequisitionTransfer.new()
		add_child(_transfer)
		_transfer.setup(player, cfg)
	state_changed.connect(_handover)


func _exit_tree() -> void:
	if is_instance_valid(player):
		player.set_meta(&"rk8_charge", charge)
	_release()
	super._exit_tree()


func regen_scale() -> float:
	return body.stat(&"processing") if body else 1.0


func hud_name() -> String:
	if _linked and is_instance_valid(target):
		if target.pilot and not target.piloted:
			return "%s   LINKING" % data.short_name
		var role := "%s   %s" % [data.short_name, "PILOT" if target.piloted else "ALLY"]
		return role if target.untimed() else "%s   %.1fs" % [role, target.link_left]
	return data.short_name


func _can_track() -> bool:
	return can_input() and not player.piloting and (not player.move_lock or player.seized_by != null) and not player.is_mantling() \
			and not player.weapon().wheel_open and player.clinch.phase == PlayerClinch.Phase.IDLE


## Check the scanner and thorax separately so a unit behind a low wall can
## still be caught by its exposed scanner. Never jump to a second chassis.
func _acquire() -> HunterKiller:
	_failure = "AIM AT A HUNTER-KILLER"
	if not _can_track():
		return null
	var cam := player.camera()
	var eye := cam.global_position
	var forward := -cam.global_basis.z
	var tracking := state == State.DEPLOYING
	var cone := (cfg.cone_deg + (cfg.retain_deg if tracking else 0.0)) * minf(1.0, cam.fov / Settings.vertical_fov)
	var best := deg_to_rad(cone)
	var pick: HunterKiller
	for robot: HunterKiller in get_tree().get_nodes_in_group(&"hunters"):
		if tracking and robot != target:
			continue
		if not robot.hackable():
			continue
		for point: Vector3 in robot.aim_points():
			var offset := point - eye
			if forward.dot(offset) <= 0.0:
				continue
			var distance := offset.length()
			var angle := forward.angle_to(offset) - atan2(cfg.lock_radius_m, distance)
			if angle > best or not FieldImpact.clear_path(player, eye, point):
				continue
			if distance > cfg.reach:
				_failure = "OUT OF RANGE   /   %d m MAX" % roundi(cfg.reach)
				continue
			if player.augments.link_jammed(point) or player.augments.link_jammed(eye):
				_failure = "LINK JAMMED"
				continue
			best = angle
			pick = robot
	return pick


func toggle() -> void:
	if is_running():
		stop()
		return
	if not can_start():
		if charge < data.min_to_start and not is_offline():
			_view.notify("RECHARGING   %d%%" % floori(charge_fraction() * 100.0))
		_on_denied()
		return
	target = _acquire()
	if not target:
		_view.notify(_failure)
		_on_denied()
		return
	super.toggle()


func _on_start() -> void:
	_warned = false
	# Ease the gun down during acquisition so the hands can come back up
	# on the cuff. Never displace a melee weapon or another active part.
	if _transfer and player.hands.is_empty() and not player.weapon().is_melee_stowed() and not player.weapon().stowed:
		player.claim_hand(&"right", self)
	_view.notify("")
	Sfx.play_ui(&"sr1_scan", -5.0, 0.0)
	rumble(0.18, 0.08, cfg.deploy_time)


func _process(delta: float) -> void:
	if state == State.DEPLOYING and (not is_instance_valid(target) or _acquire() != target):
		_lost_lock()
	super._process(delta)
	if not is_running():
		target = _acquire() if player.augments.selected_part() == self and can_start() else null
	_view.update_sight(TimeControl.real_delta(delta))


func _handover(next: State) -> void:
	if next != State.ACTIVE:
		return
	if not is_instance_valid(target) or not target.hack(cfg.mark, cfg.duration, _transfer):
		_lost_lock()
		return
	_linked = true
	# Spend exactly one pip on acknowledgement. Releasing the link or
	# rebuilding the loadout never refunds a successful takeover.
	super._on_start()
	rumble(0.28, 0.55, 0.18)


func _lost_lock() -> void:
	interrupt()
	_view.notify("LOCK LOST")
	_on_denied()


func _on_active(_delta: float) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion() or not target.hacked:
		stop()
	elif not target.piloted and not _warned and target.link_left <= cfg.warning_s:
		_warned = true
		Sfx.play_ui(&"sd3_alarm", -6.0, 0.0)
		rumble(0.2, 0.12, 0.24)


func _on_stop() -> void:
	if _linked and cfg.mark == 1 and not player.dead:
		var live := is_instance_valid(target) and not target.is_queued_for_deletion() and target.operational()
		if is_instance_valid(target) and target is Ravager:
			_view.notify("RAVAGER BURNED OUT")
		else:
			_view.notify("HUNTER HOSTILE" if live else "ALLY LOST")
		Sfx.play_ui(&"sd3_lost", -7.0, 0.0)
	_release()


func _release() -> void:
	var cut := _linked and is_instance_valid(target) and target.hacked
	_linked = false
	if cut:
		target.end_hack()
	if is_instance_valid(player):
		player.release_hand(&"right", self)
	target = null
