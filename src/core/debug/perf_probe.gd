class_name PerfProbe
extends Node
## CPU cost probe for the cloud (`-- --perf=<seconds>` on Chinatown, best
## with --headless): rolling spawns on, the player invulnerable, and a bot
## that fires the M14 at a random man every BOT_GAP seconds from the
## player's eye, so the fight has hits, cuts, ragdolls, blood and respawns.
## After WARMUP seconds it records every frame for <seconds>, then prints
## one JSON line ("perf: {...}") and quits.
##
## Built 2026-11-11 when the phone held ~45 fps in Chinatown whatever the
## render scale: the frame wasn't paying for pixels. Scripts can add their
## own sections with PerfProbe.add(&"name", usec) (see `sections`).
## `godot --headless -d ... --perf-profile` also prints the cost of every
## script function over the measured time.

const WARMUP: float = 6.0
const BOT_GAP: float = 0.45

static var sections: Dictionary[StringName, int] = {}
static var calls: Dictionary[StringName, int] = {}
static var worst: Dictionary[StringName, int] = {}
static var enabled: bool = false

var seconds: float = 20.0
## Cloud experiments (--perf-exp=<name>): switch one system off for every man
## to see what it costs. noanim, nopose, noai, nonav.
var experiment: String = ""
## No bot (--perf-calm): eight men alive the whole run, a steady load.
var calm: bool = false
var player: Player
var _t: float = 0.0
var _bot: float = 1.0
var _frames: PackedFloat32Array = PackedFloat32Array()
var _proc: PackedFloat32Array = PackedFloat32Array()
var _phys: PackedFloat32Array = PackedFloat32Array()
var _last_us: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _peak: Dictionary[String, int] = {}
var _snap: Dictionary[StringName, int] = {}
var _ticks: PackedInt32Array = PackedInt32Array()
## Rendering (not headless): draw calls, primitives, objects, render CPU/GPU ms per frame.
var _draws: PackedFloat32Array = PackedFloat32Array()
var _prims: PackedFloat32Array = PackedFloat32Array()
var _objs: PackedFloat32Array = PackedFloat32Array()
var _rcpu: PackedFloat32Array = PackedFloat32Array()
## Turn the view a full circle every SPIN_SECONDS (--perf-spin).
var spin: bool = false
var _yaw0: float = 0.0
var _last_tick: int = 0
var _slow: Array = []
## The main thread's own CPU time at the start (Linux): other programs on the
## machine don't count. With --fixed-fps 60 every frame has one physics tick, as
## on the phone at 60 fps.
var _cpu0: float = 0.0


## Marks when the last node of a phase is done, so a frame splits into: the
## nodes' physics step, the physics engine and navigation, the nodes' process
## step, and the rest (transforms, skeletons, rendering server, audio).
class Bracket:
	extends Node
	var probe: PerfProbe

	func _ready() -> void:
		process_priority = 100000
		process_physics_priority = 100000

	func _process(_delta: float) -> void:
		probe._mark(3)

	func _physics_process(_delta: float) -> void:
		probe._mark(1)


var _end: Bracket
const PHASES: Array[String] = ["rest", "physics nodes", "physics engine", "process nodes"]
var _phase: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var _phase_us: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _mark_us: int = 0


## Time since the last mark belongs to `phase`.
func _mark(phase: int) -> void:
	var now: int = Time.get_ticks_usec()
	_phase_us[phase] += now - _mark_us
	_mark_us = now


func _physics_process(_delta: float) -> void:
	_mark(0 if _phase_us[1] == 0.0 else 2)


## `--perf-ab=<a>,<b>...`: in one run, each system in turn is switched off for
## AB_FRAMES and back on for as long, so both sides see the same fight and the
## same busy machine. The report has the difference of the medians by phase.
const AB_FRAMES: int = 40
const AB_SKIP: int = 6
var ab: PackedStringArray = PackedStringArray()
var _ab_at: int = -1
var _ab_frames: int = 0
var _ab_targets: Array[Node] = []
var _ab_data: Dictionary[String, Samples] = {}


class Samples:
	extends RefCounted
	var by_phase: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]


