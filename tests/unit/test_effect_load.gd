extends GutTest
## The order effects are thinned out in when frames come late (EffectLoad).


func after_each() -> void:
	EffectLoad.reset()


func test_late_frames_cut_far_sparks_then_smoke_then_brass_and_never_blood() -> void:
	const SLOT: float = 1.0 / 60.0
	EffectLoad.reset()
	for i: int in 60:
		EffectLoad.step(SLOT, SLOT)
	assert_eq(EffectLoad.cut, EffectLoad.Cut.NONE)
	assert_eq(EffectLoad.particles(&"sparks", 20, 30.0), 20, "in time: nothing is cut")
	var order: Array[int] = []
	for i: int in 60:
		EffectLoad.step(SLOT * 2.0, SLOT)
		if order.is_empty() or order[-1] != EffectLoad.cut:
			order.append(EffectLoad.cut)
	assert_eq(order, [0, 1, 2, 3] as Array[int])
	assert_lt(EffectLoad.particles(&"sparks", 20, 30.0), 10)
	assert_eq(EffectLoad.particles(&"sparks", 20, 3.0), 20, "near sparks stay")
	assert_eq(EffectLoad.particles(&"blood", 20, 30.0), 20, "blood stays")
	for i: int in 400:
		EffectLoad.step(SLOT, SLOT)
	assert_eq(EffectLoad.cut, EffectLoad.Cut.NONE, "back when the frames are in time")
