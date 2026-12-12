class_name FenrirDemo
extends Node
## Range take for motion review. Run the test room with -- --demo=fenrir
## or -- --demo=fenrir:rebound and --fixed-fps 60 before the separator.

var room: TestRoom
var rebound: bool = false
var _tick: int = 0
var _impact: int = -1
var _target: Enemy


func _ready() -> void:
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	var p: Player = room.player
	p.invulnerable = true
	p.global_position = Vector3(0.5, 0.0, 6.0)
	p.reset_camera_smoothing()
	p.set_view(0.12, deg_to_rad(-2.0))
	p.weapon().select_now(p.weapon().index_of("SCAR-UH Fenrir"))
	if rebound:
		p.global_position = Vector3(0, 0, 8)
		p.set_view(0.0, 0.0)
		p.reset_camera_smoothing()
		_target = room.shooting_range.targets[0]
		_target.global_position = p.global_position + Vector3.FORWARD * 6.5


func _physics_process(_delta: float) -> void:
	_tick += 1
	if rebound:
		_rebound_take()
		return
	var w: PlayerWeapon = room.player.weapon()
	# Sweep from the first popper to the square plate, then to the round.
	if _tick in range(85, 125):
		_track_plate(3)
	elif _tick in range(145, 190):
		_track_plate(2)
	elif _tick in range(216, 241):
		_track_plate(1)
	var aim: bool = _tick >= 110 and _tick < 269
	w.script_hold((_tick >= 40 and _tick < 78) or (_tick >= 241 and _tick < 260))
	w.script_input(_tick == 130 or _tick == 202, aim, _tick == 281, false, 1 if _tick == 159 else 0)
	if _tick == 431:
		get_tree().quit()


func _track_plate(index: int) -> void:
	var p: Player = room.player
	var points: PackedVector3Array = room.shooting_range.plates[index].aim_points()
	if not points.is_empty():
		var to: Vector3 = (points[0] - p.camera().global_position).normalized()
		p.set_view(lerp_angle(p.yaw, atan2(-to.x, -to.z), 0.18), lerpf(p.pitch, asin(to.y), 0.18))


func _rebound_take() -> void:
	var p: Player = room.player
	var w: PlayerWeapon = p.weapon()
	match _tick:
		15:
			Input.action_press(&"move_forward")
		29, 39:
			Input.action_press(&"jump")
		31:
			Input.action_release(&"jump")
		41:
			Input.action_release(&"jump")
			Input.action_release(&"move_forward")
	if _impact < 0 and p.dropkick_phase_now() == Player.DropkickPhase.REBOUND:
		_impact = _tick
		p.augments.selected_part().toggle()
	if _impact >= 0:
		var since: int = _tick - _impact
		if since < 46 and is_instance_valid(_target):
			var to: Vector3 = (_target.body.chest_position() - p.camera().global_position).normalized()
			p.set_view(lerp_angle(p.yaw, atan2(-to.x, -to.z), 0.45), lerpf(p.pitch, asin(to.y), 0.45))
		w.script_input(since == 45, since >= 19 and since < 79, false, false, 1 if since == 19 else 0)
		if since == 72:
			print("Fenrir rebound at tick ", _impact, ", shell spent ", w.mechanism.under_reload > 0.0,
					", target down ", not is_instance_valid(_target) or not _target.alive)
		if since == 90:
			p.augments.selected_part().stop()
	if _tick >= 202:
		get_tree().quit()