func _ab_step() -> void:
	if ab.is_empty():
		return
	_ab_frames += 1
	if _ab_at >= 0 and _ab_frames > AB_SKIP:
		var key: String = "%s %d" % [ab[_ab_at / 2], _ab_at % 2]
		if not _ab_data.has(key):
			_ab_data[key] = Samples.new()
		for i: int in 4:
			_ab_data[key].by_phase[i].append(_phase_us[i] / 1000.0)
	if _ab_at < 0 or _ab_frames >= AB_FRAMES:
		_ab_frames = 0
		# Restore the previous target with its own switch before starting
		# the next baseline (e.g. hide:enemy followed by zones).
		if _ab_at >= 0 and _ab_at % 2 == 1:
			_ab_switch(ab[_ab_at / 2], false)
		_ab_at = (_ab_at + 1) % (ab.size() * 2)
		if _ab_at % 2 == 1:
			_ab_switch(ab[_ab_at / 2], true)


func _ab_switch(what: String, off: bool) -> void:
	if off:
		_ab_targets = _ab_find(what)
	for i: int in _ab_targets.size():
		if not is_instance_valid(_ab_targets[i]):
			continue
		var t: Node = _ab_targets[i]
		if what.begins_with("hide:"):
			(t as Node3D).visible = not off
		elif what == "follow":
			(t as Node3D).top_level = off  # left where they are: nothing moves them
		elif t is CharacterBody3D:
			# Stop the controller. Taking its capsule out of the world while
			# move_and_slide() keeps running measures Jolt errors instead.
			t.set_physics_process(not off)
		elif t is PhysicsBody3D:
			var space: RID = player.get_world_3d().space
			PhysicsServer3D.body_set_space((t as PhysicsBody3D).get_rid(), RID() if off else space)
		elif t is AnimationTree:
			(t as AnimationTree).active = not off
		else:
			t.process_mode = Node.PROCESS_MODE_DISABLED if off else Node.PROCESS_MODE_INHERIT


## Node names, class names, script file names or one of the sets below.
func _ab_find(what: String) -> Array[Node]:
	var out: Array[Node] = []
	var key: String = what.trim_prefix("hide:")
	for n: Node in get_tree().root.find_children("*", "", true, false):
		var hb: HitboxPart = n as HitboxPart
		var source: Variant = n.get_script()
		var file: String = ""
		if source is Script:
			var script: Script = source
			file = script.resource_path.get_file().get_basename()
		var hit: bool = false
		match key:
			"zones", "follow":
				hit = hb != null
			"livezones":
				hit = hb != null and hb.target is Enemy and (hb.target as Enemy).alive
			"deadzones":
				hit = hb != null and hb.target is Enemy and not (hb.target as Enemy).alive
			"loose":
				hit = n is RigidBody3D
			"livebones":
				hit = n is PhysicalBone3D
			_:
				hit = n.get_class() == key or String(n.name) == key or file == key
		# Only what's running now: switching back on must not wake what was asleep.
		if not hit:
			continue
		if what.begins_with("hide:"):
			hit = n is Node3D and (n as Node3D).visible
		elif what == "follow":
			hit = not (n as Node3D).top_level
		elif n is CharacterBody3D:
			hit = n.is_physics_processing()
		elif n is PhysicsBody3D:
			hit = PhysicsServer3D.body_get_space((n as PhysicsBody3D).get_rid()).is_valid()
		elif n is AnimationTree:
			hit = (n as AnimationTree).active
		else:
			hit = n.process_mode == Node.PROCESS_MODE_INHERIT
		if hit:
			out.append(n)
	return out


static func _median(a: PackedFloat32Array) -> float:
	var s: PackedFloat32Array = a.duplicate()
	s.sort()
	return s[s.size() / 2] if s.size() > 0 else 0.0


func _ab_report() -> void:
	for name: String in ab:
		var on: Samples = _ab_data.get(name + " 0")
		var off: Samples = _ab_data.get(name + " 1")
		if on == null or off == null:
			continue
		var line: String = ""
		var total: float = 0.0
		for i: int in 4:
			var a: float = _median(on.by_phase[i])
			var d: float = a - _median(off.by_phase[i])
			total += d
			line += "  %s %+.2f (%.2f)" % [PHASES[i], d, a]
		print("ab: %-22s costs %+.2f ms = %s" % [name, total, line])


