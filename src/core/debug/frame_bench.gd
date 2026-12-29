class_name FrameBench
extends Node
## Records frame times for a fixed duration and summarises them. Used for
## the M0 renderer comparison (Mobile vs Compatibility, by measured frame time).
## Results go to user://bench/<renderer>_<time>.json and to Settings.

signal finished(result: Dictionary)

var _frame_ms: PackedFloat32Array = PackedFloat32Array()
var _gpu_ms: PackedFloat32Array = PackedFloat32Array()
## Render CPU time (culling, draw lists, driver) on the render thread.
var _cpu_ms: PackedFloat32Array = PackedFloat32Array()
var _prims: PackedFloat32Array = PackedFloat32Array()
var _draws: PackedFloat32Array = PackedFloat32Array()
var _duration: float = 0.0
var _elapsed: float = 0.0
var _running: bool = false
var _saved_max_fps: int = 0
var _saved_cap_setting: int = 0
var _saved_held: bool = false
var _first_frame: bool = false
var _last_tick: int = 0
var _tick_counts: Dictionary[int, int] = {}
var _pipeline_start: Dictionary[String, int] = {}


func is_running() -> bool:
	return _running


## 0..1 progress of the current run.
func progress() -> float:
	return clampf(_elapsed / _duration, 0.0, 1.0) if _duration > 0.0 else 0.0


func start(duration_sec: float) -> void:
	if _running:
		return
	_frame_ms.clear()
	_gpu_ms.clear()
	_cpu_ms.clear()
	_prims.clear()
	_draws.clear()
	_tick_counts.clear()
	_duration = duration_sec
	_elapsed = 0.0
	_running = true
	_first_frame = true
	# Uncap so the numbers show headroom; vsync still limits to the panel rate.
	_saved_max_fps = Engine.max_fps
	_saved_cap_setting = Settings.max_fps
	Engine.max_fps = 0
	_saved_held = Settings.adaptive.held
	Settings.adaptive.held = true
	_pipeline_start = _pipeline_counts()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(_delta: float) -> void:
	if not _running:
		return
	# Skip the inter-frame interval spanning setup and the previous cap.
	var ticks: int = Engine.get_physics_frames()
	var delta: float = Settings.adaptive.frame_seconds
	if _first_frame or delta <= 0.0:
		_first_frame = false
		_last_tick = ticks
		return
	var n: int = ticks - _last_tick
	_tick_counts[n] = _tick_counts.get(n, 0) + 1
	_last_tick = ticks
	_elapsed += delta
	_frame_ms.append(delta * 1000.0)
	var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if gpu > 0.0:
		_gpu_ms.append(gpu)
	var cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
	if cpu > 0.0:
		_cpu_ms.append(cpu)
	_prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if _elapsed >= _duration:
		_finish()


func _exit_tree() -> void:
	cancel()


func _notification(what: int) -> void:
	if _running and (what == NOTIFICATION_UNPAUSED or what == NOTIFICATION_APPLICATION_RESUMED):
		_first_frame = true  # exclude physics ticks accumulated behind the menu


## Map changes and returning to the menu can interrupt a benchmark.
func cancel() -> void:
	if not _running:
		return
	_running = false
	# Keep changes the player made in Options during a paused benchmark.
	Engine.max_fps = Settings.max_fps if Settings.max_fps != _saved_cap_setting else _saved_max_fps
	Settings.adaptive.held = _saved_held
	if not _saved_held:
		Settings.adaptive.configure(Settings.adaptive_resolution, Settings.render_scale)


## These are cumulative engine counters. Sample only at the ends of the
## measured interval so warm-up and earlier maps don't count against it.
static func _pipeline_counts() -> Dictionary[String, int]:
	return {
		"canvas": int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)),
		"mesh": int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)),
		"surface": int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)),
		"draw": int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)),
		"specialization": int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)),
	}


