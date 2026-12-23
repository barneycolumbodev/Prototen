extends GutTest
## The even frame rate (FramePacer) and what a hot phone gives up (HeatGuard).

const WINDOW: float = 0.75


func _pacer() -> FramePacer:
	var p: FramePacer = FramePacer.new()
	p.reset(60)
	p.refresh = 120.0
	return p


func test_a_phone_that_cannot_hold_60_gets_an_even_40() -> void:
	var p: FramePacer = _pacer()
	for i: int in 20:
		p.window(WINDOW, 22.0, 21.0, true, true)
	assert_eq(p.rate, 60, "fewer pixels are tried first")
	for i: int in 6:
		p.window(WINDOW, 22.0, 21.0, false, true)
	assert_eq(p.rate, 40)


func test_it_comes_back_to_60_after_the_fight_and_waits_longer_each_time() -> void:
	var p: FramePacer = _pacer()
	for i: int in 6:
		p.window(WINDOW, 22.0, 21.0, false, true)
	for i: int in 2000:
		p.window(WINDOW, 25.0, 9.0, false, true)
	assert_eq(p.rate, 40, "never up in a fight")
	p.window(WINDOW, 25.0, 9.0, false, false)
	assert_eq(p.rate, 60)
	for i: int in 30:
		p.window(WINDOW, 22.0, 21.0, false, false)
	assert_eq(p.rate, 40, "it didn't last")
	for i: int in int(FramePacer.RETRY * 1.5 / WINDOW):
		p.window(WINDOW, 25.0, 9.0, false, false)
	assert_eq(p.rate, 40, "so the next try waits longer")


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
