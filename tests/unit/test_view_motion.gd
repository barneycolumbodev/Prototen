extends GutTest
## The view's shake and kick budget (docs/design.md §5.3b).

var view: ViewMotion


func before_each() -> void:
	view = ViewMotion.new(load("res://data/player/view_motion.tres") as ViewMotionConfig)


func test_one_blast_looks_as_it_did_and_a_pile_of_them_stays_readable() -> void:
	view.add_shake(1.0)
	assert_almost_eq(view.shake, 1.25, 0.001, "a grenade at arm's length")
	for i: int in 6:
		view.add_shake(1.0)
	assert_almost_eq(view.shake, view.cfg.shake_stack_max, 0.001, "six more on top")
	view.add_shake(1.6)
	assert_almost_eq(view.shake, 2.0, 0.001, "the boss's ground pound alone is stronger than that")


func test_a_stack_stays_under_the_ceiling_and_recoil_is_never_cut() -> void:
	var recoil := Vector3(6.0, 1.0, 0.5)
	var parts: Array[Vector3] = [Vector3(7.0, 3.0, 2.0), Vector3(6.8, -2.5, -5.2), Vector3(4.0, 0.0, 1.0)]
	var k: float = view.limit(recoil, parts)
	assert_lt(k, 1.0)
	var rest: Vector3 = parts[0] + parts[1] + parts[2]
	assert_almost_eq((recoil + rest * k).length(), view.cfg.ceiling_deg, 0.01)
	parts = [Vector3(14.4, 10.8, 6.4)]
	assert_eq(view.limit(Vector3.ZERO, parts), 1.0, "one event alone shows whole")
	assert_eq(view.limit(Vector3(20.0, 0.0, 0.0), [Vector3(5.0, 0.0, 0.0)] as Array[Vector3]), 0.0, "recoil over the ceiling leaves no room")


func test_a_kick_moves_like_the_guns_own_spring() -> void:
	var gun := Spring.new(9.0, 0.75)
	var old := Spring.new(9.0, 0.75)
	gun.kick(Vector3(1.1, 0.2, 0.0))
	view.step_kick(0.0, gun)
	view.kick.kick(Vector3(-1.6, 2.2, 4.5))
	old.kick(Vector3(1.1, 0.2, 0.0) + Vector3(-1.6, 2.2, 4.5))
	for i: int in 20:
		gun.step(1.0 / 60.0)
		view.step_kick(1.0 / 60.0, gun)
		old.step(1.0 / 60.0)
		assert_almost_eq(gun.value + view.kick.value, old.value, Vector3.ONE * 0.0005)
