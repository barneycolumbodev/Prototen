class_name Mg42TeamDemo
extends Node
## Cloud screenshots of the two-person MG42 team (`-- --demo=mg42_team`, run
## with Godot's `--fixed-fps 60`; docs/design.md §8.8f):
## 1. carry: Gunner carrying bare MG42 out + Loader alongside carrying the olive
##    Patronenkasten ammo crate (neither firing).
## 2. deploy: Planting the tripod, kneeling down, feeding the brass belt.
## 3. fire: Stationary crew ripping 1,090 rpm 7.62×51mm tracer bursts across
##    the open room at the operative.

const PLAYER_AT: Vector3 = Vector3(0.0, 0.0, -2.5)
const TEAM_START: Vector3 = Vector3(1.8, 0.0, 12.0)

var room: TestRoom
var _dir: String = ""
var _squad: Squad
var _gunner: Enemy
var _loader: Enemy
var _team: MgTeam
var _side: Camera3D
var _frame: int = 0
var _done: Dictionary[String, bool] = {}


func _ready() -> void:
	add_to_group(&"capture_busy")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
	var p: Player = room.player
	p.input_enabled = false
	p.body_config = p.body_config.duplicate() as PlayerBodyConfig
	p.body_config.max_health = 5000.0
	p.health = 5000.0
	p.global_position = PLAYER_AT
	var aim_to: Vector3 = TEAM_START - PLAYER_AT
	p.set_view(atan2(-aim_to.x, -aim_to.z), -0.02)
	room.shooting_range.clear_targets()
	room.wave_mode._build_navigation()
	_squad = Squad.new()
	room.add_child(_squad)
	_squad.set_player(p)
	_side = Camera3D.new()
	_side.fov = 50.0
	room.add_child(_side)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 20:
		var g_cfg: EnemyConfig = load("res://data/enemies/mg42_gunner.tres") as EnemyConfig
		var l_cfg: EnemyConfig = load("res://data/enemies/mg42_loader.tres") as EnemyConfig
		_gunner = Enemy.new()
		_gunner.config = g_cfg
		_gunner.look_seed = 5
		_squad.add(_gunner)
		room.add_child(_gunner)
		_gunner.global_position = TEAM_START
		var to: Vector3 = room.player.global_position - TEAM_START
		var yaw: float = atan2(to.x, to.z)
		_gunner.face(yaw)

		_loader = Enemy.new()
		_loader.config = l_cfg
		_loader.look_seed = 19
		_squad.add(_loader)
		room.add_child(_loader)
		_loader.global_position = TEAM_START + Vector3(-1.15, 0.0, 0.55)
		_loader.face(yaw)

		_team = MgTeam.link(_gunner, _loader)
		# Keep them visibly marching out across open ground in CARRYING before spotting the operative.
		_gunner.awareness = 0.0
		_gunner.last_known = Vector3(0.8, 0.0, 7.5)
		_gunner._enter(Enemy.State.ALERT)
		_loader.awareness = 0.0
		_loader.last_known = Vector3(0.8, 0.0, 7.5)
		_loader._enter(Enemy.State.ALERT)
	if _team == null:
		return
	# Hold them in pure CARRYING through frame 44 so carry capture shows them striding out with zero tripod.
	if _frame > 20 and _frame < 46:
		_gunner.awareness = 0.1
		_loader.awareness = 0.1
	# Moment 1: marching out carrying bare MG42 + ammo crate (zero fire).
	if _frame == 40 and not _done.has("carry"):
		var mid: Vector3 = (_gunner.global_position + _loader.global_position) * 0.5
		_side.look_at_from_position(mid + Vector3(-2.1, 1.45, -2.6), mid + Vector3(0.0, 1.02, 0.0))
		_snap("carry")
	if _frame == 48:
		_gunner.awareness = 1.0
		_gunner.last_known = room.player.global_position
		_gunner._enter(Enemy.State.COMBAT)
		_loader.awareness = 1.0
		_loader.last_known = room.player.global_position
		_loader._enter(Enemy.State.COMBAT)
	# Moment 2: setting the tripod and ammo crate down, feeding the brass belt.
	if _team.phase == MgTeam.Phase.DEPLOYING and _team.setup_t > 0.95 and not _done.has("deploy"):
		var pos: Vector3 = _gunner.global_position
		var fwd: Vector3 = Vector3(sin(_team.deploy_yaw), 0.0, cos(_team.deploy_yaw))
		var left: Vector3 = Vector3(cos(_team.deploy_yaw), 0.0, -sin(_team.deploy_yaw))
		# Front-left three-quarter view shows Gunner, tripod, open crate, curving brass belt, and Loader.
		_side.look_at_from_position(pos + left * 2.15 + fwd * 2.35 + Vector3.UP * 1.35, pos + left * 0.25 + fwd * 0.45 + Vector3.UP * 0.78)
		_snap("deploy")
	# Moment 3: deployed stationary nest ripping a live tracer burst across open ground!
	if _team.phase == MgTeam.Phase.DEPLOYED and _team.rounds_fired >= 8 and _team.burst_firing and not _done.has("fire"):
		var aim_to: Vector3 = _gunner.global_position - room.player.global_position
		room.player.set_view(atan2(-aim_to.x, -aim_to.z), -0.02)
		var pos: Vector3 = _gunner.global_position
		var fwd: Vector3 = Vector3(sin(_team.deploy_yaw), 0.0, cos(_team.deploy_yaw))
		var left: Vector3 = Vector3(cos(_team.deploy_yaw), 0.0, -sin(_team.deploy_yaw))
		_side.look_at_from_position(pos + left * 2.25 + fwd * 2.55 + Vector3.UP * 1.32, pos + left * 0.20 + fwd * 0.55 + Vector3.UP * 0.80)
		_snap("fire")
	if _frame > 600 or (_done.has("fire") and _frame > 240):
		print("mg42_team demo: deployments=%d rounds=%d phase=%d" % [_team.deployments, _team.rounds_fired, _team.phase])
		set_physics_process(false)
		await get_tree().create_timer(0.4).timeout
		remove_from_group(&"capture_busy")


func _snap(moment: String) -> void:
	if _done.has(moment):
		return
	_done[moment] = true
	_shoot.call_deferred(moment)


func _shoot(moment: String) -> void:
	if _dir.is_empty():
		return
	get_tree().paused = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join("mg42_team_%s.png" % moment))
	_side.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join("mg42_team_%s_side.png" % moment))
	room.player.camera().make_current()
	get_tree().paused = false
	print("capture mg42_team_%s" % moment)
