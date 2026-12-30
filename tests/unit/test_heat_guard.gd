extends GutTest
## What a hot phone gives up (HeatGuard), and what it never does: the frame cap.

const WINDOW: float = 0.75


func test_heat_takes_one_thing_at_a_time_and_never_in_a_fight() -> void:
	var h: HeatGuard = HeatGuard.new()
	for i: int in 400:
		h.window(WINDOW, 12.0, 16.7, true, true, HeatGuard.THROTTLING)
	assert_eq(h.level, HeatGuard.Step.NONE, "not in a fight")
	h.window(WINDOW, 12.0, 16.7, false, true, HeatGuard.THROTTLING)
	assert_eq(h.level, HeatGuard.Step.GLOW)
	h.window(WINDOW, 12.0, 16.7, false, true, HeatGuard.THROTTLING)
	assert_eq(h.level, HeatGuard.Step.GLOW, "one at a time")
	for i: int in int(HeatGuard.STEP_GAP * 3.0 / WINDOW):
		h.window(WINDOW, 12.0, 16.7, false, true, HeatGuard.THROTTLING)
	assert_eq(h.level, HeatGuard.Step.FOLIAGE)
	for i: int in int(HeatGuard.COOL_FOR * 4.0 / WINDOW):
		h.window(WINDOW, 8.0, 16.7, false, true, 0)
	assert_eq(h.level, HeatGuard.Step.NONE, "a cool phone gets it all back")


## Owner, 2026-12-30: "Steady frames" held the phone at 30 fps. The cap is the player's.
func test_late_frames_never_lower_the_frame_cap() -> void:
	var a: AdaptiveResolution = Settings.adaptive
	var scale: float = a.scale
	var reduced: bool = a.reduced_detail
	for i: int in 40:
		a._adjust(24.0, 38.0, 1000.0 / 60.0)
		a._watch_heat(24.0)
	assert_eq(Engine.max_fps, Settings.max_fps)
	a.heat = HeatGuard.new()
	a.set_reduced_detail(reduced)
	a.scale = scale
	a._apply()
