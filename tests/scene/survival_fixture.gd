extends GutTest
## A clear lane in the test room, with the operative looking down +Z.

const PROFILE := "user://w5_test_profile.cfg"
const CFG: SurvivalConfig = preload("res://data/run/survival.tres")
const PISTOL: WeaponData = preload("res://data/weapons/pistol_57.tres")
var room: TestRoom
var player: Player
var squad: Squad


func before_each() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	room.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child_autofree(room)
	player = room.player
	await wait_physics_frames(6)
	room.shooting_range.clear_targets()
	room.wave_mode._build_navigation()
	squad = Squad.new()
	room.add_child(squad)
	squad.set_player(player)
	player.input_enabled = false
	player.invulnerable = false
	player.global_position = Vector3(2, 0, 3)
	player.set_view(PI, 0.0)
	await wait_physics_frames(3)


func after_each() -> void:
	get_tree().paused = false
	TimeControl.set_slowmo(1.0)
	Ballistics.clear()
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))


func spawn(role: String, at: Vector3 = Vector3(2, 0, 11)) -> Enemy:
	var e := Enemy.new()
	e.config = load("res://data/enemies/%s.tres" % role) as EnemyConfig
	squad.add(e)
	room.add_child(e)
	e.global_position = at
	e.face(PI)
	e.sees_player = true
	e.awareness = 1.0
	e.last_known = player.global_position
	e._enter(Enemy.State.COMBAT)
	e.set_physics_process(false)
	return e


func shoot(at: Vector3, gun: WeaponData = PISTOL) -> void:
	var eye: Vector3 = player.camera().global_position
	Ballistics.fire(gun, eye, eye.direction_to(at), player)


func start_run() -> SurvivalRun:
	var run := SurvivalRun.new()
	run.level = room
	run.player = player
	run.profile_path = PROFILE
	run.spawn_config = RollingSpawnConfig.new()
	room.add_child(run)
	var doc: Doctrine = CFG.doctrine_named("Phantom")
	run.begin(doc, CFG.starter_weapons[0], doc.starter_actives[0], 42)
	run._wait = -1.0
	run.director.boss_intro = false
	return run