static func add(key: StringName, usec: int) -> void:
	if enabled:
		sections[key] = sections.get(key, 0) + usec
		calls[key] = calls.get(key, 0) + 1
		var w: int = worst.get(key, 0)
		worst[key] = maxi(w, usec)


func _ready() -> void:
	_rng.seed = 99
	var map: ChinatownMap = get_parent() as ChinatownMap
	if map != null and map.wave_mode != null:
		map.wave_mode.use_seed(7)  # the same men every run
	if "--pipelines" in OS.get_cmdline_user_args():
		add_child(PipelineWatch.new())
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	process_priority = -1000
	process_physics_priority = -1000
	_end = Bracket.new()
	_end.probe = self
	add_child(_end)


func _process(delta: float) -> void:
	_mark(2 if _phase_us[1] > 0.0 else 0)
	if enabled:
		for i: int in 4:
			_phase[i].append(_phase_us[i] / 1000.0)
		_ab_step()
	_phase_us.fill(0.0)
	_t += delta
	_bot -= delta
	if _bot <= 0.0 and not calm:
		_bot = BOT_GAP
		_shoot()
	var now: int = Time.get_ticks_usec()
	if _t < WARMUP:
		_last_us = now
		sections.clear()
		calls.clear()
		worst.clear()
		return
	if not enabled:
		# Uncapped: each frame then lasts as long as its work (no render
		# headless), so frames with no physics tick time the process side
		# alone and frames with one tick time process + physics.
		_yaw0 = player.rotation.y
		Engine.max_fps = 0
		OS.low_processor_usage_mode = false
		# Headless never draws, so the main loop sleeps this long every frame.
		OS.low_processor_usage_mode_sleep_usec = 0
		_last_tick = Engine.get_physics_frames()
		_last_us = now
		_cpu0 = _cpu_ms()
		enabled = true
		print("perf: measuring")
		if "--perf-profile" in OS.get_cmdline_user_args() and EngineDebugger.has_profiler(&"scripts"):
			EngineDebugger.profiler_enable(&"scripts", true)
		return
	var ticks: int = Engine.get_physics_frames() - _last_tick
	_last_tick = Engine.get_physics_frames()
	_ticks.append(ticks)
	if not experiment.is_empty():
		_apply_experiment()
	_frames.append((now - _last_us) / 1000.0)
	_last_us = now
	var proc_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_proc.append(proc_ms)
	_phys.append(phys_ms)
	if _frames[-1] > 12.0:
		var top: Array = []
		for k: StringName in sections:
			var d: int = sections[k] - _snap.get(k, 0)
			if d > 500:
				top.append("%s %.1f" % [k, d / 1000.0])
		_slow.append(["%.1f ms, %d ticks" % [_frames[-1], ticks], top])
	_snap = sections.duplicate()
	if DisplayServer.get_name() != "headless":
		var vp: RID = get_viewport().get_viewport_rid()
		_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)
		_objs.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		_rcpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
	if spin:
		player.set_view(_yaw0 + TAU * (_t - WARMUP) / seconds, -0.05)
	_track(&"enemies")
	_track(&"ragdolls_active")
	if _t >= WARMUP + seconds:
		_report()


static func _cpu_ms() -> float:
	if OS.get_name() != "Linux":
		return 0.0
	var file: FileAccess = FileAccess.open("/proc/self/task/%d/stat" % OS.get_process_id(), FileAccess.READ)
	if file == null:
		return 0.0
	var stat: String = file.get_line()  # /proc files say they're empty: read the line
	var after: PackedStringArray = stat.get_slice(") ", stat.get_slice_count(") ") - 1).split(" ")
	return (after[11].to_float() + after[12].to_float()) * 10.0  # user + system, in ticks of 10 ms


func _track(group: StringName) -> void:
	var n: int = get_tree().get_node_count_in_group(group)
	var prev: int = _peak.get(String(group), 0)
	_peak[String(group)] = maxi(prev, n)