func _finish() -> void:
	var measured_scale: float = get_tree().root.scaling_3d_scale
	var reduced_detail := Settings.adaptive.reduced_detail
	var compiled := _pipeline_counts()
	for source: String in compiled:
		compiled[source] -= _pipeline_start[source]
	cancel()
	var result: Dictionary = summarize(_frame_ms)
	result["pipeline_compilations"] = compiled
	result["gpu_avg_ms"] = _mean(_gpu_ms)
	result["render_cpu_avg_ms"] = _mean(_cpu_ms)
	result["prims_avg"] = _mean(_prims)
	result["draws_avg"] = _mean(_draws)
	_gpu_ms.sort()
	_prims.sort()
	_draws.sort()
	result["gpu_p95_ms"] = _percentile(_gpu_ms, 0.95)
	result["prims_p95"] = _percentile(_prims, 0.95)
	result["draws_p95"] = _percentile(_draws, 0.95)
	result["physics_ticks_per_frame"] = _tick_counts.duplicate()
	var hz: float = DisplayServer.screen_get_refresh_rate()
	result["refresh_hz"] = hz if hz > 0.0 else null
	result["swappy_mode"] = Settings.current_pacing_mode() if OS.has_feature("android") else null
	result["renderer"] = RenderingServer.get_current_rendering_method()
	result["driver"] = RenderingServer.get_current_rendering_driver_name()
	result["gpu"] = RenderingServer.get_video_adapter_name()
	result["render_scale"] = measured_scale
	result["reduced_detail"] = reduced_detail
	result["window"] = DisplayServer.window_get_size()
	result["time"] = Time.get_datetime_string_from_system()
	_write(result)
	finished.emit(result)


## Average, percentiles and max of frame times in milliseconds.
static func summarize(frame_ms: PackedFloat32Array) -> Dictionary:
	var sorted: PackedFloat32Array = frame_ms.duplicate()
	sorted.sort()
	var avg: float = _mean(sorted)
	# Exclusive buckets for one, two, three and four refreshes at 120 Hz.
	var buckets: Dictionary[String, int] = {"<=8.4": 0, "<=16.7": 0, "<=25": 0, "<=33.4": 0, ">33.4": 0}
	for ms: float in sorted:
		var us: int = roundi(ms * 1000.0)
		if us <= 8400:
			buckets["<=8.4"] += 1
		elif us <= 16700:
			buckets["<=16.7"] += 1
		elif us <= 25000:
			buckets["<=25"] += 1
		elif us <= 33400:
			buckets["<=33.4"] += 1
		else:
			buckets[">33.4"] += 1
	return {
		"frames": sorted.size(),
		"frame_buckets_ms": buckets,
		"low_1pct_fps": low_1pct_fps(sorted),
		"avg_ms": avg,
		"p50_ms": _percentile(sorted, 0.50),
		"p95_ms": _percentile(sorted, 0.95),
		"p99_ms": _percentile(sorted, 0.99),
		"max_ms": sorted[sorted.size() - 1] if sorted.size() > 0 else 0.0,
		"avg_fps": 1000.0 / avg if avg > 0.0 else 0.0,
	}


## Effective frame rate over the slowest 1% of frames.
static func low_1pct_fps(sorted: PackedFloat32Array) -> float:
	var count: int = ceili(sorted.size() * 0.01)
	var total: float = 0.0
	for i: int in count:
		total += sorted[-1 - i]
	return 1000.0 * count / total if total > 0.0 else 0.0


static func _percentile(sorted: PackedFloat32Array, q: float) -> float:
	if sorted.is_empty():
		return 0.0
	var index: int = clampi(ceili(q * sorted.size()) - 1, 0, sorted.size() - 1)
	return sorted[index]


static func _mean(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return 0.0
	var total: float = 0.0
	for v: float in values:
		total += v
	return total / values.size()


func _write(result: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute("user://bench")
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
	var path: String = "user://bench/%s_%s.json" % [result["renderer"], stamp]
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(result, "  "))
		print("bench: wrote ", ProjectSettings.globalize_path(path))
