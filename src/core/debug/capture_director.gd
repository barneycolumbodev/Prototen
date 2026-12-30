extends Node
## Cloud screenshot driver used by tools/screenshot.sh (CLAUDE.md §10.4).
##
## Does nothing unless the game is launched with `-- --capture-dir=<dir>`.
## Then it waits for the scene to settle, visits every Camera3D in the
## "capture_cameras" group (fixed positions in each test room), then the
## camera that was active at start, saves one PNG per camera and quits.
##
## Extra user args:
##   --capture-warmup=<frames>  frames to wait before each shot (default 30)
##   --capture-only=<name>      camera name, "active", or "operative" for the live body
##   --capture-pause            open the pause menu before shooting
##   --capture-tuning           open the gun tuning menu before shooting
##   --capture-strike=<frames>  R3 strike, then the active shot that many frames later
##   --capture-weapon=<name>    put this gun in the player's hands first (display name, "_" for spaces;
##                              an enemy's you'd snatch by its id: smg, type56, saiga12k, magnum44, m32)
##   --capture-ads              hold aim down sights for the active shot
##   --capture-views[=<json>]   the map's fixed views instead (FixedViews; tools/views.sh)
##   --set=<setting>=<value>    a Settings value for this run only, e.g. --set=picture=1
## Nodes in the "capture_busy" group (e.g. GunplayDemo) delay the first shot.

const GROUP: StringName = &"capture_cameras"

var _dir: String = ""
var _warmup: int = 30
var _only: String = ""
var _open_pause: bool = false
var _open_tuning: bool = false
var _strike: int = -1
var _weapon: String = ""
var _ads: bool = false
var _views: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_dir = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--capture-warmup="):
			_warmup = maxi(1, arg.trim_prefix("--capture-warmup=").to_int())
		elif arg.begins_with("--capture-only="):
			_only = arg.trim_prefix("--capture-only=")
		elif arg == "--capture-pause":
			_open_pause = true
		elif arg == "--capture-tuning":
			_open_tuning = true
		elif arg.begins_with("--capture-strike="):
			_strike = arg.trim_prefix("--capture-strike=").to_int()
		elif arg.begins_with("--capture-weapon="):
			_weapon = arg.trim_prefix("--capture-weapon=").replace("_", " ")
		elif arg == "--capture-ads":
			_ads = true
		elif arg.begins_with("--capture-views"):
			_views = arg.get_slice("=", 1) if arg.contains("=") else FixedViews.PATH
	if _dir.is_empty():
		set_process(false)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--set="):
			_set_setting(arg.trim_prefix("--set="))
	Settings.apply()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Software rendering is slow: keep captures at full resolution.
	Settings.adaptive.held = true
	EffectLoad.on = false
	if "--capture-reduced-detail" in OS.get_cmdline_user_args():
		Settings.adaptive.set_reduced_detail(true)
	DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()


## Changed in memory, never saved: "picture=1", "bloom=true", "render_scale=0.8".
func _set_setting(pair: String) -> void:
	var id: StringName = pair.get_slice("=", 0)
	if id not in Settings:
		push_error("capture: no setting called %s" % id)
		return
	Settings.set(id, type_convert(str_to_var(pair.get_slice("=", 1)), typeof(Settings.get(id))))


func is_capturing() -> bool:
	return not _dir.is_empty()


func _run() -> void:
	if not _views.is_empty():
		await _capture_views()
		return
	await _frames(_warmup)
	# Scripted demos (GunplayDemo) hold the capture until they finish.
	while get_tree().get_node_count_in_group(&"capture_busy") > 0:
		await _frames(5)
	if _open_pause:
		get_node("/root/PauseMenu").call("open")
	if _open_tuning:
		get_node("/root/TuningMenu").call("open")
	var scene: Node = get_tree().current_scene
	var scene_name: String = scene.scene_file_path.get_file().get_basename() if scene else "scene"
	var start_cam: Camera3D = get_viewport().get_camera_3d()
	var shots: int = 0
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var cam: Camera3D = node as Camera3D
		if cam == null or (not _only.is_empty() and cam.name != _only):
			continue
		cam.make_current()
		await _frames(_warmup)
		shots += _save("%s_%s.png" % [scene_name, cam.name])
	if _only == "operative":
		var subject: Player = get_tree().get_first_node_in_group(&"player") as Player
		if subject and subject.operative:
			shots += await _capture_operative(subject, scene_name)
	elif start_cam and (_only.is_empty() or _only == "active"):
		start_cam.make_current()
		var player: Player = get_tree().get_first_node_in_group(&"player") as Player
		if player and not _weapon.is_empty():
			var w: PlayerWeapon = player.weapon()
			_hand_over(player, w)
			await _frames(_warmup)
		if _ads:
			Input.action_press(&"aim")
		await _frames(_warmup)
		if _strike >= 0:
			var p: Player = get_tree().get_first_node_in_group(&"player") as Player
			if p and p.melee:
				if p.melee.knife:
					for i: int in 4:
						p.melee.knife.cut(true)
				p.melee.script_strike()
				await _frames(_strike)
		shots += _save("%s_active.png" % scene_name)
		Input.action_release(&"aim")
	print("capture: %d screenshots in %s (renderer %s)" % [shots, _dir, RenderingServer.get_current_rendering_method()])
	get_tree().quit(0 if shots > 0 else 1)


