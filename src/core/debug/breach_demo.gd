class_name BreachDemo
extends Node
## Cloud screenshots of Deep Water's doors from the player's own eye
## (`-- --demo=breach`, with Godot's `--fixed-fps 60`): the operative stands
## behind the front door of the House, four triad men wait outside it, and he
## puts his boot through it. Saves breach_f<frame>.png, frames counted from the
## press. `--breach-frames=8,14` saves only those.

const START: int = 60

var map: IslandMap
var _frames: Array[int] = [-6, 5, 9, 13, 20, 32, 50, 80]
var _frame: int = 0
var _dir: String = ""


func _ready() -> void:
	add_to_group(&"capture_busy")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--breach-frames="):
			_frames.clear()
			for f: String in arg.trim_prefix("--breach-frames=").split(","):
				_frames.append(f.to_int())
	map.player.invulnerable = true
	_stand.call_deferred()


func _stand() -> void:
	await get_tree().physics_frame
	var markers: Array = map.layout["markers"]
	var search: HouseSearch = HouseSearch.new(markers, map.doors)
	search.target = search.houses[0]
	var d: BreachDoor = null
	for door: BreachDoor in map.doors.of("house"):
		if door.style == "grand":
			d = door
	var out: Vector3 = search.outward(d)
	var p: Player = map.player
	p.global_position = d.position - out * 1.75 + Vector3.UP * 0.05
	p.set_view(atan2(-out.x, -out.z), -0.03)
	for i: int in 4:
		var e: Enemy = Enemy.new()
		e.config = load("res://data/enemies/%s.tres" % ["gunman", "enforcer", "gunman", "hatchet_man"][i]) as EnemyConfig
		e.passive = true
		e.look_seed = 1000 + i
		map.add_child(e)
		var at: Vector3 = [d.position + out * 1.35 + d.along * 0.4, d.position + out * 1.9 - d.along * 0.5,
				d.position + out * 0.85 + d.along * (d.width * 0.5 + 0.7), d.position + out * 3.4 + d.along * 0.2][i]
		e.global_position = at
		e.face(atan2(-out.x, -out.z))


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == START:
		map.player.melee.script_strike()
	# The cloud renders in software: draw only the frames that are kept.
	var after: int = _frame - START
	var draw: bool = _frame < 3
	for f: int in _frames:
		draw = draw or (after >= f - 2 and after <= f + 1)
	RenderingServer.render_loop_enabled = draw


func _process(_delta: float) -> void:
	var after: int = _frame - START
	if after in _frames:
		var path: String = _dir.path_join("breach_f%02d.png" % (after + 10))
		if not FileAccess.file_exists(path):
			get_viewport().get_texture().get_image().save_png(path)
	if after > _frames[-1]:
		RenderingServer.render_loop_enabled = true
		remove_from_group(&"capture_busy")
		set_process(false)
		set_physics_process(false)
