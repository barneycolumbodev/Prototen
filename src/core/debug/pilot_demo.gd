class_name PilotDemo
extends Node
## Cloud screenshots from the scanner of a machine you pilot (docs/design.md
## §8.8j): `-- --demo=pilot:<folder>`, or some of them:
## `-- --demo=pilot:<folder>:air_turn,gnd_saw`. The moves that swing the hull
## furthest from the view, so anything that gets in the way shows up.
## Only the frames it saves are drawn (software rendering).

const AIR: Array[String] = ["air_hover", "air_forward", "air_left", "air_right", "air_back", "air_turn", "air_down",
		"air_up", "air_climb", "air_dive", "air_fire", "air_rapid", "air_hold", "air_hold2", "air_salvo", "air_salvo2"]
const GROUND: Array[String] = ["gnd_stand", "gnd_walk", "gnd_turn", "gnd_down", "gnd_fire", "gnd_sights", "gnd_sights2",
		"gnd_cocked", "gnd_punch", "gnd_punch2", "gnd_step", "gnd_saw", "gnd_saw2", "gnd_saw3", "gnd_ram", "gnd_stomp"]
const HEAVY: Array[String] = ["hvy_stand", "hvy_turn", "hvy_down", "hvy_sweep", "hvy_sweep2", "hvy_sweep3", "hvy_fire", "hvy_slam"]
const HELD: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"slide",
		&"sprint", &"aim", &"fire", &"clinch", &"melee"]

var room: TestRoom
var folder: String = ""
var _robot: HunterKiller
var _team: Squad
var _men: Array[Enemy] = []


func _ready() -> void:
	add_to_group(&"capture_busy")
	DebugOverlay.visible = false
	Settings.adaptive.held = true
	_run.call_deferred()


func _run() -> void:
	room.player.invulnerable = true
	await _ticks(10)
	RenderingServer.render_loop_enabled = false
	room.shooting_range.clear_targets()
	_team = Squad.new()
	room.add_child(_team)
	_team.set_player(room.player)
	for at: Vector3 in [Vector3(-3, 0, -8), Vector3(1, 0, -11), Vector3(4, 0, -7)]:
		var man := Enemy.new()
		man.config = preload("res://data/enemies/gunman.tres")
		_team.add(man)
		room.add_child(man)
		man.global_position = at
		man.health = 100000.0
		man.set_physics_process(false)
		_men.append(man)
	var only: String = folder.get_slice(":", 1) if ":" in folder else ""
	folder = folder.get_slice(":", 0)
	for step: String in AIR + GROUND + HEAVY:
		if only.is_empty() or step in only.split(","):
			await _take(step)
	print("capture: pilot demo done")
	OS.kill(OS.get_process_id())


func _take(step: String) -> void:
	var air := step.begins_with("air")
	var role := HunterKiller.AIR_ROLE if air else HunterKiller.HEAVY_ROLE if step.begins_with("hvy") else HunterKiller.ROLE
	room.player.global_position = Vector3(8, 0, 14)
	room.player.input_enabled = true
	_robot = HunterKiller.spawn(room, _team, Vector3(0, 3.0 if air else 0.0, 10), role)
	_robot.rotation.y = PI
	_robot.hack(3, 60.0)
	_look(0.0, -0.12 if air else 0.0)
	await _ticks(45)
	match step:
		"air_forward", "gnd_walk":
			await _hold([&"move_forward"], 22)
		"air_left":
			await _hold([&"move_left"], 16)
		"air_right":
			await _hold([&"move_right"], 16)
		"air_back":
			await _hold([&"move_back"], 14)
		"air_turn", "gnd_turn", "hvy_turn":
			_look(1.35, -0.12)
			await _ticks(4)
		"air_down", "gnd_down", "hvy_down":
			_look(0.0, -1.0)
			await _ticks(12)
		"air_up":
			_look(0.0, 0.7)
			await _ticks(12)
		"air_climb":
			await _hold([&"jump", &"move_right"], 14)
		"air_dive":
			_look(0.0, -0.4)
			await _ticks(3)
			await _hold([&"sprint"], 14)
		"air_fire":
			await _hold([&"fire"], 3)
		"gnd_fire":
			await _hold([&"fire"], 30)
		"gnd_sights":
			_sight_on(_men[0])
			await _hold([&"aim"], 20)
		"gnd_sights2":
			_sight_on(_men[0])
			await _hold([&"aim", &"fire"], 32)
		"gnd_cocked", "gnd_punch", "gnd_punch2":
			_men[1].global_position = Vector3(0.2, 0, 7.6)
			await _ticks(3)
			var beats: Dictionary[String, int] = {"gnd_cocked": 5, "gnd_punch": 8, "gnd_punch2": 14}
			await _hold([&"melee"], beats[step])
		"gnd_step":
			await _hold([&"move_left", &"jump"], 7)
		"air_rapid":
			await _hold([&"fire", &"move_left"], 48)
		"air_hold", "air_hold2":
			await _hold([&"fire"], 82 if step == "air_hold" else 92)
		"air_salvo2":
			await _hold([&"aim"], 26)
		"gnd_saw2", "gnd_saw3", "hvy_sweep2", "hvy_sweep3":
			var ticks: Dictionary[String, int] = {"gnd_saw2": 33, "gnd_saw3": 38, "hvy_sweep2": 40, "hvy_sweep3": 46}
			await _hold([&"clinch"], ticks[step])
		"hvy_fire":
			await _hold([&"fire"], 31)
		"air_salvo":
			await _hold([&"aim"], 12)
		"gnd_saw", "hvy_sweep":
			await _hold([&"clinch"], 28)
		"gnd_ram":
			await _hold([&"move_forward", &"sprint"], 24)
		"gnd_stomp":
			await _hold([&"slide"], 16)
		"hvy_slam":
			await _hold([&"aim"], 24)
	await _shot(step)
	for action: StringName in HELD:
		Input.action_release(action)
	_robot.end_hack()
	_robot.queue_free()
	Ballistics.clear()
	BoltRounds.get_for(room).clear()
	await _ticks(4)


## The dot on his chest, from wherever the scanner is.
func _sight_on(man: Enemy) -> void:
	var way := room.player.camera().global_position.direction_to(man.body.chest_position())
	_look(atan2(-way.x, -way.z), asin(way.y))


func _look(yaw: float, pitch: float) -> void:
	_robot.pilot._yaw = yaw
	_robot.pilot._pitch = pitch


func _hold(actions: Array[StringName], ticks: int) -> void:
	for action: StringName in actions:
		Input.action_press(action)
	await _ticks(ticks)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(step: String) -> void:
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join("pilot_%s.png" % step))
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false