## The map's fixed views (FixedViews). Only the last frames before a shot are
## drawn: the software renderer needs about a second for each.
func _capture_views() -> void:
	var scene: Node = get_tree().current_scene
	var scene_name: String = scene.scene_file_path.get_file().get_basename()
	RenderingServer.render_loop_enabled = false
	await _frames(_warmup)
	FixedViews.steady(scene)
	var cam: Camera3D = Camera3D.new()
	scene.add_child(cam)
	var shots: int = 0
	var costs: Dictionary[String, Dictionary] = {}
	for v: Dictionary in FixedViews.of_scene(_views, scene_name):
		var view_name: String = v["name"]
		if not _only.is_empty() and view_name not in _only.split(","):
			continue
		var men: Array[Node] = await FixedViews.place(get_tree(), v, cam)
		await _frames(int(FixedViews.num(v, "settle", FixedViews.SETTLE)))
		if not v.has("hud"):
			FixedViews.hide_hud(get_tree())
		RenderingServer.render_loop_enabled = true
		await _frames(FixedViews.DRAWN)
		await RenderingServer.frame_post_draw
		shots += _save("%s_%s.png" % [scene_name, view_name])
		costs["%s_%s.png" % [scene_name, view_name]] = FixedViews.cost()
		RenderingServer.render_loop_enabled = false
		for m: Node in men:
			m.free()
	FileAccess.open(_dir.path_join("cost_%s.json" % scene_name), FileAccess.WRITE).store_string(JSON.stringify(costs, "\t"))
	print("capture: %d views of %s in %s" % [shots, scene_name, _dir])
	# Freeing a whole map under the software renderer sometimes never returns
	# and keeps 3 GB with it. The pictures are saved: end the process here.
	OS.kill(OS.get_process_id())


## Switch the current camera exactly as an observer would. These shots
## exercise the real player, equipped weapon and camera visibility rules.
func _capture_operative(player: Player, scene_name: String) -> int:
	player.input_enabled = false
	if not _weapon.is_empty():
		var weapon: PlayerWeapon = player.weapon()
		_hand_over(player, weapon)
	player.camera().make_current()
	player.set_view(player.yaw, -Player.PITCH_LIMIT)
	await _frames(_warmup)
	var shots: int = _save(scene_name + "_look_down.png")
	player.set_view(player.yaw, 0.0)
	var observer: Camera3D = Camera3D.new()
	player.get_parent().add_child(observer)
	observer.fov = 40.0
	observer.make_current()
	var views: Dictionary[String, Vector3] = {
		"front": Vector3(1.7, 1.05, -2.37),
		"carrier": Vector3(1.24, 1.34, -1.38),
		"back": Vector3(-1.45, 1.12, 2.54),
	}
	for view: String in views:
		observer.global_position = player.to_global(views[view])
		observer.look_at(player.to_global(Vector3(0.0, 1.26 if view == "carrier" else 0.95, -0.07)))
		await _frames(_warmup)
		shots += _save("%s_%s.png" % [scene_name, view])
	player.camera().make_current()
	observer.queue_free()
	return shots


func _save(file_name: String) -> int:
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _dir.path_join(file_name)
	var err: Error = image.save_png(path)
	if err != OK:
		push_error("capture: failed to save %s (%s)" % [path, error_string(err)])
		return 0
	print("capture: saved ", path)
	return 1


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _hand_over(player: Player, w: PlayerWeapon) -> void:
	if not PlayerSnatch.is_supported(StringName(_weapon)):
		w.select_named(_weapon)
		return
	var prop: SnatchableWeapon = SnatchableWeapon.new()
	prop.add_child((load(PlayerSnatch.WORLD_SCENES[StringName(_weapon)]) as PackedScene).instantiate())
	player.get_parent().add_child(prop)
	prop.configure(StringName(_weapon), null, true)
	prop.global_position = player.global_position + Vector3.UP
	player.snatch.script_snatch(prop)
