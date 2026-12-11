class_name GrenadierDemo
extends Node
## Cloud screenshots of the Grenadier (`-- --demo=grenadier`, run with Godot's
## `--fixed-fps 60`; docs/design.md §8.8d): he stands 18 m off and lobs at the
## operative. Saves grenadier_<moment>.png from the operative's eyes and
## grenadier_<moment>_side.png from beside: lob (the round in the air, the
## red ring down), burst; then lets CaptureDirector finish.

const PLAYER_AT: Vector3 = Vector3(0.0, 0.0, -6.0)
const MAN_AT: Vector3 = Vector3(0.0, 0.0, 12.0)

var room: TestRoom
var _dir: String = ""
var _man: Enemy
var _squad: Squad
var _side: Camera3D
var _frame: int = 0
var _lob_frame: int = -1
var _bursts: int = 0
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
	p.set_view(PI, 0.02)
	room.shooting_range.clear_targets()
	room.wave_mode._build_navigation()
	_squad = Squad.new()
	room.add_child(_squad)
	_squad.set_player(p)
	_side = Camera3D.new()
	_side.fov = 62.0
	room.add_child(_side)
	_side.look_at_from_position(Vector3(9.5, 3.2, 3.0), Vector3(0.0, 1.6, 3.0))
	_bursts = Grenades.bursts


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 30:
		_man = Enemy.new()
		_man.config = load("res://data/enemies/grenadier.tres") as EnemyConfig
		_man.look_seed = 7
		_squad.add(_man)
		room.add_child(_man)
		_man.global_position = MAN_AT
		_man.face(PI)
		_man.awareness = 1.0
		_man.last_known = room.player.global_position
		_man._enter(Enemy.State.COMBAT)
	if _man == null:
		return
	if _man.lobs > 0 and _lob_frame < 0:
		_lob_frame = _frame
	if _lob_frame > 0 and _frame == _lob_frame + 32:
		_snap("lob")
	if Grenades.bursts > _bursts and not _done.has("burst"):
		_snap("burst")
	if _frame > 600 or (_done.has("burst") and _frame > _lob_frame + 140):
		print("grenadier demo: lobs %d bursts %d" % [_man.lobs, Grenades.bursts - _bursts])
		set_physics_process(false)
		await get_tree().create_timer(0.5).timeout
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
	get_viewport().get_texture().get_image().save_png(_dir.path_join("grenadier_%s.png" % moment))
	_side.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join("grenadier_%s_side.png" % moment))
	room.player.camera().make_current()
	get_tree().paused = false
	print("capture grenadier_%s" % moment)
