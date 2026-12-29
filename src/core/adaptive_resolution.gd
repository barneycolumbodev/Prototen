class_name AdaptiveResolution
extends Node
## Holds the frame rate by reducing distant geometry first, then trading
## 3D resolution when the GPU falls behind
## (playtest 2026-11-05: Chinatown ran at 28-29 fps on the Moto G). The HUD
## and text always render at full resolution; only the 3D view scales.
##
## Every WINDOW seconds it averages the GPU frame time (and the real frame
## time, in case the driver doesn't report GPU time). Over budget: scale
## down in proportion (pixels ∝ scale²). Comfortably under budget for a
## while: step back up toward the player's chosen render scale. Never below
## MIN_SCALE. Off in the pause menu (Render scale: fixed), and held still
## during benchmarks.
##
## Two more things live off the same windows: the frame rate the phone can
## hold evenly (FramePacer) and what a hot phone gives up (HeatGuard).

## HeatGuard took something away or gave it back; `gives_up` says what.
signal heat_changed

signal detail_changed(reduced: bool)

const WINDOW: float = 0.75
const MIN_SCALE: float = 0.6
## Ignore the first seconds after a scene load so shader-compile and upload
## hitches don't trip a fast map down to 0.85 and trigger an upscale pass.
const SETTLE_TIME: float = 1.5
## Discrete resolution tiers: avoids the 0.90-0.99 band where Mobile Vulkan's
## extra upscale pass costs nearly as much as rendering at 1.0, and reduces
## framebuffer reallocations on Mali.
const STEPS: Array[float] = [0.6, 0.67, 0.75, 0.85, 1.0]
## Budget as a share of the frame (leaves room for the CPU and vsync jitter).
const BUDGET_SHARE: float = 0.88
## Missed frames only count against resolution when the GPU timer is silent
## or says the GPU is busy (above this share of its budget). With the GPU at
## half load, a missed frame is the CPU's or the pacing's: fewer pixels
## wouldn't bring it back, only blur the picture (2026-11-12: the owner saw
## 45 fps at 70 % and at the 60 % floor alike, and a grainier image).
const GPU_BUSY: float = 0.75
## Seconds between two questions to Android about its temperature.
const HEAT_ASK: float = 5.0
## A GPU this far under budget may climb back up even while frames miss.
const GPU_IDLE: float = 0.6

## Only these meshes may step down. Keep the viewport LOD threshold alone
## so even the small parts of the weapon and sights retain their detail.
const SCENERY := &"adaptive_scenery"
const ACTORS := &"adaptive_actors"
const DOGS := &"adaptive_dogs"
const LOD_BIAS: Dictionary[StringName, float] = {SCENERY: 0.18, ACTORS: 0.55, DOGS: 0.35}
const RECOVERY_WINDOWS := 8

var enabled: bool = true
## The player's render scale: the most this will use.
var max_scale: float = 1.0
## Benchmarks set this so they measure a fixed resolution.
var held: bool = false
var scale: float = 1.0
var reduced_detail: bool = false
## Sample the wall clock once on the Settings autoload, before the overlay
## and the map's benchmark. Both still need it at a fixed render scale.
var frame_seconds: float = 0.0
var _last_us: int = 0
var pacer: FramePacer = FramePacer.new()
var heat: HeatGuard = HeatGuard.new()
## Pause → Display → Steady frames.
var steady: bool = true
## Is there a fight on? MusicDirector says (this autoload can't ask it).
var fight: bool = false
var _heat_ask: float = 0.0
var _status: int = -1

var _t: float = 0.0
var _gpu_sum: float = 0.0
var _gpu_samples: int = 0
var _n: int = 0
var _calm_windows: int = 0
var _settle: float = SETTLE_TIME


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	scale = max_scale
	get_tree().scene_changed.connect(reset)


## Restores the target render scale when changing maps so a slow level can't
## leave the next map stuck at a lower tier and extra upscale pass.
func reset() -> void:
	_last_us = 0
	_clear_window()
	_calm_windows = 0
	_settle = SETTLE_TIME
	pacer.reset(Settings.max_fps)
	pacer.refresh = DisplayServer.screen_get_refresh_rate()
	heat.new_map()
	EffectLoad.reset()
	if not held:
		set_reduced_detail(false)
		scale = top_scale()
		_apply()
		_apply_rate()


## The most resolution there is now: the player's, or a step less when hot.
func top_scale() -> float:
	if heat.level >= HeatGuard.Step.SCALE and max_scale > MIN_SCALE:
		return maxf(MIN_SCALE, _snap_down(max_scale, max_scale))
	return max_scale


## Has a hot phone given this up?
func gives_up(step_name: HeatGuard.Step) -> bool:
	return heat.level >= step_name


func _apply_rate() -> void:
	Engine.max_fps = pacer.rate if steady else Settings.max_fps


func configure(on: bool, user_scale: float) -> void:
	if enabled != on or not is_equal_approx(max_scale, user_scale):
		_clear_window()
		_calm_windows = 0
	enabled = on
	if not on:
		set_reduced_detail(false)
	max_scale = user_scale
	scale = top_scale() if not on else minf(scale, top_scale())
	if steady != Settings.steady_frames or pacer.limit != Settings.max_fps:
		steady = Settings.steady_frames
		pacer.reset(Settings.max_fps)
	if not held:
		_apply_rate()
	if not held and not is_equal_approx(get_tree().root.scaling_3d_scale, scale):
		_apply()


## Group membership follows the scene tree. Spawns during an overload
## start at the current setting without polling from each actor.
func track(mesh: GeometryInstance3D, group: StringName) -> void:
	mesh.add_to_group(group)
	mesh.lod_bias = LOD_BIAS[group] if reduced_detail else 1.0


