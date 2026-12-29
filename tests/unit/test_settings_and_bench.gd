extends GutTest


func test_next_in_cycles_and_wraps() -> void:
	var values: Array[float] = [0.7, 0.8, 1.0]
	assert_eq(Settings.next_in(values, 0.7), 0.8)
	assert_eq(Settings.next_in(values, 1.0), 0.7)
	assert_eq(Settings.next_in(values, 0.55), 0.7)


func test_bench_summary() -> void:
	var frames: PackedFloat32Array = PackedFloat32Array()
	for i: int in 100:
		frames.append(10.0)
	frames[99] = 40.0
	var r: Dictionary = FrameBench.summarize(frames)
	var count: int = r["frames"]
	var avg: float = r["avg_ms"]
	var p50: float = r["p50_ms"]
	var p99: float = r["p99_ms"]
	var worst: float = r["max_ms"]
	assert_eq(count, 100)
	assert_almost_eq(avg, 10.3, 0.001)
	assert_eq(p50, 10.0)
	assert_eq(p99, 10.0)
	assert_eq(worst, 40.0)
	var low: float = r["low_1pct_fps"]
	assert_eq(low, 25.0, "one 40 ms hitch in a hundred frames")
	var buckets: Dictionary[String, int] = r["frame_buckets_ms"]
	assert_eq(buckets["<=16.7"], 99)
	assert_eq(buckets[">33.4"], 1)


func test_bench_summary_empty() -> void:
	var r: Dictionary = FrameBench.summarize(PackedFloat32Array())
	var count: int = r["frames"]
	var avg: float = r["avg_ms"]
	assert_eq(count, 0)
	assert_eq(avg, 0.0)
	var low: float = r["low_1pct_fps"]
	assert_eq(low, 0.0)


func test_interrupted_benchmark_restores_cap_and_uses_real_frames() -> void:
	var cap: int = Engine.max_fps
	var held: bool = Settings.adaptive.held
	var before: float = Settings.adaptive.frame_seconds
	var bench: FrameBench = FrameBench.new()
	add_child(bench)
	bench.start(1.0)
	assert_true(Settings.adaptive.held)
	assert_eq(Engine.max_fps, 0)
	Settings.adaptive.frame_seconds = 0.025
	bench._process(0.005)  # skip the partial frame at the start
	bench._process(0.005)  # 5 ms of simulated time at 0.2x
	assert_almost_eq(bench.progress(), 0.025, 0.00001)
	bench.free()
	Settings.adaptive.frame_seconds = before
	assert_eq(Engine.max_fps, cap)
	assert_eq(Settings.adaptive.held, held)


func test_look_speed_steps_without_wrapping_and_scales_the_stick() -> void:
	var saved: float = Settings.look_sensitivity
	Settings.look_sensitivity = 1.0
	Settings.step_look_sensitivity(1)
	assert_almost_eq(Settings.look_sensitivity, 1.15, 0.001)
	for i: int in 20:
		Settings.step_look_sensitivity(-1)
	assert_almost_eq(Settings.look_sensitivity, Settings.LOOK_SPEEDS[0], 0.001, "stops at the slowest")
	Settings.cycle_look_sensitivity()
	assert_gt(Settings.look_sensitivity, Settings.LOOK_SPEEDS[0])
	Settings.look_sensitivity = saved
	Settings.save_settings()


func test_default_look_is_slower_than_m1a() -> void:
	# Playtest 2026-11-01: "a little too sensitive". M1a's Standard curve turned 240°/s.
	var look: LookConfig = load("res://data/input/look_standard.tres") as LookConfig
	assert_lt(look.yaw_speed_deg, 200.0)
	assert_lt(look.yaw_speed_deg * look.full_tilt_boost, 300.0, "full-tilt turn stays controllable")


func test_cutout_margins_follow_the_window_and_canvas_scale() -> void:
	var canvas := Vector2(1604, 720)
	var screen := Rect2i(0, 0, 3208, 1440)
	var left := Rect2i(110, 0, 3098, 1400)
	var right := Rect2i(0, 0, 3098, 1400)
	assert_eq(Settings.canvas_insets(screen, left, canvas), Vector4(55, 0, 0, 20))
	assert_eq(Settings.canvas_insets(screen, right, canvas), Vector4(0, 0, 55, 20))
	assert_eq(Settings.canvas_insets(left, left, canvas), Vector4.ZERO, "the OS already inset this window")
	assert_eq(Settings.canvas_insets(screen, Rect2i(), canvas), Vector4.ZERO, "no cutout information")


func test_benchmark_report_reads_without_the_app() -> void:
	var r: Dictionary = FrameBench.summarize(PackedFloat32Array([16.0, 17.0, 50.0]))
	r.merge({"map": "Red Teak camp", "gpu_avg_ms": 11.0, "gpu_p95_ms": 14.0, "render_cpu_avg_ms": 3.0,
			"draws_avg": 140.0, "draws_p95": 170.0, "prims_avg": 201000.0, "prims_p95": 260000.0,
			"memory_peak": 1100000000, "memory_total": 3700000000, "video_memory": 512000000,
			"slices": [{"fps": 58.2, "heat": -1, "memory": 0}, {"fps": 51.0, "heat": 2, "memory": 0}],
			"warmup_worst_ms": 120.0, "kills": 14})
	var reports: Array[Dictionary] = [r]
	var text: String = BenchFight.report_text(reports, "2026-12-22 12:00")
	assert_string_contains(text, "RED TEAK CAMP")
	assert_string_contains(text, "slowest 1 % 20.0 fps")
	assert_string_contains(text, "1 of 3 frames over 33.4 ms")
	assert_string_contains(text, "GPU 11.0 ms")
	assert_string_contains(text, "memory 1.10 of 3.7 GB")
	assert_string_contains(text, "heat every 10 s: ? moderate")
	# Keep old reports readable, and show what this map actually drew.
	r["render_scale"] = 0.725
	r["reduced_detail"] = true
	r["pipeline_compilations"] = {"draw": 2, "specialization": 8, "mesh": 4, "surface": 0, "canvas": 1}
	text = BenchFight.report_text(reports, "2026-12-22 12:00")
	assert_string_contains(text, "measured 3D scale 72.5 %")
	assert_string_contains(text, "distant geometry reduced")
	assert_string_contains(text, "2 at draw, 8 specialized")
