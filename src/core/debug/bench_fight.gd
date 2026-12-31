class_name BenchFight
extends CanvasLayer
## Options → Benchmark (docs/polish-plan.md A4): the same 90-second fight on
## every map, so two builds, or two settings, can be compared. The men come
## from a fixed seed, and a bot walks a fixed round and shoots them with a
## fixed list of guns. The numbers go into one text file in Download, and onto
## the clipboard to paste into a chat.
##
## The last leg is the worst case (C4): twelve men on the docks at the most
## gore, the MG42 held down, and every few seconds two bodies blown apart next
## to an explosion.
##
## `begin()` queues the maps; each map adds one of these when it starts and
## loads the next when it's done. The pause button stops the round and keeps
## what's there.

const MAPS: Array[String] = [
	"res://src/levels/chinatown/chinatown.tscn",
	"res://src/levels/hotel/hotel.tscn",
	"res://src/levels/jungle/jungle.tscn",
	"res://src/levels/island/island.tscn",
	"res://src/levels/freighter/freighter.tscn",
	"res://src/levels/laundry/laundry.tscn",
	"res://src/levels/chinatown/chinatown.tscn" + WORST,
]
const WORST: String = "#worst"
const WORST_SECONDS: float = 40.0
const WORST_EVERY: float = 4.0
const SECONDS: float = 90.0
## Before the clock starts: the opening men arrive and the guns fire once.
const WARMUP: float = 10.0
const SEED: int = 731
## Every kind of load: single shots, a belt, buckshot, blasts, a sight picture.
const GUNS: Array[String] = ["M14/P", "MG42/A", "SPAS-12", "M32A1 MGL", "Model 629", "AUG A1"]
const GUN_SECONDS: float = 15.0
const SLICE: float = 10.0
const TURN_SPEED: float = 3.6  # rad/s
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back"]

static var queue: Array[String] = []
static var reports: Array[Dictionary] = []
static var stamp: String = ""

var map: ChinatownMap
var player: Player
var bench: FrameBench
var seconds: float = SECONDS
var _t: float = 0.0
var _slices: Array[Dictionary] = []
var _route: PackedVector3Array = PackedVector3Array()
var _leg: int = 0
var _gun: int = -1
var _shot: float = 0.0
var _hitch: float = 0.0
var _slice_ms: float = 0.0
var _slice_frames: int = 0
var _peak_memory: int = 0
var _status: Label
var _done: bool = false
var _worst: bool = false
var _gore_before: int = 0
var _blast: float = WORST_EVERY
## `-- --bench-fight=<seconds>` on a map's scene: that map alone, then quit.
var _quit: bool = false


## Queues the round and loads its first map.
static func begin(tree: SceneTree, maps: Array[String] = MAPS) -> void:
	queue = maps.duplicate()
	reports.clear()
	stamp = ""
	_load_next()


static func _load_next() -> void:
	Loading.go(queue[0].trim_suffix(WORST), "BENCHMARK")


static func wanted_on(scene_path: String) -> bool:
	return not queue.is_empty() and queue[0].trim_suffix(WORST) == scene_path


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	bench = FrameBench.new()
	bench.finished.connect(_on_measured)
	add_child(bench)
	_status = RunUi.heading("", 18, RunUi.C_DIM)
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 20)
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_status)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--bench-fight="):
			seconds = a.trim_prefix("--bench-fight=").to_float()
			_quit = true
	_worst = (not queue.is_empty() and queue[0].ends_with(WORST)) or "--bench-worst" in OS.get_cmdline_user_args()
	if _worst:
		seconds = minf(seconds, WORST_SECONDS)
		_gore_before = Settings.gore_level
		Settings.gore_level = 2
		var crowd: RollingSpawnConfig = map.wave_mode.config.duplicate() as RollingSpawnConfig
		crowd.start_count = crowd.max_alive
		crowd.low_water = crowd.max_alive
		crowd.batch = 4
		crowd.spawn_gap = 0.2
		map.wave_mode.config = crowd
	if stamp.is_empty():
		stamp = Time.get_datetime_string_from_system().replace("T", " ")
	player.invulnerable = true
	seed(SEED)
	map.wave_mode.use_seed(SEED)
	map.wave_mode.start()


