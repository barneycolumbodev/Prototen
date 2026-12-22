class_name WallDemo
extends Node
## Cloud screenshots of first-person hardware held against a wall
## (`-- --demo=wall:<set>`, --capture-dir says where they go). Presses the
## player to the test room's wall and draws one picture per item:
##   guns     every gun in the wheel, facing the wall
##   oblique  a few long ones along the wall, aimed, and firing
##   actives  every active that is held in view, deployed
## `--only=<text>` keeps the items whose name contains it. Quits when done.

const FACING: Vector3 = Vector3(5.0, 0.0, -15.58)

var room: TestRoom
var mode: String = "guns"
var _dir: String = ""
var _only: String = ""


func _ready() -> void:
	add_to_group(&"capture_busy")
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").to_lower()
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	DebugOverlay.hide()
	room.player.invulnerable = true
	await _steps(20)
	match mode:
		"guns":
			await _guns()
		"oblique":
			await _oblique()
		"actives":
			await _actives()
	OS.kill(OS.get_process_id())


func _press(yaw_deg: float, pitch_deg: float = -4.0) -> void:
	room.player.global_position = FACING
	room.player.velocity = Vector3.ZERO
	room.player.set_view(deg_to_rad(yaw_deg), deg_to_rad(pitch_deg))


func _guns() -> void:
	var w: PlayerWeapon = room.player.weapon()
	for i: int in w.slots.size():
		var label: String = w.slots[i].data.display_name
		if not _wanted(label):
			continue
		w.select_now(i)
		_press(0.0)
		await _steps(45)
		await _shot("gun_" + label)


func _oblique() -> void:
	var w: PlayerWeapon = room.player.weapon()
	for label: String in ["Kestrel", "MG42", ".44 Magnum", "MP5"]:
		for i: int in w.slots.size():
			if not w.slots[i].data.display_name.contains(label) or not _wanted(label):
				continue
			w.select_now(i)
			_press(55.0)
			await _steps(45)
			await _shot("along_left_" + label)
			_press(-55.0)
			await _steps(20)
			await _shot("along_right_" + label)
			_press(0.0)
			w.script_input(true, false)
			await _steps(3)
			await _shot("firing_" + label)
			w.script_input(false, label != "Kestrel")
			await _steps(50)
			await _shot("aimed_" + label)
			w.end_script_input()


func _actives() -> void:
	var p: Player = room.player
	for file: String in ResourceLoader.list_directory("res://data/body/parts"):
		var data: ActivePartData = load("res://data/body/parts/" + file) as ActivePartData
		if data == null or not _wanted(String(data.id)):
			continue
		var lo: BodyLoadout = p.loadout.copy()
		for id: String in ActivesDemo.NEEDS.get(String(data.id), []) + [String(data.id)]:
			lo.install(LoadoutStore.LIBRARY.find(StringName(id)))
		p.apply_loadout(lo)
		_press(0.0)
		await _steps(20)
		var part: ActivePart = p.augments.find(data.id)
		if part == null:
			print("wall: %s not installed" % data.id)
			continue
		p.augments.select(part.slot)
		if part.has_method(&"script_hold"):
			part.call(&"script_hold", true)
		p.augments.use_selected()
		for i: int in 120:
			await _steps(1)
			if part.blend > 0.99:
				break
		_press(0.0)
		await _steps(8)
		await _shot("active_" + String(data.id))
		part.interrupt()
		await _steps(30)


func _wanted(label: String) -> bool:
	return _only.is_empty() or label.to_lower().contains(_only)


func _steps(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(label: String) -> void:
	var tree: SceneTree = get_tree()
	tree.paused = true
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var path: String = _dir.path_join(label.to_lower().replace(" ", "_").replace("/", "_") + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("capture: saved ", path)
	RenderingServer.render_loop_enabled = false
	tree.paused = false
