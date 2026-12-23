extends GutTest
## The results screen: what killed you, from where, and the best so far
## (docs/polish-plan.md F5).

const PROFILE: String = "user://test_kill_report.cfg"


func after_each() -> void:
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))


func test_the_direction_is_said_in_words() -> void:
	assert_eq(KillReport.side(0.0), "in front of you")
	assert_eq(KillReport.side(deg_to_rad(90)), "on your right")
	assert_eq(KillReport.side(deg_to_rad(-140)), "behind you on the left")
	assert_eq(KillReport.side(deg_to_rad(178)), "behind you")


func test_the_best_before_this_run_is_kept_for_the_screen() -> void:
	var first := RunProfile.new(PROFILE)
	assert_null(first.record_run("chinatown", "Phantom", 4, 30, 0, 5, -1.0, 9, 400.0).before, "nothing to beat yet")
	var second := RunProfile.new(PROFILE)
	var out := second.record_run("chinatown", "Phantom", 3, 41, 0, 2, -1.0, 12, 300.0)
	assert_eq(out.before.best_kills, 30)
	assert_eq(out.before.best_headshots, 9)
	assert_almost_eq(out.before.longest_sec, 400.0, 0.1)
	var saved := RunProfile.new(PROFILE).map_records["chinatown"] as RunProfile.MapRecord
	assert_eq(saved.best_kills, 41)
	assert_eq(saved.best_hand_kills, 5)
	assert_almost_eq(saved.longest_sec, 400.0, 0.1)
