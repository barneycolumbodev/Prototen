extends Node
@warning_ignore_start("unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "unsafe_method_access", "untyped_declaration", "return_value_discarded")
## The hunter-killers as the game puts them together (rig, weapons, shader),
## standing on a map in the phone's renderer. From the project root, under Xvfb:
##   godot --path . raw_assets/characters/hunter_killer_shop/stage.tscn -- --nospawn --out=<dir> --shots=hk09:hero,hk09f:rear,all:lineup [--map=test]

const MAPS := {
	"docks": ["res://src/levels/chinatown/chinatown.tscn", Vector3(-20.0, 0.0, -7.0), PI * 0.5],
	"test": ["res://src/levels/test_room.tscn", Vector3(0.0, 0.0, 0.0), 0.0],
	"day": ["res://src/levels/jungle/jungle.tscn", Vector3(0.0, 0.0, 0.0), 0.0],
}
## Name: camera and target from the machine's feet (its front is +Z), field of view.
const SHOTS := {
	"hero": [Vector3(2.7, 1.0, 5.0), Vector3(0.0, 1.38, 0.0), 36.0],
	"low": [Vector3(1.5, 0.35, 3.6), Vector3(0.0, 1.45, 0.0), 48.0],
	"face": [Vector3(0.75, 2.35, 2.4), Vector3(0.0, 2.32, 0.1), 28.0],
	"chest": [Vector3(0.9, 1.75, 2.5), Vector3(0.0, 1.9, 0.0), 36.0],
	"side": [Vector3(5.6, 1.4, 0.2), Vector3(0.0, 1.38, 0.0), 34.0],
	"off": [Vector3(-3.2, 1.3, 4.6), Vector3(0.0, 1.38, 0.0), 36.0],
	"rear": [Vector3(-2.8, 1.9, -4.8), Vector3(0.0, 1.38, 0.0), 36.0],
	"back": [Vector3(-1.0, 2.2, -2.6), Vector3(0.0, 1.9, 0.0), 40.0],
	"legs": [Vector3(1.4, 0.7, 2.5), Vector3(0.0, 0.62, 0.0), 40.0],
	"gun": [Vector3(1.5, 1.95, 1.9), Vector3(0.15, 1.80, 0.25), 38.0],
	"barrel": [Vector3(0.1, 1.72, 3.6), Vector3(0.05, 1.72, 0.0), 26.0],
	"far": [Vector3(4.0, 1.6, 13.0), Vector3(0.0, 1.3, 0.0), 30.0],
	"air": [Vector3(2.2, 1.5, 6.4), Vector3(0.0, 4.7, 0.0), 40.0],
	"dive": [Vector3(-1.4, 1.5, 5.4), Vector3(0.0, 4.4, 0.0), 44.0],
	"up": [Vector3(1.0, -2.6, 5.4), Vector3(0.0, 1.6, 0.0), 40.0],
}

@onready var root: Window = get_tree().root
var _args := {}
var _level: Node3D
var _cam := Camera3D.new()
var _where: Array


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_go.call_deferred()


func _go() -> void:
	_where = MAPS[_args.get("--map", "docks")]
	_level = (load(_where[0]) as PackedScene).instantiate()
	root.add_child(_level)
	get_tree().current_scene = _level
	for i: int in 30:
		await get_tree().process_frame
	for n: Node in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	root.get_node("Settings").adaptive.held = true
	var player: Player = _level.get("player")
	player.invulnerable = true
	player.process_mode = Node.PROCESS_MODE_DISABLED
	for n: Node in player.find_children("*", "VisualInstance3D", true, false):
		(n as VisualInstance3D).visible = false
	var team := Squad.new()
	_level.add_child(team)
	team.set_player(player)
	_level.add_child(_cam)
	var made := {}
	for shot: String in String(_args.get("--shots", "hk09:hero")).split(","):
		var who := shot.get_slice(":", 0)
		var name := shot.get_slice(":", 1)
		var clip := shot.get_slice(":", 2) if shot.count(":") > 1 else "Walk"
		var at := float(shot.get_slice(":", 3)) if shot.count(":") > 2 else 0.0
		for k: String in made:
			(made[k] as Node3D).visible = false
		if name == "lineup":
			var names := HunterKiller.ROLES
			for i: int in names.size():
				_stand(made, team, player, names[i], "Stance" if names[i] == "hk50" else "Walk", 0.0, Vector3((i - 1.5) * 2.1, 0, 0))
			await _snap(shot, [Vector3(1.6, 1.25, 9.6), Vector3(0.0, 1.35, 0.0), 40.0])
		else:
			_stand(made, team, player, who, clip, at, Vector3.ZERO)
			await _snap(shot, SHOTS[name])
	# Leaving the map in good order takes minutes here, and nothing needs it.
	OS.kill(OS.get_process_id())


func _stand(made: Dictionary, team: Squad, player: Player, who: String, clip: String, at: float, beside: Vector3) -> void:
	var turn := Basis(Vector3.UP, _where[2])
	if not made.has(who):
		var bot := HunterKiller.spawn(_level, team, _where[1] as Vector3, who)
		bot.set_physics_process(false)
		bot.process_mode = Node.PROCESS_MODE_DISABLED
		made[who] = bot
	var robot := made[who] as HunterKiller
	robot.visible = true
	robot.global_transform = Transform3D(turn, _where[1] + turn * beside)
	robot.reset_physics_interpolation()
	# In the air as its own controller holds it: "Fly" or "Dive", then its speed
	if clip in ["Fly", "Dive"]:
		robot.global_position += Vector3.UP * 3.0
		robot.flight.diving = clip == "Dive"
		robot.flight._clock = 9.0
		robot.flight.pose(robot.rig, Vector3(1.6, 0.0, at))
		var aim := robot.global_transform * Vector3(1.5, -2.0, 9.0)
		for i: int in 40:
			robot.kit.update(0.05, aim, 0.8, Vector3.INF)
		return
	# Gun up, on a man twelve metres off ("Aim"), coils as full as the number says
	if clip == "Aim":
		var him := robot.global_transform * Vector3(0.0, 1.45, 12.0)
		for i: int in 40:
			robot.kit.update(0.05, him, at, Vector3.INF)
		return
	if clip == "Collapse" and who != "hk50":
		robot.rig.collapse()
		robot.rig.fold(0.51)
		return
	var player_node := robot.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	if player_node.has_animation(clip):
		player_node.play(clip)
		player_node.seek(at, true)
		player_node.pause()


func _snap(shot: String, view: Array) -> void:
	var turn := Basis(Vector3.UP, _where[2])
	_cam.current = true
	_cam.fov = view[2]
	_cam.look_at_from_position(_where[1] + turn * view[0], _where[1] + turn * view[1])
	for i: int in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(String(_args["--out"]).path_join(shot.replace(":", "_") + ".png"))
	print("shot ", shot)