func _shoot() -> void:
	var men: Array[Node] = get_tree().get_nodes_in_group(&"enemies")
	if men.is_empty() or player == null:
		return
	var e: Enemy = men[_rng.randi() % men.size()] as Enemy
	if e == null or not e.alive:
		return
	var zones: Array[StringName] = [&"chest", &"head", &"l_upper_arm", &"r_thigh", &"stomach", &"r_forearm"]
	var z: StringName = zones[_rng.randi() % zones.size()]
	var hb: HitboxPart = e.parts.get(z, null)
	var at: Vector3 = hb.global_position if hb else e.body.chest_position()
	var from: Vector3 = at + (player.camera().global_position - at).normalized() * 6.0
	var w: WeaponData = load("res://data/weapons/m14p.tres") as WeaponData
	Ballistics.fire(w, from, (at - from).normalized(), player)


func _apply_experiment() -> void:
	if experiment == "nozones" or experiment == "nocorpses":
		for n: Node in get_tree().root.find_children("*", "StaticBody3D", true, false):
			var hb: HitboxPart = n as HitboxPart
			if hb != null and (experiment == "nozones" or (hb.target is Enemy and not (hb.target as Enemy).alive)):
				PhysicsServer3D.body_set_space(hb.get_rid(), RID())
	match experiment:
		"noplayer":
			player.process_mode = Node.PROCESS_MODE_DISABLED
		"nohud":
			for hud: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
				hud.process_mode = Node.PROCESS_MODE_DISABLED
		"nobodies":
			# Loose things at rest and in motion: gibs, casings, props, dropped guns.
			for rb: Node in get_tree().root.find_children("*", "RigidBody3D", true, false):
				PhysicsServer3D.body_set_space((rb as RigidBody3D).get_rid(), RID())
		"noragdolls":
			for n: Node in get_tree().get_nodes_in_group(&"ragdolls_active"):
				if n is EnemyBody:
					(n as EnemyBody).freeze()
		"nophys":
			PhysicsServer3D.set_active(false)
		"nogore":
			Gore.process_mode = Node.PROCESS_MODE_DISABLED
			Fx.process_mode = Node.PROCESS_MODE_DISABLED
		"noaudio":
			for a: Node in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
				a.set_physics_process_internal(false)
		"nomusic":
			(get_node("/root/MusicDirector") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = n as Enemy
		if e == null or e.body == null:
			continue
		match experiment:
			"noanim":
				e.body._tree.active = false
			"nopose":
				e.body.pose.active = false
			"noai":
				e.set_physics_process(false)
			"nonav":
				e.nav.avoidance_enabled = false
			"hide":
				e.body.visible = false
			"hidemap":
				(get_parent() as ChinatownMap).map_root.visible = false
			"noskel":
				e.body.skeleton.process_mode = Node.PROCESS_MODE_DISABLED
			"nomove":
				e.velocity = Vector3.ZERO
				e._move_target = Vector3.INF


func _split(n: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in _ticks.size():
		if _ticks[i] == n:
			out.append(_frames[i])
	return out


## Visible geometry by kind (cloud check of what the renderer has to cull and draw).
func _dump() -> void:
	var kinds: Dictionary[String, int] = {}
	var tris: Dictionary[String, int] = {}
	for n: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var owner_name: String = String(g.get_parent().name) if g.get_parent() else ""
		var key: String = "%s/%s" % [g.get_class(), String(g.name).rstrip("0123456789")]
		if g is MeshInstance3D and (g as MeshInstance3D).mesh is ArrayMesh:
			var am: ArrayMesh = (g as MeshInstance3D).mesh as ArrayMesh
			var t: int = 0
			for si: int in am.get_surface_count():
				t += am.surface_get_array_index_len(si) / 3 if am.surface_get_array_index_len(si) > 0 else am.surface_get_array_len(si) / 3
			tris[key] = tris.get(key, 0) + t
		kinds[key] = kinds.get(key, 0) + 1
		owner_name = owner_name
	_dump_nodes()
	var keys: Array = kinds.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return kinds[a] > kinds[b])
	for k: String in keys.slice(0, 40):
		print("dump: %5d  %-50s tris %d" % [kinds[k], k, tris.get(k, 0)])


## What the scene tree holds and what runs every frame.
func _dump_nodes() -> void:
	var classes: Dictionary[String, int] = {}
	var running: Dictionary[String, int] = {}
	for n: Node in get_tree().root.find_children("*", "", true, false):
		classes[n.get_class()] = classes.get(n.get_class(), 0) + 1
		if not n.can_process():
			continue
		var source: Variant = n.get_script()
		var key: String = n.get_class()
		if source is Script:
			var script: Script = source
			key = script.resource_path.get_file()
		var runs: Dictionary[String, bool] = {
			"process": n.is_processing(), "physics": n.is_physics_processing(),
			"internal": n.is_processing_internal(), "physics internal": n.is_physics_processing_internal()}
		for kind: String in runs:
			if runs[kind]:
				var k: String = "%s: %s" % [kind, key]
				running[k] = running.get(k, 0) + 1
	var tables: Array[Dictionary] = [classes, running]
	for table: Dictionary in tables:
		var keys: Array = table.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return table[a] > table[b])
		print("nodes: " + ", ".join(keys.slice(0, 70).map(func(k: String) -> String: return "%s %d" % [k, table[k]])))


