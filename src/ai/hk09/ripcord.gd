class_name HK09Ripcord
extends Node3D
## One exposed runner, one uninterrupted pull. The HK owns the deadline,
## the human owns his movement, and the rest of his squad can keep firing.

var runner: Enemy
var progress := 0.0
var _last_hit: BallisticHit
var _retry := 0.0
var _skip: Enemy
var _stuck := 0.0
var _from: Vector3
var _called := false
var _line := MeshInstance3D.new()
var _handle := MeshInstance3D.new()
@onready var _robot := get_parent() as HunterKiller


func _ready() -> void:
	var cord := CylinderMesh.new()
	cord.height = 1.0
	cord.top_radius = 0.009
	cord.bottom_radius = 0.009
	cord.radial_segments = 6
	cord.rings = 0
	_line.mesh = cord
	var grip := BoxMesh.new()
	grip.size = Vector3(0.18, 0.044, 0.046)
	_handle.mesh = grip
	for piece: MeshInstance3D in [_line, _handle]:
		var rubber := StandardMaterial3D.new()
		rubber.albedo_color = Color("ffb225") if piece == _line else Color("ff5510")
		rubber.emission_enabled = true
		rubber.emission = rubber.albedo_color * 0.6
		piece.material_override = rubber
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
	hide()


func _eligible(e: Enemy) -> bool:
	if not is_instance_valid(e) or not e.alive or e.is_queued_for_deletion() or e.squad != _robot.squad:
		return false
	if e.passive or e.jet or e.mg or e.boss or e.config.riot_shield or not e.is_physics_processing():
		return false
	if e.state not in [Enemy.State.IDLE, Enemy.State.ALERT, Enemy.State.COMBAT]:
		return false
	return not (e.held or e.clinched or e.engulfed or e.melee_embedded or e.nailed or e.launched or e._thrown_speed > 0.0
			or e.stun_left > 0.0 or e.panicked() or e.staggered() or (e.melee and e.melee.is_vaulting())
			or e.body.is_severed(&"hand_L"))


func _dispatch() -> void:
	var nearest := _robot.config.command_radius ** 2
	for e: Enemy in _robot.squad.members:
		if not _eligible(e) or e == _skip or is_instance_valid(e.ripcord):
			continue
		var distance := global_position.distance_squared_to(e.global_position)
		if distance < nearest:
			nearest = distance
			runner = e
	_skip = null
	if not runner:
		return
	runner.ripcord = self
	_last_hit = runner.last_hit
	_from = runner.global_position
	_stuck = 0.0
	runner._release_token()
	runner._burst_left = 0
	runner.set_squad_role(Squad.Role.NONE)
	if runner.melee:
		runner.melee.reset()
	if runner.flamer:
		runner.flamer.reset()
	if runner.gear:
		runner.gear.reset_glint()
	if runner.state == Enemy.State.IDLE:
		runner._enter(Enemy.State.ALERT)
	runner._go(global_position)
	runner._callout(&"hk09_restart", not _called)
	_called = true
	if runner.squad.hunt:
		runner.squad.assign_roles()


func release() -> void:
	if is_instance_valid(runner):
		runner.ripcord = null
		runner.body.pose.grip = Vector3.INF
		runner._think = 0.0
		if runner._move_target == global_position and runner.state in [Enemy.State.ALERT, Enemy.State.COMBAT]:
			runner._stop()
	runner = null
	_last_hit = null
	progress = 0.0
	hide()


func _exit_tree() -> void:
	if is_instance_valid(runner):
		release()


func step(delta: float) -> bool:
	if not is_instance_valid(_robot.squad):
		return false
	if is_instance_valid(runner):
		if _eligible(runner) and runner.last_hit == _last_hit and _stuck < 1.5:
			return progress >= 1.0 and _in_reach()
		_skip = runner
		_retry = 0.0
	release()
	_retry -= delta
	if _retry <= 0.0:
		_retry = 0.25
		_dispatch()
	return false


func _in_reach() -> bool:
	var gap := runner.global_position - global_position
	return absf(gap.y) <= 0.45 and gap.length() <= _robot.config.ripcord_reach \
			and _robot.clear_path(runner.body.chest_position(), global_position + Vector3.UP)


## Called from the runner's normal physics tick, after wounds and stun.
func direct(delta: float) -> bool:
	if not _eligible(runner) or runner.last_hit != _last_hit:
		return false
	var gap := (global_position - runner.global_position).slide(Vector3.UP)
	var toward := gap.normalized()
	if not _in_reach():
		progress = 0.0
		runner.body.pose.grip = Vector3.INF
		hide()
		_stuck += delta
		if runner.global_position.distance_squared_to(_from) > 0.25:
			_from = runner.global_position
			_stuck = 0.0
		var nav := runner.nav
		var map := nav.get_navigation_map()
		if map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0 and not nav.is_navigation_finished():
			var next := nav.get_next_path_position()
			toward = (next - runner.global_position).slide(Vector3.UP).normalized()
		runner.body.set_stance(&"run")
		runner.body.set_aim(0.0, 0.0, 0.0)
		runner._move(delta, toward * runner.config.run_speed)
		return true
	_stuck = 0.0
	var crowded := gap.length() < _robot.config.ripcord_standoff
	runner._move(delta, toward * -1.8 if crowded else Vector3.ZERO)
	runner._turn_toward(atan2(toward.x, toward.z), delta)
	runner.body.set_stance(&"cover")
	if runner.global_basis.z.dot(toward) < 0.88:
		return true
	# Crouch, reach past the rifle with the left hand, then wrench upwards
	# and back. The grip leaves the belt only on the power stroke.
	var previous := progress
	progress = minf(1.0, progress + delta / _robot.config.ripcord_seconds)
	var yank := smoothstep(0.63, 0.94, progress)
	runner.body.set_aim(-0.28 + yank * 0.65, -0.25 + yank * 0.48)
	var across := runner.global_basis.x
	var socket := global_position + Vector3.UP * 0.98 - toward * _robot.config.ripcord_socket + across * 0.08
	var grip := socket + across * (0.04 + yank * 0.31) + (Vector3.UP * 0.45 - toward * 0.61) * yank
	if progress >= 0.16:
		runner.body.pose.grip = runner.body.bone_position(&"hand.L").lerp(grip, smoothstep(0.16, 0.31, progress))
	if previous < 0.63 and progress >= 0.63:
		Sfx.play_at(&"hk09_ripcord", socket, 3.0)
	if progress >= 0.63:
		show()
		var cable := grip - socket
		var up := cable.normalized()
		var right := toward.cross(up).normalized()
		_line.global_transform = Transform3D(Basis(right, cable, right.cross(up)), socket + cable * 0.5)
		_handle.global_transform = Transform3D(Basis(right, up, right.cross(up)), grip)
	return true