func set_reduced_detail(reduced: bool) -> void:
	if reduced == reduced_detail:
		return
	reduced_detail = reduced
	for group: StringName in LOD_BIAS:
		get_tree().set_group(group, &"lod_bias", LOD_BIAS[group] if reduced else 1.0)
	detail_changed.emit(reduced)


func _clear_window() -> void:
	_t = 0.0
	_gpu_sum = 0.0
	_gpu_samples = 0
	_n = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_last_us = 0


func _process(_delta: float) -> void:
	# Godot scales delta for the weapon wheel, hit-stop and dilation, and
	# clamps it on long frames. None of these change the display's cadence.
	var now: int = Time.get_ticks_usec()
	frame_seconds = (now - _last_us) * 0.000001 if _last_us else 0.0
	_last_us = now
	if frame_seconds > 0.0 and not Loading.active and not get_tree().paused:
		EffectLoad.watch(frame_seconds, frame_budget_ms() * 0.001)
	if held or Loading.active or get_tree().paused or frame_seconds <= 0.0:
		return
	# Keep a single load stall from dominating a whole control window.
	var delta: float = minf(frame_seconds, 0.1)
	if _settle > 0.0:
		_settle -= delta
		return
	_t += delta
	var sample: float = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if sample > 0.0:
		_gpu_sum += sample
		_gpu_samples += 1
	_n += 1
	if _t < WINDOW:
		return
	var gpu: float = _gpu_sum / maxi(1, _gpu_samples)
	var frame: float = _t * 1000.0 / _n
	_clear_window()
	var budget: float = frame_budget_ms()
	if enabled:
		_adjust(gpu, frame, budget)
	_pace(gpu, frame, budget)


## The slower things, from the same window: an even rate, and the heat.
func _pace(gpu: float, frame: float, budget: float) -> void:
	var cpu: float = (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	if steady:
		var pixels_help: bool = enabled and scale > MIN_SCALE + 0.001 and (gpu <= 0.0 or gpu > budget * BUDGET_SHARE * GPU_BUSY)
		if pacer.window(WINDOW, frame, maxf(cpu, gpu), pixels_help, fight):
			_apply_rate()
	_heat_ask -= WINDOW
	if _heat_ask <= 0.0:
		_heat_ask = HEAT_ASK
		_status = HeatGuard.thermal_status()
	if heat.window(WINDOW, maxf(cpu, gpu / (scale * scale)), 1000.0 / Settings.max_fps, fight, Settings.bloom, _status):
		scale = minf(scale, top_scale())
		_apply()
		heat_changed.emit()


func _adjust(gpu: float, frame: float, budget: float) -> void:
	var load_ms := _load_ms(gpu, frame, budget)
	if not reduced_detail and load_ms > budget * BUDGET_SHARE and get_tree().has_group(SCENERY):
		set_reduced_detail(true)
		_calm_windows = 0
		# Give the cheaper geometry a window to save a resolution change.
		# When badly behind, use both in the same window.
		if load_ms < budget * 1.25:
			return
	var next: float = clampf(step(scale, gpu, frame, budget, _calm_windows), MIN_SCALE, top_scale())
	_calm_windows = _calm_windows + 1 if is_calm(gpu, frame, budget) else 0
	if not is_equal_approx(next, scale):
		scale = next
		_calm_windows = 0
		_apply()
	elif reduced_detail and is_equal_approx(scale, top_scale()) and _calm_windows >= RECOVERY_WINDOWS:
		set_reduced_detail(false)
		_calm_windows = 0


func frame_budget_ms() -> float:
	var fps: int = Engine.max_fps if Engine.max_fps > 0 else 60
	return 1000.0 / fps


static func is_calm(gpu_ms: float, frame_ms: float, budget_ms: float) -> bool:
	var gpu_ok: bool = gpu_ms <= 0.0 or gpu_ms < budget_ms * BUDGET_SHARE * 0.72
	var gpu_idle: bool = gpu_ms > 0.0 and gpu_ms < budget_ms * BUDGET_SHARE * GPU_IDLE
	return gpu_ok and (frame_ms < budget_ms * 1.06 or gpu_idle)


static func _snap_down(want: float, current: float) -> float:
	var limit: float = minf(want, current - 0.001)
	for i: int in range(STEPS.size() - 1, -1, -1):
		if STEPS[i] <= limit + 0.001:
			return STEPS[i]
	return MIN_SCALE


static func _step_up(current: float) -> float:
	for s: float in STEPS:
		if s > current + 0.001:
			return s
	return STEPS[STEPS.size() - 1]


static func _load_ms(gpu_ms: float, frame_ms: float, budget_ms: float) -> float:
	var target: float = budget_ms * BUDGET_SHARE
	var load_ms: float = gpu_ms if gpu_ms > 0.0 else 0.0
	# Missed frames show in the frame time even when the GPU timer is silent.
	if frame_ms > budget_ms * 1.2 and (gpu_ms <= 0.0 or gpu_ms > target * GPU_BUSY):
		load_ms = maxf(load_ms, frame_ms * BUDGET_SHARE)
	return load_ms


## The next scale for one window of measurements. Pure, for tests.
static func step(current: float, gpu_ms: float, frame_ms: float, budget_ms: float, calm_windows: int) -> float:
	var target: float = budget_ms * BUDGET_SHARE
	var load_ms := _load_ms(gpu_ms, frame_ms, budget_ms)
	if load_ms > target:
		var k: float = sqrt(target / load_ms)
		var want: float = maxf(MIN_SCALE, maxf(current * k, current - 0.15))
		return _snap_down(want, current)
	if is_calm(gpu_ms, frame_ms, budget_ms) and calm_windows >= 3:
		return _step_up(current)
	return current


func _apply() -> void:
	get_tree().root.scaling_3d_scale = scale