static func _stats(a: PackedFloat32Array) -> Dictionary:
	var s: PackedFloat32Array = a.duplicate()
	s.sort()
	var sum: float = 0.0
	for v: float in s:
		sum += v
	var n: int = maxi(s.size(), 1)
	var p95: float = s[mini(int(n * 0.95), s.size() - 1)] if s.size() > 0 else 0.0
	var top: float = 0.0
	var worst_n: int = maxi(n / 100, 1)
	for i: int in mini(worst_n, s.size()):
		top += s[s.size() - 1 - i]
	return {"avg": snappedf(sum / n, 0.01), "p50": snappedf(s[n / 2] if s.size() > 0 else 0.0, 0.01), "p95": snappedf(p95, 0.01), "worst1%": snappedf(top / worst_n, 0.01)}


func _report() -> void:
	enabled = false
	if EngineDebugger.has_profiler(&"scripts") and EngineDebugger.is_profiling(&"scripts"):
		# Prints every function's total and own time (tools/perf_functions.py sorts it).
		EngineDebugger.profiler_enable(&"scripts", false)
	var n: int = maxi(_frames.size(), 1)
	var per: Dictionary = {}
	var keys: Array = sections.keys()
	keys.sort_custom(func(a: StringName, b: StringName) -> bool: return sections[a] > sections[b])
	for k: StringName in keys:
		var us: int = sections[k]
		var c: int = calls[k]
		var w: int = worst[k]
		per[String(k)] = [snappedf(us / 1000.0 / n, 0.001), c, snappedf(w / 1000.0, 0.01)]
	var phases: Dictionary = {}
	for i: int in 4:
		phases[PHASES[i]] = _stats(_phase[i])
	var out: Dictionary = {
		"frames": _frames.size(),
		"main_thread_cpu_ms": snappedf((_cpu_ms() - _cpu0) / n, 0.001),
		"phases_ms": phases,
		"frame_ms": _stats(_frames),
		"no_tick_ms": _stats(_split(0)),
		"one_tick_ms": _stats(_split(1)),
		"process_ms": _stats(_proc),
		"physics_ms": _stats(_phys),
		"sections_ms_per_frame": per,
		"peak": _peak,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"physics_active": Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		"physics_pairs": Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		"gibs": Gore.gib_count(),
		"drops": Gore.drop_count(),
		"stains": Gore.splat_count(),
		"experiment": experiment,
		"draws": _stats(_draws),
		"prims_k": _stats(_prims),
		"objects": _stats(_objs),
		"render_cpu_ms": _stats(_rcpu),
		"slow_frames": _slow.slice(0, 40),
		"slow_count": _slow.size(),
	}
	_ab_report()
	print("perf: " + JSON.stringify(out))
	if "--perf-dump" in OS.get_cmdline_user_args():
		_dump()
	get_tree().quit(0)