func _exit_tree() -> void:
	_let_go()


func _process(delta: float) -> void:
	if _done or get_tree().paused:
		return
	_t += delta
	if _t < WARMUP:
		_hitch = maxf(_hitch, Settings.adaptive.frame_seconds * 1000.0)
	elif not bench.is_running():
		bench.start(seconds)
	else:
		_measure()
	_status.text = "BENCHMARK   %s   %d %%   ·   %s stops it" % [
		_leg_name(), roundi(bench.progress() * 100.0), Glyphs.of(&"pause")]
	_pick_gun()
	_walk()
	_fight(delta)
	if _worst:
		_blow_up(delta)


func _leg_name() -> String:
	return "Worst case" if _worst else map_name(map.scene_file_path)


## Two men in view come apart, and a shell goes off between them.
func _blow_up(delta: float) -> void:
	_blast -= delta
	if _blast > 0.0:
		return
	_blast = WORST_EVERY
	var eye: Vector3 = player.camera().global_position
	var near: Array[Enemy] = []
	for e: Enemy in map.wave_mode.enemies:
		if is_instance_valid(e) and e.alive:
			near.append(e)
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	for e: Enemy in near.slice(0, 2):
		Fx.explosion(e.global_position + Vector3.UP * 0.3, Vector3.UP, 2.4, false)
		e.burst((e.global_position - eye).normalized() * 6.0 + Vector3.UP * 3.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _done and InputBindings.menu_pressed(event, &"pause"):
		get_viewport().set_input_as_handled()
		bench.cancel()
		queue.clear()
		_finish()


# ------------------------------------------------------------------ the bot

func _pick_gun() -> void:
	var want: int = GUNS.find("MG42/A") if _worst else int(_t / GUN_SECONDS) % GUNS.size()
	if want == _gun:
		return
	_gun = want
	var i: int = player.weapon().index_of(GUNS[want])
	if i >= 0:
		player.weapon().script_hold(false)
		player.weapon().request_switch(i)


## Round the map's spawn points near the middle, in their own order.
func _walk() -> void:
	if map.spawns_fixed < 0:
		return
	if _route.is_empty():
		var home: Vector3 = map.bench_point()
		var nav: RID = map.get_world_3d().navigation_map
		var last: Vector3 = player.global_position
		for p: Vector3 in [home] + map.spawn_points:
			if p.distance_to(home) < 26.0 and p.distance_to(last) > 6.0 and _route.size() < 400:
				var path: PackedVector3Array = NavigationServer3D.map_get_path(nav, last, p, true)
				if not path.is_empty():
					_route.append_array(path)
					last = path[-1]
		if _route.is_empty():
			_route.append(home)
	var to: Vector3 = _route[_leg] - player.global_position
	to.y = 0.0
	if to.length() < 0.8:
		_leg = (_leg + 1) % _route.size()
		return
	var local: Vector3 = to.normalized().rotated(Vector3.UP, -player.yaw)
	_push(&"move_left", -local.x)
	_push(&"move_right", local.x)
	_push(&"move_forward", -local.z)
	_push(&"move_back", local.z)


static func _push(action: StringName, amount: float) -> void:
	if amount > 0.05:
		Input.action_press(action, amount)
	else:
		Input.action_release(action)


func _let_go() -> void:
	for a: StringName in MOVES:
		Input.action_release(a)
	if is_instance_valid(player):
		player.weapon().end_script_input()


func _fight(delta: float) -> void:
	var eye: Vector3 = player.camera().global_position
	var best: Enemy = null
	var nearest: float = INF
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	for e: Enemy in map.wave_mode.enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d: float = e.global_position.distance_to(eye)
		if d < nearest and RollingSpawner.sees(space, eye, e.global_position):
			nearest = d
			best = e
	var gun: PlayerWeapon = player.weapon()
	var look: Vector3 = _route[_leg] - eye if not _route.is_empty() else -player.camera().global_basis.z
	look.y = 0.0
	if best:
		look = best.body.chest_position() - eye
	var yaw: float = rotate_toward(player.yaw, atan2(-look.x, -look.z), TURN_SPEED * delta)
	var pitch: float = rotate_toward(player.pitch, atan2(look.y, Vector2(look.x, look.z).length()), TURN_SPEED * delta)
	player.set_view(yaw, pitch)
	_shot -= delta
	var on_him: bool = best != null and look.normalized().dot(-player.camera().global_basis.z) > 0.997
	gun.script_hold(_worst or (on_him and fposmod(_t, 1.2) < 0.8))
	if gun.mechanism.loaded() == 0:
		gun.script_input(false, false, true)
	elif on_him and _shot <= 0.0:
		_shot = 0.45
		gun.script_input(true, nearest > 12.0)


# ------------------------------------------------------------------ the numbers

func _measure() -> void:
	_slice_ms += Settings.adaptive.frame_seconds * 1000.0
	_slice_frames += 1
	if _slice_ms < SLICE * 1000.0:
		return
	var memory: int = resident_bytes()
	_peak_memory = maxi(_peak_memory, memory)
	_slices.append({"fps": _slice_frames * 1000.0 / _slice_ms, "heat": HeatGuard.thermal_status(), "memory": memory})
	_slice_ms = 0.0
	_slice_frames = 0


func _on_measured(result: Dictionary) -> void:
	result["map"] = _leg_name()
	result["warmup_worst_ms"] = _hitch
	result["slices"] = _slices
	result["memory_peak"] = maxi(_peak_memory, resident_bytes())
	result["memory_total"] = OS.get_memory_info()["physical"]
	result["video_memory"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	result["kills"] = map.wave_mode.kills
	reports.append(result)
	Settings.store_bench_result(result)
	print("bench: ", JSON.stringify(result))
	queue.pop_front()
	_finish()


func _finish() -> void:
	_done = true
	_let_go()
	if _worst:
		Settings.gore_level = _gore_before
	map.wave_mode.stop()
	if not queue.is_empty():
		_load_next()
		return
	_status.hide()
	get_tree().paused = true
	var text: String = report_text(reports, stamp)
	var at: String = save(text) if not reports.is_empty() else ""
	if not reports.is_empty():
		DisplayServer.clipboard_set(text)
	_show_results(at)


## Everything resident in RAM, as the phone counts it (the engine's own
## counter misses the driver and the audio).
static func resident_bytes() -> int:
	var f: FileAccess = FileAccess.open("/proc/self/status", FileAccess.READ)
	while f and not f.eof_reached():
		var line: String = f.get_line()
		if line.begins_with("VmRSS:"):
			return line.to_int() * 1024
	return OS.get_static_memory_usage()


static func num(v: Variant) -> float:
	return v if v is float or v is int else 0.0


static func map_name(path: String) -> String:
	return str(PauseMenu.MAPS.get(path, path.get_file()))


## Download on the phone (visible in Files), the app's own folder elsewhere.
static func save(text: String) -> String:
	var file_name: String = "graft-benchmark %s.txt" % stamp.replace(":", "-")
	var folders: Array[String] = ["user://bench"]
	if OS.has_feature("android"):
		folders.push_front(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS))
	DirAccess.make_dir_recursive_absolute("user://bench")
	for folder: String in folders:
		var f: FileAccess = FileAccess.open(folder.path_join(file_name), FileAccess.WRITE)
		if f:
			f.store_string(text)
			return folder.path_join(file_name)
	return ""


static func report_text(of: Array[Dictionary], when: String) -> String:
	var lines: PackedStringArray = [
		"GRAFT benchmark, %s, build %s" % [when, ProjectSettings.get_setting("application/config/version")],
		"%s, %s, %s %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name(), OS.get_name(), OS.get_version()],
		"%s renderer, 3D scale setting %d %% of %s, edges %s, picture %s, glow %s, gore %s" % [
			Settings.current_renderer(), roundi(Settings.render_scale * 100.0), DisplayServer.window_get_size(),
			Settings.choice_name(&"anti_aliasing"), Settings.choice_name(&"picture"),
			"on" if Settings.bloom else "off", Settings.gore_name()],
	]
	for r: Dictionary in of:
		lines.append("")
		lines.append(str(r["map"]).to_upper())
		# Adaptive resolution can settle at a different scale on every
		# map before FrameBench holds it steady for the timed fight.
		if r.has("render_scale"):
			lines.append("  measured 3D scale %.1f %%" % (100.0 * num(r["render_scale"])))
		if r.has("reduced_detail"):
			lines.append("  distant geometry %s" % ("reduced" if r["reduced_detail"] else "normal"))
		if r.has("pipeline_compilations"):
			var counts: Dictionary = r["pipeline_compilations"]
			lines.append("  pipelines compiled during play, %d at draw, %d specialized, %d mesh, %d surface, %d canvas" % [
				counts["draw"], counts["specialization"], counts["mesh"], counts["surface"], counts["canvas"]])
		lines.append("  average %.1f fps (%.1f ms), slowest 1 %% %.1f fps, worst frame %.0f ms" % [
			r["avg_fps"], r["avg_ms"], r["low_1pct_fps"], r["max_ms"]])
		if r.has("frame_buckets_ms"):
			var buckets: Dictionary = r["frame_buckets_ms"]
			lines.append("  95 %% under %.1f ms, 99 %% under %.1f ms, %d of %d frames over 33.4 ms" % [
				r["p95_ms"], r["p99_ms"], buckets[">33.4"], r["frames"]])
		lines.append("  GPU %.1f ms (95 %% under %.1f), draw work %.1f ms" % [r["gpu_avg_ms"], r["gpu_p95_ms"], r["render_cpu_avg_ms"]])
		lines.append("  %d draw calls (95 %% under %d), %d k triangles (95 %% under %d k)" % [
			r["draws_avg"], r["draws_p95"], roundi(num(r["prims_avg"]) / 1000.0), roundi(num(r["prims_p95"]) / 1000.0)])
		lines.append("  memory %.2f of %.1f GB, graphics %d MB" % [
			num(r["memory_peak"]) / 1e9, num(r["memory_total"]) / 1e9, roundi(num(r["video_memory"]) / 1e6)])
		var fps: PackedStringArray = []
		var heat: PackedStringArray = []
		for s: Dictionary in r["slices"]:
			fps.append("%.0f" % s["fps"])
			var step: int = s["heat"]
			heat.append(HeatGuard.THERMAL_NAMES[step] if step >= 0 else "?")
		lines.append("  fps every %d s: %s" % [roundi(SLICE), " ".join(fps)])
		lines.append("  heat every %d s: %s" % [roundi(SLICE), " ".join(heat)])
		lines.append("  first %d s, not counted: worst frame %.0f ms. %d men down." % [roundi(WARMUP), r["warmup_worst_ms"], r["kills"]])
	return "\n".join(lines) + "\n"


func _show_results(at: String) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(RunUi.wash(0.85))
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.custom_minimum_size.x = 860
	centre.add_child(column)
	column.add_child(RunUi.heading("BENCHMARK" if at else "BENCHMARK STOPPED", 34))
	for r: Dictionary in reports:
		column.add_child(RunUi.label("%s   %.0f fps on average, %.0f in the slowest 1 %%, %.1f ms of GPU, %.2f GB" % [
			r["map"], r["avg_fps"], r["low_1pct_fps"], r["gpu_avg_ms"], num(r["memory_peak"]) / 1e9], 20))
	if at:
		column.add_child(RunUi.label("Copied. Paste it into the chat, or send the file: %s" % at, 18, RunUi.C_DIM, true))
	else:
		column.add_child(RunUi.label("No map was finished, so there is nothing to send.", 18, RunUi.C_DIM))
	var back := Button.new()
	back.text = "Main menu"
	RunUi.action(back, true)
	back.pressed.connect(func() -> void:
		get_tree().paused = false
		ChinatownMap.menu_on_load = true
		Loading.go(MAPS[0], ""))
	column.add_child(back)
	back.grab_focus()
	EventBus.benchmark_finished.emit(reports[-1] if not reports.is_empty() else {})
	if _quit:
		print(report_text(reports, stamp))
		get_tree().quit()
